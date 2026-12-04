import puppeteer from 'puppeteer-core';
import { seed } from './seed.js';
const { app, st, h, kurta, db } = await seed();
await app.listen({ port: 3160, host: '127.0.0.1' });
const B = 'http://127.0.0.1:3160/s/mundakkal';
const vids = (await db.query<any>('select id,product_id from variants where store_id=$1 order by id', [st.id])).rows;
const prods = (await db.query<any>("select id from products where store_id=$1 and status='active'", [st.id])).rows;
await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/pages`, headers: h, payload: { title: 'Our Story', body: 'Hand woven.\n\nIn Wayanad.' } });
for (const [a, r] of [['Anjali', 5], ['Divya', 3]] as const) await app.inject({ method: 'POST', url: '/public/mundakkal/reviews', payload: { product_id: kurta.id, author: a, rating: r, body: 'Nice one '.repeat(12) } });
const rv = (await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/reviews`, headers: h })).json().reviews;
for (const r of rv) await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/reviews/${r.id}`, headers: h, payload: { status: 'approved' } });

const mkE = async (title: string, vars: number, img: boolean, price = 99900, desc = '') => {
  const p = (await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/products`, headers: h, payload: { title, price_paise: price, description: desc } })).json();
  await db.query("update products set category_id='c1',status='active' where id=$1", [p.id]);
  for (let i = 0; i < vars; i++) await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/products/${p.id}/variants`, headers: h, payload: { sku: 'E' + p.id.slice(-4) + i, size: 'S' + i, colour: 'Red', initial_stock: 0 } });
  if (img) await db.query("insert into product_images(id,store_id,product_id,provider,public_id,url,position) values($1,$2,$3,'test',$1,$4,0)", ['i' + p.id, st.id, p.id, 'data:image/svg+xml;utf8,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="800" height="1000"><rect width="800" height="1000" fill="#888"/></svg>')]);
  return p;
};
const long = await mkE('Extra Long Hand Block Printed Pure Cotton Anarkali Kurta Set With Dupatta And Palazzo In Midnight Indigo Floral Jaal Pattern Limited Ed', 2, true, 12345678, 'x'.repeat(3000));
const noimg = await mkE('No photo kurta', 1, false);
const special = await mkE('Tom & Jerry <b>"Saree"</b> \'quote\' %20 </script>', 1, true);
const novar = await mkE('No variants product', 0, true);
const sv = (w: number, h: number, c: string) => 'data:image/svg+xml;utf8,' + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}"><rect width="${w}" height="${h}" fill="${c}"/><rect x="20" y="20" width="${w - 40}" height="60" fill="#fff"/></svg>`);
await db.query('update stores set logo_url=$1, hero_url=$2, name=$3 where id=$4', [sv(700, 700, '#c33'), sv(700, 1515, '#789'), 'A Rather Long Boutique Name Pvt', st.id]);
const only = process.argv[2];
const themes = only ? [only] : ['dawn', 'sense', 'craft', 'classic'];
const widths = [358, 412, 768];
const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
const issues: string[] = [];
const paths = ['', '/shop', '/shop?q=kurta', '/collections', '/collections/new', `/p/${kurta.id}`, `/p/${prods[1].id}`, '/cart', '/checkout', '/policy/shipping', '/policy/returns', '/pages/our-story', '/pages/nope', '/p/bogus', `/p/${long.id}`, `/p/${noimg.id}`, `/p/${special.id}`, `/p/${novar.id}`, '/shop?q=%25%27%22%3Cscript%3E', '/shop?q=' + 'a'.repeat(300), '/shop?q=zzzznomatch', '/collections/nope', '/shop?sort=price_desc&page=99'];
for (const th of themes) {
  await db.query('update stores set theme_id=$1 where id=$2', [th, st.id]);
  for (const w of widths) {
    const pg = await br.newPage();
    const errs: string[] = [];
    pg.on('pageerror', (e: any) => errs.push('JS ' + e.message));
    pg.on('console', (m: any) => { if (m.type() === 'error' && !/404|Failed to load resource/.test(m.text())) errs.push('console ' + m.text()); });
    pg.on('response', (r: any) => { if (r.status() >= 400 && !/bogus|nope/.test(r.url()) && !/favicon/.test(r.url())) errs.push(`HTTP ${r.status()} ${r.url()}`); });
    await pg.evaluateOnNewDocument('window.__name=function(f){return f}');
    await pg.setViewport({ width: w, height: 800, isMobile: w < 700, hasTouch: w < 700, deviceScaleFactor: 2 });
    await pg.goto(B, { waitUntil: 'domcontentloaded' });
    await pg.evaluate((k: string, v: string) => localStorage.setItem('cart:mundakkal', JSON.stringify({ [v]: 2 })), 'x', vids[0].id);
    for (const p of paths) {
      errs.length = 0;
      await pg.goto(B + p, { waitUntil: 'networkidle0' }).catch(() => {});
      await new Promise((r) => setTimeout(r, 150));
      const res = await pg.evaluate(() => {
        const out: string[] = [];
        const de = document.documentElement;
        if (de.scrollWidth > de.clientWidth + 1) out.push(`h-scroll ${de.scrollWidth}>${de.clientWidth}`);
        const vw = de.clientWidth;
        const vis = (e: Element) => { const r = e.getBoundingClientRect(), s = getComputedStyle(e); return r.width > 2 && r.height > 2 && s.visibility !== 'hidden' && s.display !== 'none' && s.opacity !== '0'; };
        const desc = (e: Element) => e.tagName.toLowerCase() + (e.id ? '#' + e.id : '') + (e.className && typeof e.className === 'string' ? '.' + e.className.split(' ')[0] : '') + ':' + (e.textContent || '').trim().slice(0, 18);
        // elements poking past the right edge (skip scroll containers' children)
        const inScroller = (e: Element) => { let p = e.parentElement; while (p && p !== document.body) { const s = getComputedStyle(p); if (/(auto|scroll|hidden)/.test(s.overflowX) && p.scrollWidth > p.clientWidth) return true; if (getComputedStyle(p).position === 'fixed') return true; p = p.parentElement; } return false; };
        const bad = new Set<string>();
        document.querySelectorAll('body *').forEach((e) => { if (!vis(e) || e.classList.contains('skip')) return; const r = e.getBoundingClientRect(); if ((r.right > vw + 1 || r.left < -1) && !inScroller(e) && getComputedStyle(e).position !== 'fixed' && !e.closest('[aria-hidden=true],.drawer,#drawer')) bad.add(desc(e)); });
        if (bad.size) out.push('off-screen: ' + [...bad].slice(0, 4).join(' | '));
        // text clipped
        const clip = new Set<string>();
        document.querySelectorAll('h1,h2,h3,button,a.btn,.btn,label,.tag,.pill,.chip').forEach((e) => { if (vis(e) && (e as HTMLElement).scrollWidth > (e as HTMLElement).clientWidth + 2 && getComputedStyle(e).overflow !== 'visible') clip.add(desc(e)); });
        if (clip.size) out.push('clipped: ' + [...clip].slice(0, 4).join(' | '));
        // overlapping interactive elements (viewport-agnostic, whole page)
        const hit = (e: Element) => { const r = e.getBoundingClientRect(); const x = r.left + r.width / 2, y = r.top + r.height / 2; if (x < 0 || y < 0 || x > innerWidth || y > innerHeight) return true; const t = document.elementFromPoint(x, y); return !!t && (t === e || e.contains(t) || t.contains(e)); };
        window.scrollTo(0, 0);
        const els = [...document.querySelectorAll('a[href],button,input,select,textarea')].filter((e) => vis(e) && !e.closest('[aria-hidden=true]') && !e.classList.contains('skip') && hit(e));
        const ov = new Set<string>();
        for (let i = 0; i < els.length; i++) for (let j = i + 1; j < els.length; j++) {
          const a = els[i], b = els[j];
          if (a.contains(b) || b.contains(a)) continue;
          const A = a.getBoundingClientRect(), Bb = b.getBoundingClientRect();
          const ix = Math.min(A.right, Bb.right) - Math.max(A.left, Bb.left), iy = Math.min(A.bottom, Bb.bottom) - Math.max(A.top, Bb.top);
          if (ix > 6 && iy > 6) { const sa = getComputedStyle(a).position, sb = getComputedStyle(b).position; ov.add(`${desc(a)} x ${desc(b)} (${sa}/${sb})`); }
        }
        if (ov.size) out.push('overlap: ' + [...ov].slice(0, 4).join(' | '));
        // broken images
        const bi = [...document.images].filter((i) => i.complete && i.naturalWidth === 0 && i.src && getComputedStyle(i).display !== 'none').map((i) => i.src.slice(-30));
        if (bi.length) out.push('broken img: ' + bi.slice(0, 3).join(','));
        // small tap targets on touch widths
        if (vw < 700) { const small = [...document.querySelectorAll('a[href],button,input:not([type=hidden]),select')].filter((e) => vis(e) && !e.closest('[aria-hidden=true]')).filter((e) => { const r = e.getBoundingClientRect(); return r.height < 32 && r.width < 32; }).map(desc); if (small.length) out.push('small-tap: ' + [...new Set(small)].slice(0, 4).join(' | ')); }
        return out;
      });
      for (const r of res) issues.push(`[${th} ${w}] ${p || '/'} ${r}`);
      for (const e of errs) issues.push(`[${th} ${w}] ${p || '/'} ${e}`);
    }
    await pg.close();
  }
}
const uniq = [...new Set(issues)];
console.log('ISSUES', uniq.length); console.log(uniq.join('\n'));
await br.close(); await app.close(); process.exit(0);
