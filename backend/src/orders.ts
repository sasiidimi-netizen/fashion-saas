import { resolveCoupon, redeemCoupon, releaseCoupon, CouponError } from './coupons.js';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { randomUUID } from 'node:crypto';
import type { Db, Queryable } from './db.js';
import { notify, customerMessage } from './notifications.js';
import { createPayment, expireUnpaidOrders, type PaymentProvider } from './payments.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;

// Allowed seller-driven transitions (spec 8.3). Payment state is separate.
export const TRANSITIONS: Record<string, string[]> = {
  new: ['confirmed', 'cancelled'], confirmed: ['packed', 'cancelled'], packed: ['shipped', 'cancelled'],
  shipped: ['delivered'], delivered: [], cancelled: [],
};

class Fail extends Error { constructor(public code: number, public body: object) { super('fail'); } }

export function registerOrders(app: FastifyInstance, db: Db, audit: Audit, provider?: PaymentProvider) {
  const items = z.array(z.object({ variant_id: z.string(), qty: z.number().int().min(1).max(20) })).min(1).max(30);

  async function store(slug: string) {
    return (await db.query<any>("select id,name,shipping_flat_paise,cod_enabled,cod_fee_paise,serviceable_pincodes from stores where slug=$1 and status='published'", [slug])).rows[0];
  }
  // Prices always come from the database, never from the client.
  async function price(tx: Queryable, storeId: string, lines: { variant_id: string; qty: number }[], lock: boolean) {
    const out: any[] = [];
    const seen = new Set<string>();
    for (const l of lines) {
      if (seen.has(l.variant_id)) throw new Fail(400, { error: 'duplicate_line' });
      seen.add(l.variant_id);
      const r = await tx.query<any>(
        `select v.id,v.sku,v.size,v.colour,coalesce(v.price_paise,p.price_paise) as price,p.id as product_id,p.category_id,p.title,(v.on_hand-v.reserved) as avail,
        (select i.url from product_images i where i.product_id=p.id order by i.position,i.created_at limit 1) as image_url,
        (select coalesce(array_agg(cp.collection_id),'{}') from collection_products cp where cp.product_id=p.id) as collection_ids
         from variants v join products p on p.id=v.product_id where v.id=$1 and v.store_id=$2 and p.status='active'`, [l.variant_id, storeId]);
      const v = r.rows[0];
      if (!v) throw new Fail(422, { error: 'unavailable', variant_id: l.variant_id });
      out.push({ ...v, price: Number(v.price), qty: l.qty });
    }
    void lock; return out;
  }
  const totals = (s: any, lines: any[], method: 'cod' | 'online', discount = 0) => {
    const subtotal = lines.reduce((t, l) => t + l.price * l.qty, 0);
    const shipping = Number(s.shipping_flat_paise), fee = method === 'cod' ? Number(s.cod_fee_paise) : 0;
    return { subtotal_paise: subtotal, discount_paise: discount, shipping_paise: shipping, fee_paise: fee, total_paise: subtotal - discount + shipping + fee };
  };
  const couponFail = (e: unknown) => { if (e instanceof CouponError) throw new Fail(422, { error: 'coupon_invalid', reason: e.reason, message: e.text }); throw e; };

  // ---- public storefront API (no auth, store must be published)
  app.get('/public/:slug/products', async (req, reply) => {
    const s = await store((req.params as any).slug);
    if (!s) return reply.code(404).send({ error: 'not_found' });
    const r = await db.query(
      `select p.id,p.title,p.description,p.price_paise,p.compare_at_paise,
        (select coalesce(json_agg(i.url order by i.position,i.created_at),'[]'::json) from product_images i where i.product_id=p.id) as images,
        (select coalesce(json_agg(json_build_object('id',v.id,'size',v.size,'colour',v.colour,'price_paise',coalesce(v.price_paise,p.price_paise),'in_stock',(v.on_hand-v.reserved)>0) order by v.size,v.colour),'[]'::json) from variants v where v.product_id=p.id) as variants
       from products p where p.store_id=$1 and p.status='active' order by p.created_at desc limit 100`, [s.id]);
    return { store: { name: s.name }, products: r.rows };
  });

  app.post('/public/:slug/quote', async (req, reply) => {
    const b = z.object({ items, payment_method: z.enum(['cod', 'online']).default('cod'), coupon_code: z.string().max(24).optional(), phone: z.string().regex(/^[6-9]\d{9}$/).optional() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const s = await store((req.params as any).slug);
    if (!s) return reply.code(404).send({ error: 'not_found' });
    if (b.data.payment_method === 'cod' && !s.cod_enabled) return reply.code(422).send({ error: 'cod_disabled' });
    try {
      const lines = await price(db, s.id, b.data.items, false);
      const short = lines.filter((l) => l.avail < l.qty).map((l) => ({ variant_id: l.id, available: Math.max(0, Number(l.avail)) }));
      let cp: any = null;
      try { cp = await resolveCoupon(db, s.id, b.data.coupon_code, lines, Number(s.shipping_flat_paise), b.data.phone); } catch (e) { couponFail(e); }
      return { lines: lines.map((l) => ({ variant_id: l.id, title: l.title, qty: l.qty, unit_price_paise: l.price, image_url: l.image_url ?? null, variant: [l.size, l.colour].filter(Boolean).join(' / ') })), ...totals(s, lines, b.data.payment_method, cp?.discount ?? 0), coupon: cp ? { code: cp.coupon.code, kind: cp.coupon.kind, auto: !b.data.coupon_code } : null, out_of_stock: short };
    } catch (e) { if (e instanceof Fail) return reply.code(e.code).send(e.body); throw e; }
  });

  app.post('/public/:slug/orders', async (req, reply) => {
    const key = req.headers['idempotency-key'];
    if (typeof key !== 'string' || key.length < 8 || key.length > 80) return reply.code(400).send({ error: 'idempotency_key_required' });
    const b = z.object({
      items, coupon_code: z.string().max(24).optional(), payment_method: z.enum(['cod', 'online']).default('cod'), // online runs through the payment adapter (test mode; real gateways are provider-blocked)
      customer: z.object({ name: z.string().min(1).max(100), phone: z.string().regex(/^[6-9]\d{9}$/), email: z.string().email().optional() }),
      address: z.object({ line1: z.string().min(3).max(200), line2: z.string().max(200).optional(), city: z.string().min(2).max(60), state: z.string().min(2).max(60), pincode: z.string().regex(/^[1-9]\d{5}$/) }),
      marketing_opt_in: z.boolean().optional(), // separate, unchecked by default (spec 6.5)
    }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const s = await store((req.params as any).slug);
    if (!s) return reply.code(404).send({ error: 'not_found' });
    const method = b.data.payment_method;
    if (method === 'cod' && !s.cod_enabled) return reply.code(422).send({ error: 'cod_disabled' });
    // 6.3/6.5: when the seller limits delivery to certain PINs/prefixes, enforce it at order time.
    const pins: string[] = s.serviceable_pincodes ?? [];
    if (pins.length && !pins.some((x) => b.data.address.pincode.startsWith(x)))
      return reply.code(422).send({ error: 'delivery_unavailable', message: 'This store does not deliver to your PIN code yet.' });
    if (method === 'online' && !provider) return reply.code(422).send({ error: 'online_unavailable' });
    if (provider) await expireUnpaidOrders(db);
    const d = b.data;
    try {
      const res = await db.transaction(async (tx) => {
        const prior = await tx.query<any>('select id,number,status,total_paise from orders where store_id=$1 and idempotency_key=$2', [s.id, key]);
        if (prior.rows[0]) return { replay: true, order: prior.rows[0] };
        const lines = await price(tx, s.id, d.items, true);
        // Reserve stock atomically: the UPDATE only succeeds if enough is free.
        for (const l of lines.sort((x, y) => x.id.localeCompare(y.id))) {
          const r = await tx.query<any>('update variants set reserved=reserved+$1 where id=$2 and store_id=$3 and on_hand-reserved>=$1 returning id, on_hand', [l.qty, l.id, s.id]);
          if (!r.rows.length) throw new Fail(409, { error: 'out_of_stock', variant_id: l.id });
          await tx.query("insert into stock_ledger(store_id,variant_id,delta,reason,balance_after,actor_id,note) values($1,$2,0,'reservation',$3,$4,$5)",
            [s.id, l.id, r.rows[0].on_hand, null, `${l.qty} reserved for order`]);
        }
        let cp: any = null;
        try { cp = await resolveCoupon(tx, s.id, d.coupon_code, lines, Number(s.shipping_flat_paise), d.customer.phone); } catch (e) { couponFail(e); }
        const t = totals(s, lines, method, cp?.discount ?? 0);
        const seq = (await tx.query<any>('update stores set order_seq=order_seq+1 where id=$1 returning order_seq', [s.id])).rows[0].order_seq;
        const id = randomUUID();
        await tx.query(
          `insert into orders(id,store_id,number,idempotency_key,payment_method,customer_name,customer_phone,customer_email,address,subtotal_paise,shipping_paise,fee_paise,total_paise,discount_paise,coupon_code)
           values($1,$2,$3,$4,$13,$5,$6,$7,$8,$9,$10,$11,$12,$14,$15)`,
          [id, s.id, seq, key, d.customer.name, d.customer.phone, d.customer.email ?? null, JSON.stringify(d.address), t.subtotal_paise, t.shipping_paise, t.fee_paise, t.total_paise, method, t.discount_paise, cp?.coupon.code ?? null]);
        if (cp) { try { await redeemCoupon(tx, cp.coupon, id, s.id, d.customer.phone, cp.discount); } catch (e) { couponFail(e); } }
        for (const l of lines)
          await tx.query('insert into order_items(order_id,store_id,variant_id,title,sku,size,colour,unit_price_paise,qty) values($1,$2,$3,$4,$5,$6,$7,$8,$9)',
            [id, s.id, l.id, l.title, l.sku, l.size, l.colour, l.price, l.qty]);
        await tx.query("insert into order_events(order_id,store_id,to_status) values($1,$2,'new')", [id, s.id]);
        if (d.marketing_opt_in)
          await tx.query(`insert into customer_marketing(store_id,phone,opted_in,source) values($1,$2,true,'checkout')
            on conflict(store_id,phone) do update set opted_in=true, source='checkout', updated_at=now()`, [s.id, d.customer.phone]);
        return { replay: false, order: { id, number: seq, status: 'new', total_paise: t.total_paise } };
      });
      if (!res.replay) {
        await audit(s.id, null, 'order.create', 'order', res.order.id, { number: res.order.number });
        await notify(db, s.id, 'new_order', `New order #${res.order.number}`, `${b.data.customer.name} · ₹${(Number(res.order.total_paise)/100).toFixed(0)}`, 'order', res.order.id);
        await customerMessage(db, s.id, b.data.customer.phone, 'order_confirmation', { store: s.name, customer: b.data.customer.name, number: res.order.number, total: '₹' + (Number(res.order.total_paise)/100).toFixed(0) });
      }
      let payment: any;
      if (method === 'online') {
        const ex = (await db.query<any>('select provider_ref from payments where order_id=$1', [res.order.id])).rows[0];
        payment = ex ? { provider_ref: ex.provider_ref, checkout_url: `/public/testpay/pay/${ex.provider_ref}` } : await createPayment(db, provider!, s.id, res.order.id, Number(res.order.total_paise));
      }
      return reply.code(res.replay ? 200 : 201).send({ ...res.order, payment_method: method, replay: res.replay, ...(payment ? { payment } : {}) });
    } catch (e: any) {
      if (e instanceof Fail) return reply.code(e.code).send(e.body);
      // Two concurrent requests with the same key: the loser hits the unique index; its transaction rolled back, so return the winner's order.
      if (e?.code === '23505' && String(e?.constraint ?? e?.message).includes('idempotency')) {
        const prior = (await db.query<any>('select id,number,status,total_paise from orders where store_id=$1 and idempotency_key=$2', [s.id, key])).rows[0];
        if (prior) return reply.code(200).send({ ...prior, payment_method: 'cod', replay: true });
      }
      throw e;
    }
  });

  // ---- seller side
  const P = '/v1/stores/:storeId/orders';
  // 5.3: list filters - status chips, search, plus advanced: date range, payment method/status,
  // high-value threshold, and orders with an open return/exchange.
  app.get(P, async (req) => {
    const q = z.object({ status: z.string().optional(), q: z.string().max(60).optional(),
      from: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(), to: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
      payment_method: z.enum(['cod', 'online']).optional(), payment_status: z.enum(['pending', 'paid', 'failed', 'refunded']).optional(),
      min_total_paise: z.coerce.number().int().min(0).optional(), returns: z.enum(['1']).optional() }).parse(req.query);
    const r = await db.query(`select o.id,o.number,o.status,o.payment_method,o.payment_status,o.customer_name,o.total_paise,o.created_at,
        (select coalesce(sum(qty),0) from order_items i where i.order_id=o.id)::int as item_count,
        exists(select 1 from returns rr where rr.order_id=o.id and rr.status not in ('cancelled','rejected','completed','refunded')) as has_open_return,
        (select url from product_images pi join order_items oi on oi.order_id=o.id join variants v on v.id=oi.variant_id where pi.product_id=v.product_id order by oi.id, pi.position limit 1) as image_url
        from orders o where o.store_id=$1 and ($2::text is null or o.status=$2)
        and ($3::text is null or o.customer_name ilike '%'||$3||'%' or o.customer_phone ilike '%'||$3||'%' or ('#'||o.number::text)=$3 or o.number::text=$3)
        and ($4::text is null or o.created_at >= (($4 || ' 00:00:00')::timestamp at time zone 'Asia/Kolkata'))
        and ($5::text is null or o.created_at <= (($5 || ' 23:59:59.999')::timestamp at time zone 'Asia/Kolkata'))
        and ($6::text is null or o.payment_method=$6)
        and ($7::text is null or o.payment_status=$7)
        and ($8::bigint is null or o.total_paise >= $8)
        and ($9::text is null or exists(select 1 from returns rr where rr.order_id=o.id and rr.status not in ('cancelled','rejected','completed','refunded')))
        order by o.number desc limit 200`,
      [(req.params as any).storeId, q.status ?? null, q.q ?? null, q.from ?? null, q.to ?? null,
       q.payment_method ?? null, q.payment_status ?? null, q.min_total_paise ?? null, q.returns ?? null]);
    return { orders: r.rows };
  });
  app.get(`${P}/:id`, async (req, reply) => {
    const sid = (req.params as any).storeId, id = (req.params as any).id;
    const o = (await db.query('select * from orders where id=$1 and store_id=$2', [id, sid])).rows[0];
    if (!o) return reply.code(404).send({ error: 'not_found' });
    const its = (await db.query('select oi.variant_id,oi.title,oi.sku,oi.size,oi.colour,oi.unit_price_paise,oi.qty,(select url from product_images pi join variants v on v.product_id=pi.product_id where v.id=oi.variant_id order by pi.position limit 1) as image_url from order_items oi where oi.order_id=$1', [id])).rows;
    const ev = (await db.query('select from_status,to_status,actor_id,at from order_events where order_id=$1 order by id', [id])).rows;
    return { ...o, items: its, events: ev };
  });
  app.post(`${P}/:id/transition`, async (req, reply) => {
    const r = req as any; const sid = r.params.storeId, id = r.params.id;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ to: z.enum(['confirmed', 'packed', 'shipped', 'delivered', 'cancelled']) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    try {
      const out = await db.transaction(async (tx) => {
        // conditional update on current status prevents double transitions under concurrency
        const cur = (await tx.query<any>('select status from orders where id=$1 and store_id=$2', [id, sid])).rows[0];
        if (!cur) throw new Fail(404, { error: 'not_found' });
        if (!TRANSITIONS[cur.status].includes(b.data.to)) throw new Fail(409, { error: 'illegal_transition', from: cur.status, to: b.data.to });
        const u = await tx.query('update orders set status=$1 where id=$2 and store_id=$3 and status=$4 returning id', [b.data.to, id, sid, cur.status]);
        if (!u.rows.length) throw new Fail(409, { error: 'concurrent_change' });
        const its = (await tx.query<any>('select variant_id,qty from order_items where order_id=$1', [id])).rows;
        if (b.data.to === 'shipped') {
          for (const i of its) {
            const s = await tx.query<any>('update variants set on_hand=on_hand-$1, reserved=reserved-$1 where id=$2 and store_id=$3 and on_hand>=$1 and reserved>=$1 returning on_hand', [i.qty, i.variant_id, sid]);
            if (!s.rows.length) throw new Fail(409, { error: 'stock_inconsistent', variant_id: i.variant_id });
            await tx.query("insert into stock_ledger(store_id,variant_id,delta,reason,balance_after,actor_id,note) values($1,$2,$3,'sale',$4,$5,$6)", [sid, i.variant_id, -i.qty, s.rows[0].on_hand, r.userId, 'order ' + id]);
          }
        } else if (b.data.to === 'cancelled') {
          for (const i of its) {
            const rv = await tx.query<any>('update variants set reserved=reserved-$1 where id=$2 and store_id=$3 and reserved>=$1 returning on_hand', [i.qty, i.variant_id, sid]);
            await tx.query("insert into stock_ledger(store_id,variant_id,delta,reason,balance_after,actor_id,note) values($1,$2,0,'reservation_release',$3,$4,$5)",
              [sid, i.variant_id, rv.rows[0]?.on_hand ?? 0, r.userId, `${i.qty} released from order ` + id]);
          }
          await releaseCoupon(tx, id);
        }
        if (b.data.to === 'delivered') await tx.query("update orders set payment_status='paid' where id=$1 and payment_method='cod'", [id]);
        await tx.query('insert into order_events(order_id,store_id,from_status,to_status,actor_id) values($1,$2,$3,$4,$5)', [id, sid, cur.status, b.data.to, r.userId]);
        return { id, from: cur.status, to: b.data.to };
      });
      await audit(sid, r.userId, 'order.transition', 'order', id, out);
      if (['shipped', 'delivered'].includes(b.data.to)) {
        const o = (await db.query<any>('select number, customer_phone, store_id from orders where id=$1', [id])).rows[0];
        const sname = (await db.query<any>('select name from stores where id=$1', [sid])).rows[0]?.name ?? '';
        await notify(db, sid, 'shipment', `Order #${o.number} ${b.data.to}`, b.data.to === 'shipped' ? 'Marked as shipped' : 'Marked as delivered', 'order', id);
        await customerMessage(db, sid, o.customer_phone, b.data.to === 'shipped' ? 'shipping_update' : 'delivered', { store: sname, number: o.number });
      }
      return out;
    } catch (e) { if (e instanceof Fail) return reply.code(e.code).send(e.body); throw e; }
  });
  // store settings needed for publishing / shipping fee
  app.patch('/v1/stores/:storeId/settings', async (req, reply) => {
    const r = req as any;
    if (r.role !== 'owner') return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ status: z.enum(['draft', 'published', 'paused']).optional(), shipping_flat_paise: z.number().int().min(0).optional(), cod_enabled: z.boolean().optional(), cod_fee_paise: z.number().int().min(0).optional(),
      business_category: z.string().max(60).optional(), operating_model: z.string().max(60).optional(),
      pickup_address: z.object({ line1: z.string().min(3).max(200), line2: z.string().max(200).optional(), city: z.string().min(2).max(60), state: z.string().min(2).max(60), pincode: z.string().regex(/^[1-9]\d{5}$/), phone: z.string().regex(/^[6-9]\d{9}$/) }).optional(),
      pickup_confirmed: z.boolean().optional(), wizard_progress: z.number().int().min(0).max(8).optional(),
      contact_phone: z.string().max(20).optional(), policy_shipping: z.string().max(2000).optional(), policy_returns: z.string().max(2000).optional(),
      name: z.string().min(2).max(80).optional(),
      gstin: z.string().regex(/^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$/).nullable().optional(),
      invoice_prefix: z.string().min(1).max(10).regex(/^[A-Z0-9-]+$/i).optional(),
      tax_pct: z.number().min(0).max(100).optional(),
      serviceable_pincodes: z.array(z.string().regex(/^[1-9]\d{2,5}$/)).max(500).optional() }).safeParse(req.body); // full PINs or 3-5 digit prefixes; empty = deliver everywhere
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const d = b.data as Record<string, unknown>, keys = Object.keys(d);
    if (keys.length) await db.query(`update stores set ${keys.map((k, i) => `${k}=$${i + 1}`).join(',')} where id=$${keys.length + 1}`,
      [...keys.map((k) => k === 'pickup_address' ? JSON.stringify(d[k]) : d[k]), r.params.storeId]);
    await audit(r.params.storeId, r.userId, 'store.settings', 'store', r.params.storeId, { fields: keys });
    return { ok: true };
  });

  // Launch checklist: only actual remaining launch requirements, computed live.
  app.get('/v1/stores/:storeId/launch-checklist', async (req) => {
    const sid = (req.params as any).storeId;
    const s = (await db.query<any>('select status, shipping_flat_paise, cod_enabled, pickup_address, pickup_confirmed, policy_returns from stores where id=$1', [sid])).rows[0];
    const products = (await db.query<any>("select count(*)::int as n from products where store_id=$1 and status='active'", [sid])).rows[0].n;
    const items = [
      { key: 'active_product', label: 'Add at least one active product', done: products > 0 },
      { key: 'pickup_address', label: 'Confirm pickup address', done: !!(s.pickup_confirmed && s.pickup_address) },
      { key: 'return_policy', label: 'Add a return/exchange policy', done: !!s.policy_returns },
      { key: 'payments', label: 'Choose how customers pay (COD or online)', done: !!s.cod_enabled },
      { key: 'published', label: 'Publish the store', done: s.status === 'published' },
    ];
    return { items, remaining: items.filter((i) => !i.done) };
  });
}
