import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';
import { memoryMedia } from '../src/media.js';

// Custom pages + editable menus (Phase 4): CRUD, handle generation, strict
// validation, storefront rendering, and menu links replacing the built-ins.
test('pages and menus: CRUD, validation, storefront rendering', async () => {
  const db = await openTestDb(); const media = memoryMedia();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), media });
  const reg = async (e: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json().access_token;
  const h = { authorization: 'Bearer ' + (await reg('p@x.com')) }, other = { authorization: 'Bearer ' + (await reg('q@x.com')) };
  const st = (await app.inject({ method: 'POST', url: '/v1/stores', headers: h, payload: { name: 'Page Store', slug: 'pgs' } })).json();
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/settings`, headers: h, payload: { status: 'published' } });
  const P = `/v1/stores/${st.id}/pages`, M = `/v1/stores/${st.id}/menus`;

  // Validation and tenancy.
  assert.equal((await app.inject({ method: 'POST', url: P, headers: h, payload: { title: '' } })).statusCode, 400);
  assert.equal((await app.inject({ method: 'POST', url: P, headers: h, payload: { title: 'X', rogue: 1 } })).statusCode, 400);
  assert.equal((await app.inject({ method: 'POST', url: P, headers: other, payload: { title: 'X' } })).statusCode, 404);

  // Create two pages; duplicate titles get unique handles.
  const p1 = (await app.inject({ method: 'POST', url: P, headers: h, payload: { title: 'Our Story!', body: 'We weave in Wayanad.\n\nEvery piece is <b>hand</b>-made.' } })).json();
  assert.equal(p1.handle, 'our-story');
  const p2 = (await app.inject({ method: 'POST', url: P, headers: h, payload: { title: 'Our Story', published: false } })).json();
  assert.equal(p2.handle, 'our-story-2');
  const listed = (await app.inject({ method: 'GET', url: P, headers: h })).json();
  assert.equal(listed.pages.length, 2);

  // Published page renders escaped; unpublished 404s.
  const page = (await app.inject({ method: 'GET', url: '/s/pgs/pages/our-story' })).body;
  assert.match(page, /<h1[^>]*>Our Story!<\/h1>/);
  assert.match(page, /&lt;b&gt;hand&lt;\/b&gt;-made/);
  assert.ok(!/<b>hand/.test(page));
  assert.equal((await app.inject({ method: 'GET', url: '/s/pgs/pages/our-story-2' })).statusCode, 404);
  assert.match((await app.inject({ method: 'GET', url: '/s/pgs/sitemap.xml' })).body, /\/pages\/our-story/);

  // Edit and delete.
  assert.equal((await app.inject({ method: 'PATCH', url: `${P}/${p1.id}`, headers: h, payload: { published: false } })).statusCode, 200);
  assert.equal((await app.inject({ method: 'GET', url: '/s/pgs/pages/our-story' })).statusCode, 404);
  assert.equal((await app.inject({ method: 'PATCH', url: `${P}/${p2.id}`, headers: h, payload: { published: true } })).statusCode, 200);
  assert.equal((await app.inject({ method: 'GET', url: '/s/pgs/pages/our-story-2' })).statusCode, 200);
  assert.equal((await app.inject({ method: 'DELETE', url: `${P}/${p1.id}`, headers: h })).statusCode, 200);
  assert.equal((await app.inject({ method: 'DELETE', url: `${P}/${p1.id}`, headers: h })).statusCode, 404);

  // Menus: validation, roundtrip, storefront application.
  assert.equal((await app.inject({ method: 'PUT', url: M, headers: h, payload: { header: [{ label: 'X', url: 'ftp://no' }], footer: [] } })).statusCode, 400);
  assert.equal((await app.inject({ method: 'PUT', url: M, headers: h, payload: { header: [{ label: 'X', url: '/shop', extra: 1 }], footer: [] } })).statusCode, 400);
  const menus = { header: [{ label: 'Shop', url: '/shop' }, { label: 'Our story', url: '/pages/our-story-2' }, { label: 'Instagram', url: 'https://instagram.com/pg' }], footer: [{ label: 'Track order', url: '/policy/contact' }] };
  assert.equal((await app.inject({ method: 'PUT', url: M, headers: h, payload: menus })).statusCode, 200);
  assert.deepEqual((await app.inject({ method: 'GET', url: M, headers: h })).json(), menus);

  const home = (await app.inject({ method: 'GET', url: '/s/pgs' })).body;
  assert.match(home, /<a class="nl" href="\/s\/pgs\/pages\/our-story-2">Our story<\/a>/); // nav
  assert.match(home, /<a href="\/s\/pgs\/pages\/our-story-2">Our story<\/a>/); // drawer
  assert.match(home, /href="https:\/\/instagram\.com\/pg"/);
  assert.match(home, /<a href="\/s\/pgs\/policy\/contact">Track order<\/a>/); // footer
  assert.ok(!/All products/.test(home), 'built-in footer links replaced');

  // Clearing the menus restores the built-in links.
  await app.inject({ method: 'PUT', url: M, headers: h, payload: { header: [], footer: [] } });
  const home2 = (await app.inject({ method: 'GET', url: '/s/pgs' })).body;
  assert.match(home2, /All products/);
  assert.match(home2, /<a class="nl" href="\/s\/pgs\/collections">Collections<\/a>/);
});
