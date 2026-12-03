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

  // ---- categories (create/edit/reorder/delete live in inventory.ts, spec 5.8)
  app.get(`${P}/categories`, async (req) => ({ categories: (await db.query('select id,name,slug,parent_id,position,image_url from categories where store_id=$1 order by position, name', [sid(req)])).rows }));

  // ---- products
  const dt = z.iso.datetime({ offset: true }).nullable().optional();
  const productBody = z.object({
    title: z.string().min(1).max(150), description: z.string().max(5000).default(''),
    short_description: z.string().max(300).default(''),
    price_paise: money, compare_at_paise: money.nullable().optional(), category_id: z.string().nullable().optional(),
    compare_at_start: dt, compare_at_end: dt, cost_price_paise: money.nullable().optional(),
    brand: z.string().max(60).default(''), tags: z.array(z.string().min(1).max(30)).max(20).default([]),
    featured: z.boolean().default(false),
    seo_title: z.string().max(70).default(''), seo_description: z.string().max(160).default(''),
    publish_at: dt, unpublish_at: dt,
    fit: z.string().max(30).default(''), fabric: z.string().max(120).default(''), care: z.string().max(300).default(''),
    attributes: z.record(z.string().max(40), z.string().max(200)).default({}),
    status: z.enum(['draft', 'active', 'archived']).default('draft'),
  });
  const PRODUCT_COLS = ['title','description','short_description','price_paise','compare_at_paise','category_id','compare_at_start','compare_at_end','cost_price_paise','brand','tags','featured','seo_title','seo_description','publish_at','unpublish_at','fit','fabric','care','attributes','status'] as const;
  const recordPrice = (store: string, pid: string, price: unknown, compare: unknown, actor: string) =>
    db.query('insert into product_price_history(store_id,product_id,price_paise,compare_at_paise,changed_by) values($1,$2,$3,$4,$5)', [store, pid, price, compare ?? null, actor]);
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
    if (!(await categoryOk(sid(req), d.category_id as string))) return reply.code(400).send({ error: 'bad_category' });
    const id = randomUUID();
    const cols = PRODUCT_COLS.filter((c) => c !== 'status' || true);
    await db.query(
      `insert into products(id,store_id,${cols.join(',')}) values($1,$2,${cols.map((_, i) => '$' + (i + 3)).join(',')})`,
      [id, sid(req), ...cols.map((c) => {
        const v = (d as any)[c];
        if (c === 'tags' || c === 'attributes') return c === 'tags' ? v : JSON.stringify(v);
        return v ?? null;
      })]);
    await recordPrice(sid(req), id, d.price_paise, d.compare_at_paise ?? null, uid(req));
    await audit(sid(req), uid(req), 'product.create', 'product', id, d);
    return reply.code(201).send({ id, version: 1, ...d });
  });
  app.get(`${P}/products`, async (req) => {
    const q = z.object({ status: z.enum(['draft', 'active', 'archived']).optional(), q: z.string().max(80).optional(),
      sort: z.enum(['newest', 'name', 'sales', 'stock']).default('newest') }).parse(req.query);
    const order = { newest: 'p.created_at desc', name: 'p.title asc', sales: 'sales desc, p.title asc', stock: 'available desc, p.title asc' }[q.sort];
    const r = await db.query(
      `select p.id,p.title,p.status,p.price_paise,p.compare_at_paise,p.category_id,p.version,p.updated_at,p.featured,p.brand,
        (select url from product_images i where i.product_id=p.id order by position,created_at limit 1) as image_url,
        (select count(*) from variants v where v.product_id=p.id)::int as variant_count,
        coalesce((select sum(on_hand-reserved) from variants v where v.product_id=p.id),0)::int as available,
        coalesce((select sum(oi.qty) from order_items oi join orders o on o.id=oi.order_id join variants vv on vv.id=oi.variant_id where vv.product_id=p.id and o.status not in ('cancelled','payment_failed')),0)::int as sales
       from products p where p.store_id=$1 and ($2::text is null or p.status=$2) and ($3::text is null or p.title ilike '%'||$3||'%')
       order by ${order} limit 200`, [sid(req), q.status ?? null, q.q ?? null]);
    return { products: r.rows };
  });
  app.get(`${P}/products/:id`, async (req, reply) => {
    const id = (req.params as any).id;
    const p = (await db.query('select * from products where id=$1 and store_id=$2', [id, sid(req)])).rows[0];
    if (!p) return reply.code(404).send({ error: 'not_found' });
    const v = (await db.query('select id,sku,size,colour,price_paise,on_hand,reserved,barcode,low_stock_threshold,weight_g,image_id from variants where product_id=$1 and store_id=$2 order by size,colour', [id, sid(req)])).rows;
    return { ...p, variants: v };
  });
  // optimistic concurrency: client sends the version it edited
  app.patch(`${P}/products/:id`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = productBody.partial().extend({ version: z.number().int() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    // Keep only keys the caller actually sent: zod defaults (e.g. status->draft) otherwise
    // leak through .partial() and silently overwrite columns on every PATCH.
    const { version, ...parsed } = b.data;
    const sent = (req.body ?? {}) as Record<string, unknown>;
    const d = Object.fromEntries(Object.entries(parsed).filter(([k]) => k in sent));
    if (d.category_id !== undefined && !(await categoryOk(sid(req), d.category_id as string))) return reply.code(400).send({ error: 'bad_category' });
    const id = (req.params as any).id;
    const cur = (await db.query<any>('select * from products where id=$1 and store_id=$2', [id, sid(req)])).rows[0];
    if (!cur) return reply.code(404).send({ error: 'not_found' });
    const next = { ...cur, ...d };
    if (next.compare_at_paise != null && Number(next.compare_at_paise) < Number(next.price_paise)) return reply.code(400).send({ error: 'compare_at_below_price' });
    const r = await db.query(
      `update products set ${PRODUCT_COLS.map((c, i) => `${c}=$${i + 1}`).join(',')},version=version+1,updated_at=now()
       where id=$${PRODUCT_COLS.length + 1} and store_id=$${PRODUCT_COLS.length + 2} and version=$${PRODUCT_COLS.length + 3} returning version`,
      [...PRODUCT_COLS.map((c) => c === 'attributes' ? JSON.stringify((next as any)[c]) : (next as any)[c]), id, sid(req), version]);
    if (!r.rows.length) return reply.code(409).send({ error: 'stale_version', current_version: cur.version });
    // 5.5C: preserve price history whenever the selling or compare-at price changes.
    if (String(next.price_paise) !== String(cur.price_paise) || String(next.compare_at_paise) !== String(cur.compare_at_paise))
      await recordPrice(sid(req), id, next.price_paise, next.compare_at_paise, uid(req));
    await audit(sid(req), uid(req), 'product.update', 'product', id, { before: { title: cur.title, price_paise: String(cur.price_paise), status: cur.status }, changes: d });
    return { id, version: (r.rows[0] as any).version };
  });

  // ---- variants + stock
  const variantBody = z.object({
    sku: z.string().min(1).max(60), size: z.string().max(20).default(''), colour: z.string().max(30).default(''),
    price_paise: money.nullable().optional(), initial_stock: z.number().int().min(0).max(1_000_000).default(0),
    barcode: z.string().max(40).default(''), low_stock_threshold: z.number().int().min(0).max(100000).default(5),
    weight_g: z.number().int().min(0).max(1000000).nullable().optional(), image_id: z.string().nullable().optional(),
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
        await tx.query('insert into variants(id,store_id,product_id,sku,size,colour,price_paise,on_hand,barcode,low_stock_threshold,weight_g,image_id) values($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)',
          [id, sid(req), pid, b.data.sku, b.data.size, b.data.colour, b.data.price_paise ?? null, b.data.initial_stock, b.data.barcode, b.data.low_stock_threshold, b.data.weight_g ?? null, b.data.image_id ?? null]);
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
      reason: z.enum(['restock', 'damage', 'correction', 'return', 'import', 'sample', 'other']), note: z.string().max(200).default('') }).safeParse(req.body);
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
      const vv = (await db.query<any>('select v.sku, v.size, v.colour, v.low_stock_threshold, p.title from variants v join products p on p.id=v.product_id where v.id=$1', [vid])).rows[0];
      if (out && vv && Number(out.on_hand) - Number(out.reserved) <= Number(vv.low_stock_threshold))
        await notify(db, sid(req), 'low_stock', `Low stock: ${vv.title}`, `${vv.sku} ${vv.size} ${vv.colour} · ${Number(out.on_hand) - Number(out.reserved)} left`, 'variant', vid);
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

  // 5.5C: price history, preserved for accurate promotion disclosures
  app.get(`${P}/products/:id/price-history`, async (req, reply) => {
    const id = (req.params as any).id;
    if (!(await db.query('select 1 from products where id=$1 and store_id=$2', [id, sid(req)])).rows.length) return reply.code(404).send({ error: 'not_found' });
    return { history: (await db.query('select price_paise, compare_at_paise, changed_by, changed_at from product_price_history where product_id=$1 and store_id=$2 order by changed_at desc, id desc limit 100', [id, sid(req)])).rows };
  });

  // 5.6: variant edit (price override, barcode, threshold, weight, image)
  app.patch(`${P}/variants/:vid`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = z.object({ sku: z.string().min(1).max(60).optional(), price_paise: money.nullable().optional(),
      barcode: z.string().max(40).optional(), low_stock_threshold: z.number().int().min(0).max(100000).optional(),
      weight_g: z.number().int().min(0).max(1000000).nullable().optional(), image_id: z.string().nullable().optional() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const vid = (req.params as any).vid;
    const cur = (await db.query<any>('select * from variants where id=$1 and store_id=$2', [vid, sid(req)])).rows[0];
    if (!cur) return reply.code(404).send({ error: 'not_found' });
    const d = b.data as Record<string, unknown>, keys = Object.keys(d);
    if (!keys.length) return { ok: true };
    try {
      await db.query(`update variants set ${keys.map((k, i) => `${k}=$${i + 1}`).join(',')} where id=$${keys.length + 1} and store_id=$${keys.length + 2}`,
        [...keys.map((k) => d[k]), vid, sid(req)]);
    } catch { return reply.code(409).send({ error: 'duplicate_sku' }); }
    if (d.price_paise !== undefined && String(d.price_paise ?? '') !== String(cur.price_paise ?? ''))
      await recordPrice(sid(req), cur.product_id,
        (await db.query<any>('select coalesce($1::bigint, p.price_paise) eff from products p where p.id=$2', [d.price_paise ?? cur.price_paise, cur.product_id])).rows[0].eff,
        null, uid(req));
    await audit(sid(req), uid(req), 'variant.update', 'variant', vid, { changes: d });
    return { ok: true };
  });

  // 5.5F: manual related products (ordered)
  app.get(`${P}/products/:id/related`, async (req, reply) => {
    const id = (req.params as any).id;
    const r = await db.query<any>(`select rp.related_id as id, p.title, p.price_paise, p.status, rp.position,
      (select url from product_images i where i.product_id=p.id order by position,created_at limit 1) as image_url
      from related_products rp join products p on p.id=rp.related_id where rp.product_id=$1 and rp.store_id=$2 order by rp.position`, [id, sid(req)]);
    return { related: r.rows };
  });
  app.put(`${P}/products/:id/related`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = z.object({ related_ids: z.array(z.string()).max(12) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const id = (req.params as any).id;
    if (!(await db.query('select 1 from products where id=$1 and store_id=$2', [id, sid(req)])).rows.length) return reply.code(404).send({ error: 'not_found' });
    const ids = [...new Set(b.data.related_ids)].filter((x) => x !== id);
    const valid = (await db.query<any>('select id from products where id=any($1::text[]) and store_id=$2', [ids, sid(req)])).rows.map((r) => r.id);
    if (valid.length !== ids.length) return reply.code(400).send({ error: 'unknown_product' });
    await db.transaction(async (tx) => {
      await tx.query('delete from related_products where product_id=$1 and store_id=$2', [id, sid(req)]);
      for (let i = 0; i < ids.length; i++) await tx.query('insert into related_products(store_id,product_id,related_id,position) values($1,$2,$3,$4)', [sid(req), id, ids[i], i]);
    });
    await audit(sid(req), uid(req), 'product.related', 'product', id, { count: ids.length });
    return { ok: true, count: ids.length };
  });

  // 5.5/5.6: safe bulk operations with preview before applying
  app.post(`${P}/products/bulk`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = z.object({ product_ids: z.array(z.string()).min(1).max(100),
      action: z.enum(['publish', 'archive', 'draft', 'set_category', 'set_price_fixed', 'set_price_pct']),
      category_id: z.string().nullable().optional(), price_paise: money.optional(), pct: z.number().min(-90).max(500).optional(),
      preview: z.boolean().default(false) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const d = b.data;
    const rows = (await db.query<any>('select id,title,price_paise,status,category_id from products where id=any($1::text[]) and store_id=$2', [d.product_ids, sid(req)])).rows;
    if (rows.length !== d.product_ids.length) return reply.code(404).send({ error: 'unknown_product' });
    const nextPrice = (r: any) => d.action === 'set_price_fixed' ? d.price_paise!
      : d.action === 'set_price_pct' ? Math.max(0, Math.round(Number(r.price_paise) * (1 + d.pct! / 100))) : Number(r.price_paise);
    if (d.action === 'set_category' && !(await categoryOk(sid(req), d.category_id as string))) return reply.code(400).send({ error: 'bad_category' });
    const plan = rows.map((r) => ({ id: r.id, title: r.title, from_status: r.status, from_price_paise: Number(r.price_paise),
      to_status: ['publish', 'archive', 'draft'].includes(d.action) ? d.action.replace('publish', 'active') : r.status,
      to_category_id: d.action === 'set_category' ? d.category_id ?? null : r.category_id,
      to_price_paise: nextPrice(r) }));
    if (d.preview) return { preview: plan };
    await db.transaction(async (tx) => {
      for (const p of plan) {
        await tx.query('update products set status=$1, category_id=$2, price_paise=$3, version=version+1, updated_at=now() where id=$4 and store_id=$5',
          [p.to_status, p.to_category_id, p.to_price_paise, p.id, sid(req)]);
        if (p.to_price_paise !== p.from_price_paise)
          await tx.query('insert into product_price_history(store_id,product_id,price_paise,compare_at_paise,changed_by) values($1,$2,$3,(select compare_at_paise from products where id=$2),$4)',
            [sid(req), p.id, p.to_price_paise, uid(req)]);
      }
    });
    await audit(sid(req), uid(req), 'product.bulk', 'product', null, { action: d.action, count: plan.length });
    return { ok: true, changed: plan.length };
  });

  // 5.5G: exact customer-page preview with readiness warnings
  app.get(`${P}/products/:id/preview`, async (req, reply) => {
    const id = (req.params as any).id;
    const p = (await db.query<any>('select * from products where id=$1 and store_id=$2', [id, sid(req)])).rows[0];
    if (!p) return reply.code(404).send({ error: 'not_found' });
    const images = (await db.query('select url,alt,position from product_images where product_id=$1 order by position,created_at', [id])).rows;
    const variants = (await db.query('select id,sku,size,colour,price_paise,on_hand,reserved from variants where product_id=$1 and store_id=$2 order by size,colour', [id, sid(req)])).rows;
    const store = (await db.query<any>('select policy_shipping,policy_returns,size_guide from stores where id=$1', [sid(req)])).rows[0];
    const warnings: string[] = [];
    if (!images.length) warnings.push('Add a primary image; the product page has no photos.');
    if (variants.some((v: any) => v.size) && !(store?.size_guide && Array.isArray(store.size_guide) && store.size_guide.length)) warnings.push('This product uses sizes but the store has no size guide.');
    if (!variants.length && !Number(p.price_paise)) warnings.push('Set a price before publishing.');
    if (!store?.policy_shipping || !store?.policy_returns) warnings.push('Shipping and return policies are incomplete; customers see these at checkout.');
    const sizes = variants.filter((v: any) => Number(v.on_hand) - Number(v.reserved) > 0);
    if (variants.length && !sizes.length) warnings.push('Every variant is out of stock.');
    return { product: p, images, variants, warnings };
  });

  // ---- CSV product import with validation preview and all-or-nothing apply (acceptance 12) ----
  // Columns: title, price (rupees), compare_at, category, description, size, colour, stock, sku, status.
  // One row per variant; rows with the same title become variants of one product. Categories must exist.
  const parseCsv = (text: string): string[][] => {
    const rows: string[][] = []; let row: string[] = [], cell = '', inQ = false;
    const src = text.replace(/\r\n?/g, '\n');
    for (let i = 0; i < src.length; i++) {
      const c = src[i];
      if (inQ) {
        if (c === '"') { if (src[i + 1] === '"') { cell += '"'; i++; } else inQ = false; }
        else cell += c;
      } else if (c === '"') inQ = true;
      else if (c === ',') { row.push(cell); cell = ''; }
      else if (c === '\n') { row.push(cell); rows.push(row); row = []; cell = ''; }
      else cell += c;
    }
    if (cell !== '' || row.length) { row.push(cell); rows.push(row); }
    return rows.filter((r) => r.some((c) => c.trim() !== ''));
  };
  const moneyFrom = (raw: string): number | null => {
    const n = Number(raw);
    if (!Number.isFinite(n) || n < 0 || n > 10_000_000) return null;
    return Math.round(n * 100);
  };
  app.post(`${P}/products/import`, async (req, reply) => {
    if (!canWrite(req, reply)) return;
    const b = z.object({ csv: z.string().min(1).max(200_000), mode: z.enum(['preview', 'apply']).default('preview') }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const rows = parseCsv(b.data.csv);
    if (!rows.length) return reply.code(400).send({ error: 'empty_csv' });
    const head = rows[0]!.map((h) => h.trim().toLowerCase());
    if (head[0] !== 'title' || head[1] !== 'price')
      return reply.code(400).send({ error: 'bad_header', expected: 'title,price,compare_at,category,description,size,colour,stock,sku,status' });
    if (rows.length > 501) return reply.code(413).send({ error: 'too_many_rows', max: 500 });
    const cats = (await db.query<any>('select id,name,slug from categories where store_id=$1', [sid(req)])).rows;
    const catBy = new Map(cats.flatMap((c: any) => [[c.name.toLowerCase(), c.id], [c.slug.toLowerCase(), c.id]]));
    const existingTitles = new Set((await db.query<any>('select lower(title) as t from products where store_id=$1', [sid(req)])).rows.map((r: any) => r.t));
    const existingSkus = new Set((await db.query<any>('select sku from variants where store_id=$1', [sid(req)])).rows.map((r: any) => r.sku));
    const errors: { row: number; field: string; message: string }[] = [];
    const seenSku = new Set<string>(), seenVariant = new Set<string>();
    type Row = { title: string; price: number; compare: number | null; cat: string | null; desc: string; size: string; colour: string; stock: number; sku: string; status: string };
    const clean: Row[] = [];
    rows.slice(1).forEach((r, i) => {
      const rn = i + 2; // 1-based with header
      const g = (k: number) => (r[k] ?? '').trim();
      const title = g(0), price = moneyFrom(g(1)), compare = g(2) ? moneyFrom(g(2)) : null;
      const cat = g(3), desc = g(4).slice(0, 5000), size = g(5).slice(0, 12), colour = g(6).slice(0, 40);
      const stock = g(7) === '' ? 0 : Number(g(7));
      const sku = g(8).slice(0, 60) || `IMP-${Date.now().toString(36).toUpperCase()}-${rn}`;
      const status = ['draft', 'active', 'archived'].includes(g(9).toLowerCase()) ? g(9).toLowerCase() : 'draft';
      if (!title || title.length > 150) errors.push({ row: rn, field: 'title', message: 'Title is required (max 150 characters)' });
      if (price == null || price <= 0) errors.push({ row: rn, field: 'price', message: 'Price must be a number greater than 0 (rupees)' });
      if (g(2) && compare == null) errors.push({ row: rn, field: 'compare_at', message: 'Compare-at price must be a number' });
      if (compare != null && price != null && compare < price) errors.push({ row: rn, field: 'compare_at', message: 'Compare-at must be at least the selling price' });
      if (cat && !catBy.has(cat.toLowerCase())) errors.push({ row: rn, field: 'category', message: `No category named "${cat}"` });
      if (!Number.isInteger(stock) || stock < 0 || stock > 100000) errors.push({ row: rn, field: 'stock', message: 'Stock must be a whole number 0-100000' });
      if (existingSkus.has(sku) || seenSku.has(sku)) errors.push({ row: rn, field: 'sku', message: `SKU ${sku} is already used` });
      const vk = `${title.toLowerCase()}|${size.toLowerCase()}|${colour.toLowerCase()}`;
      if (seenVariant.has(vk)) errors.push({ row: rn, field: 'size', message: 'Duplicate size/colour for this product' });
      if (existingTitles.has(title.toLowerCase()) && !clean.some((c) => c.title.toLowerCase() === title.toLowerCase()))
        errors.push({ row: rn, field: 'title', message: 'A product with this title already exists' });
      seenSku.add(sku); seenVariant.add(vk);
      if (title && price != null) clean.push({ title, price: price!, compare, cat: cat ? (catBy.get(cat.toLowerCase()) ?? null) : null, desc, size, colour, stock: Number.isInteger(stock) ? stock : 0, sku, status });
    });
    const productCount = new Set(clean.map((c) => c.title.toLowerCase())).size;
    if (b.data.mode === 'preview' || errors.length)
      return reply.send({ ok: errors.length === 0, rows: rows.length - 1, products: productCount, errors, applied: false });
    let result: any;
    try {
      result = await db.transaction(async (tx) => {
      const byTitle = new Map<string, Row[]>();
      for (const c of clean) { const k = c.title.toLowerCase(); if (!byTitle.has(k)) byTitle.set(k, []); byTitle.get(k)!.push(c); }
      let pv = 0;
      for (const [, group] of byTitle) {
        const first = group[0]!;
        const pid = randomUUID();
        await tx.query(`insert into products(id,store_id,title,description,price_paise,compare_at_paise,category_id,status)
          values($1,$2,$3,$4,$5,$6,$7,$8)`, [pid, sid(req), first.title, first.desc, first.price, first.compare, first.cat, first.status]);
        await tx.query('insert into product_price_history(store_id,product_id,price_paise,compare_at_paise,changed_by) values($1,$2,$3,$4,$5)', [sid(req), pid, first.price, first.compare, uid(req)]);
        for (const c of group) {
          const vid = randomUUID();
          await tx.query('insert into variants(id,store_id,product_id,sku,size,colour,on_hand) values($1,$2,$3,$4,$5,$6,$7)', [vid, sid(req), pid, c.sku, c.size, c.colour, c.stock]);
          if (c.stock > 0)
            await tx.query("insert into stock_ledger(store_id,variant_id,delta,reason,balance_after,actor_id,note) values($1,$2,$3,'import',$4,$5,$6)", [sid(req), vid, c.stock, c.stock, uid(req), 'CSV import']);
          pv++;
        }
      }
      return { rows: clean.length, variants: pv };
      });
    } catch (e) { throw e; }
    await audit(sid(req), uid(req), 'product.import', 'store', sid(req), { rows: clean.length, products: productCount });
    return reply.code(201).send({ ok: true, rows: result.rows, products: productCount, variants: result.variants, errors: [], applied: true });
  });
}
