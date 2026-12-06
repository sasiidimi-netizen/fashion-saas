import test from 'node:test';
import assert from 'node:assert/strict';
import { seed } from './seed.js';
import { frontsFromEnv, frontDomains, injectFront } from '../src/fronts.js';

test('frontsFromEnv parses only a plain object', () => {
  assert.deepEqual(frontsFromEnv({} as any), {});
  assert.deepEqual(frontsFromEnv({ FRONTS_JSON: 'not json' } as any), {});
  assert.deepEqual(frontsFromEnv({ FRONTS_JSON: '[1,2]' } as any), {});
  assert.deepEqual(frontsFromEnv({ FRONTS_JSON: '{"a-1":"a.surge.sh"}' } as any), { 'a-1': 'a.surge.sh' });
  // a slug can map to several domains
  assert.deepEqual(frontsFromEnv({ FRONTS_JSON: '{"a-1":["a.surge.sh","b.surge.sh"]}' } as any), { 'a-1': ['a.surge.sh', 'b.surge.sh'] });
});

test('frontDomains normalizes one domain or many', () => {
  assert.deepEqual(frontDomains('a.surge.sh'), ['a.surge.sh']);
  assert.deepEqual(frontDomains(['a.surge.sh', 'b.surge.sh']), ['a.surge.sh', 'b.surge.sh']);
  assert.deepEqual(frontDomains([]), []);
  assert.deepEqual(frontDomains(['a.surge.sh', '', 5 as any]), ['a.surge.sh']);
  assert.deepEqual(frontDomains(undefined), []);
  assert.deepEqual(frontDomains('' as any), []);
});

test('injectFront adds the api bridge and seo tags', () => {
  const out = injectFront('<head><title>X</title></head><body>shop</body>',
    { store: { name: 'A & B', tagline: 'best <shop>', logo: null, address: '' }, products: [{ title: 'Shirt', price_paise: 19900, sold_out: false, images: [] }] },
    'https://api.example.com', 'https://a.surge.sh/');
  assert.match(out, /window\.fetch/);
  assert.match(out, /api\.example\.com/);
  assert.match(out, /rel="canonical" href="https:\/\/a\.surge\.sh\/"/);
  assert.match(out, /application\/ld\+json/);
  assert.match(out, /best &lt;shop&gt;/); // description escaped
  assert.ok(!out.includes('best <shop>'));
});

test('front hook republishes debounced after a lite mutation, never on GET', async () => {
  const calls: string[] = [];
  const { app } = await seed({ frontDebounceMs: 30, frontRefresh: async (_db: any, slug: string) => { calls.push(slug); } });
  const reg = await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'fronts@x.com', password: 'correct-horse-9' } });
  const h = { authorization: 'Bearer ' + reg.json().access_token };
  const st = (await app.inject({ method: 'POST', url: '/v1/lite/stores', headers: h, payload: { name: 'Front Shop', whatsapp: '9876543210' } })).json();
  process.env.FRONTS_JSON = JSON.stringify({ [st.slug]: 'front-shop.surge.sh' });
  try {
    assert.equal((await app.inject({ method: 'GET', url: `/v1/stores/${st.id}/lite/products`, headers: h })).statusCode, 200);
    await new Promise((r) => setTimeout(r, 80));
    assert.equal(calls.length, 0);
    const p1 = await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/lite/products`, headers: h, payload: { title: 'One', price_paise: 10000 } });
    assert.ok(p1.statusCode < 300);
    const p2 = await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/lite/products`, headers: h, payload: { title: 'Two', price_paise: 10000 } });
    assert.ok(p2.statusCode < 300);
    await new Promise((r) => setTimeout(r, 150));
    assert.deepEqual(calls, [st.slug]);
  } finally {
    delete process.env.FRONTS_JSON;
    await app.close();
  }
});
