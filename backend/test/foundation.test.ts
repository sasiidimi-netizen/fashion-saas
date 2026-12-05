import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

async function setup() {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40) });
  const reg = async (email: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email, password: 'correct-horse-9' } })).json();
  const call = (tok: string, method: any, url: string, payload?: any) =>
    app.inject({ method, url, payload, headers: { authorization: 'Bearer ' + tok } });
  return { app, reg, call, db };
}

test('unauthenticated requests are rejected', async () => {
  const { app } = await setup();
  assert.equal((await app.inject({ method: 'GET', url: '/v1/stores' })).statusCode, 401);
});

test('tenant isolation: seller B cannot see or read seller A store', async () => {
  const { reg, call } = await setup();
  const a = await reg('a@x.com'), b = await reg('b@x.com');
  const s = (await call(a.access_token, 'POST', '/v1/stores', { name: 'Alpha', slug: 'alpha' })).json();
  assert.equal((await call(a.access_token, 'GET', `/v1/stores/${s.id}`)).statusCode, 200);
  assert.equal((await call(b.access_token, 'GET', `/v1/stores/${s.id}`)).statusCode, 404);
  assert.equal((await call(b.access_token, 'GET', `/v1/stores/${s.id}/audit`)).statusCode, 404);
  assert.deepEqual((await call(b.access_token, 'GET', '/v1/stores')).json().stores, []);
});

test('slug uniqueness, refresh rotation and replay rejection', async () => {
  const { app, reg, call, db } = await setup();
  const a = await reg('a@x.com');
  await call(a.access_token, 'POST', '/v1/stores', { name: 'Alpha', slug: 'alpha' });
  assert.equal((await call(a.access_token, 'POST', '/v1/stores', { name: 'Again', slug: 'alpha' })).statusCode, 409);
  const r1 = await app.inject({ method: 'POST', url: '/v1/auth/refresh', payload: { refresh_token: a.refresh_token } });
  assert.equal(r1.statusCode, 200);
  // a second refresh with the same token right away is allowed (two screens refreshing at once)...
  const twin = await app.inject({ method: 'POST', url: '/v1/auth/refresh', payload: { refresh_token: a.refresh_token } });
  assert.equal(twin.statusCode, 200);
  assert.notEqual(twin.json().refresh_token, r1.json().refresh_token);
  // ...but not after 20 seconds
  await db.query("update refresh_tokens set rotated_at=now()-interval '1 minute'");
  const replay = await app.inject({ method: 'POST', url: '/v1/auth/refresh', payload: { refresh_token: a.refresh_token } });
  assert.equal(replay.statusCode, 401);
});

test('bad login and weak password rejected; audit written for owner', async () => {
  const { app, reg, call } = await setup();
  const a = await reg('a@x.com');
  assert.equal((await app.inject({ method: 'POST', url: '/v1/auth/login', payload: { email: 'a@x.com', password: 'wrong-wrong-1' } })).statusCode, 401);
  assert.equal((await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'c@x.com', password: 'short' } })).statusCode, 400);
  const s = (await call(a.access_token, 'POST', '/v1/stores', { name: 'Alpha', slug: 'alpha' })).json();
  const au = (await call(a.access_token, 'GET', `/v1/stores/${s.id}/audit`)).json();
  assert.equal(au.entries[0].action, 'store.create');
});
