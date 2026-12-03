import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { createHash } from 'node:crypto';
import type { Db } from './db.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;
const maskPhone = (p: string) => (p.length >= 10 ? p.slice(0, 2) + '******' + p.slice(-2) : '****');
const maskEmail = (e: string | null) => (e ? e.replace(/^(.).*(@.*)$/, '$1***$2') : null);
const OPEN = `('new','confirmed','packed','shipped')`;

// Order-linked directory: a customer exists only because a real order exists. The phone number on the order is the key.
export function registerCustomers(app: FastifyInstance, db: Db, audit: Audit) {
  const P = '/v1/stores/:storeId/customers';
  const full = (r: any) => ['owner', 'manager'].includes(r.role);
  const live = "o.anonymised_at is null";

  app.get(P, async (req) => {
    const r = req as any;
    const q = z.object({ q: z.string().max(60).optional() }).parse(req.query);
    const rows = (await db.query<any>(`select o.customer_phone as phone, (array_agg(o.customer_name order by o.created_at desc))[1] as name, (array_agg(o.customer_email order by o.created_at desc) filter (where o.customer_email is not null))[1] as email,
        count(*)::int as orders, coalesce(sum(o.total_paise) filter (where o.status<>'cancelled'),0)::bigint as total_spend_paise, max(o.created_at) as last_order_at
        from orders o where o.store_id=$1 and ${live} and ($2::text is null or o.customer_name ilike '%'||$2||'%' or o.customer_phone like '%'||$2||'%' or o.customer_email ilike '%'||$2||'%')
        group by o.customer_phone order by max(o.created_at) desc limit 200`, [r.params.storeId, q.q ?? null])).rows;
    // staff see masked contact details in the list; they cannot open profiles
    return { customers: rows.map((c: any) => full(r) ? c : { ...c, phone_key: undefined, phone: maskPhone(c.phone), email: maskEmail(c.email), masked: true }), can_open: full(r) };
  });

  app.get(`${P}/:phone`, async (req, reply) => {
    const r = req as any;
    if (!full(r)) return reply.code(403).send({ error: 'forbidden' });
    const sid = r.params.storeId, phone = r.params.phone;
    const orders = (await db.query<any>(`select o.id,o.number,o.status,o.payment_method,o.payment_status,o.total_paise,o.created_at,o.customer_name,o.customer_email,o.address from orders o where o.store_id=$1 and o.customer_phone=$2 and ${live} order by o.created_at desc`, [sid, phone])).rows;
    if (!orders.length) return reply.code(404).send({ error: 'not_found' });
    const seen = new Set<string>(), addresses: any[] = [];
    for (const o of orders) { const k = JSON.stringify(o.address); if (!seen.has(k)) { seen.add(k); addresses.push(o.address); } }
    const returns = Number((await db.query<any>('select count(*) as n from returns rt join orders o on o.id=rt.order_id where rt.store_id=$1 and o.customer_phone=$2', [sid, phone])).rows[0].n);
    const notes = (await db.query('select id,note,at from customer_notes where store_id=$1 and phone=$2 order by at desc', [sid, phone])).rows;
    const mk = (await db.query<any>('select opted_in,updated_at from customer_marketing where store_id=$1 and phone=$2', [sid, phone])).rows[0];
    const spend = orders.filter((o: any) => o.status !== 'cancelled').reduce((t: number, o: any) => t + Number(o.total_paise), 0);
    return { phone, name: orders[0].customer_name, email: orders.find((o: any) => o.customer_email)?.customer_email ?? null,
      total_spend_paise: spend, order_count: orders.length, last_order_at: orders[0].created_at, returns_count: returns, addresses, notes,
      consent: { order_updates: true, marketing: mk?.opted_in === true, marketing_updated_at: mk?.updated_at ?? null },
      orders: orders.map(({ address, customer_name, customer_email, ...o }: any) => o) };
  });

  app.post(`${P}/:phone/notes`, async (req, reply) => {
    const r = req as any;
    if (!full(r)) return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ note: z.string().trim().min(1).max(1000) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    if (!(await db.query('select 1 from orders where store_id=$1 and customer_phone=$2 limit 1', [r.params.storeId, r.params.phone])).rows.length) return reply.code(404).send({ error: 'not_found' });
    await db.query('insert into customer_notes(store_id,phone,note,actor_id) values($1,$2,$3,$4)', [r.params.storeId, r.params.phone, b.data.note, r.userId]);
    await audit(r.params.storeId, r.userId, 'customer.note', 'customer', null, {});
    return reply.code(201).send({ ok: true });
  });

  app.put(`${P}/:phone/marketing`, async (req, reply) => {
    const r = req as any;
    if (!full(r)) return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ opted_in: z.boolean() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    await db.query(`insert into customer_marketing(store_id,phone,opted_in,source) values($1,$2,$3,'seller') on conflict(store_id,phone) do update set opted_in=excluded.opted_in, updated_at=now()`, [r.params.storeId, r.params.phone, b.data.opted_in]);
    await audit(r.params.storeId, r.userId, 'customer.marketing', 'customer', null, { opted_in: b.data.opted_in });
    return { ok: true };
  });

  app.get(`${P}/:phone/export`, async (req, reply) => {
    const r = req as any;
    if (r.role !== 'owner') return reply.code(403).send({ error: 'forbidden' });
    const orders = (await db.query(`select o.number,o.status,o.payment_method,o.total_paise,o.created_at,o.customer_name,o.customer_email,o.address,
      (select json_agg(json_build_object('title',i.title,'size',i.size,'colour',i.colour,'qty',i.qty,'unit_price_paise',i.unit_price_paise)) from order_items i where i.order_id=o.id) as items
      from orders o where o.store_id=$1 and o.customer_phone=$2 order by o.created_at`, [r.params.storeId, r.params.phone])).rows;
    if (!orders.length) return reply.code(404).send({ error: 'not_found' });
    const notes = (await db.query('select note,at from customer_notes where store_id=$1 and phone=$2', [r.params.storeId, r.params.phone])).rows;
    await audit(r.params.storeId, r.userId, 'customer.export', 'customer', null, {});
    return { phone: r.params.phone, exported_at: new Date().toISOString(), orders, notes };
  });

  // Anonymise: personal fields are replaced; order totals stay because accounting and tax records must be kept.
  app.post(`${P}/:phone/anonymise`, async (req, reply) => {
    const r = req as any;
    if (r.role !== 'owner') return reply.code(403).send({ error: 'forbidden' });
    const sid = r.params.storeId, phone = r.params.phone;
    const out = await db.transaction(async (tx) => {
      const open = Number((await tx.query<any>(`select count(*) as n from orders where store_id=$1 and customer_phone=$2 and status in ${OPEN}`, [sid, phone])).rows[0].n);
      if (open) return { code: 409, body: { error: 'open_orders', message: 'Finish or cancel open orders first.' } };
      const tag = 'anon-' + createHash('sha256').update(sid + phone).digest('hex').slice(0, 10);
      const u = await tx.query<any>(`update orders set customer_name='Deleted customer', customer_phone=$3, customer_email=null, address='{"line1":"removed","city":"removed","state":"removed","pincode":"000000"}'::jsonb, anonymised_at=now() where store_id=$1 and customer_phone=$2 returning id`, [sid, phone, tag]);
      if (!u.rows.length) return { code: 404, body: { error: 'not_found' } };
      await tx.query('delete from customer_notes where store_id=$1 and phone=$2', [sid, phone]);
      await tx.query('delete from customer_marketing where store_id=$1 and phone=$2', [sid, phone]);
      return { code: 200, body: { ok: true, orders_anonymised: u.rows.length } };
    });
    if (out.code === 200) await audit(sid, r.userId, 'customer.anonymise', 'customer', null, out.body);
    return reply.code(out.code).send(out.body);
  });
}
