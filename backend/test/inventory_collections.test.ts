import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

test('inventory (5.7): overview, filters, ledger with movement types, CSV export; categories and collections (5.8)', async () => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true });
  const reg = async (e: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json();
  const own = await reg('invown@x.com');
  const h = { authorization: 'Bearer ' + own.access_token };
  const call = (method: any, url: string, payload?: any, headers: any = h) => app.inject({ method, url, payload, headers });
  const s = (await call('POST', '/v1/stores', { name: 'Inv', slug: 'invst' })).json();
  const b = `/v1/stores/${s.id}`;
  await call('PATCH', `${b}/settings`, { status: 'published' });
  const c1 = (await call('POST', `${b}/categories`, { name: 'Kurtas' })).json();
  const p = (await call('POST', `${b}/products`, { title: 'Kurta', price_paise: 50000, status: 'active', category_id: c1.id })).json();
  const v1 = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'IK1', size: 'M', colour: '', initial_stock: 5 })).json();
  const v2 = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'IK2', size: 'L', colour: '', initial_stock: 1 })).json();
  const v3 = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'IK3', size: 'XL', colour: '', initial_stock: 0 })).json();

  // Overview: totals and per-variant states
  let inv = (await call('GET', `${b}/inventory`)).json();
  assert.equal(inv.totals.variants, 3); assert.equal(inv.totals.low_stock, 1); assert.equal(inv.totals.out_of_stock, 1);
  // Filters: by state, by search, by category
  inv = (await call('GET', `${b}/inventory?state=low`)).json();
  assert.equal(inv.items.length, 1); assert.equal(inv.items[0].sku, 'IK2');
  inv = (await call('GET', `${b}/inventory?q=ik3`)).json();
  assert.equal(inv.items.length, 1);
  inv = (await call('GET', `${b}/inventory?category_id=${c1.id}`)).json();
  assert.equal(inv.items.length, 3);
  inv = (await call('GET', `${b}/inventory?category_id=nope`)).json();
  assert.equal(inv.items.length, 0);

  // Manual adjustment with the widened reason set (sample) records who/when/prev/new
  const adj = await call('POST', `${b}/variants/${v1.id}/stock`, { delta: -1, reason: 'sample', note: 'photo shoot' });
  assert.equal(adj.statusCode, 200);
  let led = (await call('GET', `${b}/inventory/ledger`)).json();
  const sampleRow = led.entries.find((e: any) => e.reason === 'sample');
  assert.ok(sampleRow); assert.equal(sampleRow.delta, -1); assert.equal(sampleRow.balance_after, 4); assert.equal(sampleRow.actor, 'invown@x.com');

  // Order reservation, sale and cancellation are identifiable movement types
  const o1 = (await call('POST', '/public/invst/orders', { items: [{ variant_id: v1.id, qty: 1 }], payment_method: 'cod', customer: { name: 'Asha', phone: '9876543210' }, address: { line1: '14 Temple Road', city: 'Kalpetta', state: 'Kerala', pincode: '673121' } }, { 'idempotency-key': 'inv-key-1' })).json();
  const o2 = (await call('POST', '/public/invst/orders', { items: [{ variant_id: v1.id, qty: 1 }], payment_method: 'cod', customer: { name: 'Meera', phone: '9876501234' }, address: { line1: '14 Temple Road', city: 'Kalpetta', state: 'Kerala', pincode: '673121' } }, { 'idempotency-key': 'inv-key-2' })).json();
  for (const to of ['confirmed', 'packed', 'shipped']) await call('POST', `${b}/orders/${o1.id}/transition`, { to });
  await call('POST', `${b}/orders/${o2.id}/transition`, { to: 'cancelled' });
  led = (await call('GET', `${b}/inventory/ledger?variant_id=${v1.id}`)).json();
  const reasons = new Set(led.entries.map((e: any) => e.reason));
  assert.ok(reasons.has('reservation')); assert.ok(reasons.has('sale')); assert.ok(reasons.has('reservation_release')); assert.ok(reasons.has('initial'));

  // CSV export
  const csv = await app.inject({ method: 'GET', url: `${b}/inventory/ledger?format=csv`, headers: h });
  assert.ok(csv.headers['content-type']!.includes('text/csv'));
  assert.ok(csv.body.startsWith('at,product,sku,'));
  assert.ok(csv.body.includes('reservation'));

  // Categories: nesting one level, reorder, delete guards
  const child = (await call('POST', `${b}/categories`, { name: 'Silk Kurtas', parent_id: c1.id })).json();
  assert.ok(child.id);
  const deep = await call('POST', `${b}/categories`, { name: 'Too deep', parent_id: child.id });
  assert.equal(deep.statusCode, 422); // max one level
  const c2 = (await call('POST', `${b}/categories`, { name: 'Sarees' })).json();
  let cats = (await call('GET', `${b}/categories`)).json().categories;
  assert.deepEqual(cats.map((x: any) => x.name), ['Kurtas', 'Silk Kurtas', 'Sarees']);
  await call('PUT', `${b}/categories/order`, { ids: [c2.id, c1.id, child.id] });
  cats = (await call('GET', `${b}/categories`)).json().categories;
  assert.deepEqual(cats.map((x: any) => x.name), ['Sarees', 'Kurtas', 'Silk Kurtas']);
  // delete guards: has children, has products
  assert.equal((await call('DELETE', `${b}/categories/${c1.id}`)).statusCode, 422); // has child
  const p2 = (await call('POST', `${b}/products`, { title: 'Saree', price_paise: 90000, status: 'active', category_id: c2.id })).json();
  assert.equal((await call('DELETE', `${b}/categories/${child.id}`)).statusCode, 200); // nothing attached
  assert.equal((await call('DELETE', `${b}/categories/${c1.id}`)).statusCode, 422); // has product p
  const curP = (await call('GET', `${b}/products/${p.id}`)).json();
  assert.equal((await call('PATCH', `${b}/products/${p.id}`, { category_id: c2.id, version: curP.version })).statusCode, 200);
  assert.equal((await call('DELETE', `${b}/categories/${c1.id}`)).statusCode, 200);

  // Collections: create, order products, schedule window, public visibility rules
  const col = (await call('POST', `${b}/collections`, { title: 'Festive Edit' })).json();
  assert.equal((await call('POST', `${b}/collections`, { title: 'Festive Edit' })).statusCode, 409);
  const badProducts = await call('PUT', `${b}/collections/${col.id}/products`, { product_ids: [p.id, 'missing'] });
  assert.equal(badProducts.statusCode, 404);
  await call('PUT', `${b}/collections/${col.id}/products`, { product_ids: [p2.id, p.id] });
  let detail = (await call('GET', `${b}/collections/${col.id}`)).json();
  assert.deepEqual(detail.products.map((x: any) => x.title), ['Saree', 'Kurta']); // manual order kept
  assert.equal(detail.share_url, '/s/invst/collections/festive-edit');
  // unpublished: not on the public storefront
  let pub = await app.inject({ method: 'GET', url: '/s/invst/collections/festive-edit' });
  assert.equal(pub.statusCode, 404);
  // publish in the future: still hidden
  await call('PATCH', `${b}/collections/${col.id}`, { published: true, starts_at: new Date(Date.now() + 86400000).toISOString() });
  pub = await app.inject({ method: 'GET', url: '/s/invst/collections/festive-edit' });
  assert.equal(pub.statusCode, 404);
  // live window: visible with products in manual order
  await call('PATCH', `${b}/collections/${col.id}`, { starts_at: new Date(Date.now() - 3600000).toISOString() });
  pub = await app.inject({ method: 'GET', url: '/s/invst/collections/festive-edit' });
  assert.equal(pub.statusCode, 200);
  assert.ok(pub.body.indexOf('Saree') < pub.body.indexOf('Kurta'));
  const list = await app.inject({ method: 'GET', url: '/s/invst/collections' });
  assert.ok(list.body.includes('Festive Edit'));
  // window over: hidden again
  await call('PATCH', `${b}/collections/${col.id}`, { ends_at: new Date(Date.now() - 60000).toISOString() });
  pub = await app.inject({ method: 'GET', url: '/s/invst/collections/festive-edit' });
  assert.equal(pub.statusCode, 404);
  // a collection with no active products never shows
  await call('PATCH', `${b}/collections/${col.id}`, { ends_at: null });
  await call('PUT', `${b}/collections/${col.id}/products`, { product_ids: [] });
  pub = await app.inject({ method: 'GET', url: '/s/invst/collections/festive-edit' });
  assert.equal(pub.statusCode, 404);
});
