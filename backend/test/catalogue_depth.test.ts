import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

// Spec 5.5/5.6 catalogue depth: merchandising fields, price history, related products,
// bulk operations with preview, variant manager fields, product preview warnings.

async function setup() {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true });
  const tk = (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'cd@x.com', password: 'correct-horse-9' } })).json().access_token;
  const h = { authorization: 'Bearer ' + tk };
  const s = (await app.inject({ method: 'POST', url: '/v1/stores', payload: { name: 'CD', slug: 'cdx' }, headers: h })).json();
  const b = `/v1/stores/${s.id}`;
  const call = (method: any, url: string, payload?: any) => app.inject({ method, url, payload, headers: h });
  return { app, call, b };
}

test('product create/edit carries merchandising and fashion fields; price changes write history', async () => {
  const { call, b } = await setup();
  const c = await call('POST', `${b}/products`, { title: 'Kurta', price_paise: 99900, compare_at_paise: 149900,
    short_description: 'Handloom cotton', brand: 'WeaverCo', tags: ['festive', 'cotton'], featured: true,
    seo_title: 'Kurta | WeaverCo', seo_description: 'Handloom cotton kurta', cost_price_paise: 55000,
    fit: 'regular', fabric: 'Cotton', care: 'Cold wash', attributes: { occasion: 'festive', neckline: 'mandarin' },
    publish_at: '2026-12-01T00:00:00+05:30', status: 'active' });
  assert.equal(c.statusCode, 201, c.body);
  const id = c.json().id;
  const g = (await call('GET', `${b}/products/${id}`)).json();
  assert.equal(g.brand, 'WeaverCo'); assert.deepEqual(g.tags, ['festive', 'cotton']);
  assert.equal(g.featured, true); assert.equal(Number(g.cost_price_paise), 55000);
  assert.equal(g.fit, 'regular'); assert.equal(g.attributes.occasion, 'festive');
  let hist = (await call('GET', `${b}/products/${id}/price-history`)).json().history;
  assert.equal(hist.length, 1); assert.equal(Number(hist[0].price_paise), 99900);
  const v = g.version;
  // price change -> new history row; non-price edit -> none
  assert.equal((await call('PATCH', `${b}/products/${id}`, { version: v, price_paise: 89900 })).statusCode, 200);
  hist = (await call('GET', `${b}/products/${id}/price-history`)).json().history;
  assert.equal(hist.length, 2); assert.equal(Number(hist[0].price_paise), 89900);
  const v2 = (await call('GET', `${b}/products/${id}`)).json().version;
  assert.equal((await call('PATCH', `${b}/products/${id}`, { version: v2, brand: 'Weaver' })).statusCode, 200);
  hist = (await call('GET', `${b}/products/${id}/price-history`)).json().history;
  assert.equal(hist.length, 2);
});

test('variant manager fields: threshold/barcode/weight/image editable, sku conflict reported', async () => {
  const { call, b } = await setup();
  const p = (await call('POST', `${b}/products`, { title: 'Tee', price_paise: 1000 })).json();
  const v1 = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'T-M', size: 'M', low_stock_threshold: 9, barcode: 'B1', weight_g: 300 })).json();
  assert.equal(v1.low_stock_threshold, 9); assert.equal(v1.barcode, 'B1'); assert.equal(v1.weight_g, 300);
  assert.equal((await call('PATCH', `${b}/variants/${v1.id}`, { low_stock_threshold: 3, barcode: 'B2' })).statusCode, 200);
  const g = (await call('GET', `${b}/products/${p.id}`)).json();
  assert.equal(g.variants[0].low_stock_threshold, 3); assert.equal(g.variants[0].barcode, 'B2');
  const v2 = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'T-L', size: 'L' })).json();
  assert.equal((await call('PATCH', `${b}/variants/${v2.id}`, { sku: 'T-M' })).statusCode, 409);
});

test('related products: ordered manual list, self and unknown rejected', async () => {
  const { call, b } = await setup();
  const a = (await call('POST', `${b}/products`, { title: 'A', price_paise: 1000 })).json().id;
  const c = (await call('POST', `${b}/products`, { title: 'B', price_paise: 2000 })).json().id;
  const d = (await call('POST', `${b}/products`, { title: 'C', price_paise: 3000 })).json().id;
  assert.equal((await call('PUT', `${b}/products/${a}/related`, { related_ids: [c, d, a] })).statusCode, 200); // self dropped
  assert.equal((await call('PUT', `${b}/products/${a}/related`, { related_ids: ['nope'] })).statusCode, 400);
  const rel = (await call('GET', `${b}/products/${a}/related`)).json().related;
  assert.deepEqual(rel.map((r: any) => r.title), ['B', 'C']);
});

test('bulk operations: preview first, then apply; price history kept', async () => {
  const { call, b } = await setup();
  const ids = [];
  for (const t of ['P1', 'P2', 'P3']) ids.push((await call('POST', `${b}/products`, { title: t, price_paise: 10000 })).json().id);
  const prev = (await call('POST', `${b}/products/bulk`, { product_ids: ids, action: 'set_price_pct', pct: 10, preview: true })).json().preview;
  assert.equal(prev.length, 3); assert.equal(prev[0].to_price_paise, 11000);
  // nothing applied yet
  assert.equal(Number((await call('GET', `${b}/products/${ids[0]}`)).json().price_paise), 10000);
  const r = await call('POST', `${b}/products/bulk`, { product_ids: ids, action: 'set_price_pct', pct: 10 });
  assert.equal(r.statusCode, 200); assert.equal(r.json().changed, 3);
  assert.equal(Number((await call('GET', `${b}/products/${ids[0]}`)).json().price_paise), 11000);
  assert.equal((await call('GET', `${b}/products/${ids[0]}/price-history`)).json().history.length, 2);
  const pub = await call('POST', `${b}/products/bulk`, { product_ids: ids, action: 'publish' });
  assert.equal(pub.json().changed, 3);
  assert.equal((await call('GET', `${b}/products/${ids[1]}`)).json().status, 'active');
  assert.equal((await call('POST', `${b}/products/bulk`, { product_ids: [...ids, 'nope'], action: 'archive' })).statusCode, 404);
});

test('product preview reports readiness warnings', async () => {
  const { call, b } = await setup();
  const p = (await call('POST', `${b}/products`, { title: 'Sized', price_paise: 5000 })).json().id;
  await call('POST', `${b}/products/${p}/variants`, { sku: 'S-M', size: 'M' });
  const w = (await call('GET', `${b}/products/${p}/preview`)).json().warnings;
  assert.ok(w.some((x: string) => x.includes('primary image')));
  assert.ok(w.some((x: string) => x.includes('size guide')));
  assert.ok(w.some((x: string) => x.includes('policies')));
  assert.ok(w.some((x: string) => x.includes('out of stock')));
});

test('product list sorts by name, sales and stock', async () => {
  const { call, b } = await setup();
  const z1 = (await call('POST', `${b}/products`, { title: 'Zulu', price_paise: 1000, status: 'active' })).json().id;
  const a1 = (await call('POST', `${b}/products`, { title: 'Alpha', price_paise: 1000, status: 'active' })).json().id;
  await call('POST', `${b}/products/${a1}/variants`, { sku: 'A-1', initial_stock: 50 });
  await call('POST', `${b}/products/${z1}/variants`, { sku: 'Z-1', initial_stock: 5 });
  const byName = (await call('GET', `${b}/products?sort=name`)).json().products;
  assert.deepEqual(byName.map((p: any) => p.title), ['Alpha', 'Zulu']);
  const byStock = (await call('GET', `${b}/products?sort=stock`)).json().products;
  assert.deepEqual(byStock.map((p: any) => p.title), ['Alpha', 'Zulu']);
});
