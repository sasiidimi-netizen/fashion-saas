import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

test('staff: roles preview, invite/accept/revoke/expiry, role rules, last login, owner immutable', async () => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true });
  await db.query("update plans set entitlements='{\"max_products\":50,\"max_staff\":20,\"analytics\":\"basic\"}' where code='free'"); // room for this test's invites
  const reg = async (e: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json();
  const owner = await reg('owner@x.com');
  const h = { authorization: 'Bearer ' + owner.access_token };
  const call = (method: any, url: string, payload?: any, headers: any = h) => app.inject({ method, url, payload, headers });
  const s = (await call('POST', '/v1/stores', { name: 'Team', slug: 'teamst' })).json();
  const b = `/v1/stores/${s.id}/staff`;

  // permission preview is available before inviting
  const roles = (await call('GET', `${b}/roles`)).json().roles;
  assert.ok(roles.owner.can.length && roles.manager.cannot.includes('Refunds') && roles.staff.cannot.length);

  // owner invites a manager by email
  const inv = (await call('POST', `${b}/invites`, { contact: 'Mgr@X.com', role: 'manager' })).json();
  assert.equal(inv.contact, 'mgr@x.com'); assert.ok(inv.accept_token);
  // duplicate open invite is rejected
  assert.equal((await call('POST', `${b}/invites`, { contact: 'mgr@x.com', role: 'manager' })).statusCode, 409);
  // bad contacts rejected
  assert.equal((await call('POST', `${b}/invites`, { contact: 'not-an-email@', role: 'staff' })).statusCode, 400);
  assert.equal((await call('POST', `${b}/invites`, { contact: '123', role: 'staff' })).statusCode, 400);

  // accept requires the signed-in user's contact to match
  const other = await reg('other@x.com');
  const oh = { authorization: 'Bearer ' + other.access_token };
  assert.equal((await call('POST', '/v1/staff/accept', { token: inv.accept_token }, oh)).statusCode, 403);
  const mgr = await reg('mgr@x.com');
  const mh = { authorization: 'Bearer ' + mgr.access_token };
  const acc = (await call('POST', '/v1/staff/accept', { token: inv.accept_token }, mh)).json();
  assert.equal(acc.role, 'manager'); assert.equal(acc.store_id, s.id);
  // token is single-use
  assert.equal((await call('POST', '/v1/staff/accept', { token: inv.accept_token }, mh)).statusCode, 404);

  // manager can invite staff but not another manager; staff can invite nobody
  const sinv = (await call('POST', `${b}/invites`, { contact: 'staff@x.com', role: 'staff' }, mh)).json();
  assert.ok(sinv.accept_token);
  assert.equal((await call('POST', `${b}/invites`, { contact: 'm2@x.com', role: 'manager' }, mh)).statusCode, 403);
  const staffU = await reg('staff@x.com');
  const sth = { authorization: 'Bearer ' + staffU.access_token };
  await call('POST', '/v1/staff/accept', { token: sinv.accept_token }, sth);
  assert.equal((await call('POST', `${b}/invites`, { contact: 'x2@x.com', role: 'staff' }, sth)).statusCode, 403);

  // inviting an existing member is rejected
  assert.equal((await call('POST', `${b}/invites`, { contact: 'staff@x.com', role: 'staff' })).statusCode, 409);

  // member list: roles, sessions, last login (staff user has not logged in since register)
  let list = (await call('GET', b)).json();
  assert.equal(list.members.length, 3);
  assert.equal(list.members[0].role, 'owner');
  assert.ok(list.members.every((m: any) => m.active_sessions >= 1));
  assert.equal(list.invites.filter((i: any) => i.status === 'accepted').length, 2);
  // a real login stamps last_login_at
  await app.inject({ method: 'POST', url: '/v1/auth/login', payload: { email: 'staff@x.com', password: 'correct-horse-9' } });
  list = (await call('GET', b)).json();
  const staffRow = list.members.find((m: any) => m.email === 'staff@x.com');
  assert.ok(staffRow.last_login_at);

  // role change: owner demotes manager to staff; owner cannot be touched
  const mgrId = list.members.find((m: any) => m.email === 'mgr@x.com').user_id;
  const ownerId = list.members[0].user_id;
  assert.equal((await call('PATCH', `${b}/${mgrId}`, { role: 'staff' })).statusCode, 200);
  assert.equal((await call('PATCH', `${b}/${ownerId}`, { role: 'staff' })).statusCode, 409);
  assert.equal((await call('PATCH', `${b}/${mgrId}`, { role: 'manager' })).statusCode, 200);
  // non-owner cannot change roles
  assert.equal((await call('PATCH', `${b}/${staffRow.user_id}`, { role: 'manager' }, mh)).statusCode, 403);

  // revoke a pending invite, then accepting fails
  const rinv = (await call('POST', `${b}/invites`, { contact: 'gone@x.com', role: 'staff' })).json();
  assert.equal((await call('POST', `${b}/invites/${rinv.id}/revoke`)).statusCode, 200);
  const gh = { authorization: 'Bearer ' + (await reg('gone@x.com')).access_token };
  assert.equal((await call('POST', '/v1/staff/accept', { token: rinv.accept_token }, gh)).statusCode, 404);

  // expired invite: cannot accept, shows as expired in the list
  const einv = (await call('POST', `${b}/invites`, { contact: 'late@x.com', role: 'staff' })).json();
  await db.query("update staff_invites set expires_at=now()-interval '1 hour' where id=$1", [einv.id]);
  const lh = { authorization: 'Bearer ' + (await reg('late@x.com')).access_token };
  assert.equal((await call('POST', '/v1/staff/accept', { token: einv.accept_token }, lh)).statusCode, 410);
  list = (await call('GET', b)).json();
  assert.equal(list.invites.find((i: any) => i.id === einv.id).status, 'expired');

  // removal: manager can remove staff, not another manager; owner removes manager; removed user loses access
  assert.equal((await call('DELETE', `${b}/${mgrId}`, undefined, mh)).statusCode, 403);
  assert.equal((await call('DELETE', `${b}/${staffRow.user_id}`, undefined, mh)).statusCode, 200);
  assert.equal((await call('DELETE', `${b}/${mgrId}`)).statusCode, 200);
  assert.equal((await call('GET', b, undefined, mh)).statusCode, 404);
  assert.equal((await call('DELETE', `${b}/${ownerId}`)).statusCode, 409);

  // privileged actions were logged
  const auditLog = (await call('GET', `/v1/stores/${s.id}/audit`)).json().entries.map((e: any) => e.action);
  for (const a of ['staff.invite', 'staff.accept', 'staff.invite_revoke', 'staff.role_change', 'staff.remove']) assert.ok(auditLog.includes(a), a);

  // phone invite matched via profile phone
  const pinv = (await call('POST', `${b}/invites`, { contact: '+91 98765 43210', role: 'staff' })).json();
  assert.equal(pinv.contact, '9876543210');
  const pu = await reg('phone@x.com');
  const ph = { authorization: 'Bearer ' + pu.access_token };
  assert.equal((await call('POST', '/v1/staff/accept', { token: pinv.accept_token }, ph)).statusCode, 403); // no phone set
  assert.equal((await call('PATCH', '/v1/me', { phone: '9876543210' }, ph)).statusCode, 200);
  assert.equal((await call('POST', '/v1/staff/accept', { token: pinv.accept_token }, ph)).statusCode, 200);
});
