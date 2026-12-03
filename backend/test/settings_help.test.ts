import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

test('settings and help: account security, store settings, domains, integrations, export, articles, tickets', async () => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true });
  const reg = async (e: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json();
  const own = await reg('setown@x.com');
  const h = { authorization: 'Bearer ' + own.access_token };
  const call = (method: any, url: string, payload?: any, headers: any = h) => app.inject({ method, url, payload, headers });
  const s = (await call('POST', '/v1/stores', { name: 'SetStore', slug: 'setstore' })).json();
  const b = `/v1/stores/${s.id}`;

  // Account: profile + sessions, name change, session revoke, password change invalidates sessions.
  let acct = (await call('GET', '/v1/account')).json();
  assert.equal(acct.account.email, 'setown@x.com');
  assert.equal(acct.sessions.length, 1);
  await call('PUT', '/v1/account', { name: 'Sasi Owner' });
  acct = (await call('GET', '/v1/account')).json();
  assert.equal(acct.account.name, 'Sasi Owner');
  const second = (await app.inject({ method: 'POST', url: '/v1/auth/login', payload: { email: 'setown@x.com', password: 'correct-horse-9' } })).json();
  acct = (await call('GET', '/v1/account')).json();
  assert.equal(acct.sessions.length, 2);
  await call('DELETE', `/v1/account/sessions/${acct.sessions[0].id}`);
  acct = (await call('GET', '/v1/account')).json();
  assert.equal(acct.sessions.length, 1);
  const bad = await call('POST', '/v1/account/password', { current: 'wrong-password', next: 'new-password-1' });
  assert.equal(bad.statusCode, 401);
  const okPw = await call('POST', '/v1/account/password', { current: 'correct-horse-9', next: 'new-password-1' });
  assert.equal(okPw.statusCode, 200);
  // old access token still works (stateless JWT), but old refresh token is revoked
  const ref = await app.inject({ method: 'POST', url: '/v1/auth/refresh', payload: { refresh_token: second.refresh_token } });
  assert.equal(ref.statusCode, 401);
  const relog = (await app.inject({ method: 'POST', url: '/v1/auth/login', payload: { email: 'setown@x.com', password: 'new-password-1' } })).json();
  assert.ok(relog.access_token);

  // Store settings read + owner-only write with tax/invoice fields.
  let st = (await call('GET', `${b}/settings`)).json();
  assert.equal(st.settings.slug, 'setstore');
  await call('PATCH', `${b}/settings`, { gstin: '32ABCDE1234F1Z5', invoice_prefix: 'SS', tax_pct: 5, name: 'Set Store' });
  st = (await call('GET', `${b}/settings`)).json();
  assert.equal(st.settings.gstin, '32ABCDE1234F1Z5'); assert.equal(st.settings.invoice_prefix, 'SS'); assert.equal(Number(st.settings.tax_pct), 5);
  const badGstin = await call('PATCH', `${b}/settings`, { gstin: 'not-a-gstin' });
  assert.equal(badGstin.statusCode, 400);

  // Domains: add, list, duplicate rejected, delete.
  const d1 = await call('POST', `${b}/domains`, { domain: 'shop.setstore.in' });
  assert.equal(d1.statusCode, 201); assert.equal(d1.json().status, 'pending');
  const doms = (await call('GET', `${b}/domains`)).json();
  assert.equal(doms.domains.length, 1);
  const dup = await call('POST', `${b}/domains`, { domain: 'shop.setstore.in' });
  assert.equal(dup.statusCode, 409);
  const inv = await call('POST', `${b}/domains`, { domain: 'not a domain' });
  assert.equal(inv.statusCode, 400);
  await call('DELETE', `${b}/domains/${d1.json().id}`);
  assert.equal((await call('GET', `${b}/domains`)).json().domains.length, 0);

  // Integrations: statuses, no secrets.
  const integ = (await call('GET', `${b}/integrations`)).json();
  const keys = integ.integrations.map((i: any) => i.key);
  assert.deepEqual(keys, ['payments', 'courier', 'sms', 'whatsapp', 'images', 'email']);
  assert.equal(integ.integrations[0].status, 'test_mode');
  assert.ok(!JSON.stringify(integ).match(/secret|api_key|password/i));

  // Data export is owner-only and contains store data.
  const p = (await call('POST', `${b}/products`, { title: 'Saree', price_paise: 90000, status: 'active' })).json();
  const exp = (await call('GET', `${b}/export`)).json();
  assert.equal(exp.store.slug, 'setstore'); assert.equal(exp.products.length, 1);
  const two = await reg('settwo@x.com');
  const h2 = { authorization: 'Bearer ' + two.access_token };
  const s2 = (await call('POST', '/v1/stores', { name: 'Other', slug: 'otherst2' }, h2)).json();
  const denied = await call('GET', `${b}/export`, undefined, h2);
  assert.equal(denied.statusCode, 404); // not a member
  // staff role cannot export: add two as staff on s directly
  const twoId = (await db.query<any>('select id from users where email=$1', ['settwo@x.com'])).rows[0].id;
  await db.query('insert into memberships(store_id,user_id,role) values($1,$2,$3)', [s.id, twoId, 'staff']);
  const staffExp = await call('GET', `${b}/export`, undefined, h2);
  assert.equal(staffExp.statusCode, 403);

  // Help articles: list + search.
  const all = (await call('GET', `${b}/help/articles`)).json();
  assert.ok(all.articles.length >= 10);
  const search = (await call('GET', `${b}/help/articles?q=discount code`)).json();
  assert.ok(search.articles.length >= 1);
  assert.ok(search.articles[0].title.toLowerCase().includes('discount'));

  // Tickets: create with order ref, messages, status transitions, close.
  await call('PATCH', `${b}/settings`, { status: 'published' });
  const v = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'S1', size: 'M', colour: '', initial_stock: 2 })).json();
  const o = (await call('POST', '/public/setstore/orders', { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'cod', customer: { name: 'Asha', phone: '9876543210' }, address: { line1: '14 Temple Road', city: 'Kalpetta', state: 'Kerala', pincode: '673121' } }, { 'idempotency-key': 'sethelp-key-1' })).json();
  const rp = await call('POST', `${b}/help/report-problem`, { kind: 'payment', order_id: o.id, description: 'Customer says they paid twice.' });
  assert.equal(rp.statusCode, 201);
  const tid = rp.json().id;
  let t = (await call('GET', `${b}/help/tickets/${tid}`)).json();
  assert.equal(t.ticket.category, 'payment'); assert.equal(t.ticket.order_number, o.number);
  assert.equal(t.messages.length, 1);
  await call('POST', `${b}/help/tickets/${tid}/messages`, { body: 'Adding the screenshot reference.', attachments: [{ url: 'https://img.test/a.jpg', name: 'screenshot.jpg' }] });
  t = (await call('GET', `${b}/help/tickets/${tid}`)).json();
  assert.equal(t.messages.length, 2); assert.equal(t.messages[1].attachments.length, 1);
  // platform reply resolving, then seller reply reopens
  await db.query("update support_tickets set status='resolved' where id=$1", [tid]);
  await db.query("insert into ticket_messages(id,ticket_id,author_id,author_kind,body) values($1,$2,$3,'platform','We refunded the duplicate charge.')", ['m-platform-1', tid, null]);
  await call('POST', `${b}/help/tickets/${tid}/messages`, { body: 'Thanks, checking with the customer.', attachments: [] });
  t = (await call('GET', `${b}/help/tickets/${tid}`)).json();
  assert.equal(t.ticket.status, 'open');
  await call('POST', `${b}/help/tickets/${tid}/close`);
  t = (await call('GET', `${b}/help/tickets/${tid}`)).json();
  assert.equal(t.ticket.status, 'closed');
  const late = await call('POST', `${b}/help/tickets/${tid}/messages`, { body: 'one more', attachments: [] });
  assert.equal(late.statusCode, 422);
  // staff on the same store can read tickets; another tenant cannot
  const cross = await call('GET', `${b}/help/tickets/${tid}`, undefined, h2);
  assert.equal(cross.statusCode, 200);
  const cross2 = await app.inject({ method: 'GET', url: `/v1/stores/${s2.id}/help/tickets/${tid}`, headers: h2 });
  assert.equal(cross2.statusCode, 404);
  // ticket list
  const list = (await call('GET', `${b}/help/tickets`)).json();
  assert.equal(list.tickets.length, 1); assert.equal(list.tickets[0].message_count, 4);


});
