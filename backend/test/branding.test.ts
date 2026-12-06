import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';
import { memoryMedia } from '../src/media.js';
const PNG = Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), Buffer.alloc(64, 2)]);
test('store branding: validation, roles, brand images, and the storefront reflects it safely', async () => {
  const db = await openTestDb(); const media = memoryMedia();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), media });
  const reg = async (e: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json().access_token;
  const h = { authorization: 'Bearer ' + (await reg('b@x.com')) }, other = { authorization: 'Bearer ' + (await reg('o@x.com')) };
  const st = (await app.inject({ method: 'POST', url: '/v1/stores', headers: h, payload: { name: 'Brand Store', slug: 'brand' } })).json();
  const u = `/v1/stores/${st.id}/branding`;
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/settings`, headers: h, payload: { status: 'published' } });
  const bad = async (payload: object) => assert.equal((await app.inject({ method: 'PATCH', url: u, headers: h, payload })).statusCode, 400, JSON.stringify(payload));
  await bad({ brand_color: 'red' }); await bad({ contact_phone: '12345' }); await bad({ instagram: 'a b' }); await bad({ contact_email: 'nope' }); await bad({ size_guide: [{ size: 'M', chest_cm: 5 }] });
  assert.equal((await app.inject({ method: 'PATCH', url: u, headers: other, payload: { tagline: 'x' } })).statusCode, 404); // other tenant cannot even see the store
  const ok = await app.inject({ method: 'PATCH', url: u, headers: h, payload: { tagline: 'Wayanad <b>weaves</b>', brand_color: '#7A1F3D', contact_phone: '9876543210', contact_email: 'hi@brand.in', instagram: 'brand.threads', address: 'Kalpetta, Wayanad',
    policy_returns: 'Exchange within 7 days.\n\nItem must be unworn.', size_guide: [{ size: 'S', chest_cm: 90, length_cm: 105 }, { size: 'M', chest_cm: 96, length_cm: 107 }] } });
  assert.equal(ok.statusCode, 200);
  for (const kind of ['hero', 'logo']) {
    const r = await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/brand-image?kind=${kind}`, headers: { ...h, 'content-type': 'image/png' }, payload: PNG });
    assert.equal(r.statusCode, 201, kind);
  }
  assert.equal((await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/brand-image?kind=other`, headers: { ...h, 'content-type': 'image/png' }, payload: PNG })).statusCode, 400);
  assert.equal((await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/brand-image?kind=logo`, headers: { ...h, 'content-type': 'image/png' }, payload: Buffer.from('not an image at all') })).statusCode, 415);
  const before = media.items.size;
  await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/brand-image?kind=logo`, headers: { ...h, 'content-type': 'image/png' }, payload: PNG });
  assert.equal(media.items.size, before); // replacing the logo removed the old file
  const page = (await app.inject({ method: 'GET', url: '/s/brand' })).body;
  assert.match(page, /--pri:#7A1F3D/); assert.match(page, /class="hero img"/);
  assert.match(page, /aspect-ratio:1100\/614/); assert.ok(!/min-height:420px/.test(page)); // fixed 1100x614 cover frame assert.match(page, /Instagram @brand\.threads/); assert.match(page, /tel:\+919876543210/); assert.match(page, /Kalpetta, Wayanad/);
  assert.ok(!/<b>weaves/.test(page)); assert.match(page, /&lt;b&gt;weaves/);
  const pol = (await app.inject({ method: 'GET', url: '/s/brand/policy/returns' })).body; assert.match(pol, /Exchange within 7 days/); assert.match(pol, /<p>Item must be unworn\.<\/p>/);
  const p = (await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/products`, headers: h, payload: { title: 'Tee', price_paise: 50000 } })).json();
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/products/${p.id}`, headers: h, payload: { status: 'active', version: 1 } });
  await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/products/${p.id}/variants`, headers: h, payload: { sku: 'T1', size: 'M', colour: '', initial_stock: 3 } });
  const pdp = (await app.inject({ method: 'GET', url: `/s/brand/p/${p.id}` })).body; assert.match(pdp, /Size guide \(centimetres\)/); assert.match(pdp, /Chest \(cm\)/);
  // a colour that cannot carry white text falls back to the default green
  await app.inject({ method: 'PATCH', url: u, headers: h, payload: { brand_color: '#FFFF00' } });
  assert.ok(!/--pri:#FFFF00/.test((await app.inject({ method: 'GET', url: '/s/brand' })).body));
  const get = (await app.inject({ method: 'GET', url: u, headers: h })).json(); assert.equal(get.contact_phone, '9876543210');
});
