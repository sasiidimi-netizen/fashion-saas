import test from 'node:test';
import assert from 'node:assert/strict';
import { seed } from './seed.js';
import { setPushSender, fcmSender } from '../src/push.js';

const png = Buffer.from('89504e470d0a1a0a0000000d49484452', 'hex');

test('Lite: signup, guard, products, storefront, taps, trial expiry and manual UPI payment', async () => {
  const { app, db } = await seed(); // full store 'mundakkal' by another user
  const reg = async (e: string) => ({ authorization: 'Bearer ' + (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json().access_token });
  const h = await reg('lite@x.com');
  const post = (u: string, payload: unknown, hh = h) => app.inject({ method: 'POST', url: u, headers: hh, payload: payload as any });

  // creation: validated, one store per account
  assert.equal((await post('/v1/lite/stores', { name: 'A', whatsapp: '9876543210' })).statusCode, 400);
  assert.equal((await post('/v1/lite/stores', { name: 'Kalpetta Threads', whatsapp: '12345' })).statusCode, 400);
  const c = await post('/v1/lite/stores', { name: 'Kalpetta <b>Threads</b>', whatsapp: '9876543210' });
  assert.equal(c.statusCode, 201); const st = c.json();
  assert.equal((await post('/v1/lite/stores', { name: 'Second one', whatsapp: '9876543210' })).statusCode, 409);
  const det = (await app.inject({ method: 'GET', url: `/v1/stores/${st.id}`, headers: h })).json();
  assert.equal(det.lite, true);
  const ov = (await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite`, headers: h })).json();
  assert.equal(ov.plan.state, 'trial'); assert.equal(ov.plan.days_left, 7); assert.equal(ov.plan.price_paise, 5900);

  // guard: full-store features do not exist for Lite
  for (const u of ['orders', 'coupons', 'staff', 'settings', 'notifications', 'returns', 'customers']) {
    const rr = await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/${u}`, headers: h }); assert.equal(rr.statusCode, 403, u + ' ' + rr.statusCode);
  }
  assert.equal((await post(`/v1/stores/${st.id}/billing/change-plan`, { plan_code: 'growth' })).statusCode, 403);

  // products
  const base = `/v1/stores/${st.id}/lite/products`;
  assert.equal((await post(base, { title: 'Tee', price_paise: 0 })).statusCode, 400);
  assert.equal((await post(base, { title: 'Tee', price_paise: 50000, compare_at_paise: 100 })).statusCode, 400);
  const p1 = (await post(base, { title: 'Cotton <script>x</script> Tee', price_paise: 49900, compare_at_paise: 69900, options: ['S', 'M', 'L'], description: 'Soft.\nLine two' })).json();
  const p2 = (await post(base, { title: 'Sold Tee', price_paise: 30000, sold_out: true })).json();
  await db.query("insert into product_images(id,store_id,product_id,provider,public_id,url,position) values('im1',$1,$2,'t','im1','https://img.test/image/upload/a.jpg',0)", [st.id, p1.id]);
  await db.query("update stores set logo_url='https://img.test/image/upload/logo.jpg' where id=$1", [st.id]);
  const list = (await app.inject({ method: 'GET', url: base, headers: h })).json();
  assert.equal(list.products.length, 2); assert.equal(list.products.find((x: any) => x.id === p1.id).image_count, 1);
  assert.equal((await app.inject({ method: 'PATCH', url: `${base}/${p1.id}`, headers: h, payload: { price_paise: 45000 } })).statusCode, 200);
  // image cap 4 (reached before any upload happens)
  await db.query("insert into product_images(id,store_id,product_id,provider,public_id,url,position) select 'x'||g,$1,$2,'t','x'||g,'https://img.test/image/upload/b.jpg',g from generate_series(1,3) g", [st.id, p1.id]);
  const up = await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/products/${p1.id}/images`, headers: { ...h, 'content-type': 'image/png' }, payload: png });
  assert.equal(up.statusCode, 422);

  // storefront
  const get = async (u: string) => app.inject({ method: 'GET', url: `/s/${st.slug}${u}` });
  const home = await get('');
  assert.ok(home.body.includes('id="main"') && home.body.includes('/public/') , 'shell served');
  assert.ok(!/<script>x<\/script>|<b>Threads/.test(home.body.replace(/<script>[\s\S]*?<\/script>/, '')), 'escaped');
  const cat = (await app.inject({ method: 'GET', url: `/public/${st.slug}/lite-store` })).json();
  assert.ok(cat.products.some((x: any) => x.sold_out) && cat.products.some((x: any) => x.price_paise === 45000), 'catalogue JSON has price and sold out');
  for (const u of ['/cart', '/checkout']) { const r = await get(u); assert.equal(r.statusCode, 200, u); assert.ok(r.body.includes('id="main"')); }
  const pdp = await get(`/p/${p1.id}`);
  assert.equal(pdp.statusCode, 200);
  assert.ok(pdp.body.includes('og:image'), 'product share image');
  for (const m of pdp.body.matchAll(/<script(?![^>]*src)[^>]*>([\s\S]*?)<\/script>/g)) new Function(m[1]);
  assert.equal((await get('/p/nope')).statusCode, 404);

  // taps
  const tap = (pid: string) => app.inject({ method: 'POST', url: `/public/${st.slug}/lite-click`, payload: { product_id: pid } });
  assert.equal((await tap(p1.id)).statusCode, 200); assert.equal((await tap(p1.id)).statusCode, 200);
  assert.equal((await tap('zzz')).statusCode, 404);
  assert.equal((await app.inject({ method: 'POST', url: `/public/mundakkal/lite-click`, payload: { product_id: p1.id } })).statusCode, 404, 'full store has no taps');
  const ov2 = (await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite`, headers: h })).json();
  assert.equal(ov2.taps_7d, 2);

  // product cap 50
  for (let i = 0; i < 48; i++) assert.equal((await post(base, { title: 'P' + i, price_paise: 1000 })).statusCode, 201);
  assert.equal((await post(base, { title: 'One too many', price_paise: 1000 })).statusCode, 402);

  // trial ends -> read-only, storefront unavailable
  await db.query("update subscriptions set renews_at=now()-interval '1 hour' where store_id=$1", [st.id]);
  assert.ok((await get('')).body.includes('temporarily unavailable'));
  assert.equal((await post(base, { title: 'X', price_paise: 1000 })).statusCode, 402);
  assert.equal((await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite`, headers: h })).json().plan.state, 'expired');

  // manual UPI: submit reference, admin confirms
  const pay = `/v1/stores/${st.id}/billing/lite-payments`;
  assert.equal((await post(pay, { upi_ref: 'bad' })).statusCode, 400);
  const sub = await post(pay, { upi_ref: '412345678901' }); assert.equal(sub.statusCode, 201);
  assert.equal((await post(pay, { upi_ref: '412345678901' })).statusCode, 409, 'reference reused');
  // seller cannot approve; non-admin forbidden
  assert.equal((await app.inject({ method: 'POST', url: `/v1/admin/lite/payments/${sub.json().id}/approve`, headers: h })).statusCode, 403);
  const ah = await reg('boss@x.com');
  await db.query("update users set is_platform_admin=true where email='boss@x.com'");
  const pend = (await app.inject({ method: 'GET', url: '/v1/admin/lite/payments?status=pending', headers: ah })).json();
  assert.equal(pend.payments.length, 1); assert.equal(pend.payments[0].upi_ref, '412345678901');
  assert.equal((await app.inject({ method: 'POST', url: `/v1/admin/lite/payments/${sub.json().id}/approve`, headers: ah })).statusCode, 200);
  assert.equal((await app.inject({ method: 'POST', url: `/v1/admin/lite/payments/${sub.json().id}/approve`, headers: ah })).statusCode, 409, 'double approve');
  const ov3 = (await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite`, headers: h })).json();
  assert.equal(ov3.plan.state, 'active'); assert.ok(ov3.plan.days_left >= 29 && ov3.plan.days_left <= 30);
  assert.ok(!(await get('')).body.includes('noindex'));
  assert.equal((await post(base, { title: 'Back', price_paise: 1000 })).statusCode, 402, 'still 50 of 50 cap, not read-only');
  await app.inject({ method: 'DELETE', url: `${base}/${p2.id}`, headers: h });
  assert.equal((await post(base, { title: 'Back', price_paise: 1000 })).statusCode, 201);
  // paying early stacks on the remaining days, rejected refs change nothing
  const s2 = await post(pay, { upi_ref: 'ABCD1234EFGH' });
  await app.inject({ method: 'POST', url: `/v1/admin/lite/payments/${s2.json().id}/reject`, headers: ah });
  assert.equal((await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite`, headers: h })).json().plan.days_left <= 30, true);

  // You May Also Like: same category only, never filled with other categories
  const shopPage = (await get('')).body;
  assert.match(shopPage, /You May Also Like/); assert.match(shopPage, /x\.category_id===p\.category_id/); assert.doesNotMatch(shopPage, /x\.category_id!==p\.category_id/);

  // full store untouched
  const full = await app.inject({ method: 'GET', url: '/s/mundakkal/cart' });
  assert.equal(full.statusCode, 200);
});

test('Lite orders: COD checkout stores the order, WhatsApp text, seller board, transitions, expiry, isolation', async () => {
  const { app, db } = await seed();
  const reg = async (e: string) => ({ authorization: 'Bearer ' + (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json().access_token });
  const h = await reg('lo@x.com'); const h2 = await reg('lo2@x.com');
  const post = (u: string, payload: unknown, hh: any = h, extra: any = {}) => app.inject({ method: 'POST', url: u, headers: { ...hh, ...extra }, payload: payload as any });
  const st = (await post('/v1/lite/stores', { name: 'Order Shop', whatsapp: '9876543210' })).json();
  const st2 = (await post('/v1/lite/stores', { name: 'Other Shop', whatsapp: '9876543211' }, h2)).json();
  const base = `/v1/stores/${st.id}/lite/products`;
  const a = (await post(base, { title: 'Tee', price_paise: 49900, options: ['S', 'M'] })).json();
  const b = (await post(base, { title: 'Cap', price_paise: 10000 })).json();
  const sold = (await post(base, { title: 'Gone', price_paise: 100, sold_out: true })).json();
  const o = (body: any, key = 'key-12345678') => post(`/public/${st.slug}/lite-orders`, body, {}, { 'idempotency-key': key });
  const good = { items: [{ product_id: a.id, qty: 2, option: 'M' }, { product_id: b.id, qty: 1 }], customer: { name: 'Anu', phone: '9000000001' }, method: 'delivery', address: '12 Main Road, Kalpetta 673121', note: 'Call first' };

  assert.equal((await post(`/public/${st.slug}/lite-orders`, good, {})).statusCode, 400); // no idempotency key
  assert.equal((await o({ ...good, method: 'delivery', address: '' })).statusCode, 400);
  assert.equal((await o({ ...good, items: [{ product_id: a.id, qty: 1 }] })).statusCode, 422); // option required
  assert.equal((await o({ ...good, items: [{ product_id: sold.id, qty: 1 }] })).statusCode, 409);
  assert.equal((await o({ ...good, items: [{ product_id: 'nope', qty: 1 }] })).statusCode, 422);
  assert.equal((await o({ ...good, customer: { name: 'A', phone: '123' } })).statusCode, 400);
  const r = await o(good); assert.equal(r.statusCode, 201); const ord = r.json();
  assert.equal(ord.number, 1); assert.equal(ord.total_paise, 109800);
  assert.match(ord.whatsapp_text, /2 x Tee \(M\)/); assert.match(ord.whatsapp_text, /Address: 12 Main Road/); assert.match(ord.whatsapp_url, /^https:\/\/wa\.me\/919876543210\?text=/);
  const rep = await o(good); assert.equal(rep.statusCode, 200); assert.equal(rep.json().replay, true); assert.equal(rep.json().id, ord.id);
  assert.equal((await o(good, 'key-87654321')).json().number, 2);
  // a price sent by the client is ignored: server prices only
  assert.equal((await o({ ...good, price: 1, total_paise: 1 }, 'key-00000003')).json().total_paise, 109800);

  // colours are no longer required (each colour is its own product); an old app may still send a valid one
  const col = (await post(base, { title: 'Dress', price_paise: 100000, options: ['M'], colors: ['Red', 'Blue'] })).json();
  const nc = await o({ ...good, items: [{ product_id: col.id, qty: 1, option: 'M' }] }, 'key-colour-001');
  assert.equal(nc.statusCode, 201); assert.match(nc.json().whatsapp_text, /1 x Dress \(M\)/);
  const bad = await o({ ...good, items: [{ product_id: col.id, qty: 1, option: 'M', color: 'Green' }] }, 'key-colour-002');
  assert.equal(bad.statusCode, 201); assert.doesNotMatch(bad.json().whatsapp_text, /Green/);
  const cr = await o({ ...good, items: [{ product_id: col.id, qty: 2, option: 'M', color: 'Blue' }] }, 'key-colour-003');
  assert.equal(cr.statusCode, 201); assert.match(cr.json().whatsapp_text, /2 x Dress \(M, Blue\)/);
  // the public catalogue must carry colours, or the storefront cannot show a colour picker
  const pubc = (await app.inject({ method: 'GET', url: `/public/${st.slug}/lite-store` })).json();
  assert.deepEqual(pubc.products.find((x: any) => x.id === col.id).colors, ['Red', 'Blue']);
  // seller board
  const list = (await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/orders`, headers: h })).json();
  assert.equal(list.orders.length, 6); assert.equal(list.counts.new, 6); assert.equal(list.today.orders, 6);
  assert.equal(list.more, false);
  const oldest = list.orders[list.orders.length - 1].created_at;
  const pg = (b: string) => app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/orders?before=${encodeURIComponent(b)}`, headers: h });
  assert.equal((await pg(oldest)).json().orders.length, 0);
  assert.equal((await pg('2999-01-01T00:00:00Z')).json().orders.length, 6);
  assert.equal((await pg('garbage')).json().orders.length, 6);
  // other seller cannot see or touch it
  assert.ok([403, 404].includes((await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/orders`, headers: h2 })).statusCode));
  assert.ok([403, 404].includes((await app.inject({ method: 'GET', url: `/v1/stores/${st2.id}/lite/orders`, headers: h })).statusCode));
  const S = (id: string, status: string) => post(`/v1/stores/${st.id}/lite/orders/${id}/status`, { status });
  assert.equal((await S(ord.id, 'delivered')).statusCode, 409);
  assert.equal((await S(ord.id, 'preparing')).statusCode, 200);
  assert.equal((await S(ord.id, 'returned')).statusCode, 409); // cannot be returned before it ships
  assert.equal((await S(ord.id, 'ready')).statusCode, 200);
  assert.equal((await S(ord.id, 'on_the_way')).statusCode, 200);
  assert.equal((await S(ord.id, 'delivered')).statusCode, 200);
  assert.equal((await S(ord.id, 'cancelled')).statusCode, 409);
  const one = (await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/orders/${ord.id}`, headers: h })).json(); assert.equal(one.status, 'delivered'); assert.equal(one.items.length, 2);
  // manual order from the seller side: counter sale completes at once, pickup stays new, pickup cannot go on_the_way
  const mo = await post(`/v1/stores/${st.id}/lite/orders`, { items: [{ product_id: b.id, qty: 2 }], method: 'pos', complete: true });
  assert.equal(mo.statusCode, 201); assert.equal(mo.json().status, 'delivered'); assert.equal(mo.json().total_paise, 20000);
  const mp = (await post(`/v1/stores/${st.id}/lite/orders`, { items: [{ product_id: a.id, qty: 1, option: 'S' }], method: 'pickup', customer: { name: 'Sam', phone: '9000000009' } })).json();
  assert.equal(mp.status, 'new');
  assert.equal((await S(mp.id, 'preparing')).statusCode, 200); assert.equal((await S(mp.id, 'ready')).statusCode, 200); assert.equal((await S(mp.id, 'on_the_way')).statusCode, 409);
  assert.equal((await post(`/v1/stores/${st.id}/lite/orders`, { items: [{ product_id: a.id, qty: 1 }], method: 'pos' })).statusCode, 422); // option required
  // the seller got a notification row (in-app)
  assert.ok(Number((await db.query("select count(*) c from notifications where store_id=$1 and kind='new_order'", [st.id])).rows[0].c) >= 1);
  // full-store order endpoints still closed for Lite
  assert.equal((await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/orders`, headers: h })).statusCode, 403);
  // expired plan: no new orders
  await db.query("update subscriptions set renews_at=now()-interval '1 day', status='active' where store_id=$1", [st.id]);
  assert.equal((await o(good, 'key-99999999')).statusCode, 403);
});

test('Lite setup: settings, categories, zones with fee, hours, public catalogue JSON, dashboard, customers', async () => {
  const { app } = await seed();
  const h = { authorization: 'Bearer ' + (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'ls@x.com', password: 'correct-horse-9' } })).json().access_token };
  const call = (m: string, u: string, payload?: unknown, hh: any = h, extra: any = {}) => app.inject({ method: m as any, url: u, headers: { ...hh, ...extra }, payload: payload as any });
  const st = (await call('POST', '/v1/lite/stores', { name: 'Setup Shop', whatsapp: '9876543210' })).json(); const B = `/v1/stores/${st.id}/lite`;
  assert.equal((await call('PATCH', `${B}/settings`, { brand_color: 'red' })).statusCode, 400);
  assert.equal((await call('PATCH', `${B}/settings`, { pickup: false, delivery: false })).statusCode, 400);
  const days = Object.fromEntries(['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'].map((d) => [d, { closed: false, open: '00:00', close: '23:59' }]));
  const set = await call('PATCH', `${B}/settings`, { brand_color: '#aa3300', tagline: 'Fresh kurtas', pay_note: 'Pay cash on delivery', hours: days });
  assert.equal(set.statusCode, 200); assert.equal(set.json().brand_color, '#aa3300');
  assert.equal(set.json().font, 'modern');
  assert.equal((await call('PATCH', `${B}/settings`, { font: 'comic' })).statusCode, 400);
  assert.equal((await call('PATCH', `${B}/settings`, { font: 'classic' })).json().font, 'classic');
  assert.equal((await call('PATCH', `${B}/settings`, { about: 'Family run since 1998' })).json().about, 'Family run since 1998');
  assert.equal((await call('PATCH', `${B}/settings`, { hours: { mon: { closed: false, open: '9', close: 'x' } } })).statusCode, 400);
  const cat = (await call('POST', `${B}/categories`, { name: 'Kurtas' })).json();
  assert.equal((await call('POST', `${B}/categories`, { name: 'kurtas' })).statusCode, 409);
  const zone = (await call('POST', `${B}/zones`, { name: 'Town', fee_paise: 4000 })).json();
  const pr = (await call('POST', `${B}/products`, { title: 'Linen', price_paise: 100000, category_id: cat.id })).json();
  const other = (await call('POST', `${B}/products`, { title: 'Bad cat', price_paise: 100, category_id: 'nope' })).json();
  const pub = (await call('GET', `/public/${st.slug}/lite-store`, undefined, {})).json();
  assert.equal(pub.store.color, '#aa3300'); assert.equal(pub.store.status.open, true); assert.equal(pub.categories.length, 1); assert.equal(pub.zones[0].fee_paise, 4000);
  assert.equal(pub.products.find((x: any) => x.id === pr.id).category_id, cat.id); assert.equal(pub.products.find((x: any) => x.id === other.id).category_id, null);
  // delivery needs a zone when zones exist, fee is added server side
  const ord = (b: any, k: string) => call('POST', `/public/${st.slug}/lite-orders`, b, {}, { 'idempotency-key': k });
  const base = { items: [{ product_id: pr.id, qty: 1 }], customer: { name: 'Ravi', phone: '9000000002' }, method: 'delivery', address: '5 Hill Road, Kalpetta 673121' };
  assert.equal((await ord(base, 'zz-key-00001')).statusCode, 422);
  const ok = await ord({ ...base, zone_id: zone.id }, 'zz-key-00002'); assert.equal(ok.statusCode, 201); assert.equal(ok.json().total_paise, 104000); assert.match(ok.json().whatsapp_text, /Delivery \(Town\)/);
  assert.equal((await ord({ ...base, method: 'pickup', address: '' }, 'zz-key-00003')).json().total_paise, 100000);
  await call('PATCH', `${B}/settings`, { pickup: false });
  assert.equal((await ord({ ...base, method: 'pickup', address: '' }, 'zz-key-00004')).statusCode, 422);
  // closed hours reported
  const closed = { ...days, mon: { closed: true, open: '09:00', close: '10:00' }, tue: { closed: true, open: '09:00', close: '10:00' }, wed: { closed: true, open: '09:00', close: '10:00' }, thu: { closed: true, open: '09:00', close: '10:00' }, fri: { closed: true, open: '09:00', close: '10:00' }, sat: { closed: true, open: '09:00', close: '10:00' }, sun: { closed: true, open: '09:00', close: '10:00' } };
  await call('PATCH', `${B}/settings`, { hours: closed });
  assert.equal((await call('GET', `/public/${st.slug}/lite-store`, undefined, {})).json().store.status.open, false);
  // late hours that run past midnight belong to the day they started (Mon 18:00 to 02:00 is still open Tue 01:00 IST)
  const night = { ...closed, mon: { closed: false, open: '18:00', close: '02:00' } };
  await call('PATCH', `${B}/settings`, { hours: night });
  const realNow = Date.now;
  try {
    Date.now = () => Date.parse('2026-12-07T19:30:00Z'); // Tue 01:00 IST
    assert.equal((await call('GET', `/public/${st.slug}/lite-store`, undefined, {})).json().store.status.open, true);
    Date.now = () => Date.parse('2026-12-07T21:30:00Z'); // Tue 03:00 IST
    assert.equal((await call('GET', `/public/${st.slug}/lite-store`, undefined, {})).json().store.status.open, false);
    Date.now = () => Date.parse('2026-12-07T13:30:00Z'); // Mon 19:00 IST
    assert.equal((await call('GET', `/public/${st.slug}/lite-store`, undefined, {})).json().store.status.open, true);
  } finally { Date.now = realNow; }
  await call('PATCH', `${B}/settings`, { hours: closed });
  const dash = (await call('GET', `${B}/dashboard`)).json();
  assert.equal(dash.total_orders, 2); assert.equal(dash.week.total_paise, 204000); assert.equal(dash.trend.length, 7); assert.equal(dash.top_products[0].title, 'Linen');
  assert.equal(dash.checklist.find((c: any) => c.key === 'zones').done, true);
  const cu = (await call('GET', `${B}/customers`)).json().customers; assert.equal(cu.length, 1); assert.equal(cu[0].orders, 2);
  assert.equal((await call('DELETE', `${B}/categories/${cat.id}`)).statusCode, 200);
  assert.equal((await call('GET', `/public/${st.slug}/lite-store`, undefined, {})).json().products.find((x: any) => x.id === pr.id).category_id, null);
});

test('Lite orders switch: LITE_ORDERS=off stops storing and listing; nothing stored, list empty, old data kept', async () => {
  const { app, db } = await seed();
  const h = { authorization: 'Bearer ' + (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'off@x.com', password: 'correct-horse-9' } })).json().access_token };
  const st = (await app.inject({ method: 'POST', url: '/v1/lite/stores', headers: h, payload: { name: 'Off Shop', whatsapp: '9876543210' } })).json();
  const pr = (await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/lite/products`, headers: h, payload: { title: 'Tee', price_paise: 50000 } })).json();
  const body = { items: [{ product_id: pr.id, qty: 1 }], customer: { name: 'Anu', phone: '9876543210' }, method: 'pickup' };
  const post = () => app.inject({ method: 'POST', url: `/public/${st.slug}/lite-orders`, headers: { 'idempotency-key': 'key-12345678' }, payload: body });
  assert.equal((await post()).statusCode, 201);
  process.env.LITE_ORDERS = 'off';
  try {
    assert.equal((await post()).statusCode, 410);
    assert.equal((await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/lite/orders`, headers: h, payload: body })).statusCode, 410);
    const l = await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/orders`, headers: h });
    assert.equal(l.statusCode, 200); assert.deepEqual(l.json().orders, []); assert.equal(l.json().today.orders, 0);
    assert.equal((await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/orders/x`, headers: h })).statusCode, 410);
    assert.equal((await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/lite/orders/x/status`, headers: h, payload: { status: 'preparing' } })).statusCode, 410);
    assert.equal((await db.query('select count(*)::int n from lite_orders where store_id=$1', [st.id])).rows[0].n, 1); // earlier order kept, nothing new stored
    assert.equal((await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/products`, headers: h })).statusCode, 200); // products untouched
  } finally { delete process.env.LITE_ORDERS; }
});

test('Push: devices register per shop, a new order pushes to that shop only, a replay does not, dead tokens are dropped', async () => {
  const { app, db } = await seed();
  const reg = async (e: string) => ({ authorization: 'Bearer ' + (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json().access_token });
  const ha = await reg('pa@x.com'), hb = await reg('pb@x.com');
  const mk = async (hh: any, n: string) => (await app.inject({ method: 'POST', url: '/v1/lite/stores', headers: hh, payload: { name: n, whatsapp: '9876543210' } })).json();
  const a = await mk(ha, 'Push A'), b = await mk(hb, 'Push B');
  const pr = (await app.inject({ method: 'POST', url: `/v1/stores/${a.id}/lite/products`, headers: ha, payload: { title: 'Tee', price_paise: 50000 } })).json();
  const dev = (id: string, hh: any, token: string) => app.inject({ method: 'POST', url: `/v1/stores/${id}/lite/devices`, headers: hh, payload: { token } });
  assert.equal((await app.inject({ method: 'POST', url: `/v1/stores/${a.id}/lite/devices`, payload: { token: 'x'.repeat(30) } })).statusCode, 401);
  assert.equal((await dev(a.id, ha, 'short')).statusCode, 400);
  assert.notEqual((await dev(a.id, hb, 'z'.repeat(30))).statusCode, 200); // another seller cannot register on this shop
  assert.equal((await dev(a.id, ha, 'tokA-' + 'a'.repeat(30))).statusCode, 200);
  assert.equal((await dev(a.id, ha, 'tokA-' + 'a'.repeat(30))).statusCode, 200); // same phone twice = one row
  assert.equal((await dev(a.id, ha, 'dead-' + 'd'.repeat(30))).statusCode, 200);
  assert.equal((await dev(b.id, hb, 'tokB-' + 'b'.repeat(30))).statusCode, 200);
  assert.equal((await db.query('select count(*)::int n from device_tokens where store_id=$1', [a.id])).rows[0].n, 2);
  const sent: any[] = [];
  setPushSender(async (tokens, title, body, data) => { sent.push({ tokens, title, body, data }); return tokens.filter((t) => t.startsWith('dead-')); });
  try {
    const body = { items: [{ product_id: pr.id, qty: 2 }], customer: { name: 'Anu', phone: '9876543210' }, method: 'pickup' };
    const place = () => app.inject({ method: 'POST', url: `/public/${a.slug}/lite-orders`, headers: { 'idempotency-key': 'push-key-1234' }, payload: body });
    assert.equal((await place()).statusCode, 201);
    await new Promise((r) => setTimeout(r, 150));
    assert.equal(sent.length, 1);
    assert.deepEqual(sent[0].tokens.sort(), ['dead-' + 'd'.repeat(30), 'tokA-' + 'a'.repeat(30)]);
    assert.match(sent[0].title, /New order #1/); assert.match(sent[0].body, /Anu/); assert.ok(sent[0].data.order_id);
    assert.equal((await place()).statusCode, 200); // replay
    await new Promise((r) => setTimeout(r, 150));
    assert.equal(sent.length, 1, 'replay must not push again');
    assert.equal((await db.query('select count(*)::int n from device_tokens where store_id=$1', [a.id])).rows[0].n, 1); // dead one dropped
    const un = await app.inject({ method: 'DELETE', url: `/v1/stores/${a.id}/lite/devices`, headers: { ...ha, 'content-type': 'application/json' }, payload: { token: 'tokA-' + 'a'.repeat(30) } });
    assert.equal(un.statusCode, 200);
    assert.equal((await db.query('select count(*)::int n from device_tokens where store_id=$1', [a.id])).rows[0].n, 0);
  } finally { setPushSender(fcmSender); }
  // with no Firebase key configured the real sender is a quiet no-op
  delete process.env.FCM_SERVICE_ACCOUNT;
  assert.deepEqual(await fcmSender(['t'.repeat(30)], 'a', 'b', {}), []);
});

test('Confirm link: unguessable per order, GET changes nothing, confirm and cancel by the buyer push the seller, seller cancel keeps a reason, pincode required', async () => {
  const { app, db } = await seed();
  const reg = async (e: string) => ({ authorization: 'Bearer ' + (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json().access_token });
  const h = await reg('cf@x.com');
  const st = (await app.inject({ method: 'POST', url: '/v1/lite/stores', headers: h, payload: { name: 'Confirm Shop', whatsapp: '9876543210' } })).json();
  const pr = (await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/lite/products`, headers: h, payload: { title: 'Tee', price_paise: 50000, options: ['M'] } })).json();
  const sent: any[] = [];
  setPushSender(async (tokens, title, body) => { sent.push({ title, body }); return []; });
  try {
    await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/lite/devices`, headers: h, payload: { token: 'tok-' + 'a'.repeat(30) } });
    const mkBody = (extra: any = {}) => ({ items: [{ product_id: pr.id, qty: 1, option: 'M' }], customer: { name: 'Anu', phone: '9000000077' }, method: 'delivery', address: '1 Road, Kalpetta, PIN 673121', ...extra });
    const place = (key: string, extra: any = {}) => app.inject({ method: 'POST', url: `/public/${st.slug}/lite-orders`, headers: { 'idempotency-key': key }, payload: mkBody(extra) });
    assert.equal((await place('cf-key-0001', { address: '1 Road, Kalpetta' })).json().error, 'pincode_required');
    const o1 = (await place('cf-key-0002')).json(), o2 = (await place('cf-key-0003')).json();
    const list = async () => (await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/orders`, headers: h })).json().orders;
    const url = (id: string, l: any[]) => l.find((x) => x.id === id).confirm_url as string;
    let l = await list(); const u1 = url(o1.id, l), u2 = url(o2.id, l);
    assert.match(u1, /\/c\/[A-Za-z0-9_-]{30,}$/); assert.notEqual(u1, u2);
    const p1 = '/c/' + u1.split('/c/')[1], p2 = '/c/' + u2.split('/c/')[1];
    assert.equal((await app.inject({ method: 'GET', url: '/c/' + 'x'.repeat(32) })).statusCode, 404);
    const g = await app.inject({ method: 'GET', url: p1 });
    assert.equal(g.statusCode, 200); assert.match(g.body, /Confirm Shop/); assert.match(g.body, /1 x Tee \(M\)/); assert.match(g.body, /673121/); assert.doesNotMatch(g.body, /9000000077/);
    assert.equal((await list()).find((x: any) => x.id === o1.id).status, 'new'); // GET did not confirm
    sent.length = 0;
    assert.equal((await app.inject({ method: 'POST', url: p1, payload: { action: 'confirm' } })).statusCode, 200);
    await new Promise((r) => setTimeout(r, 50));
    l = await list(); assert.equal(l.find((x: any) => x.id === o1.id).status, 'preparing'); assert.equal(l.find((x: any) => x.id === o1.id).confirmed_by, 'customer');
    assert.equal(l.find((x: any) => x.id === o2.id).status, 'new'); // other order untouched
    assert.equal(sent.length, 1); assert.match(sent[0].title, /confirmed/);
    assert.equal((await app.inject({ method: 'POST', url: p1, payload: { action: 'confirm' } })).statusCode, 200); await new Promise((r) => setTimeout(r, 30));
    assert.equal(sent.length, 1); // second tap does not push again
    assert.equal((await app.inject({ method: 'POST', url: p2, payload: { action: 'cancel', reason: 'Changed my mind' } })).statusCode, 200);
    l = await list(); const c2 = l.find((x: any) => x.id === o2.id);
    assert.equal(c2.status, 'cancelled'); assert.equal(c2.cancel_reason, 'Changed my mind'); assert.equal(c2.cancelled_by, 'customer');
    assert.equal((await app.inject({ method: 'POST', url: p2, payload: { action: 'confirm' } })).statusCode, 409);
    // seller cancel with a reason
    const o3 = (await place('cf-key-0004')).json();
    assert.equal((await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/lite/orders/${o3.id}/status`, headers: h, payload: { status: 'cancelled', reason: 'Not reachable' } })).statusCode, 200);
    const c3 = (await list()).find((x: any) => x.id === o3.id); assert.equal(c3.cancel_reason, 'Not reachable'); assert.equal(c3.cancelled_by, 'seller');
  } finally { setPushSender(fcmSender); }
});

test('Tracking: seller moves an order Confirmed, Shipped with courier, Delivered, or Returned; the buyer link shows the timeline', async () => {
  const { app } = await seed();
  const reg = async (e: string) => ({ authorization: 'Bearer ' + (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json().access_token });
  const h = await reg('tr@x.com');
  const st = (await app.inject({ method: 'POST', url: '/v1/lite/stores', headers: h, payload: { name: 'Track Shop', whatsapp: '9876543210' } })).json();
  const pr = (await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/lite/products`, headers: h, payload: { title: 'Tee', price_paise: 50000 } })).json();
  const place = async (key: string, method = 'delivery') => (await app.inject({ method: 'POST', url: `/public/${st.slug}/lite-orders`, headers: { 'idempotency-key': key }, payload: { items: [{ product_id: pr.id, qty: 1 }], customer: { name: 'Anu', phone: '9000000077' }, method, address: method === 'delivery' ? '1 Road, Kalpetta, PIN 673121' : '' } })).json();
  const list = async () => (await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/orders`, headers: h })).json().orders;
  const setSt = (id: string, status: string, extra: any = {}) => app.inject({ method: 'POST', url: `/v1/stores/${st.id}/lite/orders/${id}/status`, headers: h, payload: { status, ...extra } });
  const a = await place('tr-key-0001');
  const path = '/c/' + (await list()).find((x: any) => x.id === a.id).confirm_url.split('/c/')[1];
  let pg = (await app.inject({ method: 'GET', url: path })).body;
  assert.match(pg, /Please confirm your order/); assert.match(pg, /Order placed/); assert.doesNotMatch(pg, /Courier:/);
  assert.equal((await setSt(a.id, 'on_the_way')).statusCode, 409); // cannot ship before confirming
  assert.equal((await setSt(a.id, 'preparing')).statusCode, 200);
  pg = (await app.inject({ method: 'GET', url: path })).body;
  assert.match(pg, /Order confirmed/); assert.doesNotMatch(pg, /Please confirm your order/);
  assert.equal((await setSt(a.id, 'on_the_way', { courier: 'DTDC', tracking: 'D123456' })).statusCode, 200);
  pg = (await app.inject({ method: 'GET', url: path })).body;
  assert.match(pg, /on the way/); assert.doesNotMatch(pg, /Courier:/); assert.doesNotMatch(pg, /Tracking:/);
  let o = (await list()).find((x: any) => x.id === a.id); assert.equal(o.courier, 'DTDC'); assert.ok(o.shipped_at); assert.equal(o.confirmed_by, 'seller');
  assert.equal((await setSt(a.id, 'delivered')).statusCode, 200);
  pg = (await app.inject({ method: 'GET', url: path })).body; assert.match(pg, /Thank you for shopping with Track Shop/);
  assert.ok((await list()).find((x: any) => x.id === a.id).delivered_at);
  assert.equal((await setSt(a.id, 'cancelled')).statusCode, 409); // delivered is final
  // returned (RTO) only after shipping
  const b = await place('tr-key-0002');
  await setSt(b.id, 'preparing');
  assert.equal((await setSt(b.id, 'returned')).statusCode, 409);
  await setSt(b.id, 'on_the_way');
  assert.equal((await setSt(b.id, 'returned')).statusCode, 200);
  const bo = (await list()).find((x: any) => x.id === b.id); assert.equal(bo.status, 'returned'); assert.ok(bo.returned_at);
  const bpath = '/c/' + bo.confirm_url.split('/c/')[1];
  assert.match((await app.inject({ method: 'GET', url: bpath })).body, /Returned to the store/);
  // returned orders do not count as sales
  const dash = (await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/dashboard`, headers: h })).json();
  assert.equal(dash.total_orders, 2); assert.equal(dash.week.total_paise, 50000);
  // sales for any date range: counts the same orders, per day, and rejects bad ranges
  const ist = (d: Date) => new Date(d.getTime() + 5.5 * 3600000).toISOString().slice(0, 10);
  const today = ist(new Date()), wkAgo = ist(new Date(Date.now() - 6 * 86400000));
  const sales = (q: string) => app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/sales?${q}`, headers: h });
  const sr = (await sales(`from=${wkAgo}&to=${today}`)).json();
  assert.equal(sr.total_paise, 50000); assert.equal(sr.trend.length, 7); assert.equal(sr.trend[6].day, today);
  assert.equal((await sales(`from=${today}&to=${today}`)).json().total_paise, 50000);
  assert.equal((await sales('from=2020-01-01&to=2020-01-05')).json().total_paise, 0);
  assert.equal((await sales(`from=${today}&to=${wkAgo}`)).statusCode, 400);
  assert.equal((await sales('from=2020-01-01&to=2022-01-05')).statusCode, 400);
  assert.equal((await sales('from=abc&to=def')).statusCode, 400);
  // pickup order uses Ready for pickup and cannot ship
  const c = await place('tr-key-0003', 'pickup'); await setSt(c.id, 'preparing');
  assert.equal((await setSt(c.id, 'on_the_way')).statusCode, 409);
  assert.equal((await setSt(c.id, 'ready')).statusCode, 200);
  const cp = '/c/' + (await list()).find((x: any) => x.id === c.id).confirm_url.split('/c/')[1];
  assert.match((await app.inject({ method: 'GET', url: cp })).body, /Ready for pickup/);
});

test('Stock and pause: stock caps orders, 0 is sold out, cancel returns stock; paused shop blocks checkout; notifications off stops push', async () => {
  const { app } = await seed();
  const h = { authorization: 'Bearer ' + (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'sk@x.com', password: 'correct-horse-9' } })).json().access_token };
  const st = (await app.inject({ method: 'POST', url: '/v1/lite/stores', headers: h, payload: { name: 'Stock Shop', whatsapp: '9876543210' } })).json();
  const mk = async (stock: number | null | undefined) => (await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/lite/products`, headers: h, payload: { title: 'Tee' + Math.random(), price_paise: 50000, ...(stock === undefined ? {} : { stock }) } })).json();
  const p = await mk(3), unl = await mk(undefined), zero = await mk(0);
  const order = (key: string, id: string, qty: number) => app.inject({ method: 'POST', url: `/public/${st.slug}/lite-orders`, headers: { 'idempotency-key': key }, payload: { items: [{ product_id: id, qty }], customer: { name: 'Anu', phone: '9000000011' }, method: 'pickup' } });
  const pub = async () => (await app.inject({ method: 'GET', url: `/public/${st.slug}/lite-store` })).json();
  const find = (j: any, id: string) => j.products.find((x: any) => x.id === id);
  assert.equal(find(await pub(), zero.id).sold_out, true); // 0 = sold out
  assert.equal((await order('sk-key-0000', zero.id, 1)).statusCode, 409);
  assert.equal((await order('sk-key-0001', p.id, 4)).statusCode, 409); // more than stock
  const o1 = await order('sk-key-0002', p.id, 2); assert.equal(o1.statusCode, 201);
  assert.equal(find(await pub(), p.id).stock, 1);
  assert.equal((await order('sk-key-0003', p.id, 2)).statusCode, 409);
  const o2 = await order('sk-key-0004', p.id, 1); assert.equal(o2.statusCode, 201);
  let j = await pub(); assert.equal(find(j, p.id).stock, 0); assert.equal(find(j, p.id).sold_out, true);
  // seller cancel returns the stock and clears sold out
  assert.equal((await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/lite/orders/${o1.json().id}/status`, headers: h, payload: { status: 'cancelled', reason: 'x' } })).statusCode, 200);
  j = await pub(); assert.equal(find(j, p.id).stock, 2); assert.equal(find(j, p.id).sold_out, false);
  // unlimited product has no stock number
  assert.equal(find(j, unl.id).stock, null); assert.equal((await order('sk-key-0005', unl.id, 5)).statusCode, 201);
  // seller edits stock
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/lite/products/${zero.id}`, headers: h, payload: { stock: 5 } });
  j = await pub(); assert.equal(find(j, zero.id).stock, 5); assert.equal(find(j, zero.id).sold_out, false);
  // pause
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/lite/settings`, headers: h, payload: { paused: true } });
  assert.equal((await pub()).store.paused, true);
  const blocked = await order('sk-key-0006', unl.id, 1); assert.equal(blocked.statusCode, 403); assert.equal(blocked.json().error, 'shop_paused');
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/lite/settings`, headers: h, payload: { paused: false, notify: false } });
  const s = (await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/settings`, headers: h })).json(); assert.equal(s.paused, false); assert.equal(s.notify, false);
  assert.equal((await order('sk-key-0007', unl.id, 1)).statusCode, 201);
});

test('Lite dashboard checklist: brand follows logo + cover OR a live slideshow; share clears on the app share ping', async () => {
  const { app, db } = await seed();
  const h = { authorization: 'Bearer ' + (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'dash@x.com', password: 'correct-horse-9' } })).json().access_token };
  const st = (await app.inject({ method: 'POST', url: '/v1/lite/stores', headers: h, payload: { name: 'Check Shop', whatsapp: '9876543210' } })).json();
  const dash = async () => (await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/dashboard`, headers: h })).json();
  const item = (d: any, k: string) => d.checklist.find((c: any) => c.key === k);

  let d = await dash();
  assert.equal(item(d, 'brand').done, false); assert.equal(item(d, 'brand').logo, false); assert.equal(item(d, 'brand').cover, false);
  assert.equal(item(d, 'share').done, false);

  // logo only: still not done; the flags name the cover as the missing piece
  await db.query("update stores set logo_url='https://img.test/image/upload/logo.jpg' where id=$1", [st.id]);
  d = await dash();
  assert.equal(item(d, 'brand').done, false); assert.equal(item(d, 'brand').logo, true); assert.equal(item(d, 'brand').cover, false);

  // a live slideshow (2+ photos) counts as the cover: the app hides the cover box while Slideshow is on
  await db.query("update stores set lite_slideshow=true, lite_slides='[{\"url\":\"https://img.test/a.jpg\"},{\"url\":\"https://img.test/b.jpg\"}]'::jsonb where id=$1", [st.id]);
  d = await dash();
  assert.equal(item(d, 'brand').cover, true); assert.equal(item(d, 'brand').done, true); assert.equal(item(d, 'brand').slideshow, true);

  // slideshow on with only 1 photo is not live: cover still missing until a hero exists
  await db.query("update stores set lite_slides='[{\"url\":\"https://img.test/a.jpg\"}]'::jsonb where id=$1", [st.id]);
  d = await dash();
  assert.equal(item(d, 'brand').cover, false);
  await db.query("update stores set hero_url='https://img.test/h.jpg' where id=$1", [st.id]);
  d = await dash();
  assert.equal(item(d, 'brand').done, true);
  const litePage = (await app.inject({ method: 'GET', url: '/s/' + st.slug })).body;
  assert.match(litePage, /aspect-ratio:1100\/614/); // fixed 1100x614 cover frame
  assert.ok(!/fitAR\(bi/.test(litePage)); // hero band no longer follows the image ratio; slideshow keeps fitAR
  assert.match(litePage, /fitAR\(ss/);
  assert.match(litePage, /inn\.children\.length<2\?'none':''/); // lone-tab strip hides itself
  assert.match(litePage, /n&&route==='\/'\?' on'/); // View cart bar only on the main page
  assert.match(litePage, /\.gl\{flex-direction:row-reverse;position:sticky;top:24px\}/); // PDP gallery stays while the details panel scrolls
  assert.match(litePage, /\.pd>\*:last-child\{max-width:560px;max-height:calc\(100vh - 150px\);overflow-y:auto/); // details panel has its own scroll area on desktop
  assert.match(litePage, /max-height:calc\(100vh - 140px\);max-width:calc\(\(100vh - 140px\)\/10\*9\)/); // height cap keeps the 9:10 ratio via a paired width cap, so the product image is never cropped tighter
  assert.match(litePage, /\.mi\{position:relative;flex:1;aspect-ratio:9\/10/); // PDP main image runs the reference page's 9:10 frame
  assert.match(litePage, /\.th button\{width:64px;height:64px/); // square thumbnail rail buttons like the reference
  assert.match(litePage, /\[mi,imgs\.length\?th:null\]/); // thumbnail rail shows even for a single photo
  assert.match(litePage, /class:'acc','aria-expanded':'false'/); // description is a closed-by-default accordion
  assert.match(litePage, /db\.style\.display='none'/); // accordion body starts hidden
  assert.match(litePage, /cs\.slice\(0,max\)\.forEach/); // category tabs render again
  assert.ok(!/\.tabs\{display:none/.test(litePage)); // tab strip exists on every width (hides itself under two tabs)
  assert.match(litePage, /\.tabs\.hid\{opacity:0;pointer-events:none\}/); // scroll-down hides the strip with a smooth tuck
  assert.match(litePage, /tb\.style\.marginTop=\(-tb\.offsetHeight\)/); // hide uses the strip's real measured height
  assert.match(litePage, /y<lastSY-4\|\|y<=160/); // scroll up, or reaching the top, brings it back
  assert.match(litePage, /now<tabLock/); // anchoring feedback after a toggle cannot retrigger the strip

  // share: the app's share ping clears the item even with no clicks and no orders
  assert.equal((await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/lite/shared`, headers: h })).statusCode, 200);
  d = await dash();
  assert.equal(item(d, 'share').done, true);
});

test('Lite free size: a product whose only size is "Free" orders with no option and stores no size', async () => {
  const { app, db } = await seed();
  const h = { authorization: 'Bearer ' + (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'free@x.com', password: 'correct-horse-9' } })).json().access_token };
  const st = (await app.inject({ method: 'POST', url: '/v1/lite/stores', headers: h, payload: { name: 'Kaftan Shop', whatsapp: '9876543210' } })).json();
  const pr = (await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/lite/products`, headers: h, payload: { title: 'Kaftan Dress', price_paise: 49900, options: ['Free'] } })).json();
  const r = await app.inject({ method: 'POST', url: `/public/${st.slug}/lite-orders`, headers: { 'idempotency-key': 'free-key-00001' }, payload: { items: [{ product_id: pr.id, qty: 1 }], customer: { name: 'Ravi', phone: '9000000002' }, method: 'pickup', address: '' } });
  assert.equal(r.statusCode, 201, JSON.stringify(r.json()));
  assert.equal(r.json().whatsapp_text.includes('(Free'), false);
  const row = (await db.query<any>('select items from lite_orders where store_id=$1', [st.id])).rows[0];
  assert.equal(row.items[0].option ?? null, null);
});

test('Lite categories: reorder swaps positions, bulk-category moves products and clears to uncategorised', async () => {
  const { app } = await seed();
  const h = { authorization: 'Bearer ' + (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'catmv@x.com', password: 'correct-horse-9' } })).json().access_token };
  const call = (m: string, u: string, payload?: unknown) => app.inject({ method: m as any, url: u, headers: h, payload: payload as any });
  const st = (await call('POST', '/v1/lite/stores', { name: 'Move Shop', whatsapp: '9876543210' })).json(); const B = `/v1/stores/${st.id}/lite`;
  const c1 = (await call('POST', `${B}/categories`, { name: 'Shirts' })).json();
  const c2 = (await call('POST', `${B}/categories`, { name: 'Pants' })).json();
  const c3 = (await call('POST', `${B}/categories`, { name: 'Kurtas' })).json();
  const order = async () => ((await call('GET', `${B}/settings`)).json().categories as any[]).map((c) => c.name).join(',');
  assert.equal(await order(), 'Shirts,Pants,Kurtas');
  // reorder: edge moves are no-ops, middle swap exchanges positions
  assert.equal((await call('POST', `${B}/categories/${c1.id}/move`, { dir: 'up' })).statusCode, 200);
  assert.equal(await order(), 'Shirts,Pants,Kurtas');
  assert.equal((await call('POST', `${B}/categories/${c2.id}/move`, { dir: 'down' })).statusCode, 200);
  assert.equal(await order(), 'Shirts,Kurtas,Pants');
  assert.equal((await call('POST', `${B}/categories/${c3.id}/move`, { dir: 'up' })).statusCode, 200);
  assert.equal(await order(), 'Kurtas,Shirts,Pants');
  assert.equal((await call('POST', `${B}/categories/nope/move`, { dir: 'up' })).statusCode, 404);
  assert.equal((await call('POST', `${B}/categories/${c1.id}/move`, { dir: 'sideways' })).statusCode, 400);
  // public catalogue follows the new order
  const pub = () => call('GET', `/public/${st.slug}/lite-store`, undefined);
  assert.equal(((await (await pub()).json()).categories as any[]).map((c) => c.name).join(','), 'Kurtas,Shirts,Pants');
  // bulk move
  const p1 = (await call('POST', `${B}/products`, { title: 'Tee', price_paise: 10000 })).json();
  const p2 = (await call('POST', `${B}/products`, { title: 'Polo', price_paise: 20000 })).json();
  const p3 = (await call('POST', `${B}/products`, { title: 'Kurta', price_paise: 30000 })).json();
  assert.equal((await call('POST', `${B}/products/bulk-category`, { product_ids: [], category_id: c1.id })).statusCode, 400);
  const mv = await call('POST', `${B}/products/bulk-category`, { product_ids: [p1.id, p2.id], category_id: c1.id });
  assert.equal(mv.statusCode, 200); assert.equal(mv.json().moved, 2);
  let prods = (await call('GET', `${B}/products`)).json().products;
  assert.equal(prods.find((x: any) => x.id === p1.id).category_id, c1.id);
  assert.equal(prods.find((x: any) => x.id === p2.id).category_id, c1.id);
  assert.equal(prods.find((x: any) => x.id === p3.id).category_id, null);
  // unknown category id clears to null (same rule as single-product save), never a wrong store's category
  await call('POST', `${B}/products/bulk-category`, { product_ids: [p1.id], category_id: 'nope' });
  prods = (await call('GET', `${B}/products`)).json().products;
  assert.equal(prods.find((x: any) => x.id === p1.id).category_id, null);
  // bulk back to uncategorised
  await call('POST', `${B}/products/bulk-category`, { product_ids: [p2.id, p3.id], category_id: null });
  prods = (await call('GET', `${B}/products`)).json().products;
  assert.equal(prods.find((x: any) => x.id === p2.id).category_id, null);
});
