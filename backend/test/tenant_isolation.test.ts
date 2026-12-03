import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

// Spec 9.6: automated cross-tenant tests for every major resource. A non-member must get
// 404 (never 403, so existence is not leaked) on every store-scoped route, read or write.
test('cross-tenant: every major resource rejects a non-member with 404', async () => {
  const app = await buildApp(await openTestDb(), { jwtSecret: 'x'.repeat(40), paymentSimulator: true });
  const reg = async (email: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email, password: 'correct-horse-9' } })).json();
  const a = await reg('a@t.com'), b = await reg('b@t.com');
  const H = (t: string) => ({ authorization: 'Bearer ' + t });
  const st = (await app.inject({ method: 'POST', url: '/v1/stores', headers: H(a.access_token), payload: { name: 'Alpha', slug: 'alpha-t' } })).json();
  const id = st.id;

  const gets = ['', '/dashboard', '/orders', '/customers', '/coupons', '/branding', '/settings', '/billing', '/staff', '/staff/roles',
    '/reports/sales', '/reports/traffic', '/returns', '/help/tickets', '/export', '/audit', '/integrations', '/domains', '/launch-checklist', '/notifications'];
  for (const g of gets) {
    const r = await app.inject({ method: 'GET', url: `/v1/stores/${id}${g}`, headers: H(b.access_token) });
    assert.equal(r.statusCode, 404, `GET ${g || '/'} returned ${r.statusCode}: ${r.body}`);
  }
  const writes: [string, string, any][] = [
    ['POST', '/products', { title: 'Intruder', price_paise: 100 }],
    ['PATCH', '/branding', { tagline: 'hacked' }],
    ['POST', '/coupons', { code: 'HACK', kind: 'percent', value: 50 }],
    ['POST', '/staff/invites', { contact: 'b@t.com', role: 'owner' }],
    ['PATCH', '/settings', { status: 'published' }],
    ['POST', '/help/tickets', { subject: 'fake ticket', category: 'general', body: 'not my store' }],
  ];
  for (const [method, g, payload] of writes) {
    const r = await app.inject({ method: method as any, url: `/v1/stores/${id}${g}`, headers: H(b.access_token), payload });
    assert.equal(r.statusCode, 404, `${method} ${g} returned ${r.statusCode}: ${r.body}`);
  }
  // A guessed internal id on a member's own store still cannot cross tenants:
  // B creates their own store, then tries to read A's store through it.
  const bStore = (await app.inject({ method: 'POST', url: '/v1/stores', headers: H(b.access_token), payload: { name: 'Beta', slug: 'beta-t' } })).json();
  const po = (await app.inject({ method: 'POST', url: `/v1/stores/${id}/products`, headers: H(a.access_token), payload: { title: 'A product', price_paise: 5000 } })).json();
  const cross = await app.inject({ method: 'GET', url: `/v1/stores/${bStore.id}/products/${po.id}`, headers: H(b.access_token) });
  assert.ok([404, 400].includes(cross.statusCode), `cross-id product read returned ${cross.statusCode}`);
  // and A's product never appears in B's product list
  const bl = (await app.inject({ method: 'GET', url: `/v1/stores/${bStore.id}/products`, headers: H(b.access_token) })).json();
  assert.equal(JSON.stringify(bl).includes('A product'), false);
});
