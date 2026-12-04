import puppeteer from 'puppeteer-core';
import { seed } from './seed.js';
// SIMULATED browser (desktop Chrome emulating phone viewport), not a real phone.
const { app, st, db, kurta } = await seed();
await app.listen({ port: 3171, host: '127.0.0.1' });
const sv = (w: number, h: number, c: string) => 'data:image/svg+xml;utf8,' + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}"><rect width="${w}" height="${h}" fill="${c}"/></svg>`);
await db.query("update stores set logo_url=$1, hero_url=$2, whatsapp_order_enabled=true, whatsapp_number='9876543210' where id=$3", [sv(700, 700, '#c33'), sv(700, 1515, '#789'), st.id]);
const vids = (await db.query<any>('select v.id from variants v where v.product_id=$1 and v.on_hand-v.reserved>0 limit 2', [kurta.id])).rows.map((r) => r.id);
const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
const bad: string[] = []; let msgs: string[] = [];
for (const th of ['classic']) {
  await db.query('update stores set theme_id=$1 where id=$2', [th, st.id]);
  for (const w of [412,412,412,358]) {
    const pg = await br.newPage();
    await pg.evaluateOnNewDocument('window.__name=function(f){return f}');
    await pg.setViewport({ width: w, height: 760, isMobile: w < 700, hasTouch: w < 700, deviceScaleFactor: 2 });
    await pg.setRequestInterception(true);
    let hit = '';
    pg.on('request', (r) => { if (r.url().startsWith('https://wa.me/')) { hit = r.url(); r.abort(); } else r.continue(); });
    // PDP
    await pg.goto('http://127.0.0.1:3171/s/mundakkal/p/' + kurta.id, { waitUntil: 'networkidle0' });
    const hasBtn = await pg.$('#wa'); if (!hasBtn) { bad.push(`[${th} ${w}] PDP no button`); await pg.close(); continue; }
    // click without choosing options -> must warn, not open WhatsApp
    await pg.evaluate(() => (document.getElementById('wa') as HTMLElement).scrollIntoView({ block: 'center' }));
    console.log('PRE', JSON.stringify(await pg.evaluate(() => { const e=document.getElementById('wa')!; const r=e.getBoundingClientRect(); const t=document.elementFromPoint(r.left+r.width/2,r.top+r.height/2) as HTMLElement; return {top:r.top,h:r.height,w:r.width,at:t&&(t.id||t.className||t.tagName), iw: innerWidth, ph: !!document.querySelector('.buy')}; })));
    await pg.click('#wa').catch(() => bad.push(`[${th} ${w}] PDP button not clickable`));
    const warn = await pg.$eval('#msg', (e) => e.textContent);
    if (hit) bad.push(`[${th} ${w}] opened WA without options`); if (!/choose/i.test(warn || '') && (await pg.$$('.opt')).length) bad.push(`[${th} ${w}] no choose warning: ${warn}`);
    // pick first available option of each group
    for (const k of ['colour', 'size']) { const b = await pg.$(`.opt[data-${k}]:not([disabled])`); if (b) await b.click(); }
    await pg.evaluate(() => (document.getElementById('wa') as HTMLElement).scrollIntoView({ block: 'center' }));
    const cover = await pg.evaluate(() => { const e = document.getElementById('wa')!; const r = e.getBoundingClientRect(); const t = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2); return { ok: t === e || e.contains(t), w: r.width, h: r.height, ov: document.documentElement.scrollWidth > innerWidth }; });
    if (!cover.ok) bad.push(`[${th} ${w}] PDP button covered by another element`); if (cover.h < 44) bad.push(`[${th} ${w}] PDP button short ${cover.h}`); if (cover.ov) bad.push(`[${th} ${w}] horizontal overflow PDP`);
    await pg.click('#wa'); await new Promise((r) => setTimeout(r, 300));
    if (!hit.startsWith('https://wa.me/919876543210?text=')) bad.push(`[${th} ${w}] PDP wrong link ${hit}`); else msgs.push(decodeURIComponent(hit.split('text=')[1]));
    if (w === 358) await pg.screenshot({ path: `/tmp/wa_pdp_${th}.png` });
    // Cart
    await pg.goto('http://127.0.0.1:3171/s/mundakkal/policy/returns', { waitUntil: 'networkidle0' });
    await pg.evaluate((ids) => { const c: any = {}; ids.forEach((i: string, n: number) => (c[i] = 1)); localStorage.setItem('cart:mundakkal', JSON.stringify(c)); }, vids);
    hit = '';
    await pg.goto('http://127.0.0.1:3171/s/mundakkal/cart', { waitUntil: 'networkidle0' });
    const a = await pg.$('#cart a[href^="https://wa.me/"]');
    if (!a) bad.push(`[${th} ${w}] cart no button`); else {
      const href = await a.evaluate((e) => (e as HTMLAnchorElement).href);
      if (!href.startsWith('https://wa.me/919876543210?text=')) bad.push(`[${th} ${w}] cart bad link`); else if (w === 358) msgs.push('CART ' + decodeURIComponent(href.split('text=')[1]));
      const c2 = await a.evaluate((e) => { const r = e.getBoundingClientRect(); return { h: r.height, w: r.width, ov: document.documentElement.scrollWidth > innerWidth }; });
      if (c2.h < 44) bad.push(`[${th} ${w}] cart button short`); if (c2.ov) bad.push(`[${th} ${w}] overflow cart`);
    }
    if (w === 358) await pg.screenshot({ path: `/tmp/wa_cart_${th}.png`, fullPage: true });
    await pg.close();
  }
}
console.log('WA ISSUES', bad.length); console.log([...new Set(bad)].join('\n')); console.log([...new Set(msgs)].slice(0, 3).join('\n---\n'));
await br.close(); process.exit(0);
