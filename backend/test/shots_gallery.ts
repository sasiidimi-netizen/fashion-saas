import puppeteer from 'puppeteer-core';
import { seed } from './seed.js';

// Gallery shots: storefront extra pages + admin console. Demo data only.
const { app, db, st, h } = await seed();
await app.listen({ port: 3113, host: '127.0.0.1' });
const B = 'http://127.0.0.1:3113/s/mundakkal';

// Admin user + a support ticket + a paused second store + one COD order.
const atok = (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'admin@x.com', password: 'correct-horse-9' } })).json().access_token;
await db.query("update users set platform_role='owner' where email='admin@x.com'");
await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/help/tickets`, headers: h, payload: { subject: 'Payout delay question', body: 'When does the weekly payout arrive?', category: 'payment' } });
const st2 = (await app.inject({ method: 'POST', url: '/v1/stores', headers: h, payload: { name: 'Demo Paused Store', slug: 'paused-demo' } })).json();
await app.inject({ method: 'PATCH', url: `/v1/stores/${st2.id}/settings`, headers: h, payload: { status: 'paused' } });
const v = (await db.query<any>("select id from variants where size='M' and colour='Black'")).rows[0];
const o = (await app.inject({ method: 'POST', url: '/public/mundakkal/orders', headers: { 'idempotency-key': 'gallery-0001' }, payload: { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'cod', customer: { name: 'Asha K', phone: '9876543210' }, address: { line1: '12 Main Road', city: 'Kalpetta', state: 'Kerala', pincode: '673121' } } })).json();
const oid = o.id ?? o.order_id;
for (const to of ['confirmed', 'packed', 'shipped']) await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/orders/${oid}/transition`, headers: h, payload: { to } });

const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
const pg = await br.newPage();
const errs: string[] = []; pg.on('pageerror', (e: any) => errs.push(String(e.message)));
const shot = async (n: string, full = true) => { await new Promise((r) => setTimeout(r, 450)); await pg.screenshot({ path: `/downloads/shots/${n}.png`, fullPage: full }); };

await pg.setViewport({ width: 390, height: 844, isMobile: true, deviceScaleFactor: 2 });
await pg.goto(B + '/shop?q=kurta'); await shot('store_10_search');
await pg.goto(B + '/collections'); await shot('store_11_collections');
await pg.goto(B + '/policy/about'); await shot('store_12_about');
await pg.goto(B + '/policy/contact'); await shot('store_13_contact');
await pg.goto(B + '/policy/shipping'); await shot('store_14_shipping');
await pg.goto(B + '/policy/returns'); await shot('store_15_returns_policy');
await pg.goto(B + '/policy/privacy'); await shot('store_16_privacy');
await pg.goto(B + '/policy/terms'); await shot('store_17_terms');
await pg.goto(B + '/cart'); await pg.evaluate(() => localStorage.clear()); await pg.goto(B + '/cart'); await shot('store_18_cart_empty');
await pg.goto(`${B}/order/${oid}`); await shot('store_19_tracking');
await pg.goto('http://127.0.0.1:3113/s/paused-demo'); await shot('store_20_paused');
// 320px narrow viewport (minimum supported).
await pg.setViewport({ width: 320, height: 700, isMobile: true, deviceScaleFactor: 2 });
await pg.goto(B); await shot('store_21_home_320', false);
await pg.goto(`${B}/p/${(await db.query<any>("select id from products where title='Handloom Cotton Kurta'")).rows[0].id}`); await shot('store_22_product_320', false);
// Desktop storefront.
await pg.setViewport({ width: 1280, height: 900, deviceScaleFactor: 1 });
await pg.goto(B); await shot('store_23_home_desktop');
await pg.goto(B + '/shop'); await shot('store_24_shop_desktop');

// Admin console (real sign-in through the login form).
await pg.setViewport({ width: 1280, height: 900, deviceScaleFactor: 1 });
await pg.goto('http://127.0.0.1:3113/admin'); await shot('admin_00_login', false);
await pg.type('#em', 'admin@x.com'); await pg.type('#pw', 'correct-horse-9');
await pg.click('#li'); await pg.waitForFunction(() => document.querySelector('#rail a') !== null, { timeout: 5000 }).catch(() => {});
await shot('admin_01_overview');
const tabs: [string, string][] = [['Stores', 'admin_02_stores'], ['Subscriptions', 'admin_03_subscriptions'], ['Plans', 'admin_04_plans'], ['Orders / transactions', 'admin_05_transactions'], ['Complaints & support', 'admin_06_support_sla'], ['Integrations & webhooks', 'admin_07_integrations'], ['Background jobs', 'admin_08_jobs'], ['Audit log', 'admin_09_audit'], ['System health', 'admin_10_health'], ['Platform settings', 'admin_11_settings']];
for (const [label, name] of tabs) {
  const ok = await pg.evaluate((l) => { const a = [...document.querySelectorAll('#rail a')].find((x) => x.textContent === l) as HTMLElement | undefined; if (a) { a.click(); return true; } return false; }, label);
  if (!ok) { errs.push('missing tab ' + label); continue; }
  await shot(name);
}
console.log('page errors:', JSON.stringify(errs));
await br.close(); await app.close(); process.exit(0);
