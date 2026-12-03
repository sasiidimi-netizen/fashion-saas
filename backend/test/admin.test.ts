import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

test('admin: role guards, overview, stores, masked transactions, support queue, settings, health', async () => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true });
  const reg = async (e: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json();
  const call = (method: any, url: string, payload?: any, headers?: any) => app.inject({ method, url, payload, headers });

  // a seller with an order and a return
  const own = await reg('own@x.com');
  const h = { authorization: 'Bearer ' + own.access_token };
  const s = (await call('POST', '/v1/stores', { name: 'AdminT', slug: 'admint' }, h)).json();
  await call('PATCH', `/v1/stores/${s.id}/settings`, { status: 'published' }, h);
  const p = (await call('POST', `/v1/stores/${s.id}/products`, { title: 'Kurta', price_paise: 50000, status: 'active' }, h)).json();
  const v = (await call('POST', `/v1/stores/${s.id}/products/${p.id}/variants`, { sku: 'K1', size: 'M', colour: '', initial_stock: 5 }, h)).json();
  await call('POST', '/public/admint/orders', { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'cod', customer: { name: 'Secret Customer', phone: '9876543210' }, address: { line1: '1 Main St', city: 'Kochi', state: 'Kerala', pincode: '682001' } }, { 'idempotency-key': 'adm-key-001' });

  // plain user is not a platform admin
  const plain = await reg('plain@x.com');
  const ph = { authorization: 'Bearer ' + plain.access_token };
  assert.equal((await call('GET', '/v1/admin/overview', undefined, ph)).statusCode, 403);
  assert.equal((await call('GET', '/v1/admin/support', undefined, ph)).statusCode, 403);

  // support role: support + health only
  await reg('sup@x.com');
  await db.query("update users set platform_role='support' where email='sup@x.com'");
  const supTok = (await app.inject({ method: 'POST', url: '/v1/auth/login', payload: { email: 'sup@x.com', password: 'correct-horse-9' } })).json().access_token;
  const sh = { authorization: 'Bearer ' + supTok };
  assert.equal((await call('GET', '/v1/admin/overview', undefined, sh)).statusCode, 403);
  assert.equal((await call('GET', '/v1/admin/support', undefined, sh)).statusCode, 200);
  assert.equal((await call('GET', '/v1/admin/health', undefined, sh)).statusCode, 200);

  // platform owner
  await reg('root@x.com');
  await db.query("update users set platform_role='owner' where email='root@x.com'");
  const rh = { authorization: 'Bearer ' + (await app.inject({ method: 'POST', url: '/v1/auth/login', payload: { email: 'root@x.com', password: 'correct-horse-9' } })).json().access_token };

  const ov = (await call('GET', '/v1/admin/overview', undefined, rh)).json();
  assert.equal(ov.stores, 1); assert.equal(ov.orders, 1); assert.ok(Number(ov.gmv_paise) === 50000);
  assert.deepEqual(ov.subscriptions_by_plan, [{ code: 'free', n: 1 }]);

  const stores = (await call('GET', '/v1/admin/stores', undefined, rh)).json().stores;
  assert.equal(stores.length, 1); assert.equal(stores[0].slug, 'admint'); assert.equal(stores[0].plan, 'free');
  assert.equal((await call('GET', '/v1/admin/stores?q=nomatch', undefined, rh)).json().stores.length, 0);

  const detail = (await call('GET', `/v1/admin/stores/${s.id}`, undefined, rh)).json();
  assert.equal(detail.counts.products, 1); assert.ok(detail.members[0].email_masked.includes('***')); assert.ok(!JSON.stringify(detail).includes('own@x.com'));

  // transactions are masked: no customer name or phone anywhere
  const txRes = await call('GET', '/v1/admin/transactions', undefined, rh);
  assert.equal(txRes.statusCode, 200);
  assert.ok(!txRes.body.includes('Secret Customer') && !txRes.body.includes('9876543210'));
  assert.equal(txRes.json().orders.length, 1);

  // suspend and restore
  assert.equal((await call('POST', `/v1/admin/stores/${s.id}/status`, { status: 'suspended' }, rh)).statusCode, 400); // 7.2: reason required
  assert.equal((await call('POST', `/v1/admin/stores/${s.id}/status`, { status: 'suspended', reason: 'Policy violation test' }, rh)).statusCode, 200);
  const stAudit = (await db.query<any>("select detail from audit_log where action='admin.store_status' order by id desc limit 1")).rows[0];
  assert.match(stAudit.detail.reason, /Policy violation test/);
  assert.equal((await call('GET', '/s/admint', undefined, {})).statusCode, 404); // storefront hidden while suspended
  await call('POST', `/v1/admin/stores/${s.id}/status`, { status: 'published', reason: 'Resolved' }, rh);

  // subscriptions, integrations, jobs, audit
  assert.equal((await call('GET', '/v1/admin/subscriptions', undefined, rh)).json().subscriptions.length, 1);
  const integ = (await call('GET', '/v1/admin/integrations', undefined, rh)).json();
  assert.ok(integ.providers.find((p: any) => p.name.startsWith('courier') && !p.configured));
  assert.ok((await call('GET', '/v1/admin/jobs', undefined, rh)).json().jobs.length >= 1);
  assert.ok((await call('GET', '/v1/admin/audit', undefined, rh)).json().entries.length >= 1);

  // settings round trip
  assert.equal((await call('PUT', '/v1/admin/settings/maintenance_note', { value: 'none' }, rh)).statusCode, 200);
  const settings = (await call('GET', '/v1/admin/settings', undefined, rh)).json().settings;
  assert.equal(settings.find((x: any) => x.key === 'maintenance_note').value, 'none');

  // health
  const health = (await call('GET', '/v1/admin/health', undefined, rh)).json();
  assert.equal(health.ok, true); assert.ok(health.uptime_seconds >= 0);

  // admin page is served
  const page = await app.inject({ method: 'GET', url: '/admin' });
  assert.equal(page.statusCode, 200); assert.ok(page.body.includes('Platform admin'));
});
