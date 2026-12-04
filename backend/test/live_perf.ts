import puppeteer from 'puppeteer-core';
const base = 'https://fashion-saas.onrender.com/s/webinarnmrt';
const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
for (const [name, path] of [['home', ''], ['shop', '/shop'], ['product', '/p/c812f733-6fc2-426d-af8a-ab5644b6ecfb'], ['cart', '/cart']]) {
  const pg = await br.newPage();
  const cdp = await pg.createCDPSession();
  await cdp.send('Network.enable');
  await cdp.send('Network.emulateNetworkConditions', { offline: false, latency: 300, downloadThroughput: (400 * 1024) / 8, uploadThroughput: (200 * 1024) / 8 });
  await cdp.send('Emulation.setCPUThrottlingRate', { rate: 4 });
  await pg.setViewport({ width: 358, height: 760, isMobile: true, hasTouch: true, deviceScaleFactor: 2 });
  await pg.evaluateOnNewDocument(`window.__cls=0;new PerformanceObserver(l=>{for(const e of l.getEntries())if(!e.hadRecentInput)window.__cls+=e.value}).observe({type:'layout-shift',buffered:true});`);
  const t0 = Date.now();
  await pg.goto(base + path, { waitUntil: 'domcontentloaded', timeout: 90000 });
  const tDom = Date.now() - t0;
  await new Promise((r) => setTimeout(r, 1200));
  if (name === 'home') await pg.screenshot({ path: '/tmp/slow_early.png' });
  await pg.waitForNetworkIdle({ idleTime: 1500, timeout: 90000 }).catch(() => {});
  const tIdle = Date.now() - t0;
  const m = await pg.evaluate(() => {
    const imgs = [...document.images];
    return { cls: Math.round((window as any).__cls * 1000) / 1000, imgs: imgs.length, noDims: imgs.filter((i) => !(i.getAttribute('width') && i.getAttribute('height')) && !getComputedStyle(i).aspectRatio.match(/\d/) && !i.closest('.ph,.hero,.gal,.galw')).length, brokenImgs: imgs.filter((i) => i.complete && !i.naturalWidth).length, hScroll: document.documentElement.scrollWidth > innerWidth };
  });
  // address bar emulation: viewport grows 760 -> 840 while scrolled
  await pg.evaluate(() => scrollTo(0, 300));
  const before = await pg.evaluate(() => ({ top: document.querySelector('header.top')!.getBoundingClientRect().top, y: scrollY }));
  await pg.setViewport({ width: 358, height: 840, isMobile: true, hasTouch: true, deviceScaleFactor: 2 });
  await new Promise((r) => setTimeout(r, 400));
  const after = await pg.evaluate(() => ({ top: document.querySelector('header.top')!.getBoundingClientRect().top, y: scrollY, hs: document.documentElement.scrollWidth > innerWidth, heroH: document.querySelector('.hero')?.getBoundingClientRect().height }));
  console.log(name, 'DOM', tDom, 'ms idle', tIdle, 'ms', JSON.stringify(m), 'addressbar', JSON.stringify(before), JSON.stringify(after));
  await pg.close();
}
await br.close();
