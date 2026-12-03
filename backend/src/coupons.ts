import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { randomUUID } from 'node:crypto';
import type { Db, Queryable } from './db.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;
export class CouponError extends Error { constructor(public reason: string, public text: string) { super(reason); } }

export interface PriceLine { id: string; price: number; qty: number; product_id: string; category_id: string | null; collection_ids?: string[] }

/** Pure discount maths. The same function prices the quote and the order, so they cannot disagree. */
export function evaluateCoupon(c: any, lines: PriceLine[], shipping: number, now = new Date()): { discount: number } {
  if (!c.active) throw new CouponError('inactive', 'This code is not active.');
  if (c.starts_at && new Date(c.starts_at) > now) throw new CouponError('not_started', 'This code is not valid yet.');
  if (c.ends_at && new Date(c.ends_at) < now) throw new CouponError('expired', 'This code has expired.');
  if (c.total_cap != null && c.redeemed >= c.total_cap) throw new CouponError('used_up', 'This code has been fully used.');
  const subtotal = lines.reduce((t, l) => t + l.price * l.qty, 0);
  if (subtotal < Number(c.min_order_paise)) throw new CouponError('min_order', `Add items worth ₹${Math.ceil((Number(c.min_order_paise) - subtotal) / 100)} more to use this code.`);
  const collectionIds: string[] = c.collection_ids ?? [];
  const restricted = c.product_ids.length > 0 || c.category_ids.length > 0 || collectionIds.length > 0;
  const eligible = lines.filter((l) => !restricted || c.product_ids.includes(l.product_id) || (l.category_id && c.category_ids.includes(l.category_id))
    || (l.collection_ids ?? []).some((x) => collectionIds.includes(x)));
  const base = eligible.reduce((t, l) => t + l.price * l.qty, 0);
  if (base <= 0) throw new CouponError('not_applicable', 'This code does not apply to the items in your cart.');
  let d = 0;
  if (c.kind === 'percent') { d = Math.floor((base * Number(c.value)) / 100); if (c.max_discount_paise != null) d = Math.min(d, Number(c.max_discount_paise)); }
  else if (c.kind === 'fixed') d = Math.min(Number(c.value), base);
  else { if (shipping <= 0) throw new CouponError('no_shipping', 'Shipping is already free.'); d = shipping; }
  return { discount: d };
}

/** Finds the coupon to apply: the entered code, else the best auto-apply rule. One coupon per order (no stacking). */
export async function resolveCoupon(q: Queryable, storeId: string, code: string | null | undefined, lines: PriceLine[], shipping: number, phone?: string | null) {
  if (code) {
    const c = (await q.query<any>('select * from coupons where store_id=$1 and code=$2', [storeId, code.trim().toUpperCase()])).rows[0];
    if (!c) throw new CouponError('unknown', 'This code is not valid.');
    const { discount } = evaluateCoupon(c, lines, shipping);
    if (phone) await checkPerCustomer(q, c, phone);
    return { coupon: c, discount };
  }
  const autos = (await q.query<any>('select * from coupons where store_id=$1 and auto_apply and active', [storeId])).rows;
  let best: { coupon: any; discount: number } | null = null;
  for (const c of autos) {
    try {
      const { discount } = evaluateCoupon(c, lines, shipping);
      if (phone) await checkPerCustomer(q, c, phone);
      if (!best || discount > best.discount) best = { coupon: c, discount };
    } catch (e) { if (!(e instanceof CouponError)) throw e; }
  }
  return best;
}
async function checkPerCustomer(q: Queryable, c: any, phone: string) {
  if (c.per_customer_limit == null) return;
  const n = Number((await q.query<any>('select count(*) as n from coupon_redemptions where coupon_id=$1 and customer_phone=$2', [c.id, phone])).rows[0].n);
  if (n >= c.per_customer_limit) throw new CouponError('per_customer', 'You have already used this code the allowed number of times.');
}

/** Called inside the order transaction. The conditional UPDATE serialises redemptions per coupon, so the cap cannot be exceeded. */
export async function redeemCoupon(tx: Queryable, c: any, orderId: string, storeId: string, phone: string, amount: number) {
  const u = await tx.query('update coupons set redeemed=redeemed+1 where id=$1 and active and (total_cap is null or redeemed<total_cap) returning id', [c.id]);
  if (!u.rows.length) throw new CouponError('used_up', 'This code has been fully used.');
  await checkPerCustomer(tx, c, phone);
  await tx.query('insert into coupon_redemptions(coupon_id,store_id,order_id,customer_phone,amount_paise) values($1,$2,$3,$4,$5)', [c.id, storeId, orderId, phone, amount]);
}
/** Cancelled or failed orders give the redemption back. */
export async function releaseCoupon(tx: Queryable, orderId: string) {
  const r = (await tx.query<any>('delete from coupon_redemptions where order_id=$1 returning coupon_id', [orderId])).rows[0];
  if (r) await tx.query('update coupons set redeemed=greatest(redeemed-1,0) where id=$1', [r.coupon_id]);
}

const money = z.number().int().min(0).max(100_000_000);
const base = z.object({
  code: z.string().min(3).max(24).regex(/^[A-Za-z0-9_-]+$/).transform((s) => s.toUpperCase()),
  kind: z.enum(['percent', 'fixed', 'free_shipping']), value: z.number().int().min(0).max(100_000_000).default(0),
  max_discount_paise: money.positive().nullable().optional(), min_order_paise: money.default(0),
  starts_at: z.string().datetime({ offset: true }).nullable().optional(), ends_at: z.string().datetime({ offset: true }).nullable().optional(),
  per_customer_limit: z.number().int().min(1).max(1000).nullable().optional(), total_cap: z.number().int().min(1).max(10_000_000).nullable().optional(),
  product_ids: z.array(z.string().max(60)).max(100).default([]), category_ids: z.array(z.string().max(60)).max(50).default([]), collection_ids: z.array(z.string().max(60)).max(50).default([]),
  auto_apply: z.boolean().default(false), active: z.boolean().default(true),
});
const createSchema = base.superRefine((c, ctx) => {
  if (c.kind === 'percent' && (c.value < 1 || c.value > 100)) ctx.addIssue({ code: 'custom', message: 'percent 1-100', path: ['value'] });
  if (c.kind === 'fixed' && c.value < 1) ctx.addIssue({ code: 'custom', message: 'amount required', path: ['value'] });
  if (c.starts_at && c.ends_at && new Date(c.ends_at) <= new Date(c.starts_at)) ctx.addIssue({ code: 'custom', message: 'end after start', path: ['ends_at'] });
});

export function registerCoupons(app: FastifyInstance, db: Db, audit: Audit) {
  const P = '/v1/stores/:storeId/coupons';
  const manager = (r: any) => ['owner', 'manager'].includes(r.role);
  app.get(P, async (req) => ({ coupons: (await db.query('select * from coupons where store_id=$1 order by created_at desc', [(req.params as any).storeId])).rows }));
  app.post(P, async (req, reply) => {
    const r = req as any;
    if (!manager(r)) return reply.code(403).send({ error: 'forbidden' });
    const b = createSchema.safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const d = b.data, id = randomUUID();
    try {
      await db.query('insert into coupons(id,store_id,code,kind,value,max_discount_paise,min_order_paise,starts_at,ends_at,per_customer_limit,total_cap,product_ids,category_ids,collection_ids,auto_apply,active) values($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16)',
        [id, r.params.storeId, d.code, d.kind, d.kind === 'free_shipping' ? 0 : d.value, d.max_discount_paise ?? null, d.min_order_paise, d.starts_at ?? null, d.ends_at ?? null, d.per_customer_limit ?? null, d.total_cap ?? null, d.product_ids, d.category_ids, d.collection_ids, d.auto_apply, d.active]);
    } catch { return reply.code(409).send({ error: 'code_exists' }); }
    await audit(r.params.storeId, r.userId, 'coupon.create', 'coupon', id, { code: d.code });
    return reply.code(201).send({ id, code: d.code });
  });
  app.patch(`${P}/:id`, async (req, reply) => {
    const r = req as any;
    if (!manager(r)) return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ active: z.boolean(), ends_at: z.string().datetime({ offset: true }).nullable(), total_cap: z.number().int().min(1).nullable(), per_customer_limit: z.number().int().min(1).nullable(), auto_apply: z.boolean(), min_order_paise: money }).partial().safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const d = b.data as Record<string, unknown>, keys = Object.keys(d);
    if (!keys.length) return { ok: true };
    const u = await db.query(`update coupons set ${keys.map((k, i) => `${k}=$${i + 1}`).join(',')} where id=$${keys.length + 1} and store_id=$${keys.length + 2} returning id`, [...keys.map((k) => d[k]), r.params.id, r.params.storeId]); // keys from zod schema
    if (!u.rows.length) return reply.code(404).send({ error: 'not_found' });
    await audit(r.params.storeId, r.userId, 'coupon.update', 'coupon', r.params.id, { fields: keys });
    return { ok: true };
  });
  app.get(`${P}/:id/usage`, async (req, reply) => {
    const p = req.params as any;
    const c = (await db.query<any>('select * from coupons where id=$1 and store_id=$2', [p.id, p.storeId])).rows[0];
    if (!c) return reply.code(404).send({ error: 'not_found' });
    const rows = (await db.query(`select cr.amount_paise,cr.at,cr.customer_phone,o.number as order_number,o.status from coupon_redemptions cr join orders o on o.id=cr.order_id where cr.coupon_id=$1 order by cr.at desc limit 200`, [p.id])).rows;
    return { coupon: c, redemptions: rows, total_discount_paise: rows.reduce((t: number, x: any) => t + Number(x.amount_paise), 0) };
  });
}
