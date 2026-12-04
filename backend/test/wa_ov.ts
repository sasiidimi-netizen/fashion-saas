import puppeteer from 'puppeteer-core';
import { seed } from './seed.js';
const { app, st, db, kurta } = await seed();
await app.listen({ port: 3172, host: '127.0.0.1' });
const sv = (w: number, h: number, c: string) => 'data:image/svg+xml;utf8,' + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}"><rect width="${w}" height="${h}" fill="${c}"/></svg>`);
await db.query("update stores set logo_url=$1, hero_url=$2, theme_id='classic' where id=$3", [sv(700, 700, '#c33'), sv(700, 1515, '#789'), st.id]);
const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
for (const on of [false, true]) {
  await db.query("update stores set whatsapp_order_enabled=$1, whatsapp_number='9876543210' where id=$2", [on, st.id]);
  const pg = await br.newPage(); await pg.evaluateOnNewDocument('window.__name=function(f){return f}');
  await pg.setViewport({ width: 412, height: 760, isMobile: true, hasTouch: true, deviceScaleFactor: 2 });
  await pg.goto('http://127.0.0.1:3172/s/mundakkal/p/' + kurta.id, { waitUntil: 'networkidle0' });
  console.log('wa', on, JSON.stringify(await pg.evaluate(() => { const w: string[] = []; document.querySelectorAll('body *').forEach((e) => { const r = e.getBoundingClientRect(); if (r.right > 413 && r.width > 0) w.push((e as HTMLElement).tagName + '.' + (e as HTMLElement).className + ':' + Math.round(r.right)); }); return { iw: innerWidth, sw: document.documentElement.scrollWidth, w: w.slice(0, 6) }; })));
  await pg.close();
}
process.exit(0);
