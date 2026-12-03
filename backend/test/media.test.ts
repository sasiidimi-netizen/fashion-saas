import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';
import { memoryMedia, sniffImage } from '../src/media.js';

const JPEG = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.alloc(64, 1)]);
const PNG = Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), Buffer.alloc(64, 2)]);
async function setup() {
  const db = await openTestDb(); const media = memoryMedia();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(20), media });
  const reg = async (email: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email, password: 'correct-horse-9' } })).json().access_token as string;
  const t = await reg('m@x.com'); const h = { authorization: 'Bearer ' + t };
  const s = (await app.inject({ method: 'POST', url: '/v1/stores', headers: h, payload: { name: 'Media Store', slug: 'media-store' } })).json();
  const b = `/v1/stores/${s.id}`;
  const p = (await app.inject({ method: 'POST', url: `${b}/products`, headers: h, payload: { title: 'Saree', price_paise: 150000, status: 'active' } })).json();
  const up = (buf: Buffer, ct = 'image/jpeg', hh = h, pid = p.id) => app.inject({ method: 'POST', url: `${b}/products/${pid}/images`, headers: { ...hh, 'content-type': ct }, payload: buf });
  return { db, app, media, h, s, b, p, up, reg };
}

test('sniffImage trusts bytes, not the declared type', () => {
  assert.equal(sniffImage(JPEG), 'image/jpeg'); assert.equal(sniffImage(PNG), 'image/png');
  assert.equal(sniffImage(Buffer.from('<?php echo 1; ?>padding padding')), null);
});

test('upload stores image, lists it, shows as product thumbnail and on the public storefront', async () => {
  const { app, b, h, s, p, up, media } = await setup();
  const r = await up(JPEG); assert.equal(r.statusCode, 201); assert.ok(r.json().thumb_url.includes('w_400')); assert.equal(media.items.size, 1);
  const list = (await app.inject({ method: 'GET', url: `${b}/products`, headers: h })).json().products[0];
  assert.ok(list.image_url.startsWith('https://')); assert.equal(list.variant_count, 0);
  await app.inject({ method: 'PATCH', url: `${b}/settings`, headers: h, payload: { status: 'published' } });
  const pub = (await app.inject({ method: 'GET', url: '/public/media-store/products' })).json();
  assert.equal(pub.products[0].images.length, 1); void s; void p;
});

test('rejects disguised files, empty, oversized, and unauthenticated or foreign-tenant uploads', async () => {
  const { up, reg, b, p, app } = await setup();
  assert.equal((await up(Buffer.from('<script>alert(1)</script> not an image at all'), 'image/jpeg')).statusCode, 415);
  assert.equal((await up(Buffer.alloc(0), 'image/jpeg')).statusCode, 400);
  assert.equal((await up(Buffer.concat([JPEG, Buffer.alloc(9 * 1024 * 1024)]))).statusCode, 413);
  assert.equal((await app.inject({ method: 'POST', url: `${b}/products/${p.id}/images`, headers: { 'content-type': 'image/jpeg' }, payload: JPEG })).statusCode, 401);
  const other = { authorization: 'Bearer ' + (await reg('other@x.com')) };
  assert.equal((await up(JPEG, 'image/jpeg', other)).statusCode, 404);
});

test('max 10 images, delete reorders, make-primary moves to first', async () => {
  const { app, b, h, p, up, media } = await setup();
  const ids: string[] = [];
  for (let i = 0; i < 3; i++) ids.push((await up(i % 2 ? PNG : JPEG, i % 2 ? 'image/png' : 'image/jpeg')).json().id);
  assert.equal((await app.inject({ method: 'POST', url: `${b}/products/${p.id}/images/${ids[2]}/primary`, headers: h })).statusCode, 200);
  let imgs = (await app.inject({ method: 'GET', url: `${b}/products/${p.id}/images`, headers: h })).json().images;
  assert.equal(imgs[0].id, ids[2]);
  assert.equal((await app.inject({ method: 'DELETE', url: `${b}/products/${p.id}/images/${ids[2]}`, headers: h })).statusCode, 200);
  imgs = (await app.inject({ method: 'GET', url: `${b}/products/${p.id}/images`, headers: h })).json().images;
  assert.deepEqual(imgs.map((x: any) => x.position), [0, 1]); assert.equal(media.items.size, 2);
  for (let i = 0; i < 8; i++) await up(JPEG);
  assert.equal((await up(JPEG)).statusCode, 422);
});

test('dashboard: counts only captured sales, ignores cancelled and unpaid, shows low stock and action items', async () => {
  const { app, db, b, h, p } = await setup();
  const v = (await app.inject({ method: 'POST', url: `${b}/products/${p.id}/variants`, headers: h, payload: { sku: 'S1', size: 'Free', colour: 'Red', initial_stock: 2 } })).json();
  await app.inject({ method: 'PATCH', url: `${b}/settings`, headers: h, payload: { status: 'published', cod_enabled: true, shipping_flat_paise: 0 } });
  const body = { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'cod', customer: { name: 'Asha', phone: '9876543210' }, address: { line1: '1 MG Rd', city: 'Kochi', state: 'Kerala', pincode: '682001' } };
  const o1 = (await app.inject({ method: 'POST', url: '/public/media-store/orders', headers: { 'idempotency-key': 'dash-key-0001' }, payload: body })).json();
  let d = (await app.inject({ method: 'GET', url: `${b}/dashboard?range=today`, headers: h })).json();
  assert.equal(d.metrics.orders, 1); assert.equal(d.metrics.sales_paise, 0); // COD not delivered yet: not captured
  assert.equal(d.action.new_orders, 1); assert.equal(d.action.low_stock.length, 1);
  await db.query("update orders set status='delivered' where id=$1", [o1.id]);
  d = (await app.inject({ method: 'GET', url: `${b}/dashboard?range=7d`, headers: h })).json();
  assert.equal(d.metrics.sales_paise, Number(o1.total_paise)); assert.equal(d.recent_orders.length, 1);
  assert.equal((await app.inject({ method: 'GET', url: `${b}/dashboard?range=bad`, headers: h })).statusCode, 400);
  // top products module: the delivered COD order's product shows with units and revenue
  assert.equal(d.top_products.length, 1); assert.equal(d.top_products[0].units, 1);
  assert.equal(Number(d.top_products[0].revenue_paise), Number(o1.total_paise));
  // custom range: today included, last month excluded
  const today = new Date().toLocaleDateString('en-CA', { timeZone: 'Asia/Kolkata' });
  const c = (await app.inject({ method: 'GET', url: `${b}/dashboard?range=custom&from=${today}&to=${today}`, headers: h })).json();
  assert.equal(c.metrics.orders, 1); assert.equal(c.metrics.sales_paise, Number(o1.total_paise));
  const old_ = (await app.inject({ method: 'GET', url: `${b}/dashboard?range=custom&from=2020-01-01&to=2020-01-31`, headers: h })).json();
  assert.equal(old_.metrics.orders, 0); assert.equal(old_.top_products.length, 0);
  assert.equal((await app.inject({ method: 'GET', url: `${b}/dashboard?range=custom&from=2026-01-10&to=2026-01-01`, headers: h })).statusCode, 400);
});

test('order list: item count, search by customer and number', async () => {
  const { app, db, b, h, p } = await setup();
  const v = (await app.inject({ method: 'POST', url: `${b}/products/${p.id}/variants`, headers: h, payload: { sku: 'S2', size: 'M', colour: 'Blue', initial_stock: 5 } })).json();
  await app.inject({ method: 'PATCH', url: `${b}/settings`, headers: h, payload: { status: 'published', cod_enabled: true } });
  await app.inject({ method: 'POST', url: '/public/media-store/orders', headers: { 'idempotency-key': 'list-key-0001' }, payload: { items: [{ variant_id: v.id, qty: 2 }], payment_method: 'cod', customer: { name: 'Meera Nair', phone: '9876500000' }, address: { line1: '1 MG Rd', city: 'Kochi', state: 'Kerala', pincode: '682001' } } });
  const l = (qs: string) => app.inject({ method: 'GET', url: `${b}/orders${qs}`, headers: h }).then((r) => { if (r.statusCode !== 200) console.error('ORDERS-ERR', qs, r.statusCode, r.body); return r.json().orders; });
  assert.equal((await l(''))[0].item_count, 2);
  assert.equal((await l('?q=meera')).length, 1); assert.equal((await l('?q=zzz')).length, 0); assert.equal((await l('?q=1')).length, 1);

  // 5.3 advanced filters: payment method/status, date range, high value, open returns
  assert.equal((await l('?payment_method=cod')).length, 1);
  assert.equal((await l('?payment_method=online')).length, 0);
  assert.equal((await l('?payment_status=paid')).length, 0);
  assert.equal((await l('?payment_status=pending')).length, 1);
  const today = new Date().toLocaleDateString('en-CA', { timeZone: 'Asia/Kolkata' });
  assert.equal((await l(`?from=${today}&to=${today}`)).length, 1);
  assert.equal((await l('?from=2020-01-01&to=2020-01-31')).length, 0);
  const total = Number((await l(''))[0].total_paise);
  assert.equal((await l(`?min_total_paise=${total}`)).length, 1);
  assert.equal((await l(`?min_total_paise=${total + 1}`)).length, 0);
  assert.equal((await l('?returns=1')).length, 0);
  const oid = (await l(''))[0].id;
  await db.query("update orders set status='delivered', payment_status='paid' where id=$1", [oid]);
  const oi = (await db.query<any>('select id from order_items where order_id=$1 limit 1', [oid])).rows[0];
  const rr = await app.inject({ method: 'POST', url: '/public/media-store/returns', payload: { order_id: oid, phone: '9876500000', kind: 'return', reason: 'defective', items: [{ order_item_id: oi.id, qty: 1 }] } });
  assert.equal(rr.statusCode, 201, rr.body);
  const withRet = await l('?returns=1');
  assert.equal(withRet.length, 1); assert.equal(withRet[0].has_open_return, true);
});
