import puppeteer from 'puppeteer-core';
const [url, out, w = '358', act = ''] = process.argv.slice(2);
const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
const pg = await br.newPage();
await pg.setUserAgent('Mozilla/5.0 (Linux; Android 12; RMX3491) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36');
await pg.setViewport({ width: Number(w), height: 760, isMobile: true, hasTouch: true, deviceScaleFactor: 2 });
await pg.goto(url, { waitUntil: 'networkidle2', timeout: 60000 });
await new Promise((r) => setTimeout(r, 1500));
if (act) { await pg.evaluate(act); await new Promise((r) => setTimeout(r, 800)); }
await pg.screenshot({ path: out });
console.log('ok');
await br.close();
