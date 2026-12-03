import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { randomUUID } from 'node:crypto';
import type { Db } from './db.js';
import { notify } from './notifications.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;
const WRITE = new Set(['owner', 'manager']);

export function registerCatalog(app: FastifyInstance, db: Db, audit: Audit) {
  const P = '/v1/stores/:storeId';
  const sid = (r: any) => r.params.storeId as string;
  const uid = (r: any) => r.userId as string;
  const canWrite = (r: any, reply: any) => { if (!WRITE.has(r.role)) { reply.code(403).send({ error: 'forbidden' }); return false; } return true; };
  const money = z.number().int().min(0).max(100_000_000_00);

  // ---- categories
  app.post(`${P}/categories`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = z.object({ name: z.string().min(1).max(60), slug: z.string().regex(/^[a-z0-9-]{1,50}$/) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const id = randomUUID();
    try { await db.query('insert into categories(id,store_id,name,slug) values($1,$2,$3,$4)', [id, sid(req), b.data.name, b.data.slug]); }
    catch { return reply.code(409).send({ error: 'slug_taken' }); }
    await audit(sid(req), uid(req), 'category.create', 'category', id);
    return reply.code(201).send({ id, ...b.data });
  });
  app.get(`${P}/categories`, async (req) => ({ categories: (await db.query('select id,name,slug from categories where store_id=$1 order by name', [sid(req)])).rows }));

  // ---- products
  const productBody = z.object({
    title: z.string().min(1).max(150), description: z.string().max(5000).default(''),
    price_paise: money, compare_at_paise: money.nullable().optional(), category_id: z.string().nullable().optional(),
    status: z.enum(['draft', 'active', 'archived']).default('draft'),
  });
  async function categoryOk(store: string, cid?: string | null) {
    if (!cid) return true;
    return (await db.query('select 1 from categories where id=$1 and store_id=$2', [cid, store])).rows.length > 0;
  }
  app.post(`${P}/products`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = productBody.safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const d = b.data;
    if (d.compare_at_paise != null && d.compare_at_paise < d.price_paise) return reply.code(400).send({ error: 'compare_at_below_price' });
    if (!(await categoryOk(sid(req), d.category_id))) return reply.code(400).send({ error: 'bad_category' });
    const id = randomUUID();
    await db.query('insert into products(id,store_id,title,description,price_paise,compare_at_paise,category_id,status) values($1,$2,$3,$4,$5,$6,$7,$8)',
      [id, sid(req), d.title, d.description, d.price_paise, d.compare_at_paise ?? null, d.category_id ?? null, d.status]);
    await audit(sid(req), uid(req), 'product.create', 'product', id, d);
    return reply.code(201).send({ id, version: 1, ...d });
  });
  app.get(`${P}/products`, async (req) => {
    const q = z.object({ status: z.enum(['draft', 'active', 'archived']).optional(), q: z.string().max(80).optional() }).parse(req.query);
    const r = await db.query(
      `select p.id,p.title,p.status,p.price_paise,p.category_id,p.version,p.updated_at,
        (select url from product_images i where i.product_id=p.id order by position,created_at limit 1) as image_url,
        (select count(*) from variants v where v.product_id=p.id)::int as variant_count,
        coalesce((select sum(on_hand-reserved) from variants v where v.product_id=p.id),0)::int as available
       from products p where p.store_id=$1 and ($2::text is null or p.status=$2) and ($3::text is null or p.title ilike '%'||$3||'%')
       order by p.created_at desc limit 200`, [sid(req), q.status ?? null, q.q ?? null]);
    return { products: r.rows };
  });
  app.get(`${P}/products/:id`, async (req, reply) => {
    const id = (req.params as any).id;
    const p = (await db.query('select * from products where id=$1 and store_id=$2', [id, sid(req)])).rows[0];
    if (!p) return reply.code(404).send({ error: 'not_found' });
    const v = (await db.query('select id,sku,size,colour,price_paise,on_hand,reserved from variants where product_id=$1 and store_id=$2 order by size,colour', [id, sid(req)])).rows;
    return { ...p, variants: v };
  });
  // optimistic concurrency: client sends the version it edited
  app.patch(`${P}/products/:id`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = productBody.partial().extend({ version: z.number().int() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const { version, ...d } = b.data;
    if (d.category_id !== undefined && !(await categoryOk(sid(req), d.category_id))) return reply.code(400).send({ error: 'bad_category' });
    const id = (req.params as any).id;
    const cur = (await db.query<any>('select * from products where id=$1 and store_id=$2', [id, sid(req)])).rows[0];
    if (!cur) return reply.code(404).send({ error: 'not_found' });
    const next = { ...cur, ...d };
    if (next.compare_at_paise != null && Number(next.compare_at_paise) < Number(next.price_paise)) return reply.code(400).send({ error: 'compare_at_below_price' });
    const r = await db.query(
      `update products set title=$1,description=$2,price_paise=$3,compare_at_paise=$4,category_id=$5,status=$6,version=version+1,updated_at=now()
       where id=$7 and store_id=$8 and version=$9 returning version`,
      [next.title, next.description, next.price_paise, next.compare_at_paise, next.category_id, next.status, id, sid(req), version]);
    if (!r.rows.length) return reply.code(409).send({ error: 'stale_version', current_version: cur.version });
    await audit(sid(req), uid(req), 'product.update', 'product', id, { before: { title: cur.title, price_paise: String(cur.price_paise), status: cur.status }, changes: d });
    return { id, version: (r.rows[0] as any).version };
  });

  // ---- variants + stock
  const variantBody = z.object({
    sku: z.string().min(1).max(60), size: z.string().max(20).default(''), colour: z.string().max(30).default(''),
    price_paise: money.nullable().optional(), initial_stock: z.number().int().min(0).max(1_000_000).default(0),
  });
  app.post(`${P}/products/:id/variants`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = variantBody.safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const pid = (req.params as any).id;
    if (!(await db.query('select 1 from products where id=$1 and store_id=$2', [pid, sid(req)])).rows.length) return reply.code(404).send({ error: 'not_found' });
    const id = randomUUID();
    try {
      await db.transaction(async (tx) => {
        await tx.query('insert into variants(id,store_id,product_id,sku,size,colour,price_paise,on_hand) values($1,$2,$3,$4,$5,$6,$7,$8)',
          [id, sid(req), pid, b.data.sku, b.data.size, b.data.colour, b.data.price_paise ?? null, b.data.initial_stock]);
        if (b.data.initial_stock > 0)
          await tx.query("insert into stock_ledger(store_id,variant_id,delta,reason,balance_after,actor_id) values($1,$2,$3,'initial',$3,$4)", [sid(req), id, b.data.initial_stock, uid(req)]);
      });
    } catch { return reply.code(409).send({ error: 'duplicate_sku_or_option' }); }
    await audit(sid(req), uid(req), 'variant.create', 'variant', id, { sku: b.data.sku });
    return reply.code(201).send({ id, ...b.data });
  });

  // Atomic stock change: single conditional UPDATE so concurrent requests can never push stock negative.
  app.post(`${P}/variants/:vid/stock`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = z.object({ delta: z.number().int().refine((n) => n !== 0 && Math.abs(n) <= 1_000_000),
      reason: z.enum(['restock', 'damage', 'correction', 'return', 'import']), note: z.string().max(200).default('') }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const vid = (req.params as any).vid;
    let out: any;
    try {
      out = await db.transaction(async (tx) => {
        const r = await tx.query<any>('update variants set on_hand=on_hand+$1 where id=$2 and store_id=$3 and on_hand+$1>=reserved returning on_hand,reserved', [b.data.delta, vid, sid(req)]);
        if (!r.rows.length) {
          const ex = await tx.query('select 1 from variants where id=$1 and store_id=$2', [vid, sid(req)]);
          throw Object.assign(new Error(ex.rows.length ? 'insufficient' : 'nf'), {});
        }
        await tx.query('insert into stock_ledger(store_id,variant_id,delta,reason,balance_after,actor_id,note) values($1,$2,$3,$4,$5,$6,$7)',
          [sid(req), vid, b.data.delta, b.data.reason, r.rows[0].on_hand, uid(req), b.data.note]);
        return r.rows[0];
      });
      if (out && Number(out.on_hand) - Number(out.reserved) <= 2) {
        const v = (await db.query<any>('select v.sku, v.size, v.colour, p.title from variants v join products p on p.id=v.product_id where v.id=$1', [vid])).rows[0];
        await notify(db, sid(req), 'low_stock', `Low stock: ${v?.title ?? 'variant'}`, `${v?.sku ?? ''} ${v?.size ?? ''} ${v?.colour ?? ''} · ${Number(out.on_hand) - Number(out.reserved)} left`, 'variant', vid);
      }
    } catch (e: any) {
      if (e.message === 'nf') return reply.code(404).send({ error: 'not_found' });
      if (e.message === 'insufficient') return reply.code(409).send({ error: 'insufficient_stock' });
      throw e;
    }
    return { on_hand: out.on_hand, reserved: out.reserved };
  });
  app.get(`${P}/variants/:vid/ledger`, async (req, reply) => {
    const vid = (req.params as any).vid;
    if (!(await db.query('select 1 from variants where id=$1 and store_id=$2', [vid, sid(req)])).rows.length) return reply.code(404).send({ error: 'not_found' });
    return { entries: (await db.query('select id,delta,reason,balance_after,actor_id,note,at from stock_ledger where variant_id=$1 and store_id=$2 order by id desc limit 200', [vid, sid(req)])).rows };
  });
}
