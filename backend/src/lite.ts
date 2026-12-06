import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { randomUUID, randomBytes } from 'node:crypto';
import type { Db } from './db.js';
import { esc } from './storefront.js';
import { refreshStatus, subOf } from './billing.js';
import { notify } from './notifications.js';
import { pushToStore } from './push.js';
import { LITE_CSS, LITE_JS } from './lite_ui.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;

export const LITE_PRICE_PAISE = 5900;
export const LITE_TRIAL_DAYS = 7;
export const LITE_PAID_DAYS = 30;
const MAX_IMAGES = 4;

// What a Lite store may call on the seller API. Everything else is refused, so the full-store
// features (orders, checkout, coupons, couriers, staff, reports) simply do not exist for Lite.
const ALLOWED = [
  /^\/v1\/stores\/[^/]+\/?$/,
  /^\/v1\/stores\/[^/]+\/lite(\/|$)/,
  /^\/v1\/stores\/[^/]+\/products\/[^/]+\/images(\/|$)/,
  /^\/v1\/stores\/[^/]+\/brand-image/,
  /^\/v1\/stores\/[^/]+\/slides/,
  /^\/v1\/stores\/[^/]+\/billing\/?$/,
  /^\/v1\/stores\/[^/]+\/billing\/lite-payments\/?$/,
];
const WA_ORDER_STATUS = ['new', 'preparing', 'ready', 'on_the_way', 'delivered', 'cancelled', 'returned'] as const;

const phone10 = z.string().regex(/^[6-9]\d{9}$/, 'ten digit Indian mobile number');
const money = z.number().int().min(1).max(100_000_000);
const optionsSchema = z.array(z.string().trim().min(1).max(20)).max(12);
const productSchema = z.object({
  title: z.string().trim().min(1).max(100),
  price_paise: money,
  compare_at_paise: money.nullable().optional(),
  description: z.string().max(1000).default(''),
  options: optionsSchema.default([]),
  colors: optionsSchema.default([]),
  sold_out: z.boolean().default(false),
  stock: z.number().int().min(0).max(100000).nullable().optional(),
  category_id: z.string().max(60).nullable().optional(),
});

const patchSchema = z.object({
  title: z.string().trim().min(1).max(100).optional(), price_paise: money.optional(), compare_at_paise: money.nullable().optional(),
  description: z.string().max(1000).optional(), options: optionsSchema.optional(), colors: optionsSchema.optional(), sold_out: z.boolean().optional(), stock: z.number().int().min(0).max(100000).nullable().optional(), category_id: z.string().max(60).nullable().optional(),
});
const rs = (paise: number) => 'Rs ' + (paise / 100).toLocaleString('en-IN', { maximumFractionDigits: 2 });
const slugify = (n: string) => n.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 28);


/** The single place that turns a confirmed payment into 30 more days. Manual UPI approval calls it today;
 *  a payment gateway webhook (Razorpay etc.) can call it later with its own note, nothing else changes. */
export async function activateLite(tx: { query: Db['query'] }, storeId: string, amountPaise: number, note: string) {
  const sub = (await tx.query<any>('select id, renews_at from subscriptions where store_id=$1', [storeId])).rows[0];
  const base = sub.renews_at && new Date(sub.renews_at) > new Date() ? new Date(sub.renews_at) : new Date();
  const end = new Date(base.getTime() + LITE_PAID_DAYS * 86400000);
  await tx.query("update subscriptions set status='active', renews_at=$2, grace_until=null where id=$1", [sub.id, end]);
  await tx.query("insert into billing_invoices(id,store_id,subscription_id,kind,amount_paise,status,period_start,period_end,note,paid_at) values($1,$2,$3,'charge',$4,'paid',$5,$6,$7,now())",
    [randomUUID(), storeId, sub.id, amountPaise, base, end, note]);
  return end;
}

export function registerLite(app: FastifyInstance, db: Db, audit: Audit) {
  const isLite = async (storeId: string) => (await db.query<any>('select lite from stores where id=$1', [storeId])).rows[0]?.lite === true;
  const imgOf = (url: string, w: number) => { const m = (app as any).media; return m?.derive ? m.derive(url, w) : url; };

  // ---- guard: Lite stores only reach the Lite allowlist
  app.addHook('preHandler', async (req, reply) => {
    const sid = (req.params as any)?.storeId;
    if (!sid || !(req as any).role) return;
    if (!(await isLite(sid))) return;
    const path = req.url.split('?')[0];
    if (!ALLOWED.some((r) => r.test(path))) return reply.code(403).send({ error: 'not_in_lite_plan' });
    if (req.method === 'POST' && /\/products\/[^/]+\/images\/?$/.test(path)) {
      const pid = path.split('/')[5];
      const c = Number((await db.query<any>('select count(*) c from product_images where product_id=$1', [pid])).rows[0].c);
      if (c >= MAX_IMAGES) return reply.code(422).send({ error: 'too_many_images', max: MAX_IMAGES });
    }
  });

  // ---- create a Lite store (name + WhatsApp number; logo is uploaded afterwards, optional)
  app.post('/v1/lite/stores', async (req, reply) => {
    const b = z.object({ name: z.string().trim().min(2).max(60), whatsapp: phone10 }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const uid = (req as any).userId as string;
    if ((await db.query('select 1 from memberships where user_id=$1', [uid])).rows.length) return reply.code(409).send({ error: 'already_has_store' });
    const id = randomUUID();
    let slug = '';
    for (let i = 0; i < 6 && !slug; i++) {
      const cand = (slugify(b.data.name) || 'store') + '-' + randomBytes(2).toString('hex');
      if (!(await db.query('select 1 from stores where slug=$1', [cand])).rows.length) slug = cand;
    }
    if (!slug) return reply.code(503).send({ error: 'try_again' });
    await db.transaction(async (tx) => {
      await tx.query("insert into stores(id,slug,name,created_by,status,lite,whatsapp_number,whatsapp_order_enabled,wizard_progress) values($1,$2,$3,$4,'published',true,$5,true,8)", [id, slug, b.data.name, uid, b.data.whatsapp]);
      await tx.query("insert into memberships(store_id,user_id,role) values($1,$2,'owner')", [id, uid]);
      await tx.query(`insert into subscriptions(id,store_id,plan_id,status,renews_at) values($1,$2,'plan_lite','active',now()+interval '${LITE_TRIAL_DAYS} days')`, ['sub_' + id, id]);
    });
    await audit(id, uid, 'lite.store.create', 'store', id, { slug });
    return reply.code(201).send({ id, slug, name: b.data.name, role: 'owner', lite: true });
  });

  // ---- seller overview: link, plan state, UPI details, 7 day taps
  const overview = async (storeId: string) => {
    const st = (await db.query<any>('select id,slug,name,logo_url,whatsapp_number,status from stores where id=$1', [storeId])).rows[0];
    const sub = await refreshStatus(db, await subOf(db, storeId));
    const left = sub.renews_at ? Math.max(0, Math.ceil((new Date(sub.renews_at).getTime() - Date.now()) / 86400000)) : 0;
    const paid = Number((await db.query<any>("select count(*) c from lite_payments where store_id=$1 and status='approved'", [storeId])).rows[0].c) > 0;
    const state = sub.status === 'expired' ? 'expired' : paid ? 'active' : 'trial';
    const set = async (k: string) => { const v = (await db.query<any>('select value from platform_settings where key=$1', [k])).rows[0]?.value; return typeof v === 'string' ? v : ''; };
    const payments = (await db.query<any>('select id,upi_ref,amount_paise,status,note,created_at,decided_at from lite_payments where store_id=$1 order by created_at desc limit 20', [storeId])).rows;
    const taps = (await db.query<any>("select coalesce(sum(n),0)::int t from lite_clicks where store_id=$1 and day>current_date-7", [storeId])).rows[0].t;
    return {
      store: st, plan: { code: 'lite', price_paise: LITE_PRICE_PAISE, state, days_left: left, renews_at: sub.renews_at, max_products: 50, trial_days: LITE_TRIAL_DAYS, paid_days: LITE_PAID_DAYS },
      pay: { upi_id: await set('lite_upi_id'), payee: await set('lite_upi_name'), amount_paise: LITE_PRICE_PAISE },
      payments, taps_7d: taps,
    };
  };
  app.get('/v1/stores/:storeId/lite', async (req) => overview((req.params as any).storeId));

  // ---- seller pays by UPI outside the app, then sends the reference; the platform admin confirms
  app.post('/v1/stores/:storeId/billing/lite-payments', async (req, reply) => {
    const sid = (req.params as any).storeId; const r = req as any;
    if (r.role !== 'owner') return reply.code(403).send({ error: 'forbidden' });
    if (!(await isLite(sid))) return reply.code(404).send({ error: 'not_found' });
    const b = z.object({ upi_ref: z.string().trim().regex(/^[A-Za-z0-9]{8,30}$/, 'UPI reference is 8 to 30 letters or digits') }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const pend = Number((await db.query<any>("select count(*) c from lite_payments where store_id=$1 and status='pending'", [sid])).rows[0].c);
    if (pend >= 3) return reply.code(429).send({ error: 'too_many_pending' });
    const dup = (await db.query('select 1 from lite_payments where upi_ref=$1', [b.data.upi_ref.toUpperCase()])).rows.length;
    if (dup) return reply.code(409).send({ error: 'reference_already_used' });
    const id = randomUUID();
    await db.query('insert into lite_payments(id,store_id,upi_ref,amount_paise) values($1,$2,$3,$4)', [id, sid, b.data.upi_ref.toUpperCase(), LITE_PRICE_PAISE]);
    await audit(sid, r.userId, 'lite.payment.submit', 'lite_payment', id, {});
    return reply.code(201).send({ id, status: 'pending' });
  });

  // ---- products (one call carries options and sold-out; photos go through the normal image route)
  const prodRow = `p.id,p.title,p.price_paise,p.compare_at_paise,p.description,p.sold_out,p.lite_stock as stock,p.lite_options as options,p.lite_colors as colors,p.lite_category_id as category_id,p.created_at,
    (select url from product_images i where i.product_id=p.id order by position,created_at limit 1) as image_url,
    (select count(*)::int from product_images i where i.product_id=p.id) as image_count,
    (select coalesce(sum(n),0)::int from lite_clicks c where c.product_id=p.id and c.day>current_date-7) as taps_7d`;
  app.get('/v1/stores/:storeId/lite/products', async (req) => {
    const sid = (req.params as any).storeId;
    const rows = (await db.query<any>(`select ${prodRow} from products p where p.store_id=$1 and p.status<>'archived' order by p.created_at desc`, [sid])).rows;
    return { products: rows.map((x) => ({ ...x, price_paise: Number(x.price_paise), compare_at_paise: x.compare_at_paise == null ? null : Number(x.compare_at_paise), thumb_url: x.image_url ? imgOf(x.image_url, 300) : null })), max: 50 };
  });
  app.post('/v1/stores/:storeId/lite/products', async (req, reply) => {
    const sid = (req.params as any).storeId; const r = req as any;
    const b = productSchema.safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const d = b.data;
    if (d.compare_at_paise != null && d.compare_at_paise < d.price_paise) return reply.code(400).send({ error: 'compare_at_below_price' });
    const id = randomUUID();
    await db.query("insert into products(id,store_id,title,description,price_paise,compare_at_paise,status,sold_out,lite_options,lite_category_id,lite_colors,lite_stock) values($1,$2,$3,$4,$5,$6,'active',$7,$8,$9,$10,$11)",
      [id, sid, d.title, d.description, d.price_paise, d.compare_at_paise ?? null, d.stock === 0 ? true : d.sold_out, JSON.stringify(d.options), await catOk(sid, d.category_id), JSON.stringify(d.colors), d.stock ?? null]);
    await audit(sid, r.userId, 'lite.product.create', 'product', id, {});
    return reply.code(201).send({ id });
  });
  app.patch('/v1/stores/:storeId/lite/products/:id', async (req, reply) => {
    const sid = (req.params as any).storeId; const id = (req.params as any).id; const r = req as any;
    const b = patchSchema.safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const cur = (await db.query<any>('select price_paise,compare_at_paise from products where id=$1 and store_id=$2', [id, sid])).rows[0];
    if (!cur) return reply.code(404).send({ error: 'not_found' });
    const d = b.data;
    const price = d.price_paise ?? Number(cur.price_paise);
    const cmp = d.compare_at_paise === undefined ? (cur.compare_at_paise == null ? null : Number(cur.compare_at_paise)) : d.compare_at_paise;
    if (cmp != null && cmp < price) return reply.code(400).send({ error: 'compare_at_below_price' });
    await db.query(`update products set title=coalesce($3,title), description=coalesce($4,description), price_paise=$5, compare_at_paise=$6,
      sold_out=coalesce($7,sold_out), lite_stock=case when $12::boolean then $13::int else lite_stock end, lite_options=coalesce($8::jsonb,lite_options), lite_colors=coalesce($11::jsonb,lite_colors), lite_category_id=case when $9::boolean then $10 else lite_category_id end, version=version+1 where id=$1 and store_id=$2`,
      [id, sid, d.title ?? null, d.description ?? null, price, cmp, (d.sold_out === true ? true : d.stock === undefined ? (d.sold_out ?? null) : d.stock === 0 ? true : d.stock === null ? (d.sold_out ?? null) : false), d.options ? JSON.stringify(d.options) : null, d.category_id !== undefined, d.category_id === undefined ? null : await catOk(sid, d.category_id), d.colors ? JSON.stringify(d.colors) : null, d.stock !== undefined, d.stock ?? null]);
    await audit(sid, r.userId, 'lite.product.update', 'product', id, {});
    return { ok: true };
  });
  app.delete('/v1/stores/:storeId/lite/products/:id', async (req, reply) => {
    const sid = (req.params as any).storeId; const id = (req.params as any).id; const r = req as any;
    const row = (await db.query('update products set status=\'archived\', version=version+1 where id=$1 and store_id=$2 returning id', [id, sid])).rows[0];
    if (!row) return reply.code(404).send({ error: 'not_found' });
    await audit(sid, r.userId, 'lite.product.delete', 'product', id, {});
    return { ok: true };
  });

  // ---- tap counter (no personal data: product, day, count)
  app.post('/public/:slug/lite-click', async (req, reply) => {
    const b = z.object({ product_id: z.string().max(60) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const s = (await db.query<any>('select id from stores where slug=$1 and lite', [(req.params as any).slug])).rows[0];
    if (!s) return reply.code(404).send({ error: 'not_found' });
    const p = (await db.query('select 1 from products where id=$1 and store_id=$2', [b.data.product_id, s.id])).rows.length;
    if (!p) return reply.code(404).send({ error: 'not_found' });
    await db.query('insert into lite_clicks(store_id,product_id,n) values($1,$2,1) on conflict(store_id,product_id,day) do update set n=lite_clicks.n+1', [s.id, b.data.product_id]);
    return { ok: true };
  });

  const loadLite = async (slug: string) => (await db.query<any>("select id,slug,name,logo_url,whatsapp_number,status from stores where slug=$1 and lite", [slug])).rows[0];


  const catOk = async (sid: string, cid: string | null | undefined) => {
    if (!cid) return null;
    const r = await db.query('select 1 from lite_categories where id=$1 and store_id=$2', [cid, sid]);
    return r.rows.length ? cid : null;
  };
  const DAYS = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'] as const;
  const hhmm = z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/);
  const hoursSchema = z.object(Object.fromEntries(DAYS.map((d) => [d, z.object({ closed: z.boolean(), open: hhmm, close: hhmm })]))).nullable();
  const settingsOut = async (sid: string) => {
    const s = (await db.query<any>('select name,whatsapp_number,brand_color,lite_tagline,lite_pay_note,lite_pickup,lite_delivery,lite_hours,logo_url,hero_url,lite_font,lite_about,lite_instagram,lite_address,lite_returns,lite_paused,lite_notify,lite_slides,lite_slideshow from stores where id=$1', [sid])).rows[0];
    const zones = (await db.query<any>('select id,name,fee_paise from lite_zones where store_id=$1 order by created_at', [sid])).rows;
    const cats = (await db.query<any>('select id,name,position from lite_categories where store_id=$1 order by position,created_at', [sid])).rows;
    return { paused: s.lite_paused, notify: s.lite_notify, name: s.name, whatsapp: s.whatsapp_number, brand_color: s.brand_color, tagline: s.lite_tagline, pay_note: s.lite_pay_note, pickup: s.lite_pickup, delivery: s.lite_delivery, hours: s.lite_hours, logo_url: s.logo_url, hero_url: s.hero_url, slides: (s.lite_slides || []).map((x: any) => x.url), slideshow: !!s.lite_slideshow, slideshow_live: !!s.lite_slideshow && (s.lite_slides || []).length >= 2, font: s.lite_font, about: s.lite_about, instagram: s.lite_instagram, address: s.lite_address, returns: s.lite_returns, zones: zones.map((z) => ({ ...z, fee_paise: Number(z.fee_paise) })), categories: cats };
  };
  app.get('/v1/stores/:storeId/lite/settings', async (req) => settingsOut((req.params as any).storeId));
  app.patch('/v1/stores/:storeId/lite/settings', async (req, reply) => {
    const sid = (req.params as any).storeId; const r = req as any;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ name: z.string().trim().min(2).max(60).optional(), whatsapp: phone10.optional(), brand_color: z.string().regex(/^#[0-9A-Fa-f]{6}$/).optional(),
      tagline: z.string().trim().max(120).optional(), pay_note: z.string().trim().max(200).optional(), pickup: z.boolean().optional(), delivery: z.boolean().optional(), hours: hoursSchema.optional(), font: z.enum(['modern', 'classic', 'friendly', 'elegant', 'bold']).optional(), about: z.string().trim().max(400).optional(),
      instagram: z.string().trim().max(120).regex(/^(https:\/\/(www\.)?instagram\.com\/[A-Za-z0-9._\/?=&%-]*|@?[A-Za-z0-9._]{1,30}|)$/, 'Instagram link or @name').optional(), address: z.string().trim().max(200).optional(), returns: z.string().trim().max(120).optional(), paused: z.boolean().optional(), notify: z.boolean().optional(), slideshow: z.boolean().optional() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const d = b.data;
    if (d.pickup === false && d.delivery === false) return reply.code(400).send({ error: 'need_one_order_type' });
    const cur = (await db.query<any>('select lite_pickup p, lite_delivery d from stores where id=$1', [sid])).rows[0];
    if ((d.pickup ?? cur.p) === false && (d.delivery ?? cur.d) === false) return reply.code(400).send({ error: 'need_one_order_type' });
    await db.query(`update stores set name=coalesce($2,name), whatsapp_number=coalesce($3,whatsapp_number), brand_color=coalesce($4,brand_color), lite_tagline=coalesce($5,lite_tagline), lite_font=coalesce($11,lite_font), lite_about=coalesce($12,lite_about), lite_instagram=coalesce($13,lite_instagram), lite_address=coalesce($14,lite_address), lite_returns=coalesce($15,lite_returns),
      lite_pay_note=coalesce($6,lite_pay_note), lite_pickup=coalesce($7,lite_pickup), lite_delivery=coalesce($8,lite_delivery),
      lite_hours=case when $9::boolean then $10::jsonb else lite_hours end where id=$1`,
      [sid, d.name ?? null, d.whatsapp ?? null, d.brand_color ?? null, d.tagline ?? null, d.pay_note ?? null, d.pickup ?? null, d.delivery ?? null, d.hours !== undefined, d.hours === undefined ? null : JSON.stringify(d.hours), d.font ?? null, d.about ?? null, d.instagram === undefined ? null : d.instagram.replace(/^@/, '').replace(/^(?!https:)(.+)$/, 'https://instagram.com/$1'), d.address ?? null, d.returns ?? null]);
    if (d.paused !== undefined || d.notify !== undefined) await db.query('update stores set lite_paused=coalesce($2,lite_paused), lite_notify=coalesce($3,lite_notify) where id=$1', [sid, d.paused ?? null, d.notify ?? null]);
    if (d.slideshow !== undefined) {
      await db.query('update stores set lite_slideshow=$2 where id=$1', [sid, d.slideshow]);
    }
    await audit(sid, r.userId, 'lite.settings', 'store', sid, {});
    return settingsOut(sid);
  });
  app.post('/v1/stores/:storeId/lite/categories', async (req, reply) => {
    const sid = (req.params as any).storeId;
    const b = z.object({ name: z.string().trim().min(1).max(40) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const n = Number((await db.query<any>('select count(*) c from lite_categories where store_id=$1', [sid])).rows[0].c);
    if (n >= 12) return reply.code(422).send({ error: 'too_many_categories', max: 12 });
    if ((await db.query('select 1 from lite_categories where store_id=$1 and lower(name)=lower($2)', [sid, b.data.name])).rows.length) return reply.code(409).send({ error: 'exists' });
    const id = randomUUID();
    await db.query('insert into lite_categories(id,store_id,name,position) values($1,$2,$3,$4)', [id, sid, b.data.name, n]);
    return reply.code(201).send({ id, name: b.data.name });
  });
  app.patch('/v1/stores/:storeId/lite/categories/:cid', async (req, reply) => {
    const sid = (req.params as any).storeId;
    const b = z.object({ name: z.string().trim().min(1).max(40) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const r = await db.query('update lite_categories set name=$3 where id=$1 and store_id=$2 returning id', [(req.params as any).cid, sid, b.data.name]);
    return r.rows.length ? { ok: true } : reply.code(404).send({ error: 'not_found' });
  });
  app.delete('/v1/stores/:storeId/lite/categories/:cid', async (req, reply) => {
    const sid = (req.params as any).storeId; const cid = (req.params as any).cid;
    await db.query('update products set lite_category_id=null where lite_category_id=$1 and store_id=$2', [cid, sid]);
    const r = await db.query('delete from lite_categories where id=$1 and store_id=$2 returning id', [cid, sid]);
    return r.rows.length ? { ok: true } : reply.code(404).send({ error: 'not_found' });
  });
  app.post('/v1/stores/:storeId/lite/categories/:cid/move', async (req, reply) => {
    const sid = (req.params as any).storeId; const cid = (req.params as any).cid;
    const b = z.object({ dir: z.enum(['up', 'down']) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const cats = (await db.query<any>('select id,position from lite_categories where store_id=$1 order by position,created_at', [sid])).rows;
    const i = cats.findIndex((c) => c.id === cid);
    if (i < 0) return reply.code(404).send({ error: 'not_found' });
    const j = b.data.dir === 'up' ? i - 1 : i + 1;
    if (j < 0 || j >= cats.length) return { ok: true };
    await db.query('update lite_categories set position=$3 where id=$1 and store_id=$2', [cats[i].id, sid, cats[j].position]);
    await db.query('update lite_categories set position=$3 where id=$1 and store_id=$2', [cats[j].id, sid, cats[i].position]);
    return { ok: true };
  });
  app.post('/v1/stores/:storeId/lite/products/bulk-category', async (req, reply) => {
    const sid = (req.params as any).storeId;
    const b = z.object({ product_ids: z.array(z.string().max(60)).min(1).max(100), category_id: z.string().max(60).nullable() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const cat = await catOk(sid, b.data.category_id);
    const r = await db.query('update products set lite_category_id=$3, version=version+1 where store_id=$1 and id=any($2) returning id', [sid, b.data.product_ids, cat]);
    return { ok: true, moved: r.rows.length };
  });
  const zoneSchema = z.object({ name: z.string().trim().min(1).max(40), fee_paise: z.number().int().min(0).max(1_000_000) });
  app.post('/v1/stores/:storeId/lite/zones', async (req, reply) => {
    const sid = (req.params as any).storeId;
    const b = zoneSchema.safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    if (Number((await db.query<any>('select count(*) c from lite_zones where store_id=$1', [sid])).rows[0].c) >= 10) return reply.code(422).send({ error: 'too_many_zones', max: 10 });
    const id = randomUUID();
    await db.query('insert into lite_zones(id,store_id,name,fee_paise) values($1,$2,$3,$4)', [id, sid, b.data.name, b.data.fee_paise]);
    return reply.code(201).send({ id });
  });
  app.patch('/v1/stores/:storeId/lite/zones/:zid', async (req, reply) => {
    const b = zoneSchema.partial().safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const r = await db.query('update lite_zones set name=coalesce($3,name), fee_paise=coalesce($4,fee_paise) where id=$1 and store_id=$2 returning id', [(req.params as any).zid, (req.params as any).storeId, b.data.name ?? null, b.data.fee_paise ?? null]);
    return r.rows.length ? { ok: true } : reply.code(404).send({ error: 'not_found' });
  });
  app.delete('/v1/stores/:storeId/lite/zones/:zid', async (req, reply) => {
    const r = await db.query('delete from lite_zones where id=$1 and store_id=$2 returning id', [(req.params as any).zid, (req.params as any).storeId]);
    return r.rows.length ? { ok: true } : reply.code(404).send({ error: 'not_found' });
  });

  // ---- customers: built from stored orders (no separate table)
  app.get('/v1/stores/:storeId/lite/customers', async (req) => {
    const rows = (await db.query<any>(`select customer_phone as phone, (array_agg(customer_name order by created_at desc))[1] as name, count(*)::int orders,
      coalesce(sum(total_paise) filter (where status not in ('cancelled','returned')),0) total, max(created_at) last_order from lite_orders where store_id=$1 group by customer_phone order by max(created_at) desc limit 500`, [(req.params as any).storeId])).rows;
    return { customers: rows.map((x) => ({ ...x, total_paise: Number(x.total) })) };
  });

  // ---- dashboard numbers + start-selling checklist
  // Sales for any date range (IST days, from and to included, up to 366 days). Cancelled and returned orders are not counted.
  app.get('/v1/stores/:storeId/lite/sales', async (req, reply) => {
    const sid = (req.params as any).storeId;
    const q = z.object({ from: z.string().regex(/^\d{4}-\d{2}-\d{2}$/), to: z.string().regex(/^\d{4}-\d{2}-\d{2}$/) }).safeParse(req.query);
    if (!q.success) return reply.code(400).send({ error: 'invalid_range' });
    const a = Date.parse(q.data.from + 'T00:00:00Z'), b = Date.parse(q.data.to + 'T00:00:00Z');
    if (!Number.isFinite(a) || !Number.isFinite(b) || b < a || (b - a) / 86400000 > 365) return reply.code(400).send({ error: 'invalid_range' });
    const days = (await db.query<any>(`select to_char(d::date,'YYYY-MM-DD') as day,
        coalesce((select sum(o.total_paise) from lite_orders o where o.store_id=$1 and o.status not in ('cancelled','returned') and (o.created_at at time zone 'Asia/Kolkata')::date=d::date),0) as total,
        (select count(*) from lite_orders o where o.store_id=$1 and o.status not in ('cancelled','returned') and (o.created_at at time zone 'Asia/Kolkata')::date=d::date)::int as n
      from generate_series($2::date, $3::date, interval '1 day') d order by d`, [sid, q.data.from, q.data.to])).rows;
    const trend = days.map((r) => ({ day: r.day, n: r.n, total_paise: Number(r.total) }));
    return { from: q.data.from, to: q.data.to, total_paise: trend.reduce((m, x) => m + x.total_paise, 0), orders: trend.reduce((m, x) => m + x.n, 0), trend };
  });

  app.get('/v1/stores/:storeId/lite/dashboard', async (req) => {
    const sid = (req.params as any).storeId;
    const one = async (q: string) => (await db.query<any>(q, [sid])).rows[0];
    const wk = await one("select coalesce(sum(total_paise) filter (where status not in ('cancelled','returned')),0) t, (count(*) filter (where status not in ('cancelled','returned')))::int n from lite_orders where store_id=$1 and created_at > now()-interval '7 days'");
    const day = await one("select coalesce(sum(total_paise) filter (where status not in ('cancelled','returned')),0) t, (count(*) filter (where status not in ('cancelled','returned')))::int n from lite_orders where store_id=$1 and created_at >= date_trunc('day', now() at time zone 'Asia/Kolkata') at time zone 'Asia/Kolkata'");
    const tot = await one('select count(*)::int n from lite_orders where store_id=$1');
    const trend = (await db.query<any>("select to_char(d::date,'YYYY-MM-DD') as day, (select count(*) from lite_orders o where o.store_id=$1 and o.status not in ('cancelled','returned') and (o.created_at at time zone 'Asia/Kolkata')::date=d::date)::int as n from generate_series((now() at time zone 'Asia/Kolkata')::date-6,(now() at time zone 'Asia/Kolkata')::date,interval '1 day') d", [sid])).rows;
    const top = (await db.query<any>("select (array_agg(i->>'title' order by o.created_at desc))[1] title, sum((i->>'qty')::int)::int qty from lite_orders o, jsonb_array_elements(o.items) i where o.store_id=$1 and o.status not in ('cancelled','returned') group by coalesce(i->>'product_id', i->>'title') order by 2 desc limit 5", [sid])).rows;
    const recent = (await db.query<any>('select id,number,customer_name,total_paise,status,created_at from lite_orders where store_id=$1 order by created_at desc limit 5', [sid])).rows;
    const st = await one('select logo_url,hero_url,lite_slideshow,lite_slides,lite_hours,lite_pay_note,lite_shared_at from stores where id=$1');
    const prods = Number((await one("select count(*) c from products where store_id=$1 and status='active'")).c);
    const zones = Number((await one('select count(*) c from lite_zones where store_id=$1')).c);
    const shared = Number((await one('select count(*) c from lite_clicks where store_id=$1')).c) > 0 || tot.n > 0 || !!st.lite_shared_at;
    // Brand needs the logo plus what the storefront actually shows on top: a cover photo, or an active slideshow (2+ photos).
    // Asking for a cover when the slideshow replaced it made this item impossible to finish.
    const logoDone = !!st.logo_url;
    const coverDone = !!st.hero_url || (st.lite_slideshow === true && Array.isArray(st.lite_slides) && st.lite_slides.length >= 2);
    return { week: { total_paise: Number(wk.t), orders: wk.n }, today: { total_paise: Number(day.t), orders: day.n }, total_orders: tot.n, trend, top_products: top,
      recent: recent.map((r) => ({ ...r, total_paise: Number(r.total_paise) })),
      checklist: [
        { key: 'products', done: prods > 0 }, { key: 'brand', done: logoDone && coverDone, logo: logoDone, cover: coverDone, slideshow: st.lite_slideshow == true }, { key: 'payments', done: !!st.lite_pay_note },
        { key: 'zones', done: zones > 0 }, { key: 'share', done: shared }, { key: 'hours', done: !!st.lite_hours, optional: true }] };
  });

  // The seller tapped Share in the app: remember it so the share checklist item clears at once,
  // even before the first storefront click or order comes in.
  app.post('/v1/stores/:storeId/lite/shared', async (req) => {
    await db.query('update stores set lite_shared_at=coalesce(lite_shared_at, now()) where id=$1', [(req.params as any).storeId]);
    return { ok: true };
  });


  // ---- public catalogue JSON for the Lite storefront page (one call: store, categories, products, zones, hours)
  const openNow = (hours: any) => {
    if (!hours) return { set: false, open: true };
    const ist = new Date(Date.now() + 5.5 * 3600000);
    const day = DAYS[(ist.getUTCDay() + 6) % 7]; const h = hours[day];
    const mins = ist.getUTCHours() * 60 + ist.getUTCMinutes();
    const t = (x: string) => Number(x.slice(0, 2)) * 60 + Number(x.slice(3));
    const yd = hours[DAYS[(ist.getUTCDay() + 5) % 7]];
    const spill = !!yd && !yd.closed && t(yd.open) > t(yd.close) && mins < t(yd.close); // yesterday's late hours run past midnight
    const open = spill || (!!h && !h.closed && (t(h.open) <= t(h.close) ? mins >= t(h.open) && mins < t(h.close) : mins >= t(h.open)));
    return { set: true, open, today: h ?? null };
  };
  app.get('/public/:slug/lite-store', async (req, reply) => {
    const s = (await db.query<any>("select id,slug,name,logo_url,hero_url,lite_slides,lite_slideshow,brand_color,whatsapp_number,status,lite_tagline,lite_pay_note,lite_pickup,lite_delivery,lite_hours,lite_font,lite_about,lite_instagram,lite_address,lite_returns,lite_paused from stores where slug=$1 and lite", [(req.params as any).slug])).rows[0];
    if (!s) return reply.code(404).send({ error: 'not_found' });
    const sub = await refreshStatus(db, await subOf(db, s.id));
    if (sub?.status === 'expired' || s.status !== 'published') return reply.code(403).send({ error: 'store_unavailable' });
    const cats = (await db.query<any>('select id,name from lite_categories where store_id=$1 order by position,created_at', [s.id])).rows;
    const zones = (await db.query<any>('select id,name,fee_paise from lite_zones where store_id=$1 order by created_at', [s.id])).rows;
    const prods = (await db.query<any>(`select p.id,p.title,p.description,p.price_paise,p.compare_at_paise,p.sold_out,p.lite_stock as stock,p.lite_options as options,p.lite_colors as colors,p.lite_category_id as category_id,
      (select coalesce(json_agg(i.url order by i.position,i.created_at),'[]'::json) from product_images i where i.product_id=p.id) as images
      from products p where p.store_id=$1 and p.status='active' order by p.created_at desc limit 50`, [s.id])).rows;
    reply.header('cache-control', 'no-cache');
    return {
      store: { paused: s.lite_paused, name: s.name, slug: s.slug, logo: s.logo_url ? imgOf(s.logo_url, 160) : null, hero: s.hero_url ? imgOf(s.hero_url, 1400) : null, slides: s.lite_slideshow && (s.lite_slides || []).length >= 2 ? (s.lite_slides as any[]).map((x) => imgOf(x.url, 1200)) : [], color: s.brand_color || '#1b6b4f', font: s.lite_font || 'modern', about: s.lite_about || '', instagram: s.lite_instagram || '', address: s.lite_address || '', returns: s.lite_returns || '', tagline: s.lite_tagline, pay_note: s.lite_pay_note,
        pickup: s.lite_pickup, delivery: s.lite_delivery, whatsapp: waNum(s.whatsapp_number), hours: s.lite_hours, status: openNow(s.lite_hours) },
      categories: cats, zones: zones.map((z) => ({ ...z, fee_paise: Number(z.fee_paise) })),
      products: prods.map((p) => ({ stock: p.stock, id: p.id, title: p.title, description: p.description, price_paise: Number(p.price_paise), compare_at_paise: p.compare_at_paise == null ? null : Number(p.compare_at_paise), sold_out: p.sold_out, options: p.options, colors: p.colors ?? [], category_id: p.category_id,
        images: (p.images as string[]).map((u) => ({ thumb: imgOf(u, 500), full: imgOf(u, 900) })) })),
    };
  });

  // ---- Lite orders: cash on delivery, stored, then the customer sends the order text on WhatsApp
  const waNum = (n: any) => { const d = String(n ?? '').replace(/\D/g, '').slice(-10); return /^[6-9]\d{9}$/.test(d) ? '91' + d : ''; };
  const orderText = (storeName: string, o: { number: number; name: string; phone: string; method: string; address: string; note: string; items: any[]; total: number; fee?: number; zone?: string; pay?: string }) =>
    [`Hello ${storeName},`, '', `I would like to place order #${o.number}.`, '', ...o.items.map((i) => `${i.qty} x ${i.title}${i.option || i.color ? ' (' + [i.option, i.color].filter(Boolean).join(', ') + ')' : ''}: ${rs(i.unit_price_paise * i.qty)}`), '',
      ...(o.fee ? [`Delivery (${o.zone}): ${rs(o.fee)}`] : []), `Total: ${rs(o.total)} (cash on ${o.method === 'delivery' ? 'delivery' : 'pickup'})`, '', `Name: ${o.name}`, `Phone: ${o.phone}`,
      o.method === 'delivery' ? `Address: ${o.address}` : 'Pickup from the store', ...(o.note ? [`Note: ${o.note}`] : []), '', 'Thank you.'].join('\n');
  const orderItems = z.array(z.object({ product_id: z.string().max(60), qty: z.number().int().min(1).max(20), option: z.string().max(20).optional(), color: z.string().max(20).optional() })).min(1).max(30);
  // Orders are on by default. Set LITE_ORDERS=off in the environment to switch the order endpoints off (nothing stored or listed, data kept).
  app.addHook('preHandler', async (req, reply) => {
    if (process.env.LITE_ORDERS !== 'off') return;
    const path = req.url.split('?')[0];
    const list = /^\/v1\/stores\/[^/]+\/lite\/orders$/.test(path);
    const other = /^\/public\/[^/]+\/lite-orders$/.test(path) || /^\/v1\/stores\/[^/]+\/lite\/orders\//.test(path);
    if (list && req.method === 'GET') return reply.send({ orders: [], counts: { new: 0, preparing: 0, ready: 0, on_the_way: 0, delivered: 0, cancelled: 0 }, today: { orders: 0, total_paise: 0 } });
    if (list || other) return reply.code(410).send({ error: 'orders_on_whatsapp', message: 'Orders are taken on WhatsApp.' });
  });
  app.post('/public/:slug/lite-orders', async (req, reply) => {
    const key = req.headers['idempotency-key'];
    if (typeof key !== 'string' || key.length < 8 || key.length > 80) return reply.code(400).send({ error: 'idempotency_key_required' });
    const b = z.object({
      items: orderItems,
      customer: z.object({ name: z.string().trim().min(1).max(80), phone: phone10 }),
      method: z.enum(['pickup', 'delivery']),
      zone_id: z.string().max(60).optional(),
      address: z.string().trim().max(300).default(''),
      note: z.string().trim().max(300).default(''),
    }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    if (b.data.method === 'delivery' && b.data.address.length < 6) return reply.code(400).send({ error: 'address_required' });
    if (b.data.method === 'delivery' && !/(^|\D)[1-9]\d{5}(\D|$)/.test(b.data.address)) return reply.code(400).send({ error: 'pincode_required' });
    const s = await loadLite((req.params as any).slug);
    if (!s) return reply.code(404).send({ error: 'not_found' });
    const sub = await refreshStatus(db, await subOf(db, s.id));
    if (sub?.status === 'expired' || s.status !== 'published') return reply.code(403).send({ error: 'store_unavailable' });
    const d = b.data;
    const full = (await db.query<any>('select lite_pickup,lite_delivery,lite_paused from stores where id=$1', [s.id])).rows[0];
    if (full.lite_paused) return reply.code(403).send({ error: 'shop_paused' });
    if ((d.method === 'pickup' && !full.lite_pickup) || (d.method === 'delivery' && !full.lite_delivery)) return reply.code(422).send({ error: 'order_type_unavailable' });
    let zone: any = null;
    if (d.method === 'delivery') {
      const nz = Number((await db.query<any>('select count(*) c from lite_zones where store_id=$1', [s.id])).rows[0].c);
      if (nz) {
        zone = (await db.query<any>('select id,name,fee_paise from lite_zones where id=$1 and store_id=$2', [d.zone_id ?? '', s.id])).rows[0];
        if (!zone) return reply.code(422).send({ error: 'zone_required' });
      }
    }
    try {
      const out = await db.transaction(async (tx) => {
        const prior = (await tx.query<any>('select id,number,items,total_paise,status,delivery_fee_paise,zone_name from lite_orders where store_id=$1 and idempotency_key=$2', [s.id, key])).rows[0];
        if (prior) return { replay: true, row: prior };
        const items: any[] = [];
        for (const it of d.items) {
          const p = (await tx.query<any>("select id,title,price_paise,sold_out,lite_stock,lite_options,lite_colors from products where id=$1 and store_id=$2 and status='active'", [it.product_id, s.id])).rows[0];
          if (!p) throw Object.assign(new Error('x'), { http: 422, body: { error: 'product_unavailable', product_id: it.product_id } });
          if (p.sold_out) throw Object.assign(new Error('x'), { http: 409, body: { error: 'sold_out', product_id: p.id, title: p.title } });
          if (p.lite_stock !== null) {
            const up = await tx.query<any>('update products set lite_stock=lite_stock-$2, sold_out=(lite_stock-$2=0) where id=$1 and lite_stock>=$2 returning lite_stock', [p.id, it.qty]);
            if (!up.rows.length) { const left = (await tx.query<any>('select lite_stock from products where id=$1', [p.id])).rows[0]?.lite_stock ?? 0; throw Object.assign(new Error('x'), { http: 409, body: { error: left > 0 ? 'not_enough_stock' : 'sold_out', product_id: p.id, title: p.title, left } }); }
          }
          const opts: string[] = (Array.isArray(p.lite_options) ? p.lite_options : []).filter((o: string) => o !== 'Free'); // 'Free' alone means no size to pick
          if (opts.length && !(it.option && opts.includes(it.option))) throw Object.assign(new Error('x'), { http: 422, body: { error: 'option_required', product_id: p.id, title: p.title } });
          const cols: string[] = Array.isArray(p.lite_colors) ? p.lite_colors : [];
          items.push({ product_id: p.id, title: p.title, option: opts.length ? it.option : undefined, color: it.color && cols.includes(it.color) ? it.color : undefined, qty: it.qty, unit_price_paise: Number(p.price_paise) });
        }
        const fee = zone ? Number(zone.fee_paise) : 0;
        const total = items.reduce((a, i) => a + i.unit_price_paise * i.qty, 0) + fee;
        const seq = (await tx.query<any>('update stores set lite_order_seq=lite_order_seq+1 where id=$1 returning lite_order_seq', [s.id])).rows[0].lite_order_seq;
        const id = randomUUID();
        await tx.query('insert into lite_orders(id,store_id,number,idempotency_key,customer_name,customer_phone,method,address,note,items,total_paise,zone_name,delivery_fee_paise,confirm_token) values($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14)',
          [id, s.id, seq, key, d.customer.name, d.customer.phone, d.method, d.method === 'delivery' ? d.address : '', d.note, JSON.stringify(items), total, zone?.name ?? '', fee, randomBytes(24).toString('base64url')]);
        return { replay: false, row: { id, number: seq, items, total_paise: total, status: 'new', delivery_fee_paise: fee, zone_name: zone?.name ?? '' } };
      });
      const o = out.row; const items = o.items as any[];
      const text = orderText(s.name, { number: o.number, name: d.customer.name, phone: d.customer.phone, method: d.method, address: d.address, note: d.note, items, total: Number(o.total_paise), fee: Number(o.delivery_fee_paise ?? 0), zone: o.zone_name });
      const wa = waNum(s.whatsapp_number);
      if (!out.replay) await notify(db, s.id, 'new_order', `New order #${o.number}`, `${d.customer.name} · ${rs(Number(o.total_paise))}`, 'lite_order', o.id);
      if (!out.replay) pushToStore(db, s.id, `New order #${o.number}`, `${d.customer.name} · ${rs(Number(o.total_paise))}`, { order_id: o.id });
      return reply.code(out.replay ? 200 : 201).send({ id: o.id, number: o.number, status: o.status, total_paise: Number(o.total_paise), replay: out.replay, whatsapp_text: text, whatsapp_url: wa ? `https://wa.me/${wa}?text=${encodeURIComponent(text)}` : null });
    } catch (e: any) { if (e?.http) return reply.code(e.http).send(e.body); throw e; }
  });

  // The owner's phone registers its push token here; every phone signed in to the shop gets new-order pushes.
  app.post('/v1/stores/:storeId/lite/devices', async (req, reply) => {
    const sid = (req.params as any).storeId;
    const b = z.object({ token: z.string().min(20).max(400) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    await db.query('insert into device_tokens(token,store_id,user_id) values($1,$2,$3) on conflict (token) do update set store_id=$2, user_id=$3, updated_at=now()', [b.data.token, sid, (req as any).userId ?? null]);
    return { ok: true };
  });
  app.delete('/v1/stores/:storeId/lite/devices', async (req, reply) => {
    const sid = (req.params as any).storeId;
    const b = z.object({ token: z.string().min(20).max(400) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    await db.query('delete from device_tokens where token=$1 and store_id=$2', [b.data.token, sid]);
    return { ok: true };
  });

  const orderOut = (r: any) => ({ id: r.id, number: r.number, customer_name: r.customer_name, customer_phone: r.customer_phone, method: r.method, address: r.address, zone_name: r.zone_name, delivery_fee_paise: Number(r.delivery_fee_paise), note: r.note, items: r.items, total_paise: Number(r.total_paise), status: r.status, created_at: r.created_at, updated_at: r.updated_at,
    confirm_url: r.confirm_token ? `${process.env.PUBLIC_BASE_URL || 'https://fashion-saas.onrender.com'}/c/${r.confirm_token}` : null, confirmed_by: r.confirmed_by ?? null, confirmed_at: r.confirmed_at ?? null, cancel_reason: r.cancel_reason ?? '', cancelled_by: r.cancelled_by ?? null,
    shipped_at: r.shipped_at ?? null, delivered_at: r.delivered_at ?? null, returned_at: r.returned_at ?? null, courier: r.courier ?? '', tracking: r.tracking ?? '' });
  app.get('/v1/stores/:storeId/lite/orders', async (req) => {
    const sid = (req.params as any).storeId; const st = (req.query as any)?.status;
    const ok = (WA_ORDER_STATUS as readonly string[]).includes(st);
    const bf = (req.query as any)?.before; const bd = typeof bf === 'string' && bf.length < 40 && !Number.isNaN(Date.parse(bf)) ? new Date(bf).toISOString() : null;
    const rows = (await db.query<any>(`select * from lite_orders where store_id=$1 ${ok ? 'and status=$2' : ''} ${bd ? `and created_at < $${ok ? 3 : 2}` : ''} order by created_at desc limit 200`, [sid, ...(ok ? [st] : []), ...(bd ? [bd] : [])])).rows;
    const c = (await db.query<any>("select status, count(*)::int n, coalesce(sum(total_paise),0) t from lite_orders where store_id=$1 group by status", [sid])).rows;
    const cnt: any = { new: 0, preparing: 0, ready: 0, on_the_way: 0, delivered: 0, cancelled: 0, returned: 0 }; c.forEach((x) => { cnt[x.status] = x.n; });
    const today = (await db.query<any>("select (count(*) filter (where status not in ('cancelled','returned')))::int n, coalesce(sum(total_paise) filter (where status not in ('cancelled','returned')),0) t from lite_orders where store_id=$1 and created_at >= date_trunc('day', now() at time zone 'Asia/Kolkata') at time zone 'Asia/Kolkata'", [sid])).rows[0];
    return { orders: rows.map(orderOut), more: rows.length >= 200, counts: cnt, today: { orders: today.n, total_paise: Number(today.t) } };
  });

  // seller creates an order by hand (counter sale, phone order). Same server-side pricing as the storefront.
  app.post('/v1/stores/:storeId/lite/orders', async (req, reply) => {
    const sid = (req.params as any).storeId;
    const b = z.object({
      items: orderItems,
      customer: z.object({ name: z.string().trim().max(80).default(''), phone: z.string().trim().max(15).default('') }).default({ name: '', phone: '' }),
      method: z.enum(['pos', 'pickup', 'delivery']).default('pos'),
      zone_id: z.string().max(60).optional(),
      address: z.string().trim().max(300).default(''),
      note: z.string().trim().max(300).default(''),
      complete: z.boolean().default(false),
    }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const d = b.data;
    const sub = await refreshStatus(db, await subOf(db, sid));
    if (sub?.status === 'expired') return reply.code(402).send({ error: 'plan_expired' });
    if (d.method === 'delivery' && d.address.length < 6) return reply.code(400).send({ error: 'address_required' });
    let zone: any = null;
    if (d.method === 'delivery' && d.zone_id) {
      zone = (await db.query<any>('select id,name,fee_paise from lite_zones where id=$1 and store_id=$2', [d.zone_id, sid])).rows[0];
      if (!zone) return reply.code(422).send({ error: 'zone_required' });
    }
    try {
      const out = await db.transaction(async (tx) => {
        const items: any[] = [];
        for (const it of d.items) {
          const p = (await tx.query<any>("select id,title,price_paise,lite_options,lite_colors from products where id=$1 and store_id=$2 and status='active'", [it.product_id, sid])).rows[0];
          if (!p) throw Object.assign(new Error('x'), { http: 422, body: { error: 'product_unavailable', product_id: it.product_id } });
          const opts: string[] = (Array.isArray(p.lite_options) ? p.lite_options : []).filter((o: string) => o !== 'Free'); // 'Free' alone means no size to pick
          if (opts.length && !(it.option && opts.includes(it.option))) throw Object.assign(new Error('x'), { http: 422, body: { error: 'option_required', product_id: p.id, title: p.title } });
          const cols: string[] = Array.isArray(p.lite_colors) ? p.lite_colors : [];
          items.push({ product_id: p.id, title: p.title, option: opts.length ? it.option : undefined, color: it.color && cols.includes(it.color) ? it.color : undefined, qty: it.qty, unit_price_paise: Number(p.price_paise) });
        }
        const fee = zone ? Number(zone.fee_paise) : 0;
        const total = items.reduce((a, i) => a + i.unit_price_paise * i.qty, 0) + fee;
        const seq = (await tx.query<any>('update stores set lite_order_seq=lite_order_seq+1 where id=$1 returning lite_order_seq', [sid])).rows[0].lite_order_seq;
        const id = randomUUID();
        const status = d.complete ? 'delivered' : 'new';
        await tx.query('insert into lite_orders(id,store_id,number,customer_name,customer_phone,method,address,note,items,total_paise,zone_name,delivery_fee_paise,status) values($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13)',
          [id, sid, seq, d.customer.name || 'Walk-in', d.customer.phone, d.method, d.method === 'delivery' ? d.address : '', d.note, JSON.stringify(items), total, zone?.name ?? '', fee, status]);
        return { id, number: seq, total_paise: total, status };
      });
      await audit(sid, (req as any).userId, 'lite.order.manual', 'lite_order', out.id, {});
      return reply.code(201).send(out);
    } catch (e: any) { if (e?.http) return reply.code(e.http).send(e.body); throw e; }
  });
  app.get('/v1/stores/:storeId/lite/orders/:oid', async (req, reply) => {
    const r = (await db.query<any>('select * from lite_orders where id=$1 and store_id=$2', [(req.params as any).oid, (req.params as any).storeId])).rows[0];
    if (!r) return reply.code(404).send({ error: 'not_found' });
    return orderOut(r);
  });
  const FLOW: Record<string, string[]> = { new: ['preparing', 'cancelled'], preparing: ['ready', 'on_the_way', 'delivered', 'cancelled'], ready: ['on_the_way', 'delivered', 'cancelled'], on_the_way: ['delivered', 'returned', 'cancelled'], delivered: [], cancelled: [], returned: [] };
  const restock = async (orderId: string) => {
    const o = (await db.query<any>('select items from lite_orders where id=$1', [orderId])).rows[0];
    for (const it of (o?.items ?? []) as any[]) await db.query('update products set lite_stock=lite_stock+$2, sold_out=case when lite_stock=0 then false else sold_out end where id=$1 and lite_stock is not null', [it.product_id, it.qty]);
  };
  app.post('/v1/stores/:storeId/lite/orders/:oid/status', async (req, reply) => {
    const sid = (req.params as any).storeId; const oid = (req.params as any).oid;
    const b = z.object({ status: z.enum(WA_ORDER_STATUS), reason: z.string().trim().max(100).optional(), courier: z.string().trim().max(40).optional(), tracking: z.string().trim().max(100).optional() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const cur = (await db.query<any>('select status, method from lite_orders where id=$1 and store_id=$2', [oid, sid])).rows[0];
    if (!cur) return reply.code(404).send({ error: 'not_found' });
    if (b.data.status === 'on_the_way' && cur.method !== 'delivery') return reply.code(409).send({ error: 'bad_transition', from: cur.status, to: b.data.status });
    if (!FLOW[cur.status].includes(b.data.status)) return reply.code(409).send({ error: 'bad_transition', from: cur.status, to: b.data.status });
    if (b.data.status === 'cancelled') { await db.query("update lite_orders set status='cancelled', cancel_reason=$3, cancelled_by='seller', updated_at=now() where id=$1 and store_id=$2", [oid, sid, b.data.reason ?? '']); await restock(oid); }
    else await db.query(`update lite_orders set status=$3, updated_at=now(),
      confirmed_at = case when $3 in ('preparing','ready','on_the_way','delivered') then coalesce(confirmed_at, now()) else confirmed_at end,
      confirmed_by = case when $3 in ('preparing','ready','on_the_way','delivered') then coalesce(confirmed_by, 'seller') else confirmed_by end,
      shipped_at = case when $3='on_the_way' then now() else shipped_at end,
      courier = case when $3='on_the_way' then $4 else courier end, tracking = case when $3='on_the_way' then $5 else tracking end,
      delivered_at = case when $3='delivered' then now() else delivered_at end, returned_at = case when $3='returned' then now() else returned_at end
      where id=$1 and store_id=$2`, [oid, sid, b.data.status, b.data.courier ?? '', b.data.tracking ?? '']);
    await audit(sid, (req as any).userId, 'lite.order.' + b.data.status, 'lite_order', oid, {});
    return { ok: true, status: b.data.status };
  });

  // ---- customer confirm link: GET only shows the order (link previews and scanners cannot change anything); the buttons POST
  const tokOk = (t: any) => typeof t === 'string' && /^[A-Za-z0-9_-]{20,64}$/.test(t);
  const byToken = async (t: string) => (await db.query<any>('select o.*, s.name store_name, s.whatsapp_number, s.brand_color, s.logo_url from lite_orders o join stores s on s.id=o.store_id where o.confirm_token=$1', [t])).rows[0];
  const cpage = (reply: any, code: number, body: string, o?: any) => {
    const col = /^#[0-9a-fA-F]{6}$/.test(o?.brand_color ?? '') ? o.brand_color : '#1b6b4f';
    const hd = o ? `<div class="h">${o.logo_url ? `<img src="${esc(imgOf(o.logo_url, 120))}" alt="" width="46" height="46">` : `<span class="lg">${esc(String(o.store_name).slice(0, 1).toUpperCase())}</span>`}<div><div class="sn">${esc(o.store_name)}</div><div class="m">Order confirmation</div></div></div>` : '';
    return reply.code(code).header('content-type', 'text/html; charset=utf-8').header('cache-control', 'no-store').header('x-robots-tag', 'noindex').send(
    `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="robots" content="noindex"><title>Confirm your order</title><style>:root{--c:${col}}*{box-sizing:border-box}body{margin:0;font:16px/1.5 system-ui,-apple-system,Segoe UI,Roboto,sans-serif;background:#f4efe6;color:#1d1a16}.c{max-width:460px;margin:0 auto;padding:18px 16px 40px}.h{display:flex;align-items:center;gap:12px;padding:6px 2px 14px;border-bottom:3px solid var(--c)}.h img,.lg{width:46px;height:46px;border-radius:8px;object-fit:cover;background:var(--c);color:#fff;display:flex;align-items:center;justify-content:center;font-weight:800;font-size:20px}.sn{font-weight:800;font-size:20px;line-height:1.2}.b{background:#fffdf8;border:2px solid #1d1a16;border-radius:6px;padding:16px;margin-top:16px;box-shadow:4px 4px 0 #1d1a16}h1{font-size:22px;margin:0 0 8px;font-weight:800}button{display:block;width:100%;border:2px solid #1d1a16;border-radius:6px;padding:14px;font:800 17px system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin-top:12px;cursor:pointer}button:disabled{opacity:.6}.y{background:var(--c);color:#fff;box-shadow:3px 3px 0 #1d1a16}.n{background:#fffdf8;color:#b3261e;border-color:#b3261e}.m{color:#6b6257;font-size:14px}.r{display:flex;justify-content:space-between;gap:10px;padding:3px 0}.t{border-top:2px dashed #1d1a16;margin-top:8px;padding-top:8px}.tl{list-style:none;margin:10px 0 0;padding:0}.tl li{position:relative;display:flex;gap:12px;padding:0 0 16px;color:#9a9186}.tl li:last-child{padding-bottom:0}.tl li:not(:last-child):before{content:'';position:absolute;left:8px;top:18px;bottom:-2px;width:2px;background:#d8d0c2}.tl li.d{color:#1d1a16}.tl li.d:not(:last-child):before{background:var(--c)}.dt{flex:none;width:18px;height:18px;border-radius:50%;border:2px solid #cfc6b6;background:#fffdf8;margin-top:2px}.tl li.d .dt{background:var(--c);border-color:var(--c)}.tl li.cur .dt{box-shadow:0 0 0 4px #0002}.tl li.x .dt{background:#b3261e;border-color:#b3261e}.tl li.x b{color:#b3261e}a{text-decoration:none}select{width:100%;padding:12px;font:inherit;border-radius:6px;border:2px solid #1d1a16;margin-top:10px;background:#fff}</style></head><body><div class="c">${hd}${body}</div></body></html>`);
  };
  const fmtT = (d: any) => d ? new Date(d).toLocaleString('en-IN', { timeZone: 'Asia/Kolkata', day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit', hour12: true }) : '';
  const timeline = (o: any) => {
    const pickup = o.method !== 'delivery';
    const st = o.status as string;
    const dead = st === 'cancelled' || st === 'returned';
    const steps: { label: string; at: any; note?: string }[] = [
      { label: 'Order placed', at: o.created_at },
      { label: 'Confirmed', at: o.confirmed_at ?? (['preparing', 'ready', 'on_the_way', 'delivered'].includes(st) ? o.updated_at : null) },
      pickup ? { label: 'Ready for pickup', at: st === 'ready' || st === 'delivered' ? (st === 'ready' ? o.updated_at : o.delivered_at) : null }
        : { label: 'Shipped', at: o.shipped_at ?? (st === 'on_the_way' || st === 'delivered' ? o.updated_at : null) },
      { label: pickup ? 'Picked up' : 'Delivered', at: o.delivered_at ?? (st === 'delivered' ? o.updated_at : null) },
    ];
    const rows = steps.map((x, k) => {
      const done = !!x.at; const cur = done && !steps[k + 1]?.at && !dead;
      return `<li class="${done ? 'd' : ''}${cur ? ' cur' : ''}"><span class="dt"></span><div><b>${esc(x.label)}</b>${done ? `<div class="m">${esc(fmtT(x.at))}</div>` : ''}${x.note && done ? `<div class="m">${esc(x.note)}</div>` : ''}</div></li>`;
    }).join('');
    const end = st === 'cancelled' ? `<li class="d x"><span class="dt"></span><div><b>Cancelled</b><div class="m">${esc(fmtT(o.updated_at))}${o.cancel_reason ? ' | ' + esc(o.cancel_reason) : ''}</div></div></li>`
      : st === 'returned' ? `<li class="d x"><span class="dt"></span><div><b>Returned to the store</b><div class="m">${esc(fmtT(o.returned_at ?? o.updated_at))}</div></div></li>` : '';
    return `<div class="b"><h1 style="font-size:18px">Order progress</h1><ol class="tl">${rows}${end}</ol></div>`;
  };
  app.get('/c/:token', async (req, reply) => {
    const t = (req.params as any).token; const o = tokOk(t) ? await byToken(t) : null;
    if (!o) return cpage(reply, 404, '<div class="b"><h1>Link not found</h1><p class="m">This link is not valid. Please contact the store.</p></div>');
    const items = (o.items as any[]).map((i) => `<div class="r"><span>${esc(`${i.qty} x ${i.title}${i.option || i.color ? ' (' + [i.option, i.color].filter(Boolean).join(', ') + ')' : ''}`)}</span><span>${esc(rs(i.unit_price_paise * i.qty))}</span></div>`).join('');
    const sum = `<div class="b"><h1>Order #${o.number}</h1><div class="m">${esc(o.customer_name)}</div>${items}<div class="r t"><b>Total (cash on ${o.method === 'delivery' ? 'delivery' : 'pickup'})</b><b>${esc(rs(Number(o.total_paise)))}</b></div>${o.method === 'delivery' ? `<p class="m">Deliver to: ${esc(o.address)}</p>` : '<p class="m">Pickup from the store</p>'}</div>`;
    const tl = timeline(o);
    const wa = String(o.whatsapp_number ?? '').replace(/\D/g, '').slice(-10);
    const help = /^[6-9]\d{9}$/.test(wa) ? `<p class="m" style="text-align:center;margin-top:18px">Questions? <a href="https://wa.me/91${wa}?text=${encodeURIComponent('Hello, I have a question about my order #' + o.number)}" style="color:var(--c);font-weight:700">Chat with ${esc(o.store_name)}</a></p>` : '';
    const msg = (title: string, text: string) => `<div class="b"><h1>${esc(title)}</h1><p class="m">${esc(text)}</p></div>`;
    if (o.status === 'cancelled') return cpage(reply, 200, msg('Order cancelled', 'This order was cancelled.') + sum + tl + help, o);
    if (o.status === 'returned') return cpage(reply, 200, msg('Order returned', 'This parcel came back to the store.') + sum + tl + help, o);
    if (o.status !== 'new') {
      const head2 = o.status === 'delivered' ? msg(o.method === 'delivery' ? 'Delivered' : 'Picked up', 'Thank you for shopping with ' + o.store_name + '.') : o.status === 'on_the_way' ? msg('Your order is on the way', 'The store has shipped your order.') : msg('Order confirmed', 'Thank you. The store is getting your order ready.');
      return cpage(reply, 200, head2 + tl + sum + help, o);
    }
    return cpage(reply, 200, `<div class="b"><h1>Please confirm your order</h1><p class="m">Tap Confirm if you placed this order and the address is right.</p><button class="y" id="y">Yes, confirm my order</button><select id="r" aria-label="Reason"><option value="">If not, why? (optional)</option><option>I did not order this</option><option>Changed my mind</option><option>Wrong address or number</option><option>Ordered by mistake</option></select><button class="n" id="n">Cancel this order</button><p class="m" id="e" role="alert"></p></div>` + sum + tl + help + `<script>function go(a){var y=document.getElementById('y'),n=document.getElementById('n');y.disabled=n.disabled=true;fetch(location.pathname,{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({action:a,reason:document.getElementById('r').value})}).then(function(r){return r.json()}).then(function(j){if(j.ok){location.reload()}else{document.getElementById('e').textContent='Could not save. Please try again.';y.disabled=n.disabled=false}}).catch(function(){document.getElementById('e').textContent='No connection. Please try again.';y.disabled=n.disabled=false})}document.getElementById('y').onclick=function(){go('confirm')};document.getElementById('n').onclick=function(){go('cancel')}</script>`, o);
  });
  app.post('/c/:token', async (req, reply) => {
    const t = (req.params as any).token; const o = tokOk(t) ? await byToken(t) : null;
    if (!o) return reply.code(404).send({ error: 'not_found' });
    const b = z.object({ action: z.enum(['confirm', 'cancel']), reason: z.string().trim().max(100).optional() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    if (b.data.action === 'confirm') {
      if (o.status === 'cancelled') return reply.code(409).send({ error: 'cancelled' });
      if (o.status !== 'new') return { ok: true, status: o.status };
      const u = await db.query<any>("update lite_orders set status='preparing', confirmed_by='customer', confirmed_at=now(), updated_at=now() where id=$1 and status='new' returning id", [o.id]);
      if (u.rows.length) {
        await notify(db, o.store_id, 'new_order', `Order #${o.number} confirmed`, `${o.customer_name} confirmed the order`, 'lite_order', o.id);
        pushToStore(db, o.store_id, `Order #${o.number} confirmed`, `${o.customer_name} confirmed the order`, { order_id: o.id });
        await audit(o.store_id, null, 'lite.order.customer_confirm', 'lite_order', o.id, {});
      }
      return { ok: true, status: 'preparing' };
    }
    if (o.status === 'cancelled') return { ok: true, status: 'cancelled' };
    if (!['new', 'preparing'].includes(o.status)) return reply.code(409).send({ error: 'too_late' });
    const reason = b.data.reason || 'Cancelled by customer';
    const u = await db.query<any>("update lite_orders set status='cancelled', cancel_reason=$2, cancelled_by='customer', updated_at=now() where id=$1 and status in ('new','preparing') returning id", [o.id, reason]);
    if (u.rows.length) {
      await restock(o.id);
      await notify(db, o.store_id, 'new_order', `Order #${o.number} cancelled`, `${o.customer_name}: ${reason}`, 'lite_order', o.id);
      pushToStore(db, o.store_id, `Order #${o.number} cancelled by customer`, reason, { order_id: o.id });
      await audit(o.store_id, null, 'lite.order.customer_cancel', 'lite_order', o.id, {});
    }
    return { ok: true, status: 'cancelled' };
  });

  // ---- platform admin: confirm UPI payments
  const adminOnly = async (req: any, reply: any) => {
    const u = (await db.query<any>('select platform_role, is_platform_admin from users where id=$1', [req.userId])).rows[0];
    if (!(u?.platform_role === 'owner' || (!u?.platform_role && u?.is_platform_admin))) { reply.code(403).send({ error: 'platform_owner_required' }); return false; }
    return true;
  };
  app.get('/v1/admin/lite/payments', async (req, reply) => {
    if (!(await adminOnly(req, reply))) return;
    const status = (req.query as any)?.status;
    const rows = (await db.query<any>(`select lp.id, lp.upi_ref, lp.amount_paise, lp.status, lp.created_at, lp.decided_at, s.name as store_name, s.slug, s.whatsapp_number
      from lite_payments lp join stores s on s.id=lp.store_id ${['pending', 'approved', 'rejected'].includes(status) ? 'where lp.status=$1' : ''} order by lp.created_at desc limit 200`,
      ['pending', 'approved', 'rejected'].includes(status) ? [status] : [])).rows;
    return { payments: rows };
  });
  app.post('/v1/admin/lite/payments/:id/:action', async (req, reply) => {
    if (!(await adminOnly(req, reply))) return;
    const { id, action } = req.params as any;
    if (action !== 'approve' && action !== 'reject') return reply.code(404).send({ error: 'not_found' });
    const out = await db.transaction(async (tx) => {
      const p = (await tx.query<any>("update lite_payments set status=$2, decided_at=now(), decided_by=$3 where id=$1 and status='pending' returning store_id, upi_ref, amount_paise", [id, action === 'approve' ? 'approved' : 'rejected', (req as any).userId])).rows[0];
      if (!p) return null;
      if (action === 'approve') await activateLite(tx, p.store_id, p.amount_paise, 'Lite, UPI ref ' + p.upi_ref);
      return p;
    });
    if (!out) return reply.code(409).send({ error: 'not_pending' });
    await audit(out.store_id, (req as any).userId, 'lite.payment.' + action, 'lite_payment', id, {});
    return { ok: true };
  });

  // ---- public storefront for Lite stores (runs before the full-store handlers)
  const page = (reply: any, code: number, title: string, body: string, extra = '') => reply.code(code).header('content-type', 'text/html; charset=utf-8').header('cache-control', 'no-cache').send(
`<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${esc(title)}</title>${extra}
<style>
:root{--ink:#121212;--mut:#6b6b6b;--line:#e6e6e6;--bg:#fff;--btn:#25a244}
*{box-sizing:border-box}body{margin:0;font:16px/1.5 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;color:var(--ink);background:var(--bg)}
a{color:inherit;text-decoration:none}.wrap{max-width:1000px;margin:0 auto;padding:0 16px}
header{border-bottom:1px solid var(--line)}header .wrap{display:flex;align-items:center;gap:12px;padding:14px 16px}
.logo{width:44px;height:44px;border-radius:50%;object-fit:cover;background:#f1f1f1;flex:none;display:flex;align-items:center;justify-content:center;font-weight:600}
h1{font-size:20px;margin:0;font-weight:600;letter-spacing:-.01em}
.grid{display:grid;grid-template-columns:repeat(2,1fr);gap:20px 12px;padding:18px 0 40px}@media(min-width:700px){.grid{grid-template-columns:repeat(4,1fr);gap:28px 18px}}
.card{display:block;min-width:0}.im{aspect-ratio:4/5;background:#f3f3f3;border-radius:4px;overflow:hidden;position:relative}.im img{width:100%;height:100%;object-fit:cover;display:block}
.ph{display:flex;align-items:center;justify-content:center;height:100%;font-size:40px;color:#aaa}.t{margin-top:8px;font-size:15px;overflow-wrap:anywhere}.pr{font-size:15px;color:var(--ink)}.was{color:var(--mut);text-decoration:line-through;margin-right:6px}
.tag{position:absolute;left:8px;top:8px;background:#fff;border:1px solid var(--line);border-radius:20px;font-size:12px;padding:2px 10px}
.search{width:100%;padding:11px 12px;border:1px solid var(--line);border-radius:6px;font:inherit;margin-top:16px}
.pdp{display:grid;gap:20px;padding:16px 0 40px}@media(min-width:760px){.pdp{grid-template-columns:1.1fr 1fr;gap:40px}}
.gal{display:flex;overflow-x:auto;scroll-snap-type:x mandatory;gap:8px;-webkit-overflow-scrolling:touch}.gal .s{flex:0 0 100%;scroll-snap-align:center;aspect-ratio:4/5;background:#f3f3f3;border-radius:4px;overflow:hidden}.gal img{width:100%;height:100%;object-fit:cover;display:block}
.opts{display:flex;flex-wrap:wrap;gap:8px;margin:8px 0 0}.opts button{border:1px solid var(--line);background:#fff;border-radius:20px;padding:8px 16px;font:inherit;cursor:pointer;min-height:40px}.opts button[aria-pressed=true]{background:var(--ink);color:#fff;border-color:var(--ink)}
.qty{display:inline-flex;align-items:center;border:1px solid var(--line);border-radius:6px;margin-top:8px}.qty button{width:44px;height:44px;border:0;background:none;font-size:20px;cursor:pointer}.qty span{min-width:36px;text-align:center}
.btn{display:block;width:100%;border:0;border-radius:6px;background:var(--btn);color:#fff;padding:14px;font:600 16px system-ui;cursor:pointer;margin-top:18px;min-height:48px}.btn[disabled]{background:#bbb;cursor:not-allowed}
.sec{background:#fff;color:var(--ink);border:1px solid var(--ink);margin-top:10px}.mut{color:var(--mut)}.err{color:#b00020;font-size:14px;min-height:20px;margin-top:8px}
.crumb{font-size:14px;color:var(--mut);padding-top:14px}.empty{text-align:center;padding:70px 16px}footer{border-top:1px solid var(--line);padding:18px 0;color:var(--mut);font-size:13px;text-align:center}
</style></head><body>${body}</body></html>`);

  const head = (s: any) => `<header><div class="wrap"><a href="/s/${esc(s.slug)}" style="display:flex;align-items:center;gap:12px">${s.logo_url ? `<img class="logo" src="${esc(imgOf(s.logo_url, 120))}" alt="${esc(s.name)} logo" width="44" height="44">` : `<span class="logo" aria-hidden="true">${esc(s.name.slice(0, 1).toUpperCase())}</span>`}<h1>${esc(s.name)}</h1></a></div></header>`;
  const closed = async (reply: any, s: any) => {
    const sub = await refreshStatus(db, await subOf(db, s.id));
    if (sub?.status !== 'expired' && s.status === 'published') return false;
    page(reply, 200, s.name, `${head(s)}<div class="wrap empty"><h2>This store is temporarily unavailable</h2><p class="mut">Please check back soon.</p></div>`, '<meta name="robots" content="noindex">');
    return true;
  };

  app.addHook('preHandler', async (req, reply) => {
    const m = /^\/s\/([^/?]+)(\/[^?]*)?(\?.*)?$/.exec(req.url);
    if (!m || req.method !== 'GET') return;
    const s = await loadLite(decodeURIComponent(m[1]));
    if (!s) return;
    const rest = (m[2] ?? '').replace(/\/+$/, '');
    if (rest === '/sitemap.xml') return;
    if (await closed(reply, s)) return reply;
    // every Lite page is one small app (home, category, product, cart, checkout) that reads /public/:slug/lite-store
    let code = 200; let ogt = s.name; let ogi: string | null = s.logo_url ? imgOf(s.logo_url, 600) : null;
    const pm = /^\/p\/([^/]+)$/.exec(rest);
    if (pm) {
      const p = (await db.query<any>("select title from products where id=$1 and store_id=$2 and status='active'", [decodeURIComponent(pm[1]), s.id])).rows[0];
      if (!p) code = 404;
      if (p) { ogt = `${p.title} | ${s.name}`; const im = (await db.query<any>('select url from product_images where product_id=$1 order by position,created_at limit 1', [decodeURIComponent(pm[1])])).rows[0]; if (im) ogi = imgOf(im.url, 900); }
    }
    const ico = (d: string) => `<svg viewBox="0 0 24 24" fill="none" stroke="#333" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${d}</svg>`;
    reply.code(code).header('content-type', 'text/html; charset=utf-8').header('cache-control', 'no-cache').send(
`<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${esc(ogt)}</title>
<meta property="og:title" content="${esc(ogt)}">${ogi ? `<meta property="og:image" content="${esc(ogi)}">` : ''}<link rel="preconnect" href="https://res.cloudinary.com" crossorigin><link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin><link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Urbanist:wght@400;500;600;700;800&display=swap"><style>${LITE_CSS}</style></head><body>
<header class="top"><div class="bar"><button class="ic hb" id="hbtn" aria-label="Menu">${ico('<path d="M4 7h16M4 12h16M4 17h16"/>')}</button><a class="brand" href="#/"><span class="lg" id="lgo"></span><span id="bn"></span></a>
<label class="sbox">${ico('<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/>')}<input id="q" type="search" placeholder="Search products..." aria-label="Search products"></label>
<div class="ics"><button class="ic" id="sbtn" aria-label="Search">${ico('<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/>')}</button>
<button class="ic" id="fbtn" aria-label="Favourites">${ico('<path d="M12 21s-7-4.6-9.3-9A5.3 5.3 0 0 1 12 6a5.3 5.3 0 0 1 9.3 6c-2.3 4.4-9.3 9-9.3 9z"/>')}</button>
<button class="ic" id="cbtn" aria-label="Cart">${ico('<path d="M5 8h14l-1 12H6z"/><path d="M9 8V6a3 3 0 0 1 6 0v2"/>')}<span class="dot" id="cn" style="display:none">0</span></button></div></div>
<div class="srch" id="srch"><input id="q2" type="search" placeholder="Search products" aria-label="Search products"></div><nav class="tabs" id="tabs" aria-label="Categories"></nav></header>
<main class="wrap" id="main"></main><footer><div class="in" id="foot"></div><div class="copy" id="copy"></div></footer>
<a class="wab" id="wab" href="#" style="display:none" aria-label="Chat on WhatsApp"><svg viewBox="0 0 24 24"><path d="M12 2a10 10 0 0 0-8.6 15L2 22l5.2-1.4A10 10 0 1 0 12 2zm5.2 14c-.2.6-1.3 1.2-1.8 1.2-.5.1-1 .2-3.3-.7-2.8-1.2-4.6-4-4.7-4.2-.1-.2-1.1-1.5-1.1-2.8s.7-2 1-2.3c.2-.3.5-.3.7-.3h.5c.2 0 .4 0 .6.5l.8 1.9c.1.2.1.4 0 .5l-.4.6c-.1.2-.3.3-.1.6.2.3.8 1.3 1.7 2.1 1.1 1 2 1.3 2.3 1.4.3.1.4.1.6-.1l.8-1c.2-.3.4-.2.6-.1l1.8.9c.3.1.5.2.5.3.1.2.1.8-.1 1.4z"/></svg></a>
<div class="sbar" id="sbar"></div><div class="cbar" id="cbar"><button class="btn" type="button"></button></div><div class="mask" id="mask"></div>
<aside class="sheet l" id="menu" aria-label="Menu"><h3>Menu<button class="ic" id="mx" aria-label="Close menu">${ico('<path d="M6 6l12 12M18 6L6 18"/>')}</button></h3><div class="sb" id="dbody"></div><div class="sf" id="dfoot"></div></aside>
<aside class="sheet" id="cart" aria-label="Cart"><h3>My cart<button class="ic" id="cx" aria-label="Close cart">${ico('<path d="M6 6l12 12M18 6L6 18"/>')}</button></h3><div class="sb" id="cbody"></div><div class="sf" id="cfoot"></div></aside>
<div id="toast" role="status" style="position:fixed;left:50%;bottom:90px;transform:translateX(-50%);background:#222;color:#fff;padding:8px 16px;border-radius:20px;opacity:0;transition:opacity .2s;z-index:60;pointer-events:none"></div>
<script>window.__SLUG=${JSON.stringify(s.slug).replace(/</g, '\\u003c')};${LITE_JS}</script></body></html>`);
    return reply;
  });
}
