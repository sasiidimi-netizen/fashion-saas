import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { Db } from './db.js';

// Every metric here has a written definition (see DEFINITIONS). Numbers that cannot be measured are returned as null, never guessed.
export const DEFINITIONS: Record<string, string> = {
  orders: 'Orders placed in the period, including cancelled ones.',
  gross_order_value: 'Total of all orders not cancelled (items minus discounts, plus shipping and COD fee), whether or not paid.',
  captured_revenue: 'Gross order value of orders that are paid online, or COD orders that were delivered.',
  discounts: 'Discount codes taken off orders that were not cancelled.',
  refunds: 'Money refunded through the payment gateway in the period.',
  net_sales: 'Captured revenue minus refunds made in the period. (Discounts are already out of the order totals.)',
  average_order_value: 'Gross order value divided by orders not cancelled.',
  cancellation_rate: 'Cancelled orders divided by all orders placed in the period.',
  return_rate: 'Return and exchange requests made in the period, per 100 orders placed in the period.',
  rto_rate: 'Not available: courier delivery events are not connected yet.',
  new_customers: 'Customers whose first ever order (not cancelled) is in the period.',
  repeat_customers: 'Customers who ordered in the period and had also ordered before it.',
  repeat_purchase_rate: 'Customers with two or more orders (not cancelled, all time) divided by customers with at least one.',
  processing_hours: 'Average hours from order placed to marked shipped.',
  delivery_hours: 'Average hours from marked shipped to marked delivered, as you recorded them. Not carrier tracking.',
  traffic: 'Not measured: the store does not track visits, so there is no conversion rate.',
};

const range = z.object({ from: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(), to: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional() });
const csvCell = (v: unknown) => {
  let s = v == null ? '' : v instanceof Date ? v.toISOString() : String(v);
  if (/^[=+\-@\t\r]/.test(s)) s = "'" + s; // stops spreadsheet formula injection
  return /[",\n\r]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
};
export const toCsv = (rows: Record<string, unknown>[]) => rows.length ? [Object.keys(rows[0]!).join(','), ...rows.map((r) => Object.values(r).map(csvCell).join(','))].join('\n') + '\n' : '';

export function registerReports(app: FastifyInstance, db: Db) {
  const P = '/v1/stores/:storeId/reports';
  const bounds = (q: unknown) => {
    const r = range.safeParse(q);
    if (!r.success) return null;
    const today = new Date(Date.now() + 5.5 * 3600_000).toISOString().slice(0, 10);
    const to = r.data.to ?? today;
    const from = r.data.from ?? new Date(new Date(to + 'T00:00:00Z').getTime() - 29 * 86400_000).toISOString().slice(0, 10);
    if (from > to) return null;
    if (new Date(to + 'T00:00:00Z').getTime() - new Date(from + 'T00:00:00Z').getTime() > 366 * 86400_000) return null;
    return { from, to };
  };
  // India-time day boundaries, end exclusive
  const W = `o.created_at >= ($2::date::timestamp at time zone 'Asia/Kolkata') and o.created_at < (($3::date + 1)::timestamp at time zone 'Asia/Kolkata')`;
  const guard = (r: any, reply: any) => { if (!['owner', 'manager'].includes(r.role)) { reply.code(403).send({ error: 'forbidden' }); return false; } return true; };

  // 5.16 traffic/conversion: counts only, no personal data. Definitions returned so the UI can explain them.
  app.get(`${P}/traffic`, async (req, reply) => {
    const r = req as any; if (!guard(r, reply)) return;
    const b = bounds(r.query); if (!b) return reply.code(400).send({ error: 'invalid_range' });
    const W2 = `e.at >= ($2::date::timestamp at time zone 'Asia/Kolkata') and e.at < (($3::date + 1)::timestamp at time zone 'Asia/Kolkata')`;
    const rows = (await db.query<any>(`select e.kind, count(*)::int as n from store_events e where e.store_id=$1 and ${W2} group by e.kind`, [(r.params as any).storeId, b.from, b.to])).rows;
    const by: Record<string, number> = { store_view: 0, product_view: 0, cart_start: 0, checkout_start: 0 };
    for (const x of rows) by[x.kind as string] = Number(x.n);
    const top = (await db.query<any>(`select p.title, count(*)::int as views from store_events e join products p on p.id=e.product_id
      where e.store_id=$1 and e.kind='product_view' and ${W2} group by p.title order by views desc limit 5`, [(r.params as any).storeId, b.from, b.to])).rows;
    return { range: b, ...by,
      definitions: {
        store_view: 'A storefront page load (home, shop or collection). Not unique visitors: one person browsing three pages counts three views.',
        product_view: 'A product page load.',
        cart_start: 'A cart page load.',
        checkout_start: 'A checkout page load.',
        checkout_rate: 'checkout_start / store_view. Only meaningful with enough views; no orders are inferred from traffic.',
      },
      checkout_rate: by.store_view > 0 ? Math.round((by.checkout_start / by.store_view) * 1000) / 1000 : null,
      top_products: top };
  });

  app.get(`${P}/overview`, async (req, reply) => {
    const r = req as any; if (!guard(r, reply)) return;
    const b = bounds(r.query); if (!b) return reply.code(400).send({ error: 'invalid_range' });
    const sid = r.params.storeId, args = [sid, b.from, b.to];
    const a = (await db.query<any>(`select count(*)::int as orders, count(*) filter (where o.status='cancelled')::int as cancelled,
        coalesce(sum(o.total_paise) filter (where o.status<>'cancelled'),0)::bigint as gross,
        coalesce(sum(o.total_paise) filter (where o.status<>'cancelled' and (o.payment_status in ('paid','refunded') or (o.payment_method='cod' and o.status='delivered'))),0)::bigint as captured,
        coalesce(sum(o.discount_paise) filter (where o.status<>'cancelled'),0)::bigint as discounts,
        count(*) filter (where o.status<>'cancelled' and o.payment_method='online')::int as online_orders, count(*) filter (where o.status<>'cancelled' and o.payment_method='cod')::int as cod_orders,
        coalesce(sum(o.total_paise) filter (where o.status<>'cancelled' and o.payment_method='online'),0)::bigint as online_value, coalesce(sum(o.total_paise) filter (where o.status<>'cancelled' and o.payment_method='cod'),0)::bigint as cod_value
        from orders o where o.store_id=$1 and ${W}`, args)).rows[0];
    const rf = Number((await db.query<any>(`select coalesce(sum(x.amount_paise),0) as n from refunds x where x.store_id=$1 and x.created_at >= ($2::date::timestamp at time zone 'Asia/Kolkata') and x.created_at < (($3::date + 1)::timestamp at time zone 'Asia/Kolkata')`, args)).rows[0].n);
    const rt = Number((await db.query<any>(`select count(*) as n from returns x where x.store_id=$1 and x.created_at >= ($2::date::timestamp at time zone 'Asia/Kolkata') and x.created_at < (($3::date + 1)::timestamp at time zone 'Asia/Kolkata')`, args)).rows[0].n);
    const live = a.orders - a.cancelled;
    const daily = (await db.query<any>(`select to_char(o.created_at at time zone 'Asia/Kolkata','YYYY-MM-DD') as day, count(*)::int as orders, coalesce(sum(o.total_paise) filter (where o.status<>'cancelled'),0)::bigint as gross from orders o where o.store_id=$1 and ${W} group by 1 order by 1`, args)).rows;
    const captured = Number(a.captured);
    return { range: b, definitions: DEFINITIONS, orders: a.orders, cancelled: a.cancelled, gross_order_value_paise: Number(a.gross), captured_revenue_paise: captured, discounts_paise: Number(a.discounts), refunds_paise: rf, net_sales_paise: captured - rf,
      average_order_value_paise: live ? Math.round(Number(a.gross) / live) : null, cancellation_rate: a.orders ? a.cancelled / a.orders : null,
      payment_mix: { online_orders: a.online_orders, cod_orders: a.cod_orders, online_value_paise: Number(a.online_value), cod_value_paise: Number(a.cod_value) },
      return_requests: rt, return_rate_per_100_orders: a.orders ? Math.round((rt / a.orders) * 1000) / 10 : null, rto_rate: null, traffic: null, daily };
  });

  app.get(`${P}/products`, async (req, reply) => {
    const r = req as any; if (!guard(r, reply)) return;
    const b = bounds(r.query); if (!b) return reply.code(400).send({ error: 'invalid_range' });
    const rows = (await db.query<any>(`select p.id as product_id, p.title, v.id as variant_id, v.sku, v.size, v.colour, (v.on_hand-v.reserved)::int as available,
        coalesce(sum(i.qty) filter (where o.id is not null),0)::int as units, coalesce(sum(i.qty*i.unit_price_paise) filter (where o.id is not null),0)::bigint as revenue_paise
        from variants v join products p on p.id=v.product_id
        left join order_items i on i.variant_id=v.id
        left join orders o on o.id=i.order_id and o.status<>'cancelled' and ${W.replace('$2', '$2').replace('$3', '$3')}
        where v.store_id=$1 and p.status<>'archived' group by p.id,p.title,v.id,v.sku,v.size,v.colour,v.on_hand,v.reserved`, [r.params.storeId, b.from, b.to])).rows;
    const byProduct = new Map<string, any>();
    for (const x of rows) {
      const p = byProduct.get(x.product_id) ?? { product_id: x.product_id, title: x.title, units: 0, revenue_paise: 0, available: 0, variants: [] };
      p.units += x.units; p.revenue_paise += Number(x.revenue_paise); p.available += x.available;
      p.variants.push({ variant_id: x.variant_id, sku: x.sku, size: x.size, colour: x.colour, units: x.units, revenue_paise: Number(x.revenue_paise), available: x.available });
      byProduct.set(x.product_id, p);
    }
    const all = [...byProduct.values()];
    const best = all.filter((p) => p.units > 0).sort((a, c) => c.units - a.units || c.revenue_paise - a.revenue_paise).slice(0, 20);
    const slow = all.filter((p) => p.available > 0).sort((a, c) => a.units - c.units || c.available - a.available).slice(0, 20);
    if (r.query.format === 'csv') return reply.header('content-type', 'text/csv; charset=utf-8').header('content-disposition', 'attachment; filename="products.csv"').send(toCsv(rows.map((x: any) => ({ product: x.title, sku: x.sku, size: x.size, colour: x.colour, units_sold: x.units, revenue_rupees: (Number(x.revenue_paise) / 100).toFixed(2), available: x.available }))));
    return { range: b, definitions: DEFINITIONS, best_selling: best, slow_moving: slow, stock_ageing: null };
  });

  app.get(`${P}/customers`, async (req, reply) => {
    const r = req as any; if (!guard(r, reply)) return;
    const b = bounds(r.query); if (!b) return reply.code(400).send({ error: 'invalid_range' });
    const x = (await db.query<any>(`with live as (select customer_phone, created_at from orders where store_id=$1 and status<>'cancelled' and anonymised_at is null),
      first as (select customer_phone, min(created_at) as f, count(*) as n from live group by 1),
      inr as (select distinct o.customer_phone from orders o where o.store_id=$1 and o.status<>'cancelled' and o.anonymised_at is null and ${W})
      select (select count(*) from inr)::int as buyers,
        (select count(*) from first f join inr using(customer_phone) where f.f >= ($2::date::timestamp at time zone 'Asia/Kolkata'))::int as new_customers,
        (select count(*) from first)::int as all_customers, (select count(*) from first where n>=2)::int as repeaters`, [r.params.storeId, b.from, b.to])).rows[0];
    return { range: b, definitions: DEFINITIONS, buyers: x.buyers, new_customers: x.new_customers, repeat_customers: x.buyers - x.new_customers, repeat_purchase_rate: x.all_customers ? x.repeaters / x.all_customers : null };
  });

  app.get(`${P}/operations`, async (req, reply) => {
    const r = req as any; if (!guard(r, reply)) return;
    const b = bounds(r.query); if (!b) return reply.code(400).send({ error: 'invalid_range' });
    const sid = r.params.storeId;
    const t = (await db.query<any>(`select avg(extract(epoch from (s.at - o.created_at))/3600) as processing, avg(extract(epoch from (d.at - s.at))/3600) as delivery
      from orders o left join lateral (select min(at) as at from order_events e where e.order_id=o.id and e.to_status='shipped') s on true
      left join lateral (select min(at) as at from order_events e where e.order_id=o.id and e.to_status='delivered') d on true
      where o.store_id=$1 and ${W}`, [sid, b.from, b.to])).rows[0];
    const low = (await db.query<any>(`select p.title, v.sku, v.size, v.colour, (v.on_hand-v.reserved)::int as available from variants v join products p on p.id=v.product_id where v.store_id=$1 and p.status='active' and (v.on_hand-v.reserved)<=3 order by 5,1 limit 100`, [sid])).rows;
    const pend = (await db.query<any>(`select
      (select count(*) from orders where store_id=$1 and payment_method='online' and payment_status='pending' and status='new')::int as unpaid_online,
      (select coalesce(sum(total_paise),0) from orders where store_id=$1 and payment_method='cod' and status in ('new','confirmed','packed','shipped'))::bigint as cod_to_collect,
      (select count(*) from returns where store_id=$1 and status='refund_pending')::int as refunds_pending`, [sid])).rows[0];
    return { range: b, definitions: DEFINITIONS, processing_hours: t.processing == null ? null : Math.round(Number(t.processing) * 10) / 10, delivery_hours: t.delivery == null ? null : Math.round(Number(t.delivery) * 10) / 10,
      low_stock: low, pending: { unpaid_online_orders: pend.unpaid_online, cod_to_collect_paise: Number(pend.cod_to_collect), refunds_pending: pend.refunds_pending } };
  });

  app.get(`${P}/orders.csv`, async (req, reply) => {
    const r = req as any; if (!guard(r, reply)) return;
    const b = bounds(r.query); if (!b) return reply.code(400).send({ error: 'invalid_range' });
    const rows = (await db.query<any>(`select o.number as order_number, to_char(o.created_at at time zone 'Asia/Kolkata','YYYY-MM-DD HH24:MI') as placed_ist, o.status, o.payment_method, o.payment_status,
      (o.subtotal_paise/100.0)::numeric(12,2) as subtotal, (o.discount_paise/100.0)::numeric(12,2) as discount, (o.shipping_paise/100.0)::numeric(12,2) as shipping, (o.fee_paise/100.0)::numeric(12,2) as cod_fee, (o.total_paise/100.0)::numeric(12,2) as total, o.coupon_code
      from orders o where o.store_id=$1 and ${W} order by o.number`, [r.params.storeId, b.from, b.to])).rows;
    return reply.header('content-type', 'text/csv; charset=utf-8').header('content-disposition', 'attachment; filename="orders.csv"').send(toCsv(rows));
  });
}
