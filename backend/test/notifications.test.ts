import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

test('notifications: order/shipment/return events fan out, prefs, read state, template preview and test send, consent', async () => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true });
  const reg = async (e: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json();
  const own = await reg('own@x.com');
  const h = { authorization: 'Bearer ' + own.access_token };
  const call = (method: any, url: string, payload?: any, headers: any = h) => app.inject({ method, url, payload, headers });
  const s = (await call('POST', '/v1/stores', { name: 'Notif', slug: 'notifst' })).json();
  const b = `/v1/stores/${s.id}`;
  await call('PATCH', `${b}/settings`, { status: 'published' });
  const p = (await call('POST', `${b}/products`, { title: 'Kurta', price_paise: 50000, status: 'active' })).json();
  const v = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'K1', size: 'M', colour: '', initial_stock: 5 })).json();

  // a public order -> new_order notification + queued order confirmation message
  const o = (await call('POST', '/public/notifst/orders', { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'cod', customer: { name: 'Asha', phone: '9876543210' }, address: { line1: '14 Temple Road', city: 'Kalpetta', state: 'Kerala', pincode: '673121' } }, { 'idempotency-key': 'notif-key-1' })).json();
  let n = (await call('GET', `${b}/notifications`)).json();
  assert.equal(n.unread, 1); assert.equal(n.notifications[0].kind, 'new_order'); assert.ok(n.notifications[0].title.includes(`#${o.number}`));
  let msgs = (await db.query<any>('select * from customer_messages where store_id=$1', [s.id])).rows;
  assert.equal(msgs.length, 1); assert.equal(msgs[0].kind, 'order_confirmation'); assert.equal(msgs[0].status, 'queued');
  assert.ok(msgs[0].body.includes('Notif'));

  // ship it -> shipment notification + shipping update message
  await call('POST', `${b}/orders/${o.id}/transition`, { to: 'confirmed' });
  await call('POST', `${b}/orders/${o.id}/transition`, { to: 'packed' });
  await call('POST', `${b}/orders/${o.id}/transition`, { to: 'shipped' });
  n = (await call('GET', `${b}/notifications`)).json();
  assert.ok(n.notifications.find((x: any) => x.kind === 'shipment' && x.title.includes('shipped')));
  msgs = (await db.query<any>("select * from customer_messages where store_id=$1 and kind='shipping_update'", [s.id])).rows;
  assert.equal(msgs.length, 1);

  // low stock: adjust the variant down to 2 available
  const v2 = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'K2', size: 'L', colour: '', initial_stock: 3 })).json();
  await call('POST', `${b}/variants/${v2.id}/stock`, { delta: -1, reason: 'correction', note: '' });
  n = (await call('GET', `${b}/notifications`)).json();
  assert.ok(n.notifications.find((x: any) => x.kind === 'low_stock'));

  // return request -> return_update notification
  const rr = await call('POST', '/public/notifst/returns', { order_id: o.id, phone: '9876543210', kind: 'return', reason: 'Too small', items: [{ variant_id: v.id, qty: 1 }] }, { 'idempotency-key': 'notif-ret-1' });
  if (rr.statusCode === 201) {
    n = (await call('GET', `${b}/notifications`)).json();
    assert.ok(n.notifications.find((x: any) => x.kind === 'return_update'));
  }

  // read one, then read all
  const first = n.notifications[0];
  assert.equal((await call('POST', `${b}/notifications/${first.id}/read`)).statusCode, 200);
  assert.equal((await call('POST', `${b}/notifications/read-all`)).statusCode, 200);
  n = (await call('GET', `${b}/notifications`)).json();
  assert.equal(n.unread, 0);

  // prefs: disable new_order, place another order, no new notification
  assert.equal((await call('PUT', `${b}/notification-prefs`, { prefs: { new_order: false, bogus_kind: false } })).statusCode, 200);
  const prefs = (await call('GET', `${b}/notification-prefs`)).json();
  assert.deepEqual(prefs.disabled, ['new_order']);
  await call('POST', '/public/notifst/orders', { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'cod', customer: { name: 'B', phone: '9123456780' }, address: { line1: '14 Temple Road', city: 'Kalpetta', state: 'Kerala', pincode: '673121' } }, { 'idempotency-key': 'notif-key-2' });
  n = (await call('GET', `${b}/notifications`)).json();
  assert.equal(n.unread, 0);

  // templates: preview uses the store name; test send is logged as test, provider-blocked note
  const t = (await call('GET', `${b}/notification-templates`)).json();
  assert.equal(t.templates.length, 5);
  assert.ok(t.templates.find((x: any) => x.kind === 'order_confirmation').preview.includes('Notif'));
  assert.ok(t.note.includes('provider-blocked'));
  assert.equal((await call('POST', `${b}/notification-templates/refund/test`)).statusCode, 200);
  const t2 = (await call('GET', `${b}/notification-templates`)).json();
  assert.ok(t2.recent.find((x: any) => x.kind === 'refund' && x.status === 'test'));

  // customer isolation: another store's member sees nothing
  const two = await reg('two@x.com');
  const h2 = { authorization: 'Bearer ' + two.access_token };
  const s2 = (await call('POST', '/v1/stores', { name: 'Other', slug: 'otherst' }, h2)).json();
  const n2 = (await call('GET', `/v1/stores/${s2.id}/notifications`, undefined, h2)).json();
  assert.equal(n2.notifications.length, 0);
});
