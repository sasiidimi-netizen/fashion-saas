import puppeteer from 'puppeteer-core';
import { seed } from './seed.js';
const { app, st, h, kurta } = await seed();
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
await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/branding`, headers: h, payload: { theme_id: 'dawn' } });
const pg = await br.newPage();
await pg.setViewport({ width: 390, height: 844, isMobile: true, deviceScaleFactor: 2 });
pg.on('pageerror', (e: any) => errs.push('journey: ' + String(e.message)));
const shot = async (n: string, full = true) => { await new Promise((r) => setTimeout(r, 400)); await pg.screenshot({ path: `/downloads/shots/v2_${n}.png`, fullPage: full }); };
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
