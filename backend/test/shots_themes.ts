import puppeteer from 'puppeteer-core';
import { seed } from './seed.js';
const { app, st, h, kurta, db } = await seed();
await app.listen({ port: 3112, host: '127.0.0.1' });
const B = 'http://127.0.0.1:3112/s/mundakkal';
const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
const errs: string[] = [];
for (const theme of ['dawn', 'sense', 'craft', 'classic']) {
  const r = await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/branding`, headers: h, payload: { theme_id: theme } });
  if (r.statusCode !== 200) { console.error('PATCH failed', theme, r.statusCode, r.body); process.exit(1); }
  for (const [name, vp] of [['m', { width: 390, height: 844, isMobile: true, deviceScaleFactor: 2 }], ['d', { width: 1440, height: 900, deviceScaleFactor: 1 }]] as const) {
    const pg = await br.newPage();
    await pg.setViewport(vp as any);
    pg.on('pageerror', (e: any) => errs.push(theme + '/' + name + ': ' + String(e.message)));
    await pg.goto(B, { waitUntil: 'networkidle0' });
    await new Promise((r2) => setTimeout(r2, 400));
    await pg.screenshot({ path: `/downloads/shots/theme_${theme}_${name}_home.png`, fullPage: true });
    await pg.close();
  }
}
// Full v2 journey on the default (Signal) theme: shop, PDP, cart, empty cart, checkout.
const hero = 'data:image/svg+xml;utf8,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="1600" height="1000"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#7A5A3A"/><stop offset="1" stop-color="#245B4A"/></linearGradient></defs><rect width="1600" height="1000" fill="url(#g)"/></svg>');
await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/branding`, headers: h, payload: { theme_id: 'dawn', tagline: 'Handpicked clothing, delivered to your door.' } });
await db.query('update stores set hero_url=$1 where id=$2', [hero, st.id]);
const pg = await br.newPage();
await pg.setViewport({ width: 390, height: 844, isMobile: true, deviceScaleFactor: 2 });
pg.on('pageerror', (e: any) => errs.push('journey: ' + String(e.message)));
const shot = async (n: string, full = true) => { await new Promise((r) => setTimeout(r, 400)); await pg.screenshot({ path: `/downloads/shots/v2_${n}.png`, fullPage: full }); };
await pg.goto(B, { waitUntil: 'networkidle0' }); await shot('home_hero');
await pg.goto(B + '/shop', { waitUntil: 'networkidle0' }); await shot('shop');
await pg.goto(`${B}/p/${kurta.id}`, { waitUntil: 'networkidle0' }); await shot('pdp');
await pg.click('[data-colour="Black"]'); await pg.click('[data-size="M"]');
await pg.click('#add'); await new Promise((r) => setTimeout(r, 400));
await pg.goto(B + '/cart', { waitUntil: 'networkidle0' }); await new Promise((r) => setTimeout(r, 800)); await shot('cart');
await pg.goto(B + '/checkout', { waitUntil: 'networkidle0' }); await new Promise((r) => setTimeout(r, 800)); await shot('checkout');
await pg.evaluate(() => localStorage.clear());
await pg.goto(B + '/cart', { waitUntil: 'networkidle0' }); await new Promise((r) => setTimeout(r, 800)); await shot('cart_empty');
console.log('page errors:', JSON.stringify(errs));
await br.close(); await app.close(); process.exit(0);
