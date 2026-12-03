import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

// Spec line 2916: rate-limit and enumeration tests. The limiter is enabled with
// opts.rateLimit (server.ts turns it on; the rest of the suite leaves it off so
// the injected-test client, which shares one IP, is not throttled).

test('rate limiting: login brute force is throttled with 429 + retry-after', async () => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true, rateLimit: true });
  await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'rl@x.com', password: 'correct-horse-9' } });
  let last: any;
  for (let i = 0; i < 11; i++) last = await app.inject({ method: 'POST', url: '/v1/auth/login', payload: { email: 'rl@x.com', password: 'wrong-password' } });
  assert.equal(last.statusCode, 429);
  assert.equal(last.json().error, 'rate_limited');
  assert.ok(Number(last.headers['retry-after']) >= 1);
  // a different rule is unaffected: refresh still answers (with its own 400/401, not 429)
  const r = await app.inject({ method: 'POST', url: '/v1/auth/refresh', payload: { refresh_token: 'nope' } });
  assert.equal(r.statusCode, 401);
});

test('rate limiting: checkout and public return lookup are throttled', async () => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true, rateLimit: true });
  const tk = (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'o@x.com', password: 'correct-horse-9' } })).json().access_token;
  const h = { authorization: 'Bearer ' + tk };
  const s = (await app.inject({ method: 'POST', url: '/v1/stores', payload: { name: 'RL', slug: 'rl' }, headers: h })).json();
  await app.inject({ method: 'PATCH', url: `/v1/stores/${s.id}/settings`, payload: { status: 'published' }, headers: h });
  const p = (await app.inject({ method: 'POST', url: `/v1/stores/${s.id}/products`, payload: { title: 'Tee', price_paise: 10000, status: 'active' }, headers: h })).json();
  const v = (await app.inject({ method: 'POST', url: `/v1/stores/${s.id}/products/${p.id}/variants`, payload: { sku: 'T-1', size: 'M', colour: 'Red', initial_stock: 100 }, headers: h })).json();
  const order = (i: number) => app.inject({ method: 'POST', url: '/public/rl/orders', payload: { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'cod', customer: { name: 'Asha', phone: '9876543210' }, address: { line1: '12 MG Road', city: 'Kochi', state: 'Kerala', pincode: '682001' } }, headers: { 'idempotency-key': 'rl-' + i } });
  let last: any;
  for (let i = 0; i < 11; i++) last = await order(i);
  assert.equal(last.statusCode, 429);
  let lookup: any;
  for (let i = 0; i < 11; i++) lookup = await app.inject({ method: 'POST', url: '/public/rl/returns/lookup', payload: { order_id: 'x', phone: '9876543210' } });
  assert.equal(lookup.statusCode, 429);
});

test('rate limiting: disabled by default so normal clients are unaffected', async () => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true });
  await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'nrl@x.com', password: 'correct-horse-9' } });
  let last: any;
  for (let i = 0; i < 12; i++) last = await app.inject({ method: 'POST', url: '/v1/auth/login', payload: { email: 'nrl@x.com', password: 'wrong-password' } });
  assert.equal(last.statusCode, 401); // never 429 without the flag
});
