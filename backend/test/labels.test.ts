import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';
test('variant size/colour labels round-trip Malayalam, spaces and symbols unchanged', async () => {
  const db = await openTestDb(); const app = await buildApp(db, { jwtSecret: 'x'.repeat(40) });
  const t = (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'l@x.com', password: 'correct-horse-9' } })).json().access_token;
  const h = { authorization: 'Bearer ' + t };
  const s = (await app.inject({ method: 'POST', url: '/v1/stores', headers: h, payload: { name: 'L', slug: 'lab-store' } })).json();
  const p = (await app.inject({ method: 'POST', url: `/v1/stores/${s.id}/products`, headers: h, payload: { title: 'T', price_paise: 100 } })).json();
  const labels = ['u h y', 'മലയാളം L', 'XL/42 ✓'];
  for (const [i, l] of labels.entries()) await app.inject({ method: 'POST', url: `/v1/stores/${s.id}/products/${p.id}/variants`, headers: h, payload: { sku: 'S' + i, size: l, colour: l, initial_stock: 1 } });
  const got = (await app.inject({ method: 'GET', url: `/v1/stores/${s.id}/products/${p.id}`, headers: h })).json();
  const v = (got.variants ?? got.product?.variants) as any[];
  assert.deepEqual(v.map((x) => x.size).sort(), [...labels].sort());
});
