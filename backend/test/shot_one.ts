import puppeteer from 'puppeteer-core';
import { seed } from './seed.js';
const { app, st, db } = await seed();
await app.listen({ port: 3121, host: '127.0.0.1' });
const [th, w, path, out, act] = process.argv.slice(2);
await db.query('update stores set theme_id=$1 where id=$2', [th, st.id]);
const v = (await db.query<any>('select id from variants where store_id=$1 order by id limit 1', [st.id])).rows[0].id;
const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
const pg = await br.newPage();
await pg.evaluateOnNewDocument('window.__name=function(f){return f}');
await pg.setViewport({ width: Number(w), height: 844, isMobile: Number(w) < 700, deviceScaleFactor: 1 });
await pg.goto('http://127.0.0.1:3121/s/mundakkal', { waitUntil: 'domcontentloaded' });
await pg.evaluate((v: string) => localStorage.setItem('cart:mundakkal', JSON.stringify({ [v]: 2 })), v);
await pg.goto('http://127.0.0.1:3121/s/mundakkal' + path, { waitUntil: 'networkidle0' });
if (act) { await pg.evaluate(act); await new Promise((r) => setTimeout(r, 400)); }
await pg.screenshot({ path: out, fullPage: !act });
await br.close(); await app.close(); process.exit(0);
