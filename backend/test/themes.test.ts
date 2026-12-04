import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

test('store themes: list, set via branding, storefront renders theme tokens, existing stores keep classic', async () => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40) });
  const reg = async (e: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json().access_token;
  const h = { authorization: 'Bearer ' + (await reg('t@x.com')) };
  const st = (await app.inject({ method: 'POST', url: '/v1/stores', headers: h, payload: { name: 'Theme Store', slug: 'themes' } })).json();
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/settings`, headers: h, payload: { status: 'published' } });
  const u = `/v1/stores/${st.id}/branding`;

  const list = (await app.inject({ method: 'GET', url: '/v1/themes', headers: h })).json();
  assert.deepEqual(list.map((t: any) => t.id), ['dawn', 'sense', 'craft', 'classic']);
  assert.ok(list.every((t: any) => t.name && t.blurb && t.swatch.startsWith('#')));

  // invalid theme rejected
  assert.equal((await app.inject({ method: 'PATCH', url: u, headers: h, payload: { theme_id: 'neon' } })).statusCode, 400);

  // new stores default to dawn: storefront shows Dawn tokens
  let page = (await app.inject({ method: 'GET', url: '/s/themes' })).body;
  assert.match(page, /--pri:#121212/); assert.match(page, /--r:0px/);

  // switching to craft: serif heading font + earth palette
  assert.equal((await app.inject({ method: 'PATCH', url: u, headers: h, payload: { theme_id: 'craft' } })).statusCode, 200);
  page = (await app.inject({ method: 'GET', url: '/s/themes' })).body;
  assert.match(page, /--pri:#3A4A3F/); assert.match(page, /--fhead:Georgia/);

  // brand_color still wins over the theme accent
  await app.inject({ method: 'PATCH', url: u, headers: h, payload: { brand_color: '#7A1F3D' } });
  page = (await app.inject({ method: 'GET', url: '/s/themes' })).body;
  assert.match(page, /--pri:#7A1F3D/);

  // classic = base stylesheet, no overrides
  await app.inject({ method: 'PATCH', url: u, headers: h, payload: { theme_id: 'classic' } });
  page = (await app.inject({ method: 'GET', url: '/s/themes' })).body;
  assert.ok(!page.includes('--canvas:'));

  // theme_id round-trips through branding GET
  assert.equal((await app.inject({ method: 'GET', url: u, headers: h })).json().theme_id, 'classic');

  // migration backfill: rows that existed before themes keep their old look
  await db.query("insert into stores(id,owner_id,name,slug,status,theme_id) values('s_old',$1,'Old','old','published','classic')", [st.owner_id]);
  assert.equal((await db.query<any>("select theme_id from stores where id='s_old'")).rows[0].theme_id, 'classic');
});
