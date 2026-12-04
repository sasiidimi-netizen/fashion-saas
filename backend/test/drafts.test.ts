import test from 'node:test';
import assert from 'node:assert/strict';
import { seed } from './seed.js';

// Phase 5: abandoned checkouts are list-only; draft orders complete via the real pipeline.
test('abandoned checkouts: capture, idle window, cleared by an order, tenancy', async () => {
  const { app, db, st, h, kurta } = await seed();
  const v = (await db.query<any>("select id from variants where product_id=$1 and on_hand>0 order by id limit 1", [kurta.id])).rows[0].id;
  const cap = '/public/mundakkal/checkout-capture', A = `/v1/stores/${st.id}/abandoned-checkouts`;
  assert.equal((await app.inject({ method: 'POST', url: cap, payload: { phone: '123', items: [{ variant_id: v, qty: 1 }] } })).statusCode, 400);
  assert.equal((await app.inject({ method: 'POST', url: cap, payload: { phone: '9876543210', items: [{ variant_id: 'zz', qty: 1 }] } })).statusCode, 400);
  assert.equal((await app.inject({ method: 'POST', url: '/public/ghost-x/checkout-capture', payload: { phone: '9876543210', items: [{ variant_id: v, qty: 1 }] } })).statusCode, 404);
  assert.equal((await app.inject({ method: 'POST', url: cap, payload: { phone: '9876543210', name: 'Meera', items: [{ variant_id: v, qty: 2 }] } })).statusCode, 200);
  // Fresh capture is not abandoned yet.
  assert.equal((await app.inject({ method: 'GET', url: A, headers: h })).json().checkouts.length, 0);
  await db.query("update checkouts set updated_at=now()-interval '2 hours'");
  const l = (await app.inject({ method: 'GET', url: A, headers: h })).json().checkouts;
  assert.equal(l.length, 1);
  assert.equal(l[0].name, 'Meera'); assert.equal(l[0].lines[0].qty, 2); assert.ok(l[0].subtotal_paise > 0);
  // Tenancy.
  const o = (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'o2@x.com', password: 'correct-horse-9' } })).json().access_token;
  assert.equal((await app.inject({ method: 'GET', url: A, headers: { authorization: 'Bearer ' + o } })).statusCode, 404);
  // An order from that phone clears it.
  await app.inject({ method: 'POST', url: '/public/mundakkal/orders', headers: { 'idempotency-key': 'abandon-test-1' }, payload: { items: [{ variant_id: v, qty: 1 }], customer: { name: 'Meera', phone: '9876543210' }, address: { line1: '12 Main Rd', city: 'Kalpetta', state: 'Kerala', pincode: '673121' } } });
  assert.equal((await app.inject({ method: 'GET', url: A, headers: h })).json().checkouts.length, 0);
});

test('draft orders: validate, list, complete into a real order, delete', async () => {
  const { app, db, st, h, kurta } = await seed();
  const v = (await db.query<any>("select id from variants where product_id=$1 and on_hand>0 order by id limit 1", [kurta.id])).rows[0].id;
  const D = `/v1/stores/${st.id}/draft-orders`;
  const body = { customer: { name: 'Ravi', phone: '9123456780' }, address: { line1: '5 Temple St', city: 'Kalpetta', state: 'Kerala', pincode: '673121' }, items: [{ variant_id: v, qty: 1 }], note: 'Phone order' };
  assert.equal((await app.inject({ method: 'POST', url: D, headers: h, payload: { ...body, customer: { name: 'R', phone: '1' } } })).statusCode, 400);
  assert.equal((await app.inject({ method: 'POST', url: D, headers: h, payload: { ...body, rogue: 1 } })).statusCode, 400);
  assert.equal((await app.inject({ method: 'POST', url: D, headers: h, payload: { ...body, items: [{ variant_id: 'nope', qty: 1 }] } })).statusCode, 422);
  const d = (await app.inject({ method: 'POST', url: D, headers: h, payload: body })).json();
  assert.equal(d.status, 'open'); assert.equal(d.lines[0].qty, 1);
  assert.equal((await app.inject({ method: 'GET', url: D, headers: h })).json().drafts.length, 1);
  const before = Number((await db.query<any>('select on_hand-reserved a from variants where id=$1', [v])).rows[0].a);
  const c = await app.inject({ method: 'POST', url: `${D}/${d.id}/complete`, headers: h });
  assert.equal(c.statusCode, 200);
  const done = c.json(); assert.ok(done.order_id && done.number);
  assert.equal(Number((await db.query<any>('select on_hand-reserved a from variants where id=$1', [v])).rows[0].a), before - 1);
  assert.equal((await db.query<any>('select customer_name from orders where id=$1', [done.order_id])).rows[0].customer_name, 'Ravi');
  assert.equal((await app.inject({ method: 'POST', url: `${D}/${d.id}/complete`, headers: h })).statusCode, 409);
  assert.equal((await app.inject({ method: 'GET', url: `${D}/${d.id}`, headers: h })).json().status, 'completed');
  // Completed drafts cannot be deleted; open ones can; other tenants get 404.
  assert.equal((await app.inject({ method: 'DELETE', url: `${D}/${d.id}`, headers: h })).statusCode, 404);
  const d2 = (await app.inject({ method: 'POST', url: D, headers: h, payload: body })).json();
  const o = (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'o3@x.com', password: 'correct-horse-9' } })).json().access_token;
  assert.equal((await app.inject({ method: 'DELETE', url: `${D}/${d2.id}`, headers: { authorization: 'Bearer ' + o } })).statusCode, 404);
  assert.equal((await app.inject({ method: 'DELETE', url: `${D}/${d2.id}`, headers: h })).statusCode, 200);
});

test('draft orders: paused store and COD off give clear errors, nothing created', async () => {
  const { app, db, st, h, kurta } = await seed();
  const v = (await db.query<any>("select id from variants where product_id=$1 and on_hand>0 order by id limit 1", [kurta.id])).rows[0].id;
  const D = `/v1/stores/${st.id}/draft-orders`;
  const body = { customer: { name: 'Ravi', phone: '9123456780' }, address: { line1: '5 Temple St', city: 'Kalpetta', state: 'Kerala', pincode: '673121' }, items: [{ variant_id: v, qty: 1 }] };
  const d = (await app.inject({ method: 'POST', url: D, headers: h, payload: body })).json();
  await db.query("update stores set cod_enabled=false where id=$1", [st.id]);
  const r1 = await app.inject({ method: 'POST', url: `${D}/${d.id}/complete`, headers: h });
  assert.equal(r1.statusCode, 422); assert.equal(r1.json().error, 'cod_disabled');
  await db.query("update stores set cod_enabled=true, status='draft' where id=$1", [st.id]);
  const r2 = await app.inject({ method: 'POST', url: `${D}/${d.id}/complete`, headers: h });
  assert.equal(r2.json().error, 'store_not_published');
  assert.equal((await db.query<any>('select count(*)::int n from orders')).rows[0].n, 0);
  assert.equal((await app.inject({ method: 'GET', url: `${D}/${d.id}`, headers: h })).json().status, 'open');
});
