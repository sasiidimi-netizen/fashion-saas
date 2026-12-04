import puppeteer from 'puppeteer-core';
// SIMULATED phone browser (desktop Chrome emulation) against the LIVE site, populated logo + cover.
const B = 'https://fashion-saas.onrender.com/s/watest31287', PID = '33ef9064-5e3f-4f50-b1b3-da5d9837f5cd';
const T = (await Bun_or_fs()).trim(); const SID = '8a3545a9-332f-4efa-bffc-9111972a4cf9';
async function Bun_or_fs() { return (await import('node:fs')).readFileSync('/tmp/wa_tok', 'utf8'); }
const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
const bad: string[] = []; const msgs: string[] = [];
for (const th of ['dawn', 'sense', 'craft', 'classic']) {
  await fetch(`https://fashion-saas.onrender.com/v1/stores/${SID}/branding`, { method: 'PATCH', headers: { authorization: 'Bearer ' + T, 'content-type': 'application/json' }, body: JSON.stringify({ theme_id: th }) });
  for (const w of [320, 358, 412]) {
    const pg = await br.newPage(); await pg.evaluateOnNewDocument('window.__name=function(f){return f}'); await pg.evaluateOnNewDocument(`window.__W=${w}`);
    await pg.setViewport({ width: w, height: 760, isMobile: true, hasTouch: true, deviceScaleFactor: 2 });
    await pg.setRequestInterception(true); let hit = '';
    pg.on('request', (r) => { if (r.url().startsWith('https://wa.me/')) { hit = r.url(); r.abort(); } else r.continue(); });
    await pg.goto(`${B}/p/${PID}`, { waitUntil: 'networkidle0' });
    if (!(await pg.$('#wa'))) { bad.push(`[${th} ${w}] no button`); await pg.close(); continue; }
    await pg.evaluate(() => (document.getElementById('wa') as HTMLElement).scrollIntoView({ block: 'center' }));
    await pg.click('#wa'); if (hit) bad.push(`[${th} ${w}] opened without options`);
    for (const k of ['colour', 'size']) { const b = await pg.$(`.opt[data-${k}]:not([disabled])`); if (b) await b.click(); }
    await pg.evaluate(() => (document.getElementById('wa') as HTMLElement).scrollIntoView({ block: 'center' }));
    const c = await pg.evaluate(() => { const e = document.getElementById('wa')!, r = e.getBoundingClientRect(), t = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2); return { ok: t === e || e.contains(t), h: r.height, ov: document.documentElement.scrollWidth > (window as any).__W + 1 }; });
    if (!c.ok) bad.push(`[${th} ${w}] covered`); if (c.h < 44) bad.push(`[${th} ${w}] short`); if (c.ov) bad.push(`[${th} ${w}] overflow`);
    await pg.click('#wa'); await new Promise((r) => setTimeout(r, 400));
    if (!hit.startsWith('https://wa.me/919876543210?text=')) bad.push(`[${th} ${w}] bad link ${hit}`); else msgs.push(decodeURIComponent(hit.split('text=')[1]));
    if (w === 358) await pg.screenshot({ path: `/downloads/live_wa_pdp_${th}.png` });
    await pg.goto(`${B}/policy/returns`, { waitUntil: 'networkidle0' });
    await pg.evaluate((id) => localStorage.setItem('cart:watest31287', JSON.stringify({ [id]: 1 })), '0eaac085-1693-4efc-9f74-513b5ac67ca9');
    await pg.goto(`${B}/cart`, { waitUntil: 'networkidle0' });
    const a = await pg.$('#cart a[href^="https://wa.me/"]'); if (!a) bad.push(`[${th} ${w}] cart no link`); else { const ov = await pg.evaluate(() => document.documentElement.scrollWidth > (window as any).__W + 1); if (ov) bad.push(`[${th} ${w}] cart overflow`); }
    if (w === 358) await pg.screenshot({ path: `/downloads/live_wa_cart_${th}.png` });
    await pg.close();
  }
}
console.log('LIVE ISSUES', bad.length); console.log([...new Set(bad)].join('\n')); console.log(msgs[0]);
await br.close(); process.exit(0);
