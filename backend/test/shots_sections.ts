import puppeteer from 'puppeteer-core';
import { seed } from './seed.js';
const { app, st, h, db } = await seed();
await app.listen({ port: 3113, host: '127.0.0.1' });
const B = 'http://127.0.0.1:3113/s/mundakkal';
const hero = 'data:image/svg+xml;utf8,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="1600" height="1000"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#7A5A3A"/><stop offset="1" stop-color="#245B4A"/></linearGradient></defs><rect width="1600" height="1000" fill="url(#g)"/></svg>');
await db.query('update stores set hero_url=$1 where id=$2', [hero, st.id]);
const put = await app.inject({ method: 'PUT', url: `/v1/stores/${st.id}/sections`, headers: h, payload: { sections: [
  { type: 'hero_banner', settings: { heading: 'Mundakkal Threads', subtext: 'Handloom weaves from Wayanad', button_label: 'Shop now', button_link: '/shop' } },
  { type: 'rich_text', settings: { heading: 'Fresh every Friday', text: 'Small batches, woven to order. New pieces drop every Friday at 6 pm.' } },
  { type: 'featured_products', settings: { heading: 'Just in', count: 4 } },
  { type: 'image_with_text', settings: { heading: 'Woven by hand', text: 'Every piece comes from a family loom in Kalpetta.', button_label: 'Our story', button_link: '/shop', layout: 'right' } },
] } });
if (put.statusCode !== 200) { console.error('PUT failed', put.statusCode, put.body); process.exit(1); }
const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
const errs: string[] = [];
const pg = await br.newPage();
pg.on('pageerror', (e: any) => errs.push(String(e.message)));
await pg.setViewport({ width: 390, height: 844, isMobile: true, deviceScaleFactor: 2 });
await pg.goto(B, { waitUntil: 'networkidle0' });
await new Promise((r) => setTimeout(r, 400));
await pg.screenshot({ path: '/downloads/shots/v2_sections_home.png', fullPage: true });
await pg.setViewport({ width: 1440, height: 900, deviceScaleFactor: 1 });
await pg.goto(B, { waitUntil: 'networkidle0' });
await new Promise((r) => setTimeout(r, 400));
await pg.screenshot({ path: '/downloads/shots/v2_sections_home_d.png', fullPage: true });
console.log('page errors:', JSON.stringify(errs));
await br.close(); await app.close(); process.exit(0);
