import puppeteer from 'puppeteer-core';
import { seed } from './seed.js';
const { app, st, h } = await seed();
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
console.log('page errors:', JSON.stringify(errs));
await br.close(); await app.close(); process.exit(0);
