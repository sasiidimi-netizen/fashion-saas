import puppeteer from 'puppeteer-core';
const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
const pg = await br.newPage();
await pg.setViewport({ width: 358, height: 760, isMobile: true, hasTouch: true, deviceScaleFactor: 2 });
await pg.goto('https://fashion-saas.onrender.com/s/webinarnmrt', { waitUntil: 'networkidle2', timeout: 60000 });
const r = await pg.evaluate(() => {
  const hero = document.querySelector('.hero')!; const hr = hero.getBoundingClientRect();
  const kids = [...hero.querySelectorAll('*')].map((e) => e.tagName.toLowerCase() + (e.className ? '.' + e.className : ''));
  const strip = [] as string[];
  for (const y of [hr.bottom - 120, hr.bottom - 60, hr.bottom - 10]) for (const x of [40, 120, 250]) strip.push(document.elementsFromPoint(x, y + scrollY - scrollY).slice(0, 3).map((e) => e.tagName.toLowerCase() + (e.className ? '.' + e.className : '')).join('>'));
  const img = hero.querySelector('img')!;
  const text = document.body.innerText;
  return { heroBox: [Math.round(hr.top), Math.round(hr.bottom), Math.round(hr.height)], heroChildren: kids, strip: [...new Set(strip)], imgSrc: img.src, natural: [img.naturalWidth, img.naturalHeight], fit: getComputedStyle(img).objectFit, pageHasChikankariText: /Chikankari/i.test(text), thumbsInDom: document.querySelectorAll('.thumbs,.gal,.galw,.thumb').length, pseudo: getComputedStyle(hero, '::after').content + ' / ' + getComputedStyle(hero, '::after').backgroundImage };
});
console.log(JSON.stringify(r, null, 1));
await pg.evaluate(() => scrollTo(0, 0));
const el = await pg.$('.hero');
await el!.screenshot({ path: '/tmp/hero_render.png' });
await br.close();
