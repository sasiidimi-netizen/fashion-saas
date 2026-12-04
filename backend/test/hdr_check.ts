import puppeteer from 'puppeteer-core';
import { seed } from './seed.js';
const { app, st, db } = await seed();
await app.listen({ port: 3170, host: '127.0.0.1' });
const sv = (w: number, h: number, c: string) => 'data:image/svg+xml;utf8,' + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}"><rect width="${w}" height="${h}" fill="${c}"/><circle cx="${w / 2}" cy="${h / 2}" r="${w / 3}" fill="#fff"/></svg>`);
await db.query('update stores set logo_url=$1, hero_url=$2 where id=$3', [sv(700, 700, '#c33'), sv(700, 1515, '#789'), st.id]);
const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
const bad: string[] = [];
for (const th of ['dawn', 'sense', 'craft', 'classic']) {
  await db.query('update stores set theme_id=$1 where id=$2', [th, st.id]);
  for (const w of [320, 358, 412, 768, 1280]) {
    const pg = await br.newPage();
    await pg.evaluateOnNewDocument('window.__name=function(f){return f}');
    await pg.setViewport({ width: w, height: 760, isMobile: w < 700, hasTouch: w < 700, deviceScaleFactor: 2 });
    for (const p of ['', '/shop', '/cart']) {
      await pg.goto('http://127.0.0.1:3170/s/mundakkal' + p, { waitUntil: 'networkidle0' });
      const r = await pg.evaluate(() => {
        const t = document.querySelector('header.top') as HTMLElement; const tr = t.getBoundingClientRect(); const out: string[] = [];
        if (tr.height > 80) out.push('header tall ' + Math.round(tr.height));
        t.querySelectorAll('img,.brand,.iconbtn,.nav a,.hmenu').forEach((e) => { const r = e.getBoundingClientRect(); if (r.width < 2) return; if (r.top < tr.top - 1 || r.bottom > tr.bottom + 1 || r.right > innerWidth + 1 || r.left < -1) out.push(`${e.tagName}.${(e as any).className} outside header (${Math.round(r.top)}-${Math.round(r.bottom)} vs ${Math.round(tr.top)}-${Math.round(tr.bottom)})`); });
        const b = t.querySelector('.brand img'); const bn = t.querySelector('.brand');
        if (b && bn) { const a = b.getBoundingClientRect(), c = bn.getBoundingClientRect(); if (Math.abs((a.top + a.bottom) / 2 - (c.top + c.bottom) / 2) > 6) out.push('logo not vertically centred on name'); }
        const hero = document.querySelector('.hero'); if (hero) { const h = hero.getBoundingClientRect(); const im = hero.querySelector('img'); if (im) { const i = im.getBoundingClientRect(); if (i.width < h.width - 1 || i.height < h.height - 1) out.push(`hero image smaller than hero ${Math.round(i.width)}x${Math.round(i.height)} vs ${Math.round(h.width)}x${Math.round(h.height)}`); } }
        return out;
      });
      for (const x of r) bad.push(`[${th} ${w}] ${p || '/'} ${x}`);
      if (p === '' && w === 358) await pg.screenshot({ path: `/tmp/hdr_${th}.png`, clip: { x: 0, y: 0, width: 358, height: 560 } });
    }
    await pg.close();
  }
}
console.log('HDR ISSUES', bad.length); console.log([...new Set(bad)].join('\n'));
await br.close(); process.exit(0);
