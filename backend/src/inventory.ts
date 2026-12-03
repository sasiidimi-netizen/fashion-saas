import type { FastifyInstance } from 'fastify';
import { randomUUID } from 'node:crypto';
import { z } from 'zod';
import type { Db } from './db.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;

// 5.7 Inventory overview and the store-wide movement ledger; 5.8 categories and collections.
export function registerInventory(app: FastifyInstance, db: Db, audit: Audit) {
  const P = '/v1/stores/:storeId';
  const sid = (r: any) => r.params.storeId as string;
  const canWrite = (r: any, reply: any) => {
    if (!['owner', 'manager'].includes((r as any).role)) { reply.code(403).send({ error: 'forbidden' }); return false; }
    return true;
  };

  // Inventory overview: totals plus a searchable/filterable variant list.
  app.get(`${P}/inventory`, async (req) => {
    const q = String((req.query as any)?.q ?? '').trim().toLowerCase().slice(0, 80);
    const state = String((req.query as any)?.state ?? '');
    const cat = String((req.query as any)?.category_id ?? '');
    const rows = (await db.query<any>(
      `select v.id, v.sku, v.size, v.colour, v.on_hand, v.reserved, (v.on_hand - v.reserved) as available,
              p.id as product_id, p.title, p.category_id, c.name as category_name
       from variants v join products p on p.id=v.product_id and p.store_id=v.store_id
       left join categories c on c.id=p.category_id
       where v.store_id=$1 and p.status<>'archived'
       order by p.title, v.size, v.colour`, [sid(req)])).rows;
    let items = rows;
    if (q) items = items.filter((i) => `${i.title} ${i.sku}`.toLowerCase().includes(q));
    if (cat) items = items.filter((i) => i.category_id === cat);
    const st = (i: any) => Number(i.available) <= 0 ? 'out' : (Number(i.available) <= 2 ? 'low' : 'ok');
    if (state) items = items.filter((i) => st(i) === state);
    return {
      totals: {
        variants: rows.length,
        low_stock: rows.filter((i) => st(i) === 'low').length,
        out_of_stock: rows.filter((i) => st(i) === 'out').length,
      },
      items: items.map((i) => ({ ...i, state: st(i) })),
    };
  });

  // Store-wide movement ledger; ?format=csv exports the same rows.
  app.get(`${P}/inventory/ledger`, async (req, reply) => {
    const vid = String((req.query as any)?.variant_id ?? '');
    const reason = String((req.query as any)?.reason ?? '');
    const rows = (await db.query<any>(
      `select l.id, l.variant_id, l.delta, l.reason, l.balance_after, l.note, l.at,
              coalesce(u.email, 'system') as actor, v.sku, p.title
       from stock_ledger l
       join variants v on v.id=l.variant_id
       join products p on p.id=v.product_id
       left join users u on u.id=l.actor_id
       where l.store_id=$1 ${vid ? 'and l.variant_id=$2' : ''} ${reason && vid ? 'and l.reason=$3' : reason ? 'and l.reason=$2' : ''}
       order by l.id desc limit 1000`,
      [sid(req), ...(vid && reason ? [vid, reason] : vid ? [vid] : reason ? [reason] : [])])).rows;
    if ((req.query as any)?.format === 'csv') {
      const esc = (s: unknown) => `"${String(s ?? '').replace(/"/g, '""')}"`;
      const csv = ['at,product,sku,variant_id,delta,reason,balance_after,actor,note',
        ...rows.map((r) => [r.at, esc(r.title), esc(r.sku), r.variant_id, r.delta, r.reason, r.balance_after, esc(r.actor), esc(r.note)].join(','))].join('\n');
      return reply.header('content-type', 'text/csv; charset=utf-8').send(csv);
    }
    return { entries: rows };
  });

  // ---- Categories (nested one level, ordered, optional image) ----------------
  app.post(`${P}/categories`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = z.object({
      name: z.string().min(1).max(60),
      slug: z.string().regex(/^[a-z0-9-]{1,50}$/).optional(),
      parent_id: z.string().optional().nullable(),
      image_url: z.string().url().max(500).optional().nullable(),
    }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const s = sid(req);
    if (b.data.parent_id) {
      const parent = (await db.query<any>('select id, parent_id from categories where id=$1 and store_id=$2', [b.data.parent_id, s])).rows[0];
      if (!parent) return reply.code(404).send({ error: 'parent_not_found' });
      if (parent.parent_id) return reply.code(422).send({ error: 'max_depth', message: 'Categories nest one level deep.' });
    }
    const slug = b.data.slug ?? (b.data.name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || randomUUID().slice(0, 8));
    if ((await db.query('select 1 from categories where store_id=$1 and slug=$2', [s, slug])).rows.length) return reply.code(409).send({ error: 'slug_taken' });
    const id = randomUUID();
    const pos = (await db.query<any>('select coalesce(max(position),0)+1 p from categories where store_id=$1', [s])).rows[0].p;
    await db.query('insert into categories(id,store_id,name,slug,parent_id,position,image_url) values($1,$2,$3,$4,$5,$6,$7)',
      [id, s, b.data.name, slug, b.data.parent_id ?? null, pos, b.data.image_url ?? null]);
    await audit(s, (req as any).userId, 'category.create', 'category', id, { name: b.data.name });
    return reply.code(201).send({ id, slug, name: b.data.name });
  });

  app.patch(`${P}/categories/:cid`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = z.object({
      name: z.string().min(1).max(60).optional(),
      parent_id: z.string().nullable().optional(),
      image_url: z.string().url().max(500).nullable().optional(),
      position: z.number().int().min(0).optional(),
    }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const s = sid(req); const cid = (req.params as any).cid;
    const cur = (await db.query<any>('select id, parent_id from categories where id=$1 and store_id=$2', [cid, s])).rows[0];
    if (!cur) return reply.code(404).send({ error: 'not_found' });
    if (b.data.parent_id !== undefined && b.data.parent_id !== null) {
      if (b.data.parent_id === cid) return reply.code(422).send({ error: 'invalid_parent' });
      const parent = (await db.query<any>('select parent_id from categories where id=$1 and store_id=$2', [b.data.parent_id, s])).rows[0];
      if (!parent) return reply.code(404).send({ error: 'parent_not_found' });
      if (parent.parent_id) return reply.code(422).send({ error: 'max_depth' });
      if ((await db.query('select 1 from categories where parent_id=$1', [cid])).rows.length) return reply.code(422).send({ error: 'has_children' });
    }
    const d = b.data as Record<string, unknown>; const keys = Object.keys(d);
    if (keys.length) await db.query(`update categories set ${keys.map((k, i) => `${k}=$${i + 1}`).join(',')} where id=$${keys.length + 1} and store_id=$${keys.length + 2}`,
      [...keys.map((k) => d[k]), cid, s]);
    await audit(s, (req as any).userId, 'category.update', 'category', cid, { fields: keys });
    return { ok: true };
  });

  app.delete(`${P}/categories/:cid`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const s = sid(req); const cid = (req.params as any).cid;
    if (!(await db.query('select 1 from categories where id=$1 and store_id=$2', [cid, s])).rows.length) return reply.code(404).send({ error: 'not_found' });
    if ((await db.query('select 1 from categories where parent_id=$1', [cid])).rows.length) return reply.code(422).send({ error: 'has_children' });
    if ((await db.query('select 1 from products where category_id=$1', [cid])).rows.length) return reply.code(422).send({ error: 'has_products' });
    await db.query('delete from categories where id=$1', [cid]);
    await audit(s, (req as any).userId, 'category.delete', 'category', cid);
    return { ok: true };
  });

  // Reorder: full ordered list of category ids.
  app.put(`${P}/categories/order`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = z.object({ ids: z.array(z.string()).max(500) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const s = sid(req);
    for (let i = 0; i < b.data.ids.length; i++) await db.query('update categories set position=$1 where id=$2 and store_id=$3', [i, b.data.ids[i], s]);
    await audit(s, (req as any).userId, 'category.reorder', 'category', null, { count: b.data.ids.length });
    return { ok: true };
  });

  // ---- Collections ------------------------------------------------------------
  const C = `${P}/collections`;
  app.get(C, async (req) => {
    const rows = (await db.query<any>(
      `select c.*, (select count(*)::int from collection_products cp join products p on p.id=cp.product_id
              where cp.collection_id=c.id and p.status='active') as active_products
       from collections c where c.store_id=$1 order by c.position, c.created_at`, [sid(req)])).rows;
    return { collections: rows };
  });

  app.post(C, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = z.object({
      title: z.string().min(1).max(80),
      published: z.boolean().default(false),
      starts_at: z.string().datetime().nullable().optional(),
      ends_at: z.string().datetime().nullable().optional(),
    }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    if (b.data.starts_at && b.data.ends_at && new Date(b.data.ends_at) <= new Date(b.data.starts_at)) return reply.code(422).send({ error: 'window_order' });
    const s = sid(req);
    const slug = b.data.title.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || randomUUID().slice(0, 8);
    if ((await db.query('select 1 from collections where store_id=$1 and slug=$2', [s, slug])).rows.length) return reply.code(409).send({ error: 'slug_taken' });
    const id = randomUUID();
    const pos = (await db.query<any>('select coalesce(max(position),0)+1 p from collections where store_id=$1', [s])).rows[0].p;
    await db.query('insert into collections(id,store_id,title,slug,published,starts_at,ends_at,position) values($1,$2,$3,$4,$5,$6,$7,$8)',
      [id, s, b.data.title, slug, b.data.published, b.data.starts_at ?? null, b.data.ends_at ?? null, pos]);
    await audit(s, (req as any).userId, 'collection.create', 'collection', id, { title: b.data.title });
    return reply.code(201).send({ id, slug });
  });

  app.get(`${C}/:cid`, async (req, reply) => {
    const c = (await db.query<any>('select * from collections where id=$1 and store_id=$2', [(req.params as any).cid, sid(req)])).rows[0];
    if (!c) return reply.code(404).send({ error: 'not_found' });
    const products = (await db.query<any>(
      `select p.id, p.title, p.status, p.price_paise, p.compare_at_paise, cp.position,
              (select url from product_images i where i.product_id=p.id order by i.position limit 1) as image_url,
              (select coalesce(sum(v.on_hand - v.reserved),0)::int from variants v where v.product_id=p.id) as available
       from collection_products cp join products p on p.id=cp.product_id
       where cp.collection_id=$1 order by cp.position, p.title`, [c.id])).rows;
    const store = (await db.query<any>('select slug from stores where id=$1', [sid(req)])).rows[0];
    return { collection: c, products, share_url: `/s/${store.slug}/collections/${c.slug}` };
  });

  app.patch(`${C}/:cid`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = z.object({
      title: z.string().min(1).max(80).optional(),
      published: z.boolean().optional(),
      starts_at: z.string().datetime().nullable().optional(),
      ends_at: z.string().datetime().nullable().optional(),
      position: z.number().int().min(0).optional(),
    }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const s = sid(req); const cid = (req.params as any).cid;
    if (!(await db.query('select 1 from collections where id=$1 and store_id=$2', [cid, s])).rows.length) return reply.code(404).send({ error: 'not_found' });
    const d = b.data as Record<string, unknown>; const keys = Object.keys(d);
    if (keys.length) await db.query(`update collections set ${keys.map((k, i) => `${k}=$${i + 1}`).join(',')} where id=$${keys.length + 1}`, [...keys.map((k) => d[k]), cid]);
    await audit(s, (req as any).userId, 'collection.update', 'collection', cid, { fields: keys });
    return { ok: true };
  });

  app.delete(`${C}/:cid`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const x = await db.query('delete from collections where id=$1 and store_id=$2 returning id', [(req.params as any).cid, sid(req)]);
    if (!x.rows.length) return reply.code(404).send({ error: 'not_found' });
    await audit(sid(req), (req as any).userId, 'collection.delete', 'collection', (req.params as any).cid);
    return { ok: true };
  });

  // Set the full product list with manual order (replace semantics).
  app.put(`${C}/:cid/products`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = z.object({ product_ids: z.array(z.string()).max(500) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const s = sid(req); const cid = (req.params as any).cid;
    if (!(await db.query('select 1 from collections where id=$1 and store_id=$2', [cid, s])).rows.length) return reply.code(404).send({ error: 'not_found' });
    const valid = (await db.query('select id from products where store_id=$1 and id = any($2::text[])', [s, b.data.product_ids])).rows.map((x: any) => x.id);
    if (valid.length !== new Set(b.data.product_ids).size || valid.length !== b.data.product_ids.length) return reply.code(404).send({ error: 'product_not_found' });
    await db.transaction(async (tx) => {
      await tx.query('delete from collection_products where collection_id=$1', [cid]);
      for (let i = 0; i < b.data.product_ids.length; i++)
        await tx.query('insert into collection_products(collection_id,product_id,position) values($1,$2,$3)', [cid, b.data.product_ids[i], i]);
    });
    await audit(s, (req as any).userId, 'collection.products', 'collection', cid, { count: b.data.product_ids.length });
    return { ok: true };
  });
}
