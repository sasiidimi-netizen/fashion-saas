// Phase 5: abandoned checkouts (list only: nothing is ever sent to shoppers) and
// draft orders (seller builds an order for a customer, then completes it into a
// real order through the normal order pipeline).
import { randomUUID } from 'node:crypto';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { Db } from './db.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;

const items = z.array(z.object({ variant_id: z.string().min(1), qty: z.number().int().min(1).max(20) })).min(1).max(30);
const customer = z.object({ name: z.string().min(1).max(100), phone: z.string().regex(/^[6-9]\d{9}$/), email: z.string().email().optional() }).strict();
const address = z.object({ line1: z.string().min(3).max(200), line2: z.string().max(200).optional(), city: z.string().min(2).max(60), state: z.string().min(2).max(60), pincode: z.string().regex(/^[1-9]\d{5}$/) }).strict();
const draftBody = z.object({ customer, address, items, payment_method: z.enum(['cod', 'online']).default('cod'), note: z.string().max(500).default('') }).strict();
const capture = z.object({ phone: z.string().regex(/^[6-9]\d{9}$/), name: z.string().max(100).default(''), email: z.string().email().optional(), items }).strict();

// Resolve line titles and current prices for display.
async function describe(db: Db, storeId: string, lines: { variant_id: string; qty: number }[]) {
  const out: any[] = []; let total = 0;
  for (const l of lines) {
    const v = (await db.query<any>(`select v.id,v.size,v.colour,p.title,coalesce(v.price_paise,p.price_paise) price from variants v join products p on p.id=v.product_id where v.id=$1 and v.store_id=$2`, [l.variant_id, storeId])).rows[0];
    if (!v) { out.push({ variant_id: l.variant_id, title: 'Item removed', variant: '', qty: l.qty, unit_price_paise: 0 }); continue; }
    total += Number(v.price) * l.qty;
    out.push({ variant_id: v.id, title: v.title, variant: [v.size, v.colour].filter(Boolean).join(' / '), qty: l.qty, unit_price_paise: Number(v.price) });
  }
  return { lines: out, subtotal_paise: total };
}

export function registerDrafts(app: FastifyInstance, db: Db, audit: Audit) {
  // Public: remember a started checkout once the shopper has typed a valid phone.
  app.post('/public/:slug/checkout-capture', async (req, reply) => {
    const s = (await db.query<any>("select id from stores where slug=$1 and status='published'", [(req.params as any).slug])).rows[0];
    if (!s) return reply.code(404).send({ error: 'not_found' });
    const b = capture.safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    for (const l of b.data.items) {
      const ok = (await db.query('select 1 from variants where id=$1 and store_id=$2', [l.variant_id, s.id])).rows[0];
      if (!ok) return reply.code(400).send({ error: 'invalid' });
    }
    await db.query(`insert into checkouts(id,store_id,phone,name,email,items) values($1,$2,$3,$4,$5,$6)
      on conflict(store_id,phone) do update set name=excluded.name, email=excluded.email, items=excluded.items, updated_at=now()`,
      [randomUUID(), s.id, b.data.phone, b.data.name.trim(), b.data.email ?? null, JSON.stringify(b.data.items)]);
    return { ok: true };
  });

  const A = '/v1/stores/:storeId/abandoned-checkouts';
  // Abandoned = idle 30+ minutes and no order from that phone since it started.
  app.get(A, async (req) => {
    const r = req as any, sid = r.params.storeId;
    const rows = (await db.query<any>(
      `select c.id,c.phone,c.name,c.email,c.items,c.created_at,c.updated_at from checkouts c
       where c.store_id=$1 and c.updated_at < now() - interval '30 minutes'
         and not exists (select 1 from orders o where o.store_id=c.store_id and o.customer_phone=c.phone and o.created_at >= c.created_at)
       order by c.updated_at desc limit 100`, [sid])).rows;
    const out = [];
    for (const c of rows) { const d = await describe(db, sid, c.items); out.push({ id: c.id, phone: c.phone, name: c.name, email: c.email, started_at: c.created_at, last_seen_at: c.updated_at, ...d }); }
    return { checkouts: out };
  });
  app.delete(A + '/:cid', async (req, reply) => {
    const r = req as any;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    const res = await db.query('delete from checkouts where id=$1 and store_id=$2', [r.params.cid, r.params.storeId]);
    return res.rowCount ? { ok: true } : reply.code(404).send({ error: 'not_found' });
  });

  const D = '/v1/stores/:storeId/draft-orders';
  const shape = async (sid: string, d: any) => ({ id: d.id, status: d.status, customer: d.customer, address: d.address, payment_method: d.payment_method, note: d.note, order_id: d.order_id, created_at: d.created_at, ...(await describe(db, sid, d.items)) });
  app.get(D, async (req) => {
    const r = req as any;
    const rows = (await db.query<any>('select * from draft_orders where store_id=$1 order by (status=\'open\') desc, created_at desc limit 100', [r.params.storeId])).rows;
    const out = []; for (const d of rows) out.push(await shape(r.params.storeId, d));
    return { drafts: out };
  });
  app.post(D, async (req, reply) => {
    const r = req as any;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    const b = draftBody.safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    for (const l of b.data.items) {
      const ok = (await db.query("select 1 from variants v join products p on p.id=v.product_id where v.id=$1 and v.store_id=$2 and p.status='active'", [l.variant_id, r.params.storeId])).rows[0];
      if (!ok) return reply.code(422).send({ error: 'unavailable', variant_id: l.variant_id });
    }
    const id = randomUUID();
    await db.query('insert into draft_orders(id,store_id,customer,address,items,payment_method,note) values($1,$2,$3,$4,$5,$6,$7)',
      [id, r.params.storeId, JSON.stringify(b.data.customer), JSON.stringify(b.data.address), JSON.stringify(b.data.items), b.data.payment_method, b.data.note]);
    await audit(r.params.storeId, r.userId, 'draft_order.create', 'draft_order', id);
    return reply.code(201).send(await shape(r.params.storeId, (await db.query<any>('select * from draft_orders where id=$1', [id])).rows[0]));
  });
  app.get(D + '/:did', async (req, reply) => {
    const r = req as any;
    const d = (await db.query<any>('select * from draft_orders where id=$1 and store_id=$2', [r.params.did, r.params.storeId])).rows[0];
    return d ? shape(r.params.storeId, d) : reply.code(404).send({ error: 'not_found' });
  });
  app.delete(D + '/:did', async (req, reply) => {
    const r = req as any;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    const res = await db.query("delete from draft_orders where id=$1 and store_id=$2 and status='open'", [r.params.did, r.params.storeId]);
    if (!res.rowCount) return reply.code(404).send({ error: 'not_found' });
    await audit(r.params.storeId, r.userId, 'draft_order.delete', 'draft_order', r.params.did);
    return { ok: true };
  });
  // Complete: runs the normal order pipeline (stock reservation, totals, events,
  // notifications). Idempotent per draft.
  app.post(D + '/:did/complete', async (req, reply) => {
    const r = req as any;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    const d = (await db.query<any>('select d.*, s.slug, s.status as store_status from draft_orders d join stores s on s.id=d.store_id where d.id=$1 and d.store_id=$2', [r.params.did, r.params.storeId])).rows[0];
    if (!d) return reply.code(404).send({ error: 'not_found' });
    if (d.store_status !== 'published') return reply.code(409).send({ error: 'store_not_published' });
    if (d.status === 'completed') return reply.code(409).send({ error: 'already_completed', order_id: d.order_id });
    const res = await app.inject({ method: 'POST', url: `/public/${encodeURIComponent(d.slug)}/orders`, headers: { 'idempotency-key': 'draft-' + d.id, 'content-type': 'application/json' },
      payload: { items: d.items, payment_method: d.payment_method, customer: d.customer, address: d.address } });
    const j: any = res.json();
    if (res.statusCode >= 400) return reply.code(res.statusCode).send(j);
    await db.query("update draft_orders set status='completed', order_id=$1 where id=$2", [j.id, d.id]);
    await audit(r.params.storeId, r.userId, 'draft_order.complete', 'draft_order', d.id, { order_id: j.id, number: j.number });
    return { ok: true, order_id: j.id, number: j.number };
  });
}
