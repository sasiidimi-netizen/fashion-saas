import puppeteer from 'puppeteer-core';
import { seed } from './seed.js';
const { app, st, h, kurta } = await seed();
await app.listen({ port: 3115, host: '127.0.0.1' });
const B = 'http://127.0.0.1:3115/s/mundakkal';
for (const [a, r, b] of [['Anjali', 5, 'Lovely fabric, fits well and the colour is true to the photos.'], ['Divya', 4, 'Good quality. Delivery took four days.']] as const) {
  await app.inject({ method: 'POST', url: '/public/mundakkal/reviews', payload: { product_id: kurta.id, author: a, rating: r, body: b } });
}
const list = (await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/reviews`, headers: h })).json().reviews;
for (const r of list) await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/reviews/${r.id}`, headers: h, payload: { status: 'approved' } });
const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
const errs: string[] = [];
const pg = await br.newPage();
pg.on('pageerror', (e: any) => errs.push(String(e.message)));
await pg.setViewport({ width: 390, height: 844, isMobile: true, deviceScaleFactor: 2 });
await pg.goto(`${B}/p/${kurta.id}`, { waitUntil: 'networkidle0' });
await pg.evaluate(() => document.getElementById('reviews')!.scrollIntoView());
await new Promise((r) => setTimeout(r, 300));
await pg.screenshot({ path: '/downloads/shots/v2_reviews.png' });
await pg.type('#rv-name', 'Test Shopper'); await pg.click('#rv-go');
await new Promise((r) => setTimeout(r, 600));
await pg.screenshot({ path: '/downloads/shots/v2_reviews_thanks.png' });
console.log('page errors:', JSON.stringify(errs));
await br.close(); await app.close(); process.exit(0);
