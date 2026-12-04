import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';
import { memoryMedia } from '../src/media.js';

// Homepage sections engine: derived defaults for legacy stores, strict PUT
// validation, and the storefront rendering the saved order/enable state.
test('store sections: derived defaults, strict validation, storefront rendering', async () => {
  const db = await openTestDb(); const media = memoryMedia();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), media });
  const reg = async (e: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json().access_token;
  const h = { authorization: 'Bearer ' + (await reg('s@x.com')) }, other = { authorization: 'Bearer ' + (await reg('o@x.com')) };
  const st = (await app.inject({ method: 'POST', url: '/v1/stores', headers: h, payload: { name: 'Section Store', slug: 'sect' } })).json();
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/settings`, headers: h, payload: { status: 'published' } });
  const u = `/v1/stores/${st.id}/sections`;

  // Nothing saved: the list is derived from the legacy layout fields.
  const derived = (await app.inject({ method: 'GET', url: u, headers: h })).json();
  assert.deepEqual(derived.sections.map((x: any) => x.type), ['hero_banner', 'categories', 'featured_products', 'about']);
  assert.ok(derived.types.length >= 6 && derived.types.every((t: any) => t.name && t.blurb));

  // Legacy home_layout order is honoured by the bridge.
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/branding`, headers: h, payload: { home_layout: ['about', 'hero'] } });
  const relayout = (await app.inject({ method: 'GET', url: u, headers: h })).json();
  assert.deepEqual(relayout.sections.map((x: any) => x.type), ['about', 'hero_banner', 'categories', 'featured_products']);

  // Strict validation: unknown section type, unknown settings key, too many.
  const put = (payload: object) => app.inject({ method: 'PUT', url: u, headers: h, payload });
  assert.equal((await put({ sections: [{ type: 'banner_ads', settings: {} }] })).statusCode, 400);
  assert.equal((await put({ sections: [{ type: 'rich_text', settings: { text: 'hi', evil: true } }] })).statusCode, 400);
  assert.equal((await put({ sections: Array.from({ length: 21 }, () => ({ type: 'categories', settings: {} })) })).statusCode, 400);
  assert.equal((await put({ sections: [{ type: 'rich_text', settings: {} }] })).statusCode, 400); // text required
  assert.equal((await put({ sections: [{ type: 'featured_products', settings: { count: 99 } }] })).statusCode, 400);
  assert.equal((await put({ sections: 'nope' })).statusCode, 400);
  assert.equal((await app.inject({ method: 'PUT', url: u, headers: other, payload: { sections: [] } })).statusCode, 404); // other tenant

  // A valid list round-trips with server-generated ids.
  const list = [
    { type: 'rich_text', settings: { heading: 'Hello', text: 'Fresh drops every Friday.' } },
    { type: 'featured_products', settings: { heading: 'Just in', count: 4 } },
    { type: 'hero_banner', enabled: false, settings: {} },
    { type: 'image_with_text', settings: { heading: 'Our craft', text: 'Handwoven in Wayanad.', layout: 'right' } },
  ];
  const saved = (await put({ sections: list })).json();
  assert.equal(saved.ok, true);
  assert.equal(saved.sections.length, 4);
  assert.ok(saved.sections.every((x: any) => typeof x.id === 'string' && x.id.length > 0));
  const got = (await app.inject({ method: 'GET', url: u, headers: h })).json();
  assert.deepEqual(got.sections.map((x: any) => [x.type, x.enabled]), [['rich_text', true], ['featured_products', true], ['hero_banner', false], ['image_with_text', true]]);

  // The storefront renders the saved order, skips disabled sections, escapes text.
  const page = (await app.inject({ method: 'GET', url: '/s/sect' })).body;
  assert.match(page, /Fresh drops every Friday\./);
  assert.match(page, />Just in</);
  assert.match(page, /New styles are on the way/); // featured grid with no products yet
  assert.match(page, /Handwoven in Wayanad\./);
  assert.ok(page.indexOf('Fresh drops every Friday.') < page.indexOf('Just in'), 'rich_text before featured_products');
  assert.ok(page.indexOf('Just in') < page.indexOf('Handwoven in Wayanad.'), 'featured before image_with_text');
  assert.ok(!/class="hero/.test(page), 'hero_banner disabled -> no hero rendered');
  assert.ok(!/class="chips"/.test(page), 'categories section not in list -> no chips');

  // Saved sections win over home_layout: changing the legacy order changes nothing.
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/branding`, headers: h, payload: { home_layout: ['about', 'categories', 'new_arrivals', 'hero'] } });
  const page2 = (await app.inject({ method: 'GET', url: '/s/sect' })).body;
  assert.match(page2, /Fresh drops every Friday\./);
  assert.ok(!/class="hero/.test(page2));

  // XSS safety in free-text fields.
  await put({ sections: [{ type: 'rich_text', settings: { text: '<script>alert(1)</script>' } }] });
  const page3 = (await app.inject({ method: 'GET', url: '/s/sect' })).body;
  assert.ok(!/<script>alert/.test(page3));
  assert.match(page3, /&lt;script&gt;/);
});
