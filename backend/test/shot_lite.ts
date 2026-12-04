import puppeteer from 'puppeteer-core';
import { readFileSync } from 'node:fs';
import { seed } from './seed.js';
const { app, db } = await seed();
await app.listen({ port: 3131, host: '127.0.0.1' });
const du = (f: string, m: string) => `data:${m};base64,` + readFileSync('/downloads/fx/' + f).toString('base64');
const h = { authorization: 'Bearer ' + (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'sh@x.com', password: 'correct-horse-9' } })).json().access_token };
const call = (m: string, u: string, p?: unknown) => app.inject({ method: m as any, url: u, headers: h, payload: p as any });
const st = (await call('POST', '/v1/lite/stores', { name: 'Kalpetta Threads', whatsapp: '9876543210' })).json(); const B = `/v1/stores/${st.id}/lite`;
await db.query('update stores set logo_url=$2, hero_url=$3 where id=$1', [st.id, du('logo.png', 'image/png'), du('cover.jpg', 'image/jpeg')]);
const days = Object.fromEntries(['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'].map((d) => [d, { closed: d === 'sun', open: '09:00', close: '21:00' }]));
await call('PATCH', `${B}/settings`, { brand_color: '#1b6b4f', tagline: 'Everyday cotton, made in Wayanad', pay_note: 'Pay cash when it reaches you', hours: days });
const k = (await call('POST', `${B}/categories`, { name: 'Kurtas' })).json(); const t = (await call('POST', `${B}/categories`, { name: 'Tops' })).json();
await call('POST', `${B}/zones`, { name: 'Kalpetta town', fee_paise: 4000 }); await call('POST', `${B}/zones`, { name: 'Rest of Wayanad', fee_paise: 8000 });
const names = [['Cotton Kurta', 129900, k.id, ['S', 'M', 'L']], ['Block Print Kurta', 149900, k.id, ['M', 'L']], ['Linen Top', 79900, t.id, ['S', 'M']], ['Striped Top', 59900, t.id, []], ['Festive Kurta', 249900, k.id, ['M']], ['Plain Tee', 39900, null, []]] as const;
for (const [i, [n, p, c, o]] of names.entries()) {
  const id = (await call('POST', `${B}/products`, { title: n, price_paise: p, compare_at_paise: i === 0 ? 169900 : undefined, category_id: c ?? undefined, options: o, description: 'Soft, breathable fabric.\nMachine wash cold.', sold_out: i === 5 })).json().id;
  await db.query("insert into product_images(id,store_id,product_id,provider,public_id,url,position) values($1,$2,$3,'t',$1,$4,0)", ['im' + i, st.id, id, du(`p${i}.jpg`, 'image/jpeg')]);
}
const br = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'], headless: true });
const pg = await br.newPage();
const shot = async (n: string) => { await new Promise((r) => setTimeout(r, 500)); await pg.screenshot({ path: `/downloads/lite_${n}.png`, fullPage: false }); };
const errs: string[] = []; pg.on('pageerror', (e) => errs.push(String(e))); pg.on('console', (m) => { if (m.type() === 'error') errs.push(m.text()); });
for (const [tag, w, hh] of [['m360', 360, 740], ['d1280', 1280, 800]] as const) {
  await pg.setViewport({ width: w, height: hh, isMobile: w < 700, deviceScaleFactor: 1 });
  const base = `http://127.0.0.1:3131/s/${st.slug}`;
  await pg.goto(base, { waitUntil: 'networkidle0' }); await pg.evaluate('localStorage.clear()'); await pg.goto(base, { waitUntil: 'networkidle0' });
  await shot(tag + '_1home');
  await pg.evaluate("location.hash='#/c/'+document.querySelector('.nav a:nth-child(2)').getAttribute('href').split('/')[2]"); await shot(tag + '_2category');
  await pg.evaluate("location.hash='#/'"); await pg.click('.card .im'); await shot(tag + '_3product');
  await pg.evaluate("document.querySelector('.chips button').click()"); await pg.evaluate("[...document.querySelectorAll('.btn')].find(b=>b.textContent==='Add to cart').click()"); await shot(tag + '_4cart');
  await pg.evaluate("[...document.querySelectorAll('#cfoot .btn')][0].click()"); await shot(tag + '_5checkout');
  await pg.type('#f_n', 'Anu Mathew'); await pg.type('#f_p', '9446012345'); await pg.type('#f_a', '12 Main Road, Kalpetta'); await pg.type('#f_t', 'Call before delivery');
  await shot(tag + '_6filled');
  await pg.evaluate("[...document.querySelectorAll('.btn')].find(b=>b.textContent==='Confirm order').click()"); await pg.waitForSelector('.done', { timeout: 5000 }); await shot(tag + '_7done');
}
const n = (await db.query('select count(*)::int c from lite_orders')).rows[0].c;
console.log('ORDERS_STORED', n, 'ERRORS', JSON.stringify(errs));
await br.close(); await app.close(); process.exit(0);
