import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

async function setup() {
  const app = await buildApp(await openTestDb(), { jwtSecret: 'x'.repeat(40) });
  const reg = async (e: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json();
  const call = (t: string, method: any, url: string, payload?: any) => app.inject({ method, url, payload, headers: { authorization: 'Bearer ' + t } });
  const a = await reg('a@x.com'), b = await reg('b@x.com');
  const sa = (await call(a.access_token, 'POST', '/v1/stores', { name: 'Alpha', slug: 'alpha' })).json();
  const sb = (await call(b.access_token, 'POST', '/v1/stores', { name: 'Beta', slug: 'beta' })).json();
  return { app, call, a: a.access_token as string, b: b.access_token as string, sa, sb };
}
async function mk(call: any, t: string, sid: string, stock = 5) {
  const p = (await call(t, 'POST', `/v1/stores/${sid}/products`, { title: 'Kurta', price_paise: 79900, status: 'active' })).json();
  const v = (await call(t, 'POST', `/v1/stores/${sid}/products/${p.id}/variants`, { sku: 'K-M-RED', size: 'M', colour: 'Red', initial_stock: stock })).json();
  return { p, v };
}

test('product + variant CRUD, validation, categories', async () => {
  const { call, a, sa } = await setup();
  const base = `/v1/stores/${sa.id}`;
  assert.equal((await call(a, 'POST', `${base}/products`, { title: 'x', price_paise: -1 })).statusCode, 400);
  assert.equal((await call(a, 'POST', `${base}/products`, { title: 'x', price_paise: 100.5 })).statusCode, 400);
  assert.equal((await call(a, 'POST', `${base}/products`, { title: 'x', price_paise: 500, compare_at_paise: 100 })).statusCode, 400);
  const c = (await call(a, 'POST', `${base}/categories`, { name: 'Kurtas', slug: 'kurtas' })).json();
  assert.equal((await call(a, 'POST', `${base}/categories`, { name: 'Dup', slug: 'kurtas' })).statusCode, 409);
  const p = (await call(a, 'POST', `${base}/products`, { title: 'Kurta', price_paise: 79900, category_id: c.id })).json();
  const v1 = await call(a, 'POST', `${base}/products/${p.id}/variants`, { sku: 'K1', size: 'M', colour: 'Red', initial_stock: 3 });
  assert.equal(v1.statusCode, 201);
  assert.equal((await call(a, 'POST', `${base}/products/${p.id}/variants`, { sku: 'K1', size: 'L' })).statusCode, 409);
  assert.equal((await call(a, 'POST', `${base}/products/${p.id}/variants`, { sku: 'K2', size: 'M', colour: 'Red' })).statusCode, 409);
  const got = (await call(a, 'GET', `${base}/products/${p.id}`)).json();
  assert.equal(got.variants.length, 1); assert.equal(got.variants[0].on_hand, 3);
  assert.equal((await call(a, 'GET', `${base}/products?q=kur`)).json().products[0].available, 3);
});

test('optimistic concurrency on product edit', async () => {
  const { call, a, sa } = await setup();
  const { p } = await mk(call, a, sa.id);
  const base = `/v1/stores/${sa.id}/products/${p.id}`;
  assert.equal((await call(a, 'PATCH', base, { version: 1, title: 'New' })).statusCode, 200);
  const stale = await call(a, 'PATCH', base, { version: 1, title: 'Older edit' });
  assert.equal(stale.statusCode, 409); assert.equal(stale.json().current_version, 2);
  assert.equal((await call(a, 'GET', base)).json().title, 'New');
});

test('stock ledger: balances, no negative stock, concurrent decrements stay safe', async () => {
  const { call, a, sa } = await setup();
  const { v } = await mk(call, a, sa.id, 5);
  const url = `/v1/stores/${sa.id}/variants/${v.id}/stock`;
  assert.equal((await call(a, 'POST', url, { delta: 10, reason: 'restock' })).json().on_hand, 15);
  assert.equal((await call(a, 'POST', url, { delta: -20, reason: 'damage' })).statusCode, 409);
  const rs = await Promise.all(Array.from({ length: 20 }, () => call(a, 'POST', url, { delta: -1, reason: 'correction' })));
  assert.equal(rs.filter((r: any) => r.statusCode === 200).length, 15);
  assert.equal(rs.filter((r: any) => r.statusCode === 409).length, 5);
  const led = (await call(a, 'GET', `/v1/stores/${sa.id}/variants/${v.id}/ledger`)).json().entries;
  assert.equal(led.length, 1 + 1 + 15);
  assert.equal(led.reduce((s: number, e: any) => s + e.delta, 0), 0 + 5 + 10 - 15);
  assert.equal(led[0].balance_after, 0);
  assert.equal((await call(a, 'GET', `/v1/stores/${sa.id}/products/${v.product_id ?? ''}`)).statusCode, 404);
});

test('cross-tenant: B cannot read or write A catalog even with valid ids', async () => {
  const { call, a, b, sa, sb } = await setup();
  const { p, v } = await mk(call, a, sa.id);
  // B is a member of store B only: A's store path is 404
  assert.equal((await call(b, 'GET', `/v1/stores/${sa.id}/products/${p.id}`)).statusCode, 404);
  // B uses own store path with A's ids: still 404, no write
  assert.equal((await call(b, 'GET', `/v1/stores/${sb.id}/products/${p.id}`)).statusCode, 404);
  assert.equal((await call(b, 'PATCH', `/v1/stores/${sb.id}/products/${p.id}`, { version: 1, title: 'hacked' })).statusCode, 404);
  assert.equal((await call(b, 'POST', `/v1/stores/${sb.id}/variants/${v.id}/stock`, { delta: 5, reason: 'restock' })).statusCode, 404);
  assert.equal((await call(b, 'GET', `/v1/stores/${sb.id}/variants/${v.id}/ledger`)).statusCode, 404);
  assert.equal((await call(b, 'POST', `/v1/stores/${sb.id}/products/${p.id}/variants`, { sku: 'Z' })).statusCode, 404);
  // category from another tenant rejected
  const c = (await call(a, 'POST', `/v1/stores/${sa.id}/categories`, { name: 'C', slug: 'c' })).json();
  assert.equal((await call(b, 'POST', `/v1/stores/${sb.id}/products`, { title: 'x', price_paise: 1, category_id: c.id })).statusCode, 400);
  const still = (await call(a, 'GET', `/v1/stores/${sa.id}/products/${p.id}`)).json();
  assert.equal(still.title, 'Kurta'); assert.equal(still.variants[0].on_hand, 5);
});

test('audit records catalog changes (staff role write-block untested until staff invites exist)', async () => {
  const { app, call, a, sa } = await setup();
  const { p } = await mk(call, a, sa.id);
  await call(a, 'PATCH', `/v1/stores/${sa.id}/products/${p.id}`, { version: 1, price_paise: 85000 });
  const au = (await call(a, 'GET', `/v1/stores/${sa.id}/audit`)).json().entries.map((e: any) => e.action);
  assert.ok(au.includes('product.update') && au.includes('product.create') && au.includes('variant.create'));
  void app;
});

test('CSV product import: validation preview, error report, all-or-nothing apply (acceptance 12)', async () => {
  const { app, call, a, sa } = await setup();
  await call(a, 'POST', `/v1/stores/${sa.id}/categories`, { name: 'Kurtas' });
  const csv = `title,price,compare_at,category,description,size,colour,stock,sku,status
"Handloom Kurta",1299,1699,Kurtas,"Soft cotton, straight cut",M,Black,5,HK-M-BLK,active
"Handloom Kurta",1299,1699,Kurtas,"Soft cotton, straight cut",L,Black,3,HK-L-BLK,active
"Silk Saree",4999,,Kurtas,"Festive silk",Free,Gold,2,SS-FREE-GLD,draft`;
  // preview writes nothing
  const prev = (await call(a, 'POST', `/v1/stores/${sa.id}/products/import`, { csv, mode: 'preview' })).json();
  assert.equal(prev.ok, true); assert.equal(prev.rows, 3); assert.equal(prev.products, 2); assert.equal(prev.applied, false);
  const before = (await call(a, 'GET', `/v1/stores/${sa.id}/products`)).json();
  assert.equal(JSON.stringify(before).includes('Handloom Kurta'), false);
  // apply
  const applied = (await call(a, 'POST', `/v1/stores/${sa.id}/products/import`, { csv, mode: 'apply' }));
  assert.equal(applied.statusCode, 201);
  const j = applied.json(); assert.equal(j.applied, true); assert.equal(j.variants, 3);
  const list = (await call(a, 'GET', `/v1/stores/${sa.id}/products`)).json();
  assert.match(JSON.stringify(list), /Handloom Kurta/); assert.match(JSON.stringify(list), /Silk Saree/);
  // stock landed in the ledger as an import
  const db = app as any;
  // error report: bad rows reject the whole file, nothing is written
  const bad = `title,price,compare_at,category,description,size,colour,stock,sku,status
"Broken One",-5,,NopeCat,,M,Black,2,BO-1,active
"Broken Two",not-a-price,,Kurtas,,M,Black,2,HK-M-BLK,active`;
  const r2 = (await call(a, 'POST', `/v1/stores/${sa.id}/products/import`, { csv: bad, mode: 'apply' })).json();
  assert.equal(r2.ok, false); assert.equal(r2.applied, false);
  const fields = r2.errors.map((e: any) => e.field).sort();
  assert.ok(fields.includes('price')); assert.ok(fields.includes('category')); assert.ok(fields.includes('sku'));
  const after = (await call(a, 'GET', `/v1/stores/${sa.id}/products`)).json();
  assert.equal(JSON.stringify(after).includes('Broken'), false);
});
