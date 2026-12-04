import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

async function setup() {
  const app = await buildApp(await openTestDb(), { jwtSecret: 'x'.repeat(40) });
  const reg = async (email: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email, password: 'correct-horse-9' } })).json().access_token as string;
  const a = await reg('a@x.com'), o = await reg('o@x.com');
  const as = (t: string) => (method: any, url: string, payload?: any, headers: any = {}) => app.inject({ method, url, payload, headers: { authorization: 'Bearer ' + t, ...headers } });
  const call = as(a), other = as(o);
  const pub = (method: any, url: string, payload?: any, headers: any = {}) => app.inject({ method, url, payload, headers });
  const s = (await call('POST', '/v1/stores', { name: 'Alpha', slug: 'alpha' })).json();
  const b = `/v1/stores/${s.id}`;
  await call('PATCH', `${b}/settings`, { status: 'published' });
  const p = (await call('POST', `${b}/products`, { title: 'Kurta', price_paise: 79900, status: 'active' })).json();
  const v = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'K1', size: 'M', colour: 'Red', initial_stock: 5 })).json();
  const body = (qty: any = 1, over: any = {}) => ({ items: [{ variant_id: v.id, qty }], payment_method: 'cod',
    customer: { name: 'Asha', phone: '9876543210' }, address: { line1: '12 MG Road', city: 'Kochi', state: 'Kerala', pincode: '682001' }, ...over });
  let n = 0; const key = () => ({ 'idempotency-key': 'abuse-key-' + String(++n).padStart(6, '0') });
  return { app, call, other, pub, b, v, p, body, key };
}

test('checkout rejects bad quantities, fields and oversized input; stock untouched', async () => {
  const { pub, call, b, p, body, key } = await setup();
  for (const q of [0, -1, 1.5, '2', null, 1e9, 101]) {
    const r = await pub('POST', '/public/alpha/orders', body(q), key());
    assert.ok([400, 409, 422].includes(r.statusCode), `qty ${String(q)} => ${r.statusCode}`);
  }
  assert.equal((await pub('POST', '/public/alpha/orders', body(1, { address: { line1: 'x'.repeat(5000), city: 'K', state: 'K', pincode: '682001' } }), key())).statusCode, 400);
  assert.equal((await pub('POST', '/public/alpha/orders', body(1, { customer: { name: 'A', phone: 'abc' } }), key())).statusCode, 400);
  assert.equal((await pub('POST', '/public/alpha/orders', body(1, { address: { line1: '12 MG Road', city: 'K', state: 'K', pincode: '12' } }), key())).statusCode, 400);
  assert.equal((await pub('POST', '/public/alpha/orders', { ...body(1), items: [] }, key())).statusCode, 400);
  assert.equal((await pub('POST', '/public/alpha/orders', { ...body(1), items: Array.from({ length: 500 }, () => body().items[0]) }, key())).statusCode, 400);
  assert.equal((await pub('POST', '/public/alpha/orders', body(1, { items: [{ variant_id: 'nope', qty: 1 }] }), key())).statusCode >= 400, true);
  assert.equal((await pub('POST', '/public/alpha/orders', body(1, { coupon_code: 'x'.repeat(100) }), key())).statusCode, 400);
  const got = (await call('GET', `${b}/products/${p.id}`)).json().variants[0];
  assert.equal(got.reserved, 0);
});

test('cancel releases reserved stock exactly once; illegal transitions refused', async () => {
  const { pub, call, b, p, body, key } = await setup();
  const o = (await pub('POST', '/public/alpha/orders', body(2), key())).json();
  const st = async () => (await call('GET', `${b}/products/${p.id}`)).json().variants[0];
  assert.equal((await st()).reserved, 2);
  assert.equal((await call('POST', `${b}/orders/${o.id}/transition`, { to: 'cancelled' })).statusCode, 200);
  assert.equal((await st()).reserved, 0);
  assert.equal((await call('POST', `${b}/orders/${o.id}/transition`, { to: 'cancelled' })).statusCode, 409);
  assert.equal((await call('POST', `${b}/orders/${o.id}/transition`, { to: 'shipped' })).statusCode, 409);
  const s = await st(); assert.equal(s.reserved, 0); assert.equal(s.on_hand ?? s.stock ?? 5, 5);
  assert.equal((await call('POST', `${b}/orders/${o.id}/transition`, { to: 'bogus' })).statusCode, 400);
});

test('another seller cannot read or change this store, orders or products; unauthenticated is refused', async () => {
  const { pub, call, other, b, p, body, key } = await setup();
  const o = (await pub('POST', '/public/alpha/orders', body(1), key())).json();
  for (const [m, u, pl] of [['GET', `${b}/orders`], ['GET', `${b}/orders/${o.id}`], ['POST', `${b}/orders/${o.id}/transition`, { to: 'cancelled' }], ['GET', `${b}/products/${p.id}`], ['PATCH', `${b}/settings`, { status: 'draft' }], ['GET', `${b}/customers`], ['GET', `${b}/coupons`], ['GET', `${b}/reviews`]] as any[]) {
    const r = await other(m, u, pl); assert.ok([403, 404].includes(r.statusCode), `${m} ${u} => ${r.statusCode}`);
    const n = await pub(m, u, pl); assert.ok([401, 403, 404].includes(n.statusCode), `anon ${m} ${u} => ${n.statusCode}`);
  }
  assert.equal((await call('GET', `${b}/orders/${o.id}`)).statusCode, 200);
});

test('public review and quote endpoints reject junk', async () => {
  const { pub, p, v } = await setup();
  for (const rating of [0, 6, 2.5, 'x', null]) assert.equal((await pub('POST', '/public/alpha/reviews', { product_id: p.id, author: 'A', rating, body: 'ok' })).statusCode, 400, String(rating));
  assert.equal((await pub('POST', '/public/alpha/reviews', { product_id: p.id, author: 'A'.repeat(500), rating: 5, body: 'ok' })).statusCode, 400);
  assert.equal((await pub('POST', '/public/alpha/reviews', { product_id: p.id, author: 'A', rating: 5, body: 'y'.repeat(20000) })).statusCode, 400);
  assert.ok((await pub('POST', '/public/alpha/quote', { items: [{ variant_id: v.id, qty: -3 }], payment_method: 'cod' })).statusCode >= 400);
  assert.equal((await pub('GET', '/public/nope-store/products')).statusCode, 404);
});
