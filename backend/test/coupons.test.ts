import test from 'node:test';
import assert from 'node:assert/strict';
import { openTestDb } from './util.js';
import { buildApp } from '../src/app.js';
import { evaluateCoupon } from '../src/coupons.js';

const line = (price: number, qty: number, product_id = 'p1', category_id: string | null = null) => ({ id: 'v', price, qty, product_id, category_id });
const base = { active: true, starts_at: null, ends_at: null, total_cap: null, redeemed: 0, min_order_paise: 0, product_ids: [], category_ids: [], max_discount_paise: null, kind: 'percent', value: 10 };

test('coupon maths: percent, cap, fixed, free shipping, restrictions, window, min order', () => {
  assert.equal(evaluateCoupon(base, [line(10000, 3)], 5000).discount, 3000);
  assert.equal(evaluateCoupon({ ...base, value: 33 }, [line(1999, 1)], 0).discount, 659); // rounds down, never up
  assert.equal(evaluateCoupon({ ...base, value: 50, max_discount_paise: 1000 }, [line(10000, 1)], 0).discount, 1000);
  assert.equal(evaluateCoupon({ ...base, kind: 'fixed', value: 99999 }, [line(5000, 1)], 0).discount, 5000); // never more than the items
  assert.equal(evaluateCoupon({ ...base, kind: 'free_shipping', value: 0 }, [line(5000, 1)], 6000).discount, 6000);
  assert.throws(() => evaluateCoupon({ ...base, kind: 'free_shipping' }, [line(5000, 1)], 0), /no_shipping/);
  assert.equal(evaluateCoupon({ ...base, product_ids: ['p2'] }, [line(10000, 1, 'p1'), line(20000, 1, 'p2')], 0).discount, 2000); // only p2
  assert.equal(evaluateCoupon({ ...base, category_ids: ['c9'] }, [line(10000, 1, 'p1', 'c9'), line(20000, 1, 'p2')], 0).discount, 1000);
  assert.throws(() => evaluateCoupon({ ...base, product_ids: ['zz'] }, [line(10000, 1)], 0), /not_applicable/);
  assert.throws(() => evaluateCoupon({ ...base, min_order_paise: 20000 }, [line(10000, 1)], 0), /min_order/);
  const now = new Date('2026-06-01T00:00:00Z');
  assert.throws(() => evaluateCoupon({ ...base, starts_at: '2026-07-01T00:00:00Z' }, [line(10000, 1)], 0, now), /not_started/);
  assert.throws(() => evaluateCoupon({ ...base, ends_at: '2026-05-01T00:00:00Z' }, [line(10000, 1)], 0, now), /expired/);
  assert.throws(() => evaluateCoupon({ ...base, total_cap: 2, redeemed: 2 }, [line(10000, 1)], 0), /used_up/);
  assert.throws(() => evaluateCoupon({ ...base, active: false }, [line(10000, 1)], 0), /inactive/);
  // 5.13: collection restrictions
  assert.equal(evaluateCoupon({ ...base, collection_ids: ['col1'] }, [{ ...line(10000, 1), collection_ids: ['col1'] }, { ...line(20000, 1, 'p2'), collection_ids: ['col2'] }], 0).discount, 1000);
  assert.throws(() => evaluateCoupon({ ...base, collection_ids: ['col9'] }, [{ ...line(10000, 1), collection_ids: ['col1'] }], 0), /not_applicable/);
  assert.throws(() => evaluateCoupon({ ...base, collection_ids: ['col9'] }, [line(10000, 1)], 0), /not_applicable/); // no collection data = not eligible
});

test('coupons end to end: create, quote, order, caps under concurrency, per-customer, release on cancel, usage report', async () => {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), paymentSecret: 's'.repeat(32), paymentSimulator: true });
  const tok = async (e: string) => (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: e, password: 'correct-horse-9' } })).json().access_token;
  const h = { authorization: 'Bearer ' + (await tok('c@x.com')) };
  const call = (method: any, url: string, payload?: any, headers: any = h) => app.inject({ method, url, payload, headers });
  const s = (await call('POST', '/v1/stores', { name: 'Cp', slug: 'cpn' })).json(); const b = `/v1/stores/${s.id}`;
  await call('PATCH', `${b}/settings`, { status: 'published', shipping_flat_paise: 6000 });
  const p = (await call('POST', `${b}/products`, { title: 'Kurta', price_paise: 100000, status: 'active' })).json();
  const v = (await call('POST', `${b}/products/${p.id}/variants`, { sku: 'K1', size: 'M', colour: '', initial_stock: 50 })).json();
  const quote = (payload: object) => call('POST', '/public/cpn/quote', { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'online', ...payload }, {});
  const place = (key: string, phone: string, code?: string) => call('POST', '/public/cpn/orders', { items: [{ variant_id: v.id, qty: 1 }], payment_method: 'cod', coupon_code: code,
    customer: { name: 'A', phone }, address: { line1: '12 MG Road', city: 'Kochi', state: 'Kerala', pincode: '682001' } }, { 'idempotency-key': key });
  // validation and roles
  assert.equal((await call('POST', `${b}/coupons`, { code: 'X', kind: 'percent', value: 10 })).statusCode, 400);
  assert.equal((await call('POST', `${b}/coupons`, { code: 'BAD', kind: 'percent', value: 150 })).statusCode, 400);
  assert.equal((await call('POST', `${b}/coupons`, { code: 'BAD', kind: 'percent', value: 10, starts_at: '2026-02-01T00:00:00Z', ends_at: '2026-01-01T00:00:00Z' })).statusCode, 400);
  const mk = async (o: object) => { const r = await call('POST', `${b}/coupons`, o); assert.equal(r.statusCode, 201, r.body); return r.json().id as string; };
  const welcome = await mk({ code: 'welcome10', kind: 'percent', value: 10, total_cap: 3 });
  assert.equal((await call('POST', `${b}/coupons`, { code: 'WELCOME10', kind: 'fixed', value: 100 })).statusCode, 409); // case-insensitive duplicate
  // quote shows exact breakdown, code is case-insensitive, unknown code is explained
  let q = (await quote({ coupon_code: 'Welcome10' })).json(); assert.equal(q.discount_paise, 10000); assert.equal(q.total_paise, 100000 - 10000 + 6000);
  assert.equal((await quote({ coupon_code: 'NOPE' })).json().reason, 'unknown');
  // concurrency: cap of 3, ten buyers at once
  const phones = Array.from({ length: 10 }, (_, i) => '98765432' + String(10 + i));
  const rs = await Promise.all(phones.map((ph, i) => place('conc-key-' + i, ph, 'WELCOME10')));
  const okc = rs.filter((r) => r.statusCode === 201).length;
  assert.equal(okc, 3, rs.map((r) => r.statusCode).join(','));
  assert.equal(Number((await db.query<any>('select redeemed from coupons where id=$1', [welcome])).rows[0].redeemed), 3);
  assert.equal((await quote({ coupon_code: 'WELCOME10' })).json().reason, 'used_up');
  // orders that lost the race reserved nothing
  assert.equal(Number((await db.query<any>('select reserved from variants where id=$1', [v.id])).rows[0].reserved), 3);
  // cancel releases the redemption
  const won = rs.find((r) => r.statusCode === 201)!.json();
  assert.equal(Number((await db.query<any>('select discount_paise from orders where id=$1', [won.id])).rows[0].discount_paise), 10000);
  for (const to of ['cancelled']) assert.equal((await call('POST', `${b}/orders/${won.id}/transition`, { to })).statusCode, 200);
  assert.equal(Number((await db.query<any>('select redeemed from coupons where id=$1', [welcome])).rows[0].redeemed), 2);
  // per-customer limit
  await mk({ code: 'ONCE', kind: 'fixed', value: 5000, per_customer_limit: 1 });
  assert.equal((await place('once-key-1', '9000000001', 'ONCE')).statusCode, 201);
  const again = await place('once-key-2', '9000000001', 'ONCE'); assert.equal(again.statusCode, 422); assert.equal(again.json().reason, 'per_customer');
  assert.equal((await place('once-key-3', '9000000002', 'ONCE')).statusCode, 201);
  // auto-apply picks the best rule when no code is typed; free shipping works
  await mk({ code: 'AUTO5', kind: 'percent', value: 5, auto_apply: true });
  await mk({ code: 'FREESHIP', kind: 'free_shipping', auto_apply: true, min_order_paise: 90000 });
  q = (await quote({})).json(); assert.equal(q.coupon.code, 'FREESHIP'); assert.equal(q.discount_paise, 6000); assert.equal(q.coupon.auto, true); // 6000 beats 5% of 100000
  await call('PATCH', `${b}/coupons/${(await call('GET', `${b}/coupons`)).json().coupons.find((c: any) => c.code === 'FREESHIP').id}`, { active: false });
  q = (await quote({})).json(); assert.equal(q.coupon.code, 'AUTO5'); assert.equal(q.discount_paise, 5000);
  // usage report and role guard
  const u = (await call('GET', `${b}/coupons/${welcome}/usage`)).json(); assert.equal(u.redemptions.length, 2); assert.equal(u.total_discount_paise, 20000);
  const other = { authorization: 'Bearer ' + (await tok('o@x.com')) };
  assert.equal((await call('GET', `${b}/coupons`, undefined, other)).statusCode, 404);
  assert.equal((await call('PATCH', `${b}/coupons/${welcome}`, { active: false })).statusCode, 200);
  assert.equal((await quote({ coupon_code: 'WELCOME10' })).json().reason, 'inactive');
});
