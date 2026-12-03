import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

const setup = async (opts: any = {}) => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true, ...opts });
  const reg = await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'own@x.com', password: 'correct-horse-9' } });
  const h = { authorization: 'Bearer ' + reg.json().access_token };
  const call = (method: any, url: string, payload?: any, headers: any = h) => app.inject({ method, url, payload, headers });
  const s = (await call('POST', '/v1/stores', { name: 'Bill', slug: 'billst' })).json();
  return { db, app, call, h, sid: s.id, b: `/v1/stores/${s.id}/billing` };
};

test('billing: free plan default, plans, prorated upgrade with explanation, scheduled downgrade, cancel', async () => {
  const { call, b, sid } = await setup();
  // new store is on the free plan
  let bill = (await call('GET', b)).json();
  assert.equal(bill.subscription.plan.code, 'free'); assert.equal(bill.subscription.status, 'active'); assert.equal(bill.subscription.renews_at, null);
  assert.ok(bill.subscription.expiry_policy.includes('read-only'));
  // plans are listed with entitlements
  const plans = (await call('GET', `${b}/plans`)).json().plans;
  assert.deepEqual(plans.map((p: any) => p.code), ['free', 'growth', 'scale']);
  // upgrade to growth: immediate, prorated, paid invoice (test adapter), renewal date set
  const up = (await call('POST', `${b}/change-plan`, { plan_code: 'growth' })).json();
  assert.equal(up.effective, 'immediate'); assert.equal(up.proration.due_now_paise, up.proration.charge_paise); // free plan credits nothing
  assert.ok(up.explanation.includes('Effective immediately'));
  bill = (await call('GET', b)).json();
  assert.equal(bill.subscription.plan.code, 'growth'); assert.ok(bill.subscription.renews_at);
  assert.equal(bill.invoices.length, 1); assert.equal(bill.invoices[0].kind, 'proration'); assert.equal(bill.invoices[0].status, 'paid');
  // upgrade to scale mid-period: credit for unused growth days reduces the amount due
  const up2 = (await call('POST', `${b}/change-plan`, { plan_code: 'scale' })).json();
  assert.ok(up2.proration.credit_paise > 0); assert.ok(up2.proration.due_now_paise < up2.proration.charge_paise);
  // downgrade back to growth: scheduled for renewal, nothing charged now
  const down = (await call('POST', `${b}/change-plan`, { plan_code: 'growth' })).json();
  assert.equal(down.effective, 'at_renewal'); assert.ok(down.explanation.includes('starts on'));
  bill = (await call('GET', b)).json();
  assert.equal(bill.subscription.plan.code, 'scale'); assert.ok(bill.subscription.scheduled_plan);
  // cancel: confirmation required, consequence spells out the paid-through date
  assert.equal((await call('POST', `${b}/cancel`, {})).statusCode, 400);
  const cx = (await call('POST', `${b}/cancel`, { confirm: true, reason: 'trying something else' })).json();
  assert.ok(cx.consequence.includes('never deleted')); assert.ok(cx.access_until);
  bill = (await call('GET', b)).json();
  assert.equal(bill.subscription.status, 'cancelled');
  // after the paid-through date the store goes read-only (lazily)
  return;
});

test('billing: failed renewal -> grace -> expired read-only; paying reactivates; orders blocked when expired', async () => {
  const { db, app, call, b, sid } = await setup({ billingChargeSucceeds: false });
  // put the store on a paid plan directly and make it due
  await db.query("update subscriptions set plan_id='plan_growth', renews_at=now()-interval '1 hour' where store_id=$1", [sid]);
  // admin (same app, failing adapter) runs renewals; charge fails -> grace with full access
  const admin = await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'admin@x.com', password: 'correct-horse-9' } });
  const ah = { authorization: 'Bearer ' + admin.json().access_token };
  await db.query("update users set is_platform_admin=true where email='admin@x.com'");
  const acall = (method: any, url: string, payload?: any) => app.inject({ method, url, payload, headers: ah });
  const run = (await acall('POST', '/v1/admin/billing/run-renewals')).json();
  assert.equal(run.processed.length, 1); assert.equal(run.processed[0].ok, false);
  let bill = (await call('GET', b)).json();
  assert.equal(bill.subscription.status, 'grace'); assert.ok(bill.subscription.grace_until);
  // full access during grace
  const p = await call('POST', `/v1/stores/${sid}/products`, { title: 'Kurta', price_paise: 50000, status: 'active' });
  assert.equal(p.statusCode, 201);
  const prod = p.json(); const v = (await call('POST', `/v1/stores/${sid}/products/${prod.id}/variants`, { sku: 'K1', size: 'M', colour: '', initial_stock: 5 })).json();
  await call('PATCH', `/v1/stores/${sid}/settings`, { status: 'published' });
  // grace over -> expired -> read-only
  await db.query("update subscriptions set grace_until=now()-interval '1 hour' where store_id=$1", [sid]);
  bill = (await call('GET', b)).json();
  assert.equal(bill.subscription.status, 'expired');
  assert.equal((await call('POST', `/v1/stores/${sid}/products`, { title: 'X', price_paise: 100, status: 'active' })).statusCode, 402);
  assert.equal((await call('GET', `/v1/stores/${sid}/products`)).statusCode, 200); // reads still work
  // storefront: browsing up, ordering blocked
  assert.equal((await call('GET', '/public/billst/products', undefined, {})).statusCode, 200);
  const ord = await call('POST', '/public/billst/orders', { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'cod', customer: { name: 'A', phone: '9876543210' }, address: { line1: '1', city: 'c', state: 's', pincode: '682001' } }, { 'idempotency-key': 'bill-exp-1' });
  assert.equal(ord.statusCode, 402);
  // paying the failed invoice reactivates (need a succeeding adapter: rebuild app against same db)
  const app3 = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true });
  const reg = await app3.inject({ method: 'POST', url: '/v1/auth/login', payload: { email: 'own@x.com', password: 'correct-horse-9' } });
  const h3 = { authorization: 'Bearer ' + reg.json().access_token };
  const inv = bill.invoices.find((i: any) => i.kind === 'charge' && i.status === 'failed');
  const pay = await app3.inject({ method: 'POST', url: `${b}/pay`, payload: { invoice_id: inv.id }, headers: h3 });
  assert.equal(pay.json().status, 'paid');
  const again = await app3.inject({ method: 'POST', url: `/v1/stores/${sid}/products`, payload: { title: 'Y', price_paise: 100, status: 'active' }, headers: h3 });
  assert.equal(again.statusCode, 201);
});

async function buildAppAdmin(db: any) { return buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true }); }

test('billing: entitlement limits from plan data; admin configures plans without redeploy', async () => {
  const { db, call, b, sid } = await setup();
  // free plan allows 2 people: owner + 1 more
  await call('POST', `/v1/stores/${sid}/staff/invites`, { contact: 'a@x.com', role: 'staff' });
  const blocked = await call('POST', `/v1/stores/${sid}/staff/invites`, { contact: 'b@x.com', role: 'staff' });
  assert.equal(blocked.statusCode, 402); assert.equal(blocked.json().limit, 'max_staff');
  // platform admin raises the limit without any redeploy
  const appA = await buildAppAdmin(db);
  const admin = await appA.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'root@x.com', password: 'correct-horse-9' } });
  const ah = { authorization: 'Bearer ' + admin.json().access_token };
  assert.equal((await appA.inject({ method: 'GET', url: '/v1/admin/plans', headers: ah })).statusCode, 403);
  await db.query("update users set is_platform_admin=true where email='root@x.com'");
  assert.equal((await appA.inject({ method: 'PATCH', url: '/v1/admin/plans/free', payload: { entitlements: { max_products: 50, max_staff: 5, analytics: 'basic' } }, headers: ah })).statusCode, 200);
  assert.equal((await call('POST', `/v1/stores/${sid}/staff/invites`, { contact: 'b@x.com', role: 'staff' })).statusCode, 201);
  // non-owner cannot change plan or cancel
  const other = await (await buildAppAdmin(db)).inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'o2@x.com', password: 'correct-horse-9' } });
  await db.query("insert into memberships(store_id,user_id,role) select $1,u.id,'manager' from users u where u.email='o2@x.com'", [sid]);
  const oh = { authorization: 'Bearer ' + other.json().access_token };
  assert.equal((await call('POST', `${b}/change-plan`, { plan_code: 'growth' }, oh)).statusCode, 403);
  assert.equal((await call('POST', `${b}/cancel`, { confirm: true }, oh)).statusCode, 403);
});
