import puppeteer from 'puppeteer-core';
import { seed } from './seed.js';
const { app, st, kurta, db } = await seed();
await app.listen({ port: 3122, host: '127.0.0.1' });
const B = 'http://127.0.0.1:3122/s/mundakkal';
const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
const out: string[] = [];
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
const themes = process.argv[2] ? [process.argv[2]] : ['dawn', 'sense', 'craft', 'classic'];
for (const th of themes) {
  await db.query('update stores set theme_id=$1 where id=$2', [th, st.id]);
  for (const w of [390, 1280]) {
    const pg = await br.newPage();
    const errs: string[] = [];
    pg.on('pageerror', (e: any) => errs.push('JS ' + e.message));
    await pg.evaluateOnNewDocument('window.__name=function(f){return f}');
    await pg.setViewport({ width: w, height: 800, isMobile: w < 700, deviceScaleFactor: 1 });
    const T = `[${th} ${w}]`;
    await pg.goto(`${B}/p/${kurta.id}`, { waitUntil: 'networkidle0' });
    // 1. Add without choosing -> message
    await pg.click('#add'); await sleep(200);
    const m1 = await pg.$eval('#msg', (e: any) => e.textContent);
    if (!/choose/i.test(m1)) out.push(`${T} add without options: msg="${m1}"`);
    // 2. Sold-out option disabled? choose Black, L is sold out
    await pg.click('[data-colour="Black"]'); await sleep(100);
    const lDis = await pg.$eval('[data-size="L"]', (e: any) => e.disabled);
    if (!lDis) out.push(`${T} size L (sold out in Black) not disabled`);
    await pg.click('[data-size="M"]'); await sleep(100);
    await pg.click('#qp'); await pg.click('#qp'); await sleep(100);
    const q = await pg.$eval('#qv', (e: any) => e.textContent);
    // 3. add -> badge
    await pg.click('#add'); await sleep(300);
    const badge = await pg.$eval('#cc', (e: any) => e.textContent);
    if (badge !== q) out.push(`${T} cart badge ${badge} != qty ${q}`);
    // 4. fixed bar overlap at page bottom
    await pg.evaluate(() => window.scrollTo(0, document.body.scrollHeight)); await sleep(200);
    const cover = await pg.evaluate(() => {
      const fixed = [...document.querySelectorAll('body *')].filter((e) => getComputedStyle(e).position === 'fixed' && e.getBoundingClientRect().height > 20 && getComputedStyle(e).display !== 'none' && !e.closest('#drawer,.drawer') && getComputedStyle(e).visibility !== 'hidden' && getComputedStyle(e).opacity !== '0' && getComputedStyle(e).pointerEvents !== 'none' && e.getBoundingClientRect().bottom > 0 && e.getBoundingClientRect().top < innerHeight && e.getBoundingClientRect().width > 100);
      const info: string[] = [];
      for (const f of fixed) { const r = f.getBoundingClientRect(); const els = [...document.querySelectorAll('footer *, main *')].filter((e) => e.children.length === 0 && (e.textContent || '').trim()); for (const e of els) { const b = e.getBoundingClientRect(); if (b.bottom > r.top && b.top < r.bottom && b.right > r.left && b.left < r.right && b.top >= 0 && b.bottom <= innerHeight) info.push(`${f.className || f.id}:covers "${(e.textContent || '').trim().slice(0, 20)}"`); } }
      return [...new Set(info)].slice(0, 3);
    });
    for (const c of cover) out.push(`${T} PDP bottom: ${c}`);
    // 5. cart -> checkout -> order
    await pg.goto(`${B}/cart`, { waitUntil: 'networkidle0' }); await sleep(300);
    const lines = await pg.$$eval('.line', (e) => e.length);
    if (lines !== 1) out.push(`${T} cart lines=${lines}`);
    await pg.goto(`${B}/checkout`, { waitUntil: 'networkidle0' }); await sleep(300);
    await pg.click('#go'); await sleep(200);
    const e1 = await pg.$eval('#e-name', (e: any) => e.textContent);
    if (!e1) out.push(`${T} checkout empty submit shows no name error`);
    await pg.type('#name', 'Test Buyer'); await pg.type('#phone', '9876543211'); await pg.type('#l1', '12 Main Road'); await pg.type('#city', 'Kalpetta'); await pg.type('#pin', '673121'); await pg.type('#state', 'Kerala');
    await sleep(900);
    await pg.click('#go'); await sleep(1500);
    const url = pg.url();
    if (!/\/order\//.test(url)) out.push(`${T} checkout did not reach order page: ${url} top="${await pg.$eval('#top', (e: any) => e.textContent).catch(() => '')}"`);
    else {
      const txt = await pg.evaluate(() => document.body.innerText);
      if (!/Test Buyer|#\d+|Order/i.test(txt)) out.push(`${T} order page text odd`);
    }
    for (const e of errs) out.push(`${T} ${e}`);
    await pg.close();
    // reset stock/orders for next loop
    await db.query('delete from order_events'); await db.query('delete from order_items'); await db.query('delete from orders'); await db.query('update variants set reserved=0');
  }
}
const ab = await db.query<any>("select count(*)::int n from checkouts"); out.push(`(info) checkouts captured: ${ab.rows[0].n}`);
console.log('FLOW ISSUES'); console.log(out.join('\n'));
await br.close(); await app.close(); process.exit(0);
