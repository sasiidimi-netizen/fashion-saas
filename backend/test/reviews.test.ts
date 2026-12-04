import test from 'node:test';
import assert from 'node:assert/strict';
import { seed } from './seed.js';

// Product reviews (Phase 5): moderated, honeypot-guarded, tenant-isolated.
test('reviews: submit, moderate, display, validation, spam, tenancy', async () => {
  const { app, st, h, kurta, db } = await seed();
  const pub = '/public/mundakkal/reviews', R = `/v1/stores/${st.id}/reviews`;
  const good = { product_id: kurta.id, author: 'Anjali', rating: 5, body: 'Lovely <b>fabric</b>' };

  // Validation.
  for (const bad of [{ ...good, rating: 0 }, { ...good, rating: 6 }, { ...good, rating: 4.5 }, { ...good, author: '' }, { author: 'A', rating: 3 }])
    assert.equal((await app.inject({ method: 'POST', url: pub, payload: bad })).statusCode, 400);
  assert.equal((await app.inject({ method: 'POST', url: pub, payload: { ...good, product_id: 'nope' } })).statusCode, 404);
  assert.equal((await app.inject({ method: 'POST', url: '/public/ghost-store/reviews', payload: good })).statusCode, 404);

  // Submit -> pending, not shown yet.
  assert.equal((await app.inject({ method: 'POST', url: pub, payload: good })).json().ok, true);
  const pdp = `/s/mundakkal/p/${kurta.id}`;
  let page = (await app.inject({ method: 'GET', url: pdp })).body;
  assert.match(page, /id="rv-go"/);
  assert.ok(!page.includes('Anjali'));
  const l = (await app.inject({ method: 'GET', url: R + '?status=pending', headers: h })).json();
  assert.equal(l.reviews.length, 1);
  assert.equal(l.counts.pending, 1);

  // Approve -> shown with stars, average and escaped body.
  const rid = l.reviews[0].id;
  assert.equal((await app.inject({ method: 'PATCH', url: `${R}/${rid}`, headers: h, payload: { status: 'approved' } })).statusCode, 200);
  page = (await app.inject({ method: 'GET', url: pdp })).body;
  assert.match(page, /Anjali/);
  assert.match(page, /5\.0 · 1 review/);
  assert.match(page, /&lt;b&gt;fabric&lt;\/b&gt;/);
  assert.match(page, /aggregateRating/);

  // Classic-theme stores keep their exact look: no reviews block.
  await db.query("update stores set theme_id='classic' where id=$1", [st.id]);
  assert.ok(!(await app.inject({ method: 'GET', url: pdp })).body.includes('id="rv-go"'));
  await db.query("update stores set theme_id='dawn' where id=$1", [st.id]);

  // Reject -> hidden again. Bad status 400, unknown id 404.
  await app.inject({ method: 'PATCH', url: `${R}/${rid}`, headers: h, payload: { status: 'rejected' } });
  assert.ok(!(await app.inject({ method: 'GET', url: pdp })).body.includes('Anjali'));
  assert.equal((await app.inject({ method: 'PATCH', url: `${R}/${rid}`, headers: h, payload: { status: 'x' } })).statusCode, 400);
  assert.equal((await app.inject({ method: 'PATCH', url: `${R}/missing`, headers: h, payload: { status: 'approved' } })).statusCode, 404);

  // Honeypot: accepted silently, nothing stored.
  assert.equal((await app.inject({ method: 'POST', url: pub, payload: { ...good, website: 'http://spam' } })).json().ok, true);
  assert.equal((await app.inject({ method: 'GET', url: R, headers: h })).json().reviews.length, 1);

  // Other tenant cannot read or moderate.
  const o = (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'o@x.com', password: 'correct-horse-9' } })).json().access_token;
  const oh = { authorization: 'Bearer ' + o };
  assert.equal((await app.inject({ method: 'GET', url: R, headers: oh })).statusCode, 404);
  assert.equal((await app.inject({ method: 'PATCH', url: `${R}/${rid}`, headers: oh, payload: { status: 'approved' } })).statusCode, 404);
});
