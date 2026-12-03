import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';
import { toCsv } from '../src/reports.js';

test('csv cells are protected from spreadsheet formulas and quoted', () => {
  const out = toCsv([{ a: '=HYPERLINK("x")', b: 'a,b', c: 5, d: null }]);
  assert.equal(out, 'a,b,c,d\n\'=HYPERLINK(""x"")","a,b",5,\n'.replace('\'=HYPERLINK(""x"")",', '"\'=HYPERLINK(""x"")",'));
});

test('reports: documented formulas, date filters, staff blocked, csv, honest nulls', async () => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true });
  const reg = async (e: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json();
  const h = { authorization: 'Bearer ' + (await reg('rep@x.com')).access_token };
  const call = (method: any, url: string, payload?: any, headers: any = h) => app.inject({ method, url, payload, headers });
  const s = (await call('POST', '/v1/stores', { name: 'Rep', slug: 'reps' })).json(); const b = `/v1/stores/${s.id}`;
  await call('PATCH', `${b}/settings`, { status: 'published', shipping_flat_paise: 5000 });
  const p1 = (await call('POST', `${b}/products`, { title: 'Kurta', price_paise: 100000, status: 'active' })).json();
  const p2 = (await call('POST', `${b}/products`, { title: 'Saree', price_paise: 200000, status: 'active' })).json();
  const v1 = (await call('POST', `${b}/products/${p1.id}/variants`, { sku: 'K1', size: 'M', colour: '', initial_stock: 20 })).json();
  await call('POST', `${b}/products/${p2.id}/variants`, { sku: 'S1', size: 'F', colour: '', initial_stock: 5 });
  const mk = async (key: string, phone: string, method: 'cod' | 'online', qty = 1) => (await call('POST', '/public/reps/orders', { items: [{ variant_id: v1.id, qty }], payment_method: method, customer: { name: 'C' + phone, phone },
    address: { line1: '12 MG Road', city: 'Kochi', state: 'Kerala', pincode: '682001' } }, { 'idempotency-key': key })).json();
  const o1 = await mk('rep-key-0001', '9876543210', 'cod', 2); // 200000 + 5000
  const o2 = await mk('rep-key-0002', '9876543210', 'cod');   // repeat customer
  const o3 = await mk('rep-key-0003', '9123456780', 'cod');
  for (const to of ['confirmed', 'packed', 'shipped', 'delivered']) await call('POST', `${b}/orders/${o1.id}/transition`, { to });
  await call('POST', `${b}/orders/${o3.id}/transition`, { to: 'cancelled' });
  void o2;
  const ov = (await call('GET', `${b}/reports/overview`)).json();
  assert.equal(ov.orders, 3); assert.equal(ov.cancelled, 1);
  assert.equal(ov.gross_order_value_paise, 205000 + 105000); // cancelled order excluded
  assert.equal(ov.captured_revenue_paise, 205000); // only the delivered COD order
  assert.equal(ov.net_sales_paise, 205000); assert.equal(ov.average_order_value_paise, 155000);
  assert.equal(ov.cancellation_rate, 1 / 3); assert.equal(ov.payment_mix.cod_orders, 2); assert.equal(ov.rto_rate, null); assert.equal(ov.traffic, null);
  assert.ok(ov.definitions.net_sales.length > 20); assert.equal(ov.daily.length, 1);
  // date filter: a past window sees nothing, and bad ranges are refused
  const past = (await call('GET', `${b}/reports/overview?from=2020-01-01&to=2020-01-31`)).json(); assert.equal(past.orders, 0); assert.equal(past.average_order_value_paise, null);
  assert.equal((await call('GET', `${b}/reports/overview?from=2026-02-01&to=2026-01-01`)).statusCode, 400);
  assert.equal((await call('GET', `${b}/reports/overview?from=2010-01-01&to=2026-01-01`)).statusCode, 400);
  assert.equal((await call('GET', `${b}/reports/overview?from=bad`)).statusCode, 400);
  // products
  const pr = (await call('GET', `${b}/reports/products`)).json();
  assert.equal(pr.best_selling[0].title, 'Kurta'); assert.equal(pr.best_selling[0].units, 3); assert.equal(pr.slow_moving[0].title, 'Saree'); assert.equal(pr.slow_moving[0].units, 0);
  const csv = await call('GET', `${b}/reports/products?format=csv`); assert.match(csv.headers['content-type'] as string, /text\/csv/); assert.match(csv.body, /Kurta,K1,M,,3,/);
  // customers
  const cu = (await call('GET', `${b}/reports/customers`)).json(); assert.equal(cu.buyers, 1); assert.equal(cu.new_customers, 1); assert.equal(cu.repeat_purchase_rate, 1);
  // operations
  const op = (await call('GET', `${b}/reports/operations`)).json(); assert.equal(op.pending.cod_to_collect_paise, 105000); assert.ok(op.processing_hours !== null); assert.ok(op.low_stock.every((x: any) => x.available <= 3));
  // orders csv + staff blocked
  const oc = await call('GET', `${b}/reports/orders.csv`); assert.match(oc.body, /^order_number,placed_ist/); assert.equal(oc.body.trim().split('\n').length, 4);
  const staff = await reg('st@x.com');
  await db.query("insert into memberships(store_id,user_id,role) select $1,u.id,'staff' from users u where u.email='st@x.com'", [s.id]);
  assert.equal((await call('GET', `${b}/reports/overview`, undefined, { authorization: 'Bearer ' + staff.access_token })).statusCode, 403);
});
