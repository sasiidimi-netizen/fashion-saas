import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { randomUUID } from 'node:crypto';
import type { Db } from './db.js';
import { notify, customerMessage } from './notifications.js';
import type { PaymentProvider } from './payments.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;
class Fail extends Error { constructor(public code: number, public body: object) { super('fail'); } }

// Return/exchange lifecycle, validated on the server. Each step records actor, time and note.
export const RETURN_TRANSITIONS: Record<string, string[]> = {
  requested: ['approved', 'rejected', 'cancelled'], approved: ['received', 'rejected', 'cancelled'],
  received: ['inspected'], inspected: ['refund_pending', 'exchange_processing', 'rejected'],
  refund_pending: ['refunded'], refunded: ['completed'], exchange_processing: ['completed'],
  rejected: [], completed: [], cancelled: [],
};
const ACTIVE = `('requested','approved','received','inspected','refund_pending','refunded','exchange_processing','completed')`;
export const REASONS = ['size_too_small', 'size_too_big', 'defective', 'wrong_item', 'not_as_described', 'changed_mind', 'other'] as const;

const phoneOf = (p: string) => p.replace(/\D/g, '').slice(-10);
const attempts = new Map<string, { n: number; at: number }>();
const blocked = (key: string) => { const a = attempts.get(key); return !!a && Date.now() - a.at < 3_600_000 && a.n >= 10; };
function failed(key: string) { const a = attempts.get(key); if (!a || Date.now() - a.at > 3_600_000) attempts.set(key, { n: 1, at: Date.now() }); else a.n++; }

export const returnSettingsSchema = z.object({
  returns_enabled: z.boolean(), exchanges_enabled: z.boolean(), return_days: z.number().int().min(0).max(90),
  return_conditions: z.string().max(1000), non_returnable_note: z.string().max(1000), return_shipping: z.enum(['customer', 'seller']),
}).partial();

export async function returnEligibility(db: Db, store: any, orderId: string) {
  const o = (await db.query<any>('select * from orders where id=$1 and store_id=$2', [orderId, store.id])).rows[0];
  if (!o) return null;
  const ev = (await db.query<any>("select min(at) as at from order_events where order_id=$1 and to_status='delivered'", [orderId])).rows[0];
  const delivered = o.status === 'delivered' && ev?.at ? new Date(ev.at) : null;
  const deadline = delivered ? new Date(delivered.getTime() + store.return_days * 86_400_000) : null;
  let reason: string | null = null;
  if (!store.returns_enabled && !store.exchanges_enabled) reason = 'This store does not accept returns or exchanges.';
  else if (o.status !== 'delivered') reason = 'Returns open after the order is delivered.';
  else if (deadline && deadline.getTime() < Date.now()) reason = `The ${store.return_days}-day return window has ended.`;
  const items = (await db.query<any>(`select oi.id,oi.title,oi.size,oi.colour,oi.qty,oi.unit_price_paise,oi.variant_id,v.product_id,p.returnable,
      oi.qty - coalesce((select sum(ri.qty) from return_items ri join returns r on r.id=ri.return_id where ri.order_item_id=oi.id and r.status in ${ACTIVE}),0)::int as available
      from order_items oi join variants v on v.id=oi.variant_id join products p on p.id=v.product_id where oi.order_id=$1 order by oi.id`, [orderId])).rows;
  return { order: o, delivered, deadline, reason, items };
}

export function registerReturns(app: FastifyInstance, db: Db, audit: Audit, provider: PaymentProvider) {
  const P = '/v1/stores/:storeId';
  const cols = 'returns_enabled,exchanges_enabled,return_days,return_conditions,non_returnable_note,return_shipping';
  const manager = (r: any) => ['owner', 'manager'].includes(r.role);

  app.get(`${P}/return-settings`, async (req) => (await db.query(`select ${cols} from stores where id=$1`, [(req.params as any).storeId])).rows[0]);
  app.patch(`${P}/return-settings`, async (req, reply) => {
    const r = req as any;
    if (!manager(r)) return reply.code(403).send({ error: 'forbidden' });
    const b = returnSettingsSchema.safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const d = b.data as Record<string, unknown>, keys = Object.keys(d);
    if (keys.length) await db.query(`update stores set ${keys.map((k, i) => `${k}=$${i + 1}`).join(',')} where id=$${keys.length + 1}`, [...keys.map((k) => d[k]), r.params.storeId]); // keys from zod schema
    await audit(r.params.storeId, r.userId, 'store.return_settings', 'store', r.params.storeId, { fields: keys });
    return { ok: true };
  });
  app.patch(`${P}/products/:pid/returnable`, async (req, reply) => {
    const r = req as any;
    if (!manager(r)) return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ returnable: z.boolean() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const u = await db.query('update products set returnable=$1 where id=$2 and store_id=$3 returning id', [b.data.returnable, r.params.pid, r.params.storeId]);
    return u.rows.length ? { ok: true } : reply.code(404).send({ error: 'not_found' });
  });

  // ---- customer side: verified with order id (unguessable) plus the phone number on the order
  async function verified(slug: string, orderId: string, phone: string) {
    const s = (await db.query<any>("select * from stores where slug=$1 and status='published'", [slug])).rows[0];
    if (!s) return { code: 404, body: { error: 'not_found' } } as const;
    if (blocked(orderId)) return { code: 429, body: { error: 'too_many_attempts' } } as const;
    const e = await returnEligibility(db, s, orderId);
    if (!e || phoneOf(e.order.customer_phone) !== phoneOf(phone) || phoneOf(phone).length !== 10) { failed(orderId); return { code: 403, body: { error: 'verification_failed' } } as const; }
    return { s, e } as const;
  }
  app.post('/public/:slug/returns/lookup', async (req, reply) => {
    const b = z.object({ order_id: z.string().max(60), phone: z.string().max(20) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const v: any = await verified((req.params as any).slug, b.data.order_id, b.data.phone);
    if ('code' in v) return reply.code(v.code).send(v.body);
    const { s, e } = v;
    const prior = (await db.query('select id,number,kind,status,created_at from returns where order_id=$1 order by number', [e.order.id])).rows;
    const alts = (await db.query<any>(`select v.id,v.product_id,v.size,v.colour,(v.on_hand-v.reserved) as stock from variants v where v.product_id = any($1::text[])`, [e.items.map((i: any) => i.product_id)])).rows;
    return { order_number: e.order.number, eligible: !e.reason, reason: e.reason, deadline: e.deadline, returns_enabled: s.returns_enabled, exchanges_enabled: s.exchanges_enabled,
      return_shipping: s.return_shipping, conditions: s.return_conditions, non_returnable_note: s.non_returnable_note,
      items: e.items.map((i: any) => ({ id: String(i.id), title: i.title, size: i.size, colour: i.colour, available: i.returnable ? i.available : 0, returnable: i.returnable, product_id: i.product_id, unit_price_paise: i.unit_price_paise })),
      sizes: alts.map((a: any) => ({ id: a.id, product_id: a.product_id, size: a.size, colour: a.colour, in_stock: Number(a.stock) > 0 })), returns: prior };
  });
  app.post('/public/:slug/returns', async (req, reply) => {
    const b = z.object({ order_id: z.string().max(60), phone: z.string().max(20), kind: z.enum(['return', 'exchange']), reason: z.enum(REASONS), description: z.string().max(1000).default(''),
      items: z.array(z.object({ order_item_id: z.coerce.number().int().positive(), qty: z.number().int().positive().max(50), exchange_variant_id: z.string().max(60).optional() })).min(1).max(30) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const v: any = await verified((req.params as any).slug, b.data.order_id, b.data.phone);
    if ('code' in v) return reply.code(v.code).send(v.body);
    const { s, e } = v;
    if (e.reason) return reply.code(422).send({ error: 'not_eligible', message: e.reason });
    if (b.data.kind === 'return' && !s.returns_enabled) return reply.code(422).send({ error: 'returns_off' });
    if (b.data.kind === 'exchange' && !s.exchanges_enabled) return reply.code(422).send({ error: 'exchanges_off' });
    const seen = new Set<number>();
    for (const it of b.data.items) {
      const row = e.items.find((x: any) => Number(x.id) === it.order_item_id);
      if (!row || seen.has(it.order_item_id)) return reply.code(422).send({ error: 'bad_item' });
      seen.add(it.order_item_id);
      if (!row.returnable) return reply.code(422).send({ error: 'not_returnable', item: row.title });
      if (it.qty > row.available) return reply.code(422).send({ error: 'qty_too_high', item: row.title, available: row.available });
      if (b.data.kind === 'exchange') {
        if (!it.exchange_variant_id) return reply.code(422).send({ error: 'exchange_variant_required' });
        const nv = (await db.query<any>('select product_id,(on_hand-reserved) as stock from variants where id=$1 and store_id=$2', [it.exchange_variant_id, s.id])).rows[0];
        if (!nv || nv.product_id !== row.product_id) return reply.code(422).send({ error: 'bad_exchange_variant' });
        if (Number(nv.stock) < it.qty) return reply.code(409).send({ error: 'exchange_out_of_stock', item: row.title });
      }
    }
    const id = randomUUID();
    let number = 0;
    try {
      await db.transaction(async (tx) => {
        number = Number((await tx.query<any>('select coalesce(max(number),0)+1 as n from returns where store_id=$1', [s.id])).rows[0].n);
        // re-check availability inside the transaction so two requests cannot both claim the same units
        for (const it of b.data.items) {
          const a = (await tx.query<any>(`select oi.qty - coalesce((select sum(ri.qty) from return_items ri join returns r on r.id=ri.return_id where ri.order_item_id=oi.id and r.status in ${ACTIVE}),0)::int as available from order_items oi where oi.id=$1 for update`, [it.order_item_id])).rows[0];
          if (!a || a.available < it.qty) throw new Fail(422, { error: 'qty_too_high' });
        }
        await tx.query('insert into returns(id,store_id,order_id,number,kind,reason,description) values($1,$2,$3,$4,$5,$6,$7)', [id, s.id, e.order.id, number, b.data.kind, b.data.reason, b.data.description]);
        for (const it of b.data.items) await tx.query('insert into return_items(return_id,order_item_id,qty,exchange_variant_id) values($1,$2,$3,$4)', [id, it.order_item_id, it.qty, it.exchange_variant_id ?? null]);
        await tx.query("insert into return_events(return_id,store_id,from_status,to_status,actor_type,note) values($1,$2,null,'requested','customer',$3)", [id, s.id, b.data.reason]);
      });
    } catch (x) { if (x instanceof Fail) return reply.code(x.code).send(x.body); throw x; }
    await audit(s.id, null, 'return.request', 'return', id, { number, kind: b.data.kind });
    await notify(db, s.id, 'return_update', `New ${b.data.kind} request #${number}`, b.data.reason ?? '', 'return', id);
    return reply.code(201).send({ id, number, status: 'requested' });
  });
  app.get('/public/:slug/returns/:id', async (req, reply) => {
    const s = (await db.query<any>("select id,name from stores where slug=$1 and status='published'", [(req.params as any).slug])).rows[0];
    const r = s && (await db.query<any>('select id,number,kind,status,reason,refund_paise,created_at from returns where id=$1 and store_id=$2', [(req.params as any).id, s.id])).rows[0];
    if (!r) return reply.code(404).send({ error: 'not_found' });
    const ev = (await db.query('select to_status,actor_type,note,at from return_events where return_id=$1 order by id', [r.id])).rows;
    return { ...r, events: ev.map((x: any) => ({ ...x, note: x.actor_type === 'seller' ? x.note : '' })) };
  });

  // ---- seller side
  app.get(`${P}/returns`, async (req) => {
    const q = z.object({ status: z.string().max(30).optional() }).parse(req.query);
    const rows = (await db.query(`select r.id,r.number,r.kind,r.status,r.reason,r.created_at,o.number as order_number,o.customer_name,
      (select coalesce(sum(qty),0) from return_items ri where ri.return_id=r.id)::int as item_count
      from returns r join orders o on o.id=r.order_id where r.store_id=$1 and ($2::text is null or r.status=$2) order by r.created_at desc limit 200`, [(req.params as any).storeId, q.status ?? null])).rows;
    return { returns: rows };
  });
  app.get(`${P}/returns/:id`, async (req, reply) => {
    const p = req.params as any;
    const r = (await db.query<any>('select r.*,o.number as order_number,o.customer_name,o.customer_phone,o.payment_method,o.payment_status from returns r join orders o on o.id=r.order_id where r.id=$1 and r.store_id=$2', [p.id, p.storeId])).rows[0];
    if (!r) return reply.code(404).send({ error: 'not_found' });
    const items = (await db.query(`select ri.qty,ri.exchange_variant_id,oi.title,oi.size,oi.colour,oi.unit_price_paise,(select size||' / '||colour from variants where id=ri.exchange_variant_id) as exchange_to from return_items ri join order_items oi on oi.id=ri.order_item_id where ri.return_id=$1 order by ri.id`, [r.id])).rows;
    const events = (await db.query('select from_status,to_status,actor_type,note,at from return_events where return_id=$1 order by id', [r.id])).rows;
    const ord = (await db.query<any>('select subtotal_paise,discount_paise from orders where id=$1', [r.order_id])).rows[0];
    const value = Math.floor(items.reduce((t: number, i: any) => t + Number(i.unit_price_paise) * i.qty, 0) * (Number(ord.subtotal_paise) - Number(ord.discount_paise)) / Number(ord.subtotal_paise));
    return { ...r, items, events, items_value_paise: value, next: RETURN_TRANSITIONS[r.status] };
  });
  app.post(`${P}/returns/:id/transition`, async (req, reply) => {
    const r = req as any; const sid = r.params.storeId, id = r.params.id;
    if (!manager(r)) return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ to: z.enum(['approved', 'rejected', 'received', 'inspected', 'refund_pending', 'refunded', 'exchange_processing', 'completed', 'cancelled']),
      note: z.string().max(500).default(''), restock: z.boolean().optional(), refund_paise: z.number().int().positive().optional() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    try {
      const out = await db.transaction(async (tx) => {
        const cur = (await tx.query<any>('select * from returns where id=$1 and store_id=$2 for update', [id, sid])).rows[0];
        if (!cur) throw new Fail(404, { error: 'not_found' });
        if (!RETURN_TRANSITIONS[cur.status].includes(b.data.to)) throw new Fail(409, { error: 'illegal_transition', from: cur.status, to: b.data.to });
        if (b.data.to === 'rejected' && !b.data.note.trim()) throw new Fail(422, { error: 'note_required' });
        const its = (await tx.query<any>('select ri.qty,ri.exchange_variant_id,oi.variant_id,oi.unit_price_paise from return_items ri join order_items oi on oi.id=ri.order_item_id where ri.return_id=$1', [id])).rows;
        const ord = (await tx.query<any>('select subtotal_paise,discount_paise from orders where id=$1', [cur.order_id])).rows[0];
        // a coupon discount is shared across the items, so refunds are worth what the customer actually paid for them
        const value = Math.floor(its.reduce((t: number, i: any) => t + Number(i.unit_price_paise) * i.qty, 0) * (Number(ord.subtotal_paise) - Number(ord.discount_paise)) / Number(ord.subtotal_paise));
        const sets: string[] = ['status=$1', 'updated_at=now()']; const vals: unknown[] = [b.data.to];
        if (b.data.to === 'inspected') {
          const restock = b.data.restock ?? true;
          sets.push(`restock=$${vals.push(restock) }`);
          if (restock) for (const i of its) {
            const s = (await tx.query<any>('update variants set on_hand=on_hand+$1 where id=$2 and store_id=$3 returning on_hand', [i.qty, i.variant_id, sid])).rows[0];
            await tx.query("insert into stock_ledger(store_id,variant_id,delta,reason,balance_after,actor_id,note) values($1,$2,$3,'return',$4,$5,$6)", [sid, i.variant_id, i.qty, s.on_hand, r.userId, 'return #' + cur.number]);
          }
        }
        if (b.data.to === 'refund_pending' && cur.kind !== 'return') throw new Fail(422, { error: 'exchange_has_no_refund' });
        if (b.data.to === 'exchange_processing' && cur.kind !== 'exchange') throw new Fail(422, { error: 'not_an_exchange' });
        if (b.data.to === 'refund_pending') {
          const amt = b.data.refund_paise ?? value;
          if (amt > value) throw new Fail(422, { error: 'exceeds_items_value', max_paise: value });
          sets.push(`refund_paise=$${vals.push(amt)}`);
        }
        if (b.data.to === 'refunded') {
          const o = (await tx.query<any>('select payment_method from orders where id=$1', [cur.order_id])).rows[0];
          const p = (await tx.query<any>("select * from payments where order_id=$1 and status='paid' for update", [cur.order_id])).rows[0];
          let method = 'manual';
          if (o.payment_method === 'online' && p) {
            const left = Number(p.amount_paise) - Number(p.refunded_paise);
            if (Number(cur.refund_paise) > left) throw new Fail(422, { error: 'exceeds_paid', refundable_paise: left });
            const rf = provider.refund({ provider_ref: p.provider_ref, amount_paise: Number(cur.refund_paise) });
            await tx.query('insert into refunds(id,store_id,payment_id,amount_paise,provider_ref,reason,actor_id) values($1,$2,$3,$4,$5,$6,$7)', [randomUUID(), sid, p.id, cur.refund_paise, rf.provider_ref, 'return #' + cur.number, r.userId]);
            await tx.query('update payments set refunded_paise=refunded_paise+$1 where id=$2', [cur.refund_paise, p.id]);
            if (Number(cur.refund_paise) === left) await tx.query("update orders set payment_status='refunded' where id=$1", [cur.order_id]);
            method = 'original_payment';
          }
          sets.push(`refund_method=$${vals.push(method)}`);
        }
        if (b.data.to === 'exchange_processing') {
          for (const i of its) {
            const s = (await tx.query<any>('update variants set on_hand=on_hand-$1 where id=$2 and store_id=$3 and on_hand-reserved>=$1 returning on_hand', [i.qty, i.exchange_variant_id, sid])).rows[0];
            if (!s) throw new Fail(409, { error: 'insufficient_stock' });
            await tx.query("insert into stock_ledger(store_id,variant_id,delta,reason,balance_after,actor_id,note) values($1,$2,$3,'exchange',$4,$5,$6)", [sid, i.exchange_variant_id, -i.qty, s.on_hand, r.userId, 'exchange #' + cur.number]);
          }
        }
        await tx.query(`update returns set ${sets.join(',')} where id=$${vals.push(id)}`, vals); // column names are fixed strings above
        await tx.query("insert into return_events(return_id,store_id,from_status,to_status,actor_type,actor_id,note) values($1,$2,$3,$4,'seller',$5,$6)", [id, sid, cur.status, b.data.to, r.userId, b.data.note]);
        return { id, from: cur.status, to: b.data.to };
      });
      await audit(sid, r.userId, 'return.transition', 'return', id, out);
      const ro = (await db.query<any>('select o.number, o.customer_phone, o.store_id from returns rt join orders o on o.id=rt.order_id where rt.id=$1', [id])).rows[0];
      if (ro) {
        const sn = (await db.query<any>('select name from stores where id=$1', [sid])).rows[0]?.name ?? '';
        await customerMessage(db, sid, ro.customer_phone, 'return_status', { store: sn, number: ro.number, status: b.data.to });
      }
      return out;
    } catch (e) { if (e instanceof Fail) return reply.code(e.code).send(e.body); throw e; }
  });
}
