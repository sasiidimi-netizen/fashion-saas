import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

async function setup() {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true });
  const tok = async (e: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json().access_token;
  const h = { authorization: 'Bearer ' + (await tok('r@x.com')) };
  const call = (method: any, url: string, payload?: any, headers: any = h) => app.inject({ method, url, payload, headers });
  const s = (await call('POST', '/v1/stores', { name: 'Ret', slug: 'ret' })).json();
  const b = `/v1/stores/${s.id}`;
  await call('PATCH', `${b}/settings`, { status: 'published', shipping_flat_paise: 5000 });
  const p = (await call('POST', `${b}/products`, { title: 'Kurta', price_paise: 79900, status: 'active' })).json();
  const vm = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'K-M', size: 'M', colour: 'Red', initial_stock: 5 })).json();
  const vl = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'K-L', size: 'L', colour: 'Red', initial_stock: 3 })).json();
  const stock = async (id: string) => Number((await db.query<any>('select on_hand from variants where id=$1', [id])).rows[0].on_hand);
  const deliver = async (method: 'cod' | 'online') => {
    const o = (await call('POST', '/public/ret/orders', { items: [{ variant_id: vm.id, qty: 2 }], payment_method: method, customer: { name: 'Asha', phone: '9876543210' },
      address: { line1: '12 MG Road', city: 'Kochi', state: 'Kerala', pincode: '682001' } }, { 'idempotency-key': 'k' + Math.random() })).json();
    return o;
  };
  const move = async (id: string, to: string) => { const r = await call('POST', `${b}/orders/${id}/transition`, { to }); assert.equal(r.statusCode, 200, to + r.body); };
  return { db, app, call, b, h, s, vm, vl, stock, deliver, move, tok };
}

test('returns: customer verification, eligibility, lifecycle, restock, refund and exchange stock', async () => {
  const t = await setup();
  const o = await t.deliver('cod'); const id = o.id ?? o.order_id;
  const lookup = (phone: string, oid = id) => t.app.inject({ method: 'POST', url: '/public/ret/returns/lookup', payload: { order_id: oid, phone } });
  assert.equal((await lookup('9999999999')).statusCode, 403); // wrong phone
  let l = (await lookup('98765 43210')).json(); // formatting tolerated
  assert.equal(l.eligible, false); assert.match(l.reason, /after the order is delivered/);
  for (const to of ['confirmed', 'packed', 'shipped', 'delivered']) await t.move(id, to);
  l = (await lookup('9876543210')).json(); assert.equal(l.eligible, true); assert.equal(l.items[0].available, 2);
  const itemId = Number(l.items[0].id);
  const req = (payload: object) => t.app.inject({ method: 'POST', url: '/public/ret/returns', payload: { order_id: id, phone: '9876543210', reason: 'size_too_small', ...payload } });
  assert.equal((await req({ kind: 'return', items: [{ order_item_id: itemId, qty: 3 }] })).statusCode, 422); // more than bought
  assert.equal((await req({ kind: 'exchange', items: [{ order_item_id: itemId, qty: 1 }] })).statusCode, 422); // exchange needs a variant
  assert.equal((await req({ kind: 'exchange', items: [{ order_item_id: itemId, qty: 1, exchange_variant_id: 'nope' }] })).statusCode, 422);
  const ex = (await req({ kind: 'exchange', items: [{ order_item_id: itemId, qty: 1, exchange_variant_id: t.vl.id }] }));
  assert.equal(ex.statusCode, 201); const exId = ex.json().id;
  const rt = (await req({ kind: 'return', reason: 'defective', items: [{ order_item_id: itemId, qty: 2 }] })); // only 1 unit left
  assert.equal(rt.statusCode, 422);
  const rt1 = await req({ kind: 'return', reason: 'defective', items: [{ order_item_id: itemId, qty: 1 }] }); assert.equal(rt1.statusCode, 201); const rtId = rt1.json().id;
  assert.equal(rt1.json().number, 2);
  const tr = (rid: string, to: string, extra: object = {}) => t.call('POST', `${t.b}/returns/${rid}/transition`, { to, ...extra });
  // lifecycle is enforced
  assert.equal((await tr(rtId, 'refunded')).statusCode, 409);
  assert.equal((await tr(rtId, 'rejected')).statusCode, 422); // reject needs a reason
  // return: approve, receive, inspect (restock), refund
  const before = await t.stock(t.vm.id);
  for (const to of ['approved', 'received']) assert.equal((await tr(rtId, to)).statusCode, 200, to);
  assert.equal((await tr(rtId, 'inspected', { restock: true })).statusCode, 200);
  assert.equal(await t.stock(t.vm.id), before + 1);
  assert.equal((await tr(rtId, 'exchange_processing')).statusCode, 422);
  assert.equal((await tr(rtId, 'refund_pending', { refund_paise: 99_999_999 })).statusCode, 422);
  assert.equal((await tr(rtId, 'refund_pending', { refund_paise: 50000 })).statusCode, 200);
  assert.equal((await tr(rtId, 'refunded')).statusCode, 200);
  assert.equal((await tr(rtId, 'completed')).statusCode, 200);
  const d = (await t.call('GET', `${t.b}/returns/${rtId}`)).json(); assert.equal(d.status, 'completed'); assert.equal(d.refund_method, 'manual'); assert.equal(Number(d.refund_paise), 50000); assert.equal(d.events.length, 7);
  // exchange: replacement stock is taken when processing starts
  for (const to of ['approved', 'received', 'inspected']) assert.equal((await tr(exId, to, { restock: false })).statusCode, 200, to);
  const lBefore = await t.stock(t.vl.id);
  assert.equal((await tr(exId, 'exchange_processing')).statusCode, 200);
  assert.equal(await t.stock(t.vl.id), lBefore - 1);
  assert.equal((await tr(exId, 'completed')).statusCode, 200);
  assert.equal((await t.call('GET', `${t.b}/returns?status=completed`)).json().returns.length, 2);
  // public timeline hides nothing private but never leaks other order data
  const pub = (await t.app.inject({ method: 'GET', url: `/public/ret/returns/${rtId}` })).json(); assert.equal(pub.status, 'completed'); assert.ok(!('order_id' in pub));
  // roles and tenants
  const other = { authorization: 'Bearer ' + (await t.tok('o@x.com')) };
  assert.equal((await t.call('GET', `${t.b}/returns`, undefined, other)).statusCode, 404);
  // settings: returns off blocks new requests; non-returnable product blocks too
  await t.call('PATCH', `${t.b}/return-settings`, { returns_enabled: false, exchanges_enabled: false });
  assert.match((await lookup('9876543210')).json().reason, /does not accept/);
  await t.call('PATCH', `${t.b}/return-settings`, { returns_enabled: true, exchanges_enabled: true, return_days: 0 });
  await t.db.query("update order_events set at = now() - interval '2 days' where order_id=$1 and to_status='delivered'", [id]);
  assert.match((await lookup('9876543210')).json().reason, /window has ended/);
});

test('returns: online refund goes through the payment provider and non-returnable items are refused', async () => {
  const t = await setup();
  const o = await t.deliver('online'); const id = o.id ?? o.order_id;
  const pay = (await t.db.query<any>('select * from payments where order_id=$1', [id])).rows[0];
  await t.db.query("update payments set status='paid' where id=$1", [pay.id]); await t.db.query("update orders set payment_status='paid' where id=$1", [id]);
  for (const to of ['confirmed', 'packed', 'shipped', 'delivered']) await t.move(id, to);
  const itemId = Number((await t.db.query<any>('select id from order_items where order_id=$1', [id])).rows[0].id);
  const pid = (await t.db.query<any>('select product_id from variants where id=$1', [t.vm.id])).rows[0].product_id;
  assert.equal((await t.call('PATCH', `${t.b}/products/${pid}/returnable`, { returnable: false })).statusCode, 200);
  const send = () => t.app.inject({ method: 'POST', url: '/public/ret/returns', payload: { order_id: id, phone: '9876543210', kind: 'return', reason: 'changed_mind', items: [{ order_item_id: itemId, qty: 1 }] } });
  assert.equal((await send()).statusCode, 422);
  await t.call('PATCH', `${t.b}/products/${pid}/returnable`, { returnable: true });
  const rid = (await send()).json().id;
  for (const to of ['approved', 'received', 'inspected']) await t.call('POST', `${t.b}/returns/${rid}/transition`, { to });
  await t.call('POST', `${t.b}/returns/${rid}/transition`, { to: 'refund_pending' });
  assert.equal((await t.call('POST', `${t.b}/returns/${rid}/transition`, { to: 'refunded' })).statusCode, 200);
  const d = (await t.call('GET', `${t.b}/returns/${rid}`)).json(); assert.equal(d.refund_method, 'original_payment');
  assert.equal(Number((await t.db.query<any>('select refunded_paise from payments where id=$1', [pay.id])).rows[0].refunded_paise), 79900);
});
