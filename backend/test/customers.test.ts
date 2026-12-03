import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

test('customers: order-linked directory, masking for staff, notes, consent, export, anonymise, tenant isolation', async () => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true });
  const reg = async (e: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json();
  const tok = async (e: string) => (await reg(e)).access_token;
  const h = { authorization: 'Bearer ' + (await tok('own@x.com')) };
  const call = (method: any, url: string, payload?: any, headers: any = h) => app.inject({ method, url, payload, headers });
  const s = (await call('POST', '/v1/stores', { name: 'Cust', slug: 'custs' })).json(); const b = `/v1/stores/${s.id}`;
  await call('PATCH', `${b}/settings`, { status: 'published' });
  const p = (await call('POST', `${b}/products`, { title: 'Kurta', price_paise: 50000, status: 'active' })).json();
  const v = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'K1', size: 'M', colour: '', initial_stock: 20 })).json();
  const order = (key: string, name: string, phone: string, email?: string) => call('POST', '/public/custs/orders', { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'cod', customer: { name, phone, email },
    address: { line1: '12 MG Road', city: 'Kochi', state: 'Kerala', pincode: '682001' } }, { 'idempotency-key': key });
  assert.equal((await call('GET', `${b}/customers`)).json().customers.length, 0); // no order, no customer
  const o1 = (await order('cust-key-0001', 'Asha K', '9876543210', 'asha@example.com')).json();
  await order('cust-key-0002', 'Asha Kumar', '9876543210');
  await order('cust-key-0003', 'Ravi', '9123456780');
  let list = (await call('GET', `${b}/customers`)).json().customers; assert.equal(list.length, 2);
  const asha = list.find((c: any) => c.phone === '9876543210'); assert.equal(asha.orders, 2); assert.equal(asha.name, 'Asha Kumar'); assert.equal(Number(asha.total_spend_paise), 100000);
  assert.equal((await call('GET', `${b}/customers?q=ravi`)).json().customers.length, 1);
  assert.equal((await call('GET', `${b}/customers?q=asha@example`)).json().customers.length, 1);
  // staff: masked list, no profile
  const staff = await reg('staff@x.com');
  await db.query("insert into memberships(store_id,user_id,role) select $1,u.id,'staff' from users u where u.email='staff@x.com'", [s.id]);
  const sh = { authorization: 'Bearer ' + staff.access_token };
  const sl = (await call('GET', `${b}/customers`, undefined, sh)).json(); assert.equal(sl.customers[0].masked, true); assert.ok(!JSON.stringify(sl).includes('9876543210'));
  assert.equal((await call('GET', `${b}/customers/9876543210`, undefined, sh)).statusCode, 403);
  // profile, notes, marketing consent is separate and off by default
  let prof = (await call('GET', `${b}/customers/9876543210`)).json(); assert.equal(prof.order_count, 2); assert.equal(prof.consent.marketing, false); assert.equal(prof.consent.order_updates, true); assert.equal(prof.returns_count, 0); assert.equal(prof.addresses.length, 1);
  assert.equal((await call('POST', `${b}/customers/9876543210/notes`, { note: 'Prefers evening delivery' })).statusCode, 201);
  assert.equal((await call('POST', `${b}/customers/9000000000/notes`, { note: 'x' })).statusCode, 404);
  assert.equal((await call('PUT', `${b}/customers/9876543210/marketing`, { opted_in: true })).statusCode, 200);
  prof = (await call('GET', `${b}/customers/9876543210`)).json(); assert.equal(prof.notes.length, 1); assert.equal(prof.consent.marketing, true);
  // another seller never sees these customers
  const h2 = { authorization: 'Bearer ' + (await tok('two@x.com')) };
  assert.equal((await call('GET', `${b}/customers`, undefined, h2)).statusCode, 404);
  const s2 = (await call('POST', '/v1/stores', { name: 'Other', slug: 'others' }, h2)).json();
  assert.equal((await call('GET', `/v1/stores/${s2.id}/customers/9876543210`, undefined, h2)).statusCode, 404);
  // export and anonymise: owner only, open orders block it
  assert.equal((await call('GET', `${b}/customers/9876543210/export`, undefined, sh)).statusCode, 403);
  const ex = (await call('GET', `${b}/customers/9876543210/export`)).json(); assert.equal(ex.orders.length, 2); assert.equal(ex.orders[0].items[0].title, 'Kurta');
  assert.equal((await call('POST', `${b}/customers/9876543210/anonymise`)).statusCode, 409);
  const all = (await db.query<any>("select id from orders where customer_phone='9876543210'")).rows;
  for (const o of all) assert.equal((await call('POST', `${b}/orders/${o.id}/transition`, { to: 'cancelled' })).statusCode, 200);
  assert.equal((await call('POST', `${b}/customers/9876543210/anonymise`)).statusCode, 200);
  list = (await call('GET', `${b}/customers`)).json().customers; assert.equal(list.length, 1);
  const row = (await db.query<any>('select customer_name,customer_phone,customer_email,total_paise from orders where id=$1', [o1.id])).rows[0];
  assert.equal(row.customer_name, 'Deleted customer'); assert.equal(row.customer_email, null); assert.notEqual(row.customer_phone, '9876543210'); assert.ok(Number(row.total_paise) > 0); // money records stay for accounting
  assert.equal((await call('GET', `${b}/customers/9876543210`)).statusCode, 404);
});
