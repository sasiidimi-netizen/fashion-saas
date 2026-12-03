import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { randomUUID } from 'node:crypto';
import type { Db } from './db.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;

// Kinds sellers get in-app (spec 5.15).
export const IN_APP_KINDS = ['new_order', 'payment_paid', 'payment_failed', 'low_stock', 'shipment', 'return_update', 'subscription', 'integration'] as const;

// Fan a store event out to every member whose prefs allow it. Push delivery (FCM/APNs) runs
// behind an adapter; on the free tier it is provider-blocked and logged, never silently dropped.
export async function notify(db: Db, storeId: string, kind: string, title: string, body: string, entity?: string, entityId?: string) {
  await db.query(
    `insert into notifications(store_id,user_id,kind,title,body,entity,entity_id)
     select $1, m.user_id, $2, $3, $4, $5, $6 from memberships m
     left join notification_prefs np on np.user_id=m.user_id and np.store_id=m.store_id
     where coalesce((np.prefs->>$2)::boolean, true)`, [storeId, kind, title, body, entity ?? null, entityId ?? null]);
}

// Customer-facing templates (order confirmation, shipping, delivered, refund, return status).
// Rendering is server-side with order variables; sellers preview and test-send. Real delivery
// waits on approved providers and compliant opt-in; nothing unofficial is used.
export const CUSTOMER_TEMPLATES: Record<string, { label: string; channel: string; render: (v: any) => string }> = {
  order_confirmation: { label: 'Order confirmation', channel: 'sms', render: (v) => `${v.store}: Thank you ${v.customer}! Order #${v.number} (${v.total}) is confirmed. We will message you when it ships.` },
  shipping_update: { label: 'Shipping update', channel: 'sms', render: (v) => `${v.store}: Order #${v.number} has shipped${v.tracking ? ` (${v.tracking})` : ''}. Expected in a few days.` },
  delivered: { label: 'Delivered', channel: 'sms', render: (v) => `${v.store}: Order #${v.number} was delivered. We hope you love it!` },
  refund: { label: 'Refund processed', channel: 'sms', render: (v) => `${v.store}: A refund of ${v.amount} for order #${v.number} is on its way to your original payment method.` },
  return_status: { label: 'Return status', channel: 'sms', render: (v) => `${v.store}: Your return for order #${v.number} is now "${v.status}".` },
};
const SAMPLE = { store: 'Mundakkal Threads', customer: 'Asha', number: 1042, total: '₹2,499', tracking: ' courier AWB 123', amount: '₹1,299', status: 'approved' };

// Queue a customer message when there is a consent basis (order contact for transactional
// kinds; marketing consent for marketing). Records blocked_no_consent instead of sending without one.
export async function customerMessage(db: Db, storeId: string, phone: string, kind: keyof typeof CUSTOMER_TEMPLATES, vars: any) {
  const t = CUSTOMER_TEMPLATES[kind];
  if (!t) return;
  const consent = (await db.query<any>('select opted_in as marketing_opt_in from customer_marketing where store_id=$1 and phone=$2', [storeId, phone])).rows[0];
  const transactional = kind !== 'marketing';
  const status = transactional || consent?.marketing_opt_in ? 'queued' : 'blocked_no_consent';
  await db.query('insert into customer_messages(id,store_id,customer_phone,kind,body,channel,status) values($1,$2,$3,$4,$5,$6,$7)',
    [randomUUID(), storeId, phone, kind, t.render(vars), t.channel, status]);
}

export function registerNotifications(app: FastifyInstance, db: Db, audit: Audit) {
  const P = '/v1/stores/:storeId';

  app.get(`${P}/notifications`, async (req) => {
    const r = req as any;
    const rows = (await db.query<any>(
      'select id, kind, title, body, entity, entity_id, read_at, created_at from notifications where store_id=$1 and user_id=$2 order by id desc limit 100',
      [r.params.storeId, r.userId])).rows;
    return { notifications: rows, unread: rows.filter((n: any) => !n.read_at).length };
  });
  app.post(`${P}/notifications/:id/read`, async (req, reply) => {
    const u = await db.query('update notifications set read_at=now() where id=$1 and user_id=$2 and store_id=$3 returning id',
      [(req.params as any).id, (req as any).userId, (req.params as any).storeId]);
    if (!u.rows.length) return reply.code(404).send({ error: 'not_found' });
    return { ok: true };
  });
  app.post(`${P}/notifications/read-all`, async (req) => {
    await db.query('update notifications set read_at=now() where store_id=$1 and user_id=$2 and read_at is null', [(req.params as any).storeId, (req as any).userId]);
    return { ok: true };
  });

  // Per-member preferences: which kinds reach this device/user.
  app.get(`${P}/notification-prefs`, async (req) => {
    const row = (await db.query<any>('select prefs from notification_prefs where user_id=$1 and store_id=$2', [(req as any).userId, (req.params as any).storeId])).rows[0];
    const off = Object.entries((row?.prefs ?? {}) as Record<string, unknown>).filter(([, v]) => v === false).map(([k]) => k);
    return { kinds: IN_APP_KINDS, disabled: off };
  });
  app.put(`${P}/notification-prefs`, async (req, reply) => {
    const b = z.object({ prefs: z.record(z.string(), z.boolean()) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const clean = Object.fromEntries(Object.entries(b.data.prefs).filter(([k]) => (IN_APP_KINDS as readonly string[]).includes(k)));
    await db.query('insert into notification_prefs(user_id,store_id,prefs) values($1,$2,$3) on conflict(user_id,store_id) do update set prefs=$3',
      [(req as any).userId, (req.params as any).storeId, JSON.stringify(clean)]);
    return { ok: true };
  });

  // Customer templates: preview with sample data, test send (logged, provider-blocked).
  app.get(`${P}/notification-templates`, async (req) => {
    const sid = (req.params as any).storeId;
    const store = (await db.query<any>('select name from stores where id=$1', [sid])).rows[0];
    const templates = Object.entries(CUSTOMER_TEMPLATES).map(([kind, t]) => ({ kind, label: t.label, channel: t.channel, preview: t.render({ ...SAMPLE, store: store?.name ?? SAMPLE.store }) }));
    const recent = (await db.query<any>('select id, customer_phone, kind, status, created_at from customer_messages where store_id=$1 order by created_at desc limit 50', [sid])).rows;
    return { templates, recent, note: 'Delivery waits on an approved SMS/email/WhatsApp provider (provider-blocked on this plan). Messages are queued and logged; marketing requires recorded opt-in.' };
  });
  app.post(`${P}/notification-templates/:kind/test`, async (req, reply) => {
    const r = req as any;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    const t = CUSTOMER_TEMPLATES[(req.params as any).kind];
    if (!t) return reply.code(404).send({ error: 'not_found' });
    const store = (await db.query<any>('select name, contact_phone from stores where id=$1', [r.params.storeId])).rows[0];
    const phone = (store.contact_phone || '0000000000').replace(/\D/g, '').slice(-10);
    await db.query('insert into customer_messages(id,store_id,customer_phone,kind,body,channel,status) values($1,$2,$3,$4,$5,$6,$7)',
      [randomUUID(), r.params.storeId, phone, (req.params as any).kind, t.render({ ...SAMPLE, store: store.name }), t.channel, 'test']);
    await audit(r.params.storeId, r.userId, 'notify.test_send', 'customer_message', null, { kind: (req.params as any).kind });
    return { ok: true, status: 'test', note: 'Rendered and logged. Real sending is provider-blocked until an approved provider is connected.' };
  });
}
