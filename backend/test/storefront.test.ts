import test from 'node:test';
import assert from 'node:assert/strict';
import { seed } from './seed.js';
const get = (app: any, url: string) => app.inject({ method: 'GET', url });
test('storefront pages render server-side with real data, filters and no empty states', async () => {
  const { app, db, st, h, kurta } = await seed();
  const home = await get(app, '/s/mundakkal'); assert.equal(home.statusCode, 200);
  assert.match(home.body, /Mundakkal Threads/); assert.match(home.body, /Handloom Cotton Kurta/); assert.match(home.body, /₹1,299/); assert.match(home.body, /Sold out/); assert.match(home.body, />Sale</);
  const shop = await get(app, '/s/mundakkal/shop?cat=kurtas&sort=plh'); assert.match(shop.body, /2 products/); assert.ok(!/Kasavu/.test(shop.body));
  assert.ok(shop.body.indexOf('Printed Palazzo') < shop.body.indexOf('Handloom Cotton'));
  const f = await get(app, '/s/mundakkal/shop?size=L'); assert.match(f.body, /No products match/); assert.match(f.body, /Clear all/);
  const av = await get(app, '/s/mundakkal/shop?avail=1'); assert.ok(!/Printed Palazzo/.test(av.body));
  const pdp = await get(app, `/s/mundakkal/p/${kurta.id}`); assert.equal(pdp.statusCode, 200);
  assert.match(pdp.body, /data-size="L"/); assert.match(pdp.body, /application\/ld\+json/); assert.match(pdp.body, /class="buy"/); assert.match(pdp.body, /link rel="canonical"/);
  assert.match(pdp.body, /aspect-ratio:9\/10/); // PDP gallery runs the reference page's 9:10 frame
  assert.match(pdp.body, /\.pdp>div:first-child\{display:flex;flex-direction:row-reverse/); // thumbnail rail sits left of the gallery on desktop
  assert.match(pdp.body, /<details><summary>Description<\/summary>/); // description accordion starts closed, like the reference
  assert.ok(!/<details open><summary>Description/.test(pdp.body));
  // thumbnail rail shows even for a single photo
  const solo = (await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/products`, headers: h, payload: { title: 'One Shot Tee', price_paise: 39900, description: 'Single photo product.' } })).json();
  await db.query("update products set status='active' where id=$1", [solo.id]);
  await db.query("insert into product_images(id,store_id,product_id,provider,public_id,url,position) values('isolo',$1,$2,'test','isolo',$3,0)", [st.id, solo.id, 'data:image/svg+xml;utf8,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="800" height="1000"></svg>')]);
  const soloPdp = (await get(app, `/s/mundakkal/p/${solo.id}`)).body;
  assert.equal([...soloPdp.matchAll(/<div class="thumbs">/g)].length, 1);
  assert.equal([...soloPdp.matchAll(/<a href="#g\d+" aria-label="Photo /g)].length, 1); // exactly one thumbnail for one photo
  for (const url of ['/s/mundakkal/cart', '/s/mundakkal/checkout', `/s/mundakkal/p/${kurta.id}`]) {
    const b = (await get(app, url)).body; const m = [...b.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((x) => x[1]);
    for (const code of m) assert.doesNotThrow(() => new Function(code), url); // inline scripts parse
  }
  // 5.9: announcement banner on every page + og:image for link previews
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/branding`, headers: h, payload: { announcement: 'Free shipping this week' } });
  const home2 = await get(app, '/s/mundakkal');
  assert.match(home2.body, /Free shipping this week/);
  await db.query("update stores set hero_url='https://res.cloudinary.com/test/image/upload/v1/hero.jpg' where id=$1", [st.id]);
  const home3 = await get(app, '/s/mundakkal');
  assert.match(home3.body, /property="og:image" content="https:\/\/res\.cloudinary\.com\/test\/image\/upload\/f_auto,q_auto,w_1200\/v1\/hero\.jpg"/);
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/branding`, headers: h, payload: { announcement: '' } });
  assert.ok(!/Free shipping this week/.test((await get(app, '/s/mundakkal')).body));
  assert.equal((await get(app, '/s/nope')).statusCode, 404);
  assert.equal((await get(app, '/s/mundakkal/p/zzz')).statusCode, 404);
  assert.equal((await get(app, '/s/mundakkal/policy/shipping')).statusCode, 200);
  assert.match((await get(app, '/s/mundakkal/sitemap.xml')).body, /<url>/);
  const xss = await get(app, '/s/mundakkal/shop?size=%22%3E%3Cscript%3Ealert(1)%3C/script%3E'); assert.ok(!/<script>alert\(1\)/.test(xss.body));
  // 6.1/6.2: header search + best-selling sort
  const srch = await get(app, '/s/mundakkal/shop?q=handloom');
  assert.match(srch.body, /Results for "handloom"/); assert.match(srch.body, /1 product\b/);
  assert.match(srch.body, /Handloom Cotton Kurta/); assert.ok(!/Printed Palazzo Pants<\//.test(srch.body));
  const byDesc = await get(app, '/s/mundakkal/shop?q=leggings'); assert.match(byDesc.body, /Handloom Cotton Kurta/); // description match
  assert.match(srch.body, /name="robots" content="noindex"/); assert.match(srch.body, /aria-label="Remove filter Search: handloom/);
  const none = await get(app, '/s/mundakkal/shop?q=zzzznothing'); assert.match(none.body, /No products match/);
  const v = (await db.query<any>("select id from variants where product_id=$1 and size='M' and colour='Black'", [kurta.id])).rows[0];
  const oc = await app.inject({ method: 'POST', url: '/public/mundakkal/orders', headers: { 'idempotency-key': 'sf-best-0001' }, payload: { items: [{ variant_id: v.id, qty: 2 }], payment_method: 'cod', customer: { name: 'Best Seller', phone: '9876543211' }, address: { line1: '1 Rd', city: 'Kalpetta', state: 'Kerala', pincode: '673121' } } });
  assert.equal(oc.statusCode, 201, JSON.stringify(oc.json()));
  const best = await get(app, '/s/mundakkal/shop?sort=best'); assert.match(best.body, /Best selling/);
  assert.ok(best.body.indexOf('Handloom Cotton Kurta') < best.body.indexOf('Printed Palazzo'), 'best selling orders by units sold');
  assert.match(home.body, /type="search" name="q"/); // header search box on every page
  // 6.5: phone-reason copy + separate marketing opt-in, unchecked by default
  const co = await get(app, '/s/mundakkal/checkout');
  assert.match(co.body, /Needed only for delivery updates/);
  assert.match(co.body, /type="checkbox" id="mkt"/); assert.ok(!/id="mkt"[^>]*checked/.test(co.body));
  // marketing_opt_in on the order is recorded in customer_marketing; default is off
  assert.equal((await db.query("select * from customer_marketing where phone='9876543211'")).rows.length, 0); // previous COD order without opt-in
  const oc2 = await app.inject({ method: 'POST', url: '/public/mundakkal/orders', headers: { 'idempotency-key': 'sf-mkt-0001' }, payload: { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'cod', marketing_opt_in: true, customer: { name: 'Opt In', phone: '9876543212' }, address: { line1: '1 Rd', city: 'Kalpetta', state: 'Kerala', pincode: '673121' } } });
  assert.equal(oc2.statusCode, 201);
  const mkt = (await db.query<any>("select opted_in, source from customer_marketing where phone='9876543212'")).rows[0];
  assert.equal(mkt.opted_in, true); assert.equal(mkt.source, 'checkout');
  // 6.9: About and Contact pages, linked from the footer; seller's About text wins
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/branding`, headers: h, payload: { about: 'We weave small-batch handloom pieces in Wayanad.', contact_phone: '9495123456' } });
  const about = await get(app, '/s/mundakkal/policy/about');
  assert.match(about.body, /We weave small-batch handloom pieces in Wayanad\./);
  const contact = await get(app, '/s/mundakkal/policy/contact');
  assert.match(contact.body, /Contact us/); assert.match(contact.body, /tel:\+91/);
  assert.match(about.body, /policy\/about">About us/); assert.match(about.body, /policy\/contact">Contact/);
  // 7.6: platform incident banner appears on every storefront page and disappears when cleared
  await db.query("insert into platform_settings(key,value) values('maintenance_message', to_jsonb($1::text)) on conflict(key) do update set value=excluded.value", ['We are fixing a payment issue. Orders still work.']);
  assert.match((await get(app, '/s/mundakkal')).body, /We are fixing a payment issue/);
  assert.match((await get(app, '/s/mundakkal/shop')).body, /We are fixing a payment issue/);
  await db.query("delete from platform_settings where key='maintenance_message'");
  assert.ok(!/We are fixing a payment issue/.test((await get(app, '/s/mundakkal')).body));
  // 5.9: homepage section reorder via branding home_layout
  const ro = await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/branding`, headers: h, payload: { home_layout: ['about', 'new_arrivals', 'hero', 'categories'] } });
  assert.equal(ro.statusCode, 200);
  const home4 = (await get(app, '/s/mundakkal')).body;
  assert.ok(home4.indexOf('About Mundakkal Threads') < home4.indexOf('New arrivals'), 'about section moved above new arrivals');
  assert.ok(home4.indexOf('New arrivals') < home4.indexOf('<section class="hero'), 'hero moved below new arrivals');
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/branding`, headers: h, payload: { home_layout: ['hero', 'categories', 'new_arrivals', 'about'] } });
  // favicon: default SVG served, page links an icon
  const fav = await get(app, '/favicon.ico'); assert.equal(fav.statusCode, 200); assert.match(fav.headers['content-type'], /svg/);
  assert.match(home4, /rel="icon"/);
  // 6.3: PIN serviceability against the seller's own list, enforced again at checkout
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/settings`, headers: h, payload: { serviceable_pincodes: ['673'] } });
  const pdp2 = (await get(app, `/s/mundakkal/p/${kurta.id}`)).body;
  assert.match(pdp2, /Check delivery to your PIN code/); assert.match(pdp2, /PINS=\["673"\]/);
  const denied = await app.inject({ method: 'POST', url: '/public/mundakkal/orders', headers: { 'idempotency-key': 'sf-pin-0001' }, payload: { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'cod', customer: { name: 'Far Away', phone: '9876543213' }, address: { line1: '1 Rd', city: 'Kochi', state: 'Kerala', pincode: '682001' } } });
  assert.equal(denied.statusCode, 422); assert.equal(denied.json().error, 'delivery_unavailable');
  const allowed = await app.inject({ method: 'POST', url: '/public/mundakkal/orders', headers: { 'idempotency-key': 'sf-pin-0002' }, payload: { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'cod', customer: { name: 'Near By', phone: '9876543214' }, address: { line1: '1 Rd', city: 'Kalpetta', state: 'Kerala', pincode: '673121' } } });
  assert.equal(allowed.statusCode, 201);
  // 5.9: paused store shows a break page; existing order tracking still works
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/settings`, headers: h, payload: { status: 'paused' } });
  assert.match((await get(app, '/s/mundakkal')).body, /taking a short break/);
  assert.match((await get(app, '/s/mundakkal/shop')).body, /taking a short break/);
  assert.equal((await get(app, `/s/mundakkal/order/${allowed.json().id}`)).statusCode, 200); // guests keep tracking orders
  const pausedOrder = await app.inject({ method: 'POST', url: '/public/mundakkal/orders', headers: { 'idempotency-key': 'sf-pin-0003' }, payload: { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'cod', customer: { name: 'Late', phone: '9876543215' }, address: { line1: '1 Rd', city: 'Kalpetta', state: 'Kerala', pincode: '673121' } } });
  assert.equal(pausedOrder.statusCode, 404); // no new orders while paused
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/settings`, headers: h, payload: { status: 'published' } });
});

test('traffic events are counted with no personal data and reported with definitions (5.16)', async () => {
  const { app, h, st, kurta } = await seed();
  await get(app, '/s/mundakkal'); await get(app, '/s/mundakkal/shop');
  await get(app, `/s/mundakkal/p/${kurta.id}`); await get(app, `/s/mundakkal/p/${kurta.id}`);
  await get(app, '/s/mundakkal/p/does-not-exist'); // 404s do not count
  await get(app, '/s/mundakkal/cart');
  const r = await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/reports/traffic`, headers: h });
  assert.equal(r.statusCode, 200);
  const t = r.json();
  assert.equal(t.store_view, 2);
  assert.equal(t.product_view, 2);
  assert.equal(t.cart_start, 1);
  assert.equal(t.checkout_start, 0);
  assert.equal(t.checkout_rate, 0);
  assert.equal(t.top_products[0].title, 'Handloom Cotton Kurta');
  assert.equal(t.top_products[0].views, 2);
  assert.ok(t.definitions.store_view.includes('Not unique visitors'));
});
test('online order flow through the test payment page ends on a confirmation page', async () => {
  const { app, db, kurta } = await seed();
  const v = (await db.query<any>('select id from variants where product_id=$1 and size=$2 and colour=$3', [kurta.id, 'M', 'Black'])).rows[0];
  const o = (await app.inject({ method: 'POST', url: '/public/mundakkal/orders', headers: { 'idempotency-key': 'sf-test-0001' }, payload: { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'online', customer: { name: 'Asha K', phone: '9876543210' }, address: { line1: '12 Main Rd', city: 'Kalpetta', state: 'Kerala', pincode: '673121' } } })).json();
  assert.ok(o.payment.checkout_url);
  const pay = await get(app, o.payment.checkout_url); assert.equal(pay.statusCode, 200); assert.match(pay.body, /Test payment page/);
  await app.inject({ method: 'POST', url: `/public/testpay/simulate/${o.payment.provider_ref}`, payload: { outcome: 'succeeded' } });
  const c = await get(app, `/s/mundakkal/order/${o.id}`); assert.match(c.body, /Thank you, Asha/); assert.match(c.body, /Payment received/);
  assert.match(c.body, /Order progress/); assert.match(c.body, /✓ Order placed/); // 6.6 timeline
  assert.match(c.body, /12 Main Rd/); assert.match(c.body, /Kalpetta, Kerala 673121/); // 6.6 delivery address
  assert.match(c.body, /○ Confirmed/); // upcoming steps shown as pending
});
test('publish window, featured ordering, sale-window gating, related section and PDP meta render per spec 5.5/5.6/6', async () => {
  const { app, db, st, kurta } = await seed();
  // publish window: a future-dated product must be hidden from shop + category counts
  const future = await db.query<any>("insert into products(id,store_id,title,price_paise,status,category_id,publish_at) values('p-fut',$1,'Future Drop Kurta',99900,'active','c1', now() + interval '2 days') returning id", [st.id]);
  await db.query("insert into variants(id,store_id,product_id,sku,size,colour,on_hand) values('v-fut',$1,$2,'FUT1','M','Black',5)", [st.id, future.rows[0].id]);
  const shop1 = await get(app, '/s/mundakkal/shop');
  assert.ok(!/Future Drop Kurta/.test(shop1.body));
  assert.match(shop1.body, />3 products</);
  // back in window -> visible (3 products)
  await db.query("update products set publish_at = now() - interval '1 hour' where id='p-fut'");
  assert.match((await get(app, '/s/mundakkal/shop')).body, />4 products</);
  // featured first: mark the palazzo featured; it must sort ahead of others on shop
  await db.query<any>("update products set featured = true where title='Printed Palazzo Pants'");
  const shop2 = await get(app, '/s/mundakkal/shop?sort=newest');
  assert.ok(shop2.body.indexOf('Printed Palazzo') < shop2.body.indexOf('Handloom Cotton'), 'featured first');
  // sale window gating: kurta compare_at 1699 but window not started -> no discount shown; past window -> discount shows
  await db.query("update products set compare_at_start = now() + interval '1 day', compare_at_end = now() + interval '3 days' where id=$1", [kurta.id]);
  const home1 = await get(app, '/s/mundakkal');
  assert.ok(!/>Sale</.test(home1.body), "no sale badge before window");
  await db.query("update products set compare_at_start = now() - interval '1 day', compare_at_end = now() + interval '3 days' where id=$1", [kurta.id]);
  assert.match((await get(app, '/s/mundakkal')).body, />Sale</);
  const pdp1 = await get(app, `/s/mundakkal/p/${kurta.id}`);
  assert.match(pdp1.body, />Sale</);
  // related products: link saree to kurta, expect 'You may also like' on kurta PDP
  const saree = (await db.query<any>("select id from products where title='Kasavu Border Saree'")).rows[0];
  await db.query("insert into related_products(store_id,product_id,related_id) values($1,$2,$3)", [st.id, kurta.id, saree.id]);
  const pdp2 = await get(app, `/s/mundakkal/p/${kurta.id}`);
  assert.match(pdp2.body, /You may also like/);
  assert.match(pdp2.body, /Kasavu Border Saree/);
  assert.ok(pdp2.body.indexOf('Kasavu Border Saree') > pdp2.body.indexOf('You may also like'));
  // PDP meta: brand + short description and SEO title/description
  await db.query("update products set brand='Mundakkal', short_description='Soft handloom cotton kurta.' where id=$1", [kurta.id]);
  const pdp3 = await get(app, `/s/mundakkal/p/${kurta.id}`);
  assert.match(pdp3.body, /<title>Handloom Cotton Kurta \| Mundakkal Threads<\/title>/);
  assert.match(pdp3.body, /name="description" content="Soft handloom cotton kurta\."/);
  assert.match(pdp3.body, />Mundakkal<\/div>/);
});
