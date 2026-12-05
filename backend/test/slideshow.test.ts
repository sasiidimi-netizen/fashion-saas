import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';
import { memoryMedia } from '../src/media.js';
const PNG = Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), Buffer.alloc(64, 2)]);
test('Lite slideshow: switch on first, buyers see it only with 2+ images, max 4, choice kept when images are removed', async () => {
  const db = await openTestDb(); const media = memoryMedia();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), media });
  const tok = (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'sl@x.com', password: 'correct-horse-9' } })).json().access_token;
  const h = { authorization: 'Bearer ' + tok };
  const st = (await app.inject({ method: 'POST', url: '/v1/lite/stores', headers: h, payload: { name: 'Slide Shop', whatsapp: '9876543210' } })).json();
  const add = () => app.inject({ method: 'POST', url: `/v1/stores/${st.id}/slides`, headers: { ...h, 'content-type': 'image/png' }, payload: PNG });
  const set = (payload: object) => app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/lite/settings`, headers: h, payload });
  const mine = async () => (await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/settings`, headers: h })).json();
  const pub = async () => (await app.inject({ method: 'GET', url: `/public/${st.slug}/lite-store` })).json().store.slides.length;
  assert.equal((await set({ slideshow: true })).statusCode, 200); // on first, no photos yet
  let m = await mine(); assert.equal(m.slideshow, true); assert.equal(m.slideshow_live, false); assert.equal(await pub(), 0);
  assert.equal((await add()).statusCode, 201);
  m = await mine(); assert.equal(m.slideshow_live, false); assert.equal(await pub(), 0); // 1 image: buyers keep the old cover
  assert.equal((await add()).statusCode, 201);
  m = await mine(); assert.equal(m.slideshow_live, true); assert.equal(await pub(), 2);
  assert.equal((await add()).statusCode, 201); assert.equal((await add()).statusCode, 201);
  assert.equal((await add()).statusCode, 422); // max 4
  assert.equal((await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/slides`, headers: { ...h, 'content-type': 'image/png' }, payload: Buffer.from('not an image') })).statusCode, 415);
  assert.equal(await pub(), 4);
  const dj = await app.inject({ method: 'DELETE', url: `/v1/stores/${st.id}/slides?i=3`, headers: { ...h, 'content-type': 'application/json' } });
  assert.equal(dj.statusCode, 200); assert.equal(dj.json().slides.length, 3); assert.equal(dj.json().slideshow_live, true);
  assert.equal((await add()).statusCode, 201);
  for (let i = 0; i < 3; i++) assert.equal((await app.inject({ method: 'DELETE', url: `/v1/stores/${st.id}/slides?i=0`, headers: h })).statusCode, 200);
  assert.equal((await app.inject({ method: 'DELETE', url: `/v1/stores/${st.id}/slides?i=5`, headers: h })).statusCode, 404);
  m = await mine(); assert.equal(m.slides.length, 1); assert.equal(m.slideshow, true); assert.equal(m.slideshow_live, false); assert.equal(await pub(), 0); // choice kept, not shown
  assert.equal((await add()).statusCode, 201); assert.equal(await pub(), 2); // back to 2: live again with no extra tap
  assert.equal((await set({ slideshow: false })).json().slideshow, false); assert.equal(await pub(), 0);
  assert.equal((await set({ tagline: 'hi' })).json().slideshow, false);
  assert.equal(media.items.size, 2); // removed files were cleaned up
  const tok2 = (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'sl2@x.com', password: 'correct-horse-9' } })).json().access_token;
  assert.notEqual((await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/slides`, headers: { authorization: 'Bearer ' + tok2, 'content-type': 'image/png' }, payload: PNG })).statusCode, 201);
});

test('DELETE calls the app sends with a JSON content-type and no body work (products, categories)', async () => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), media: memoryMedia() });
  const tok = (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'dl@x.com', password: 'correct-horse-9' } })).json().access_token;
  const h = { authorization: 'Bearer ' + tok, 'content-type': 'application/json' };
  const st = (await app.inject({ method: 'POST', url: '/v1/lite/stores', headers: h, payload: { name: 'Del Shop', whatsapp: '9876543210' } })).json();
  const S = `/v1/stores/${st.id}/lite`;
  const p = (await app.inject({ method: 'POST', url: S + '/products', headers: h, payload: { title: 'Tee', price_paise: 49900 } })).json();
  const c = (await app.inject({ method: 'POST', url: S + '/categories', headers: h, payload: { name: 'Tees' } })).json();
  assert.equal((await app.inject({ method: 'DELETE', url: `${S}/products/${p.id}`, headers: h })).statusCode, 200);
  assert.equal((await app.inject({ method: 'DELETE', url: `${S}/products/${p.id}`, headers: h })).statusCode, 200); // archived rows can be hit again
  assert.equal((await app.inject({ method: 'DELETE', url: `${S}/products/nope`, headers: h })).statusCode, 404);
  assert.equal((await app.inject({ method: 'DELETE', url: `${S}/categories/${c.id}`, headers: h })).statusCode, 200);
  const list = (await app.inject({ method: 'GET', url: S + '/products', headers: h })).json();
  assert.equal(list.products.length, 0);
});
