import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

async function setup(stock = 3) {
  const app = await buildApp(await openTestDb(), { jwtSecret: 'x'.repeat(40) });
  const a = (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'a@x.com', password: 'correct-horse-9' } })).json().access_token;
  const call = (method: any, url: string, payload?: any, headers: any = {}) => app.inject({ method, url, payload, headers: { authorization: 'Bearer ' + a, ...headers } });
  const pub = (method: any, url: string, payload?: any, headers: any = {}) => app.inject({ method, url, payload, headers });
  const s = (await call('POST', '/v1/stores', { name: 'Alpha', slug: 'alpha' })).json();
  const b = `/v1/stores/${s.id}`;
  await call('PATCH', `${b}/settings`, { status: 'published', shipping_flat_paise: 5000, cod_fee_paise: 4000 });
  const p = (await call('POST', `${b}/products`, { title: 'Kurta', price_paise: 79900, status: 'active' })).json();
  const v = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'K1', size: 'M', colour: 'Red', initial_stock: stock })).json();
  const body = (qty = 1, over: any = {}) => ({ items: [{ variant_id: v.id, qty }], payment_method: 'cod',
    customer: { name: 'Asha', phone: '9876543210' }, address: { line1: '12 MG Road', city: 'Kochi', state: 'Kerala', pincode: '682001' }, ...over });
  return { app, call, pub, b, v, body };
}

test('unpublished store is not visible publicly; published lists active products', async () => {
  const { app, pub, call, b } = await setup();
  await call('PATCH', `${b}/settings`, { status: 'draft' });
  assert.equal((await pub('GET', '/public/alpha/products')).statusCode, 404);
  await call('PATCH', `${b}/settings`, { status: 'published' });
  const r = (await pub('GET', '/public/alpha/products')).json();
  assert.equal(r.products.length, 1); assert.equal(r.products[0].variants[0].in_stock, true);
  void app;
});

test('server computes price: quote and order ignore client totals; COD fee + shipping added', async () => {
  const { pub, v, body } = await setup();
  const q = (await pub('POST', '/public/alpha/quote', { items: [{ variant_id: v.id, qty: 2 }], payment_method: 'cod', total_paise: 1 })).json();
  assert.equal(q.subtotal_paise, 159800); assert.equal(q.total_paise, 159800 + 5000 + 4000);
  const o = await pub('POST', '/public/alpha/orders', { ...body(1), total_paise: 1, items: [{ variant_id: v.id, qty: 1, unit_price_paise: 1 }] }, { 'idempotency-key': 'key-12345678' });
  assert.equal(o.statusCode, 201); assert.equal(o.json().total_paise, 79900 + 9000); assert.equal(o.json().number, 1);
});

test('idempotency: same key returns same order and reserves stock once', async () => {
  const { pub, call, b, v, body } = await setup(3);
  const h = { 'idempotency-key': 'same-key-0001' };
  const o1 = (await pub('POST', '/public/alpha/orders', body(2), h)).json();
  const r2 = await pub('POST', '/public/alpha/orders', body(2), h);
  assert.equal(r2.statusCode, 200); assert.equal(r2.json().id, o1.id); assert.equal(r2.json().replay, true);
  const var_ = (await call('GET', `${b}/products/${(await call('GET', `${b}/products`)).json().products[0].id}`)).json().variants[0];
  assert.equal(var_.reserved, 2); assert.equal(v.id, var_.id);
  assert.equal((await pub('POST', '/public/alpha/orders', body(1))).statusCode, 400); // key required
});

test('overselling is impossible: 10 concurrent orders for 3 units => exactly 3 succeed', async () => {
  const { pub, call, b, body } = await setup(3);
  const rs = await Promise.all(Array.from({ length: 10 }, (_, i) => pub('POST', '/public/alpha/orders', body(1), { 'idempotency-key': 'race-key-' + i })));
  assert.equal(rs.filter((r) => r.statusCode === 201).length, 3);
  assert.equal(rs.filter((r) => r.statusCode === 409).length, 7);
  const list = (await call('GET', `${b}/orders`)).json().orders;
  assert.equal(list.length, 3);
  assert.deepEqual(list.map((o: any) => o.number).sort(), [1, 2, 3]);
});

test('validation: bad phone/pincode, unknown variant, qty over stock', async () => {
  const { pub, body } = await setup(1);
  const h = (k: string) => ({ 'idempotency-key': k + '-12345678' });
  assert.equal((await pub('POST', '/public/alpha/orders', body(1, { customer: { name: 'A', phone: '123' } }), h('a'))).statusCode, 400);
  assert.equal((await pub('POST', '/public/alpha/orders', body(1, { address: { line1: 'abc', city: 'Kochi', state: 'Kerala', pincode: '12' } }), h('b'))).statusCode, 400);
  assert.equal((await pub('POST', '/public/alpha/orders', body(1, { items: [{ variant_id: 'nope', qty: 1 }] }), h('c'))).statusCode, 422);
  assert.equal((await pub('POST', '/public/alpha/orders', body(2), h('d'))).statusCode, 409);
});

test('order lifecycle: stock consumed at ship, released on cancel, illegal transitions blocked, COD paid on delivery', async () => {
  const { pub, call, b, body } = await setup(5);
  const mk = async (k: string, q = 1) => (await pub('POST', '/public/alpha/orders', body(q), { 'idempotency-key': k + '-12345678' })).json();
  const o1 = await mk('o1', 2), o2 = await mk('o2', 1);
  const t = (id: string, to: string) => call('POST', `${b}/orders/${id}/transition`, { to });
  assert.equal((await t(o1.id, 'shipped')).statusCode, 409); // skipping steps
  for (const s of ['confirmed', 'packed', 'shipped']) assert.equal((await t(o1.id, s)).statusCode, 200);
  const pid = (await call('GET', `${b}/products`)).json().products[0].id;
  let v = (await call('GET', `${b}/products/${pid}`)).json().variants[0];
  assert.equal(v.on_hand, 3); assert.equal(v.reserved, 1);
  assert.equal((await t(o1.id, 'cancelled')).statusCode, 409); // can't cancel after shipping
  assert.equal((await t(o2.id, 'cancelled')).statusCode, 200);
  v = (await call('GET', `${b}/products/${pid}`)).json().variants[0];
  assert.equal(v.on_hand, 3); assert.equal(v.reserved, 0);
  assert.equal((await t(o2.id, 'confirmed')).statusCode, 409);
  await t(o1.id, 'delivered');
  const d = (await call('GET', `${b}/orders/${o1.id}`)).json();
  assert.equal(d.payment_status, 'paid'); assert.equal(d.events.length, 5); assert.equal(d.items[0].qty, 2);
  const led = (await call('GET', `${b}/variants/${v.id}/ledger`)).json().entries;
  const sale = led.find((e: any) => e.reason === 'sale'); assert.equal(sale.delta, -2);
});

test('tenant isolation on orders', async () => {
  const { app, pub, call, b, body } = await setup(2);
  const o = (await pub('POST', '/public/alpha/orders', body(1), { 'idempotency-key': 'iso-12345678' })).json();
  const bt = (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'b@x.com', password: 'correct-horse-9' } })).json().access_token;
  const sb = (await app.inject({ method: 'POST', url: '/v1/stores', payload: { name: 'Beta', slug: 'beta' }, headers: { authorization: 'Bearer ' + bt } })).json();
  const h = { authorization: 'Bearer ' + bt };
  assert.equal((await app.inject({ method: 'GET', url: `${b}/orders/${o.id}`, headers: h })).statusCode, 404);
  assert.equal((await app.inject({ method: 'GET', url: `/v1/stores/${sb.id}/orders/${o.id}`, headers: h })).statusCode, 404);
  assert.equal((await app.inject({ method: 'POST', url: `/v1/stores/${sb.id}/orders/${o.id}/transition`, payload: { to: 'confirmed' }, headers: h })).statusCode, 404);
  assert.deepEqual((await app.inject({ method: 'GET', url: `/v1/stores/${sb.id}/orders`, headers: h })).json().orders, []);
  assert.equal((await call('GET', `${b}/orders/${o.id}`)).json().status, 'new');
});

test('same idempotency key sent concurrently creates exactly one order', async () => {
  const { pub, call, b, body } = await setup(5);
  const rs = await Promise.all(Array.from({ length: 5 }, () => pub('POST', '/public/alpha/orders', body(1), { 'idempotency-key': 'dup-key-12345678' })));
  assert.ok(rs.every((r) => r.statusCode === 200 || r.statusCode === 201), rs.map((r) => r.statusCode).join());
  assert.equal(new Set(rs.map((r) => r.json().id)).size, 1);
  assert.equal((await call('GET', `${b}/orders`)).json().orders.length, 1);
});
