import test from 'node:test';
import assert from 'node:assert/strict';
import { seed } from './seed.js';
const get = (app: any, url: string) => app.inject({ method: 'GET', url });
test('storefront pages render server-side with real data, filters and no empty states', async () => {
  const { app, kurta } = await seed();
  const home = await get(app, '/s/mundakkal'); assert.equal(home.statusCode, 200);
  assert.match(home.body, /Mundakkal Threads/); assert.match(home.body, /Handloom Cotton Kurta/); assert.match(home.body, /₹1,299/); assert.match(home.body, /Sold out/); assert.match(home.body, /24% off/);
  const shop = await get(app, '/s/mundakkal/shop?cat=kurtas&sort=plh'); assert.match(shop.body, /2 products/); assert.ok(!/Kasavu/.test(shop.body));
  assert.ok(shop.body.indexOf('Printed Palazzo') < shop.body.indexOf('Handloom Cotton'));
  const f = await get(app, '/s/mundakkal/shop?size=L'); assert.match(f.body, /No products match/); assert.match(f.body, /Clear all/);
  const av = await get(app, '/s/mundakkal/shop?avail=1'); assert.ok(!/Printed Palazzo/.test(av.body));
  const pdp = await get(app, `/s/mundakkal/p/${kurta.id}`); assert.equal(pdp.statusCode, 200);
  assert.match(pdp.body, /data-size="L"/); assert.match(pdp.body, /application\/ld\+json/); assert.match(pdp.body, /class="buy"/); assert.match(pdp.body, /link rel="canonical"/);
  for (const url of ['/s/mundakkal/cart', '/s/mundakkal/checkout', `/s/mundakkal/p/${kurta.id}`]) {
    const b = (await get(app, url)).body; const m = [...b.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((x) => x[1]);
    for (const code of m) assert.doesNotThrow(() => new Function(code), url); // inline scripts parse
  }
  assert.equal((await get(app, '/s/nope')).statusCode, 404);
  assert.equal((await get(app, '/s/mundakkal/p/zzz')).statusCode, 404);
  assert.equal((await get(app, '/s/mundakkal/policy/shipping')).statusCode, 200);
  assert.match((await get(app, '/s/mundakkal/sitemap.xml')).body, /<url>/);
  const xss = await get(app, '/s/mundakkal/shop?size=%22%3E%3Cscript%3Ealert(1)%3C/script%3E'); assert.ok(!/<script>alert\(1\)/.test(xss.body));
});
test('online order flow through the test payment page ends on a confirmation page', async () => {
  const { app, db, kurta } = await seed();
  const v = (await db.query<any>('select id from variants where product_id=$1 and size=$2 and colour=$3', [kurta.id, 'M', 'Black'])).rows[0];
  const o = (await app.inject({ method: 'POST', url: '/public/mundakkal/orders', headers: { 'idempotency-key': 'sf-test-0001' }, payload: { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'online', customer: { name: 'Asha K', phone: '9876543210' }, address: { line1: '12 Main Rd', city: 'Kalpetta', state: 'Kerala', pincode: '673121' } } })).json();
  assert.ok(o.payment.checkout_url);
  const pay = await get(app, o.payment.checkout_url); assert.equal(pay.statusCode, 200); assert.match(pay.body, /Test payment page/);
  await app.inject({ method: 'POST', url: `/public/testpay/simulate/${o.payment.provider_ref}`, payload: { outcome: 'succeeded' } });
  const c = await get(app, `/s/mundakkal/order/${o.id}`); assert.match(c.body, /Thank you, Asha/); assert.match(c.body, /Payment received/);
});
