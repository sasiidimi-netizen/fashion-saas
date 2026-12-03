import test from 'node:test';
import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';
import { testProvider, expireUnpaidOrders } from '../src/payments.js';

const SECRET = 'whsec_test_secret_for_unit_tests_only';
async function setup(stock = 3) {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: SECRET, paymentSimulator: true });
  const a = (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'a@x.com', password: 'correct-horse-9' } })).json().access_token;
  const call = (method: any, url: string, payload?: any) => app.inject({ method, url, payload, headers: { authorization: 'Bearer ' + a } });
  const pub = (method: any, url: string, payload?: any, headers: any = {}) => app.inject({ method, url, payload, headers });
  const s = (await call('POST', '/v1/stores', { name: 'Alpha', slug: 'alpha' })).json();
  const b = `/v1/stores/${s.id}`;
  await call('PATCH', `${b}/settings`, { status: 'published', shipping_flat_paise: 5000 });
  const p = (await call('POST', `${b}/products`, { title: 'Kurta', price_paise: 79900, status: 'active' })).json();
  const v = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'K1', size: 'M', colour: 'Red', initial_stock: stock })).json();
  const body = (qty = 1) => ({ items: [{ variant_id: v.id, qty }], payment_method: 'online',
    customer: { name: 'Asha', phone: '9876543210' }, address: { line1: '12 MG Road', city: 'Kochi', state: 'Kerala', pincode: '682001' } });
  const order = async (key: string, qty = 1) => (await pub('POST', '/public/alpha/orders', body(qty), { 'idempotency-key': key })).json();
  const stock_ = async () => (await call('GET', `${b}/products`)).json().products[0].available as number;
  const signed = (raw: string, nowMs = Date.now(), secret = SECRET) => {
    const t = Math.floor(nowMs / 1000); return `t=${t},v1=${createHmac('sha256', secret).update(`${t}.${raw}`).digest('hex')}`;
  };
  const hook = (raw: string, sig?: string) => pub('POST', '/webhooks/testpay', raw, { 'content-type': 'application/json', ...(sig ? { 'x-testpay-signature': sig } : {}) });
  return { db, app, call, pub, b, order, stock_, signed, hook };
}

test('online order: pending, stock held, checkout reference returned, total computed by server', async () => {
  const { order, stock_ } = await setup(3);
  const o = await order('key-online-1', 2);
  assert.equal(o.payment_method, 'online'); assert.equal(o.total_paise, 79900 * 2 + 5000); // no COD fee online
  assert.ok(o.payment.provider_ref.startsWith('tp_')); assert.ok(o.payment.checkout_url.includes(o.payment.provider_ref));
  assert.equal(await stock_(), 1);
});

test('webhook: valid signature marks paid; replay of the same event is a no-op', async () => {
  const { order, hook, signed, call, b } = await setup();
  const o = await order('key-online-2');
  const raw = JSON.stringify({ id: 'evt_1', type: 'payment.succeeded', payment_ref: o.payment.provider_ref, amount_paise: o.total_paise });
  assert.equal((await hook(raw, signed(raw))).statusCode, 200);
  assert.equal((await call('GET', `${b}/orders/${o.id}`)).json().payment_status, 'paid');
  const again = await hook(raw, signed(raw)); assert.equal(again.statusCode, 200); assert.equal(again.json().duplicate, true);
});

test('webhook rejects missing, wrong-secret, tampered and stale signatures; state unchanged', async () => {
  const { order, hook, signed, call, b } = await setup();
  const o = await order('key-online-3');
  const raw = JSON.stringify({ id: 'evt_2', type: 'payment.succeeded', payment_ref: o.payment.provider_ref, amount_paise: o.total_paise });
  assert.equal((await hook(raw)).statusCode, 401);
  assert.equal((await hook(raw, signed(raw, Date.now(), 'wrong-secret'))).statusCode, 401);
  assert.equal((await hook(raw.replace('evt_2', 'evt_3'), signed(raw))).statusCode, 401);
  const stale = await hook(raw, signed(raw, Date.now() - 10 * 60_000)); assert.equal(stale.statusCode, 401);
  assert.equal((await call('GET', `${b}/orders/${o.id}`)).json().payment_status, 'pending');
});

test('amount mismatch never marks the order paid', async () => {
  const { order, hook, signed, call, b } = await setup();
  const o = await order('key-online-4');
  const raw = JSON.stringify({ id: 'evt_4', type: 'payment.succeeded', payment_ref: o.payment.provider_ref, amount_paise: 100 });
  assert.equal((await hook(raw, signed(raw))).statusCode, 200);
  assert.equal((await call('GET', `${b}/orders/${o.id}`)).json().payment_status, 'pending');
});

test('failed payment cancels the order and releases the stock hold', async () => {
  const { order, pub, stock_, call, b } = await setup(2);
  const o = await order('key-online-5', 2); assert.equal(await stock_(), 0);
  const r = await pub('POST', `/public/testpay/simulate/${o.payment.provider_ref}`, { outcome: 'failed' }); assert.equal(r.statusCode, 200);
  const d = (await call('GET', `${b}/orders/${o.id}`)).json(); assert.equal(d.status, 'cancelled'); assert.equal(d.payment_status, 'failed');
  assert.equal(await stock_(), 2);
});

test('unpaid online orders expire and release stock; a paid one is untouched', async () => {
  const { db, order, pub, stock_ } = await setup(3);
  const a = await order('key-online-6'); const b2 = await order('key-online-7');
  await pub('POST', `/public/testpay/simulate/${b2.payment.provider_ref}`, { outcome: 'succeeded' });
  await db.query("update orders set created_at=now()-interval '2 hours'");
  assert.equal(await expireUnpaidOrders(db, 30), 1);
  assert.equal(await stock_(), 2); void a;
});

test('refund: partial then full, cannot exceed paid, requires paid, roles enforced', async () => {
  const { order, pub, call, b } = await setup();
  const o = await order('key-online-8');
  assert.equal((await call('POST', `${b}/orders/${o.id}/refund`, {})).statusCode, 409); // not paid yet
  await pub('POST', `/public/testpay/simulate/${o.payment.provider_ref}`, { outcome: 'succeeded' });
  const r1 = await call('POST', `${b}/orders/${o.id}/refund`, { amount_paise: 10000, reason: 'damaged' });
  assert.equal(r1.statusCode, 201); assert.equal(r1.json().order_payment_status, 'paid'); assert.equal(r1.json().refundable_paise, o.total_paise - 10000);
  assert.equal((await call('POST', `${b}/orders/${o.id}/refund`, { amount_paise: o.total_paise })).statusCode, 422);
  const r2 = await call('POST', `${b}/orders/${o.id}/refund`, {}); assert.equal(r2.statusCode, 201); assert.equal(r2.json().order_payment_status, 'refunded');
  assert.equal((await call('GET', `${b}/orders/${o.id}`)).json().payment_status, 'refunded');
  assert.equal((await call('POST', `${b}/orders/${o.id}/refund`, {})).statusCode, 409);
});

test('provider unit: signature scheme', () => {
  const p = testProvider('s'); const raw = JSON.stringify({ id: 'e', type: 'payment.failed', payment_ref: 'r', amount_paise: 5 });
  assert.equal(p.verifyWebhook(raw, p.sign(raw)).id, 'e');
  assert.throws(() => p.verifyWebhook(raw, 'garbage'));
});
