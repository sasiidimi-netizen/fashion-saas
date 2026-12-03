import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';

test('wizard: setup fields save per step and the launch checklist shows only real remaining items', async () => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true });
  const reg = await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'own@x.com', password: 'correct-horse-9' } });
  const h = { authorization: 'Bearer ' + reg.json().access_token };
  const call = (method: any, url: string, payload?: any, headers: any = h) => app.inject({ method, url, payload, headers });
  const s = (await call('POST', '/v1/stores', { name: 'Wiz', slug: 'wizst' })).json();
  const b = `/v1/stores/${s.id}`;

  // save-and-continue-later: each step patches the draft store; progress is stored
  assert.equal((await call('PATCH', `${b}/settings`, { business_category: 'fashion', operating_model: 'made_to_order', wizard_progress: 2 })).statusCode, 200);
  assert.equal((await call('PATCH', `${b}/settings`, { contact_phone: '9876543210', pickup_address: { line1: '14 Temple Road', city: 'Kalpetta', state: 'Kerala', pincode: '673121', phone: '9876543210' }, pickup_confirmed: true, wizard_progress: 3 })).statusCode, 200);
  const detail = (await call('GET', b)).json();
  assert.equal(detail.business_category, 'fashion'); assert.equal(detail.pickup_confirmed, true); assert.equal(detail.wizard_progress, 3);
  assert.equal(detail.pickup_address.city, 'Kalpetta');

  // bad pickup address is rejected with reasons
  assert.equal((await call('PATCH', `${b}/settings`, { pickup_address: { line1: 'x', city: 'c', state: 's', pincode: '1', phone: '2' } })).statusCode, 400);

  // checklist on a half-set-up store: only real remaining items
  let cl = (await call('GET', `${b}/launch-checklist`)).json();
  assert.deepEqual(cl.remaining.map((i: any) => i.key).sort(), ['active_product', 'published', 'return_policy']);
  // finish everything
  const p = (await call('POST', `${b}/products`, { title: 'Kurta', price_paise: 50000, status: 'active' })).json();
  assert.ok(p.id);
  await call('PATCH', `${b}/settings`, { policy_returns: '7-day returns on unworn items.', cod_enabled: true });
  cl = (await call('GET', `${b}/launch-checklist`)).json();
  assert.deepEqual(cl.remaining.map((i: any) => i.key), ['published']);
  await call('PATCH', `${b}/settings`, { status: 'published' });
  cl = (await call('GET', `${b}/launch-checklist`)).json();
  assert.equal(cl.remaining.length, 0);
  assert.ok(cl.items.every((i: any) => i.done));
});
