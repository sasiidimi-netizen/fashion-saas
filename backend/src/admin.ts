import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { Db } from './db.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;

// Platform administration API. Stricter than tenant routes: every endpoint checks the user's
// platform role on the server. Customer PII is masked or omitted in platform-level views.
export function registerAdmin(app: FastifyInstance, db: Db, audit: Audit, opts: { version?: string; startedAt?: Date } = {}) {
  const startedAt = opts.startedAt ?? new Date();
  const role = async (req: any, reply: any): Promise<'owner' | 'support' | null> => {
    const u = (await db.query<any>('select platform_role, is_platform_admin from users where id=$1', [req.userId])).rows[0];
    const r = u?.platform_role ?? (u?.is_platform_admin ? 'owner' : null);
    if (!r) { reply.code(403).send({ error: 'platform_admin_required' }); return null; }
    return r;
  };
  const owner = async (req: any, reply: any) => { const r = await role(req, reply); if (r && r !== 'owner') { reply.code(403).send({ error: 'platform_owner_required' }); return null; } return r; };

  // Overview: platform totals, never per-seller business analytics.
  app.get('/v1/admin/overview', async (req, reply) => {
    if (!(await owner(req, reply))) return;
    const one = async (q: string) => Number((await db.query<any>(q)).rows[0].n);
    const gmv = (await db.query<any>("select coalesce(sum(total_paise),0)::bigint as n from orders where status<>'cancelled'")).rows[0].n;
    const byPlan = (await db.query<any>('select p.code, count(*)::int as n from subscriptions s join plans p on p.id=s.plan_id group by p.code order by p.code')).rows;
    const byStatus = (await db.query<any>('select status, count(*)::int as n from subscriptions group by status')).rows;
    return {
      stores: await one('select count(*)::int as n from stores'),
      users: await one('select count(*)::int as n from users'),
      orders: await one('select count(*)::int as n from orders'),
      gmv_paise: String(gmv),
      new_stores_7d: await one("select count(*)::int as n from stores where created_at>now()-interval '7 days'"),
      subscriptions_by_plan: byPlan, subscriptions_by_status: byStatus,
    };
  });

  app.get('/v1/admin/stores', async (req, reply) => {
    if (!(await owner(req, reply))) return;
    const q = z.object({ q: z.string().max(80).optional() }).parse(req.query);
    const rows = (await db.query<any>(
      `select s.id, s.slug, s.name, s.status, s.created_at, p.code as plan, sub.status as subscription_status,
              (select count(*)::int from memberships m where m.store_id=s.id) as members,
              (select count(*)::int from orders o where o.store_id=s.id) as orders
       from stores s
       left join subscriptions sub on sub.store_id=s.id left join plans p on p.id=sub.plan_id
       ${q.q ? 'where s.name ilike $1 or s.slug ilike $1' : ''} order by s.created_at desc limit 200`,
      q.q ? [`%${q.q}%`] : [])).rows;
    return { stores: rows };
  });

  app.get('/v1/admin/stores/:id', async (req, reply) => {
    if (!(await owner(req, reply))) return;
    const id = (req.params as any).id;
    const s = (await db.query<any>(
      `select s.*, p.code as plan, p.name as plan_name, sub.status as sub_status, sub.renews_at, sub.grace_until
       from stores s left join subscriptions sub on sub.store_id=s.id left join plans p on p.id=sub.plan_id where s.id=$1`, [id])).rows[0];
    if (!s) return reply.code(404).send({ error: 'not_found' });
    const members = (await db.query<any>(
      `select m.role, u.name, substr(u.email,1,2)||'***'||substr(u.email,position('@' in u.email)) as email_masked, u.last_login_at
       from memberships m join users u on u.id=m.user_id where m.store_id=$1`, [id])).rows;
    const counts = (await db.query<any>(
      `select (select count(*)::int from products where store_id=$1) as products,
              (select count(*)::int from orders where store_id=$1) as orders,
              (select count(*)::int from returns where store_id=$1) as returns`, [id])).rows[0];
    return { store: s, members, counts };
  });

  // Suspend a store (storefront and seller writes stop) or restore it. Audited.
  app.post('/v1/admin/stores/:id/status', async (req, reply) => {
    if (!(await owner(req, reply))) return;
    const b = z.object({ status: z.enum(['suspended', 'draft', 'published']), reason: z.string().min(3).max(300) }).safeParse(req.body); // 7.2: a reason is required, confirmation happens in the console
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const id = (req.params as any).id;
    const u = await db.query('update stores set status=$1 where id=$2 returning slug', [b.data.status, id]);
    if (!u.rows.length) return reply.code(404).send({ error: 'not_found' });
    await audit(id, (req as any).userId, 'admin.store_status', 'store', id, { status: b.data.status, reason: b.data.reason });
    return { ok: true };
  });

  app.get('/v1/admin/subscriptions', async (req, reply) => {
    if (!(await owner(req, reply))) return;
    const rows = (await db.query<any>(
      `select s.slug, s.name as store, p.code as plan, sub.status, sub.renews_at, sub.grace_until,
              (select count(*)::int from billing_invoices bi where bi.store_id=s.id and bi.status='failed') as failed_invoices
       from subscriptions sub join stores s on s.id=sub.store_id join plans p on p.id=sub.plan_id
       order by sub.renews_at nulls last limit 200`)).rows;
    return { subscriptions: rows };
  });

  // Platform-level order view: amounts and statuses only, customer identity masked.
  app.get('/v1/admin/transactions', async (req, reply) => {
    if (!(await owner(req, reply))) return;
    const rows = (await db.query<any>(
      `select s.slug, o.number, o.status, o.payment_method, o.payment_status, o.total_paise, o.created_at
       from orders o join stores s on s.id=o.store_id order by o.created_at desc limit 200`)).rows;
    return { orders: rows, note: 'customer identity masked at platform level' };
  });

  // Complaints and support: return/exchange requests across all stores. Support role allowed.
  app.get('/v1/admin/support', async (req, reply) => {
    if (!(await role(req, reply))) return;
    const rows = (await db.query<any>(
      `select r.id, s.slug, r.kind, r.status, r.reason, r.created_at, o.number as order_number
       from returns r join stores s on s.id=r.store_id join orders o on o.id=r.order_id
       order by case r.status when 'requested' then 0 else 1 end, r.created_at desc limit 200`)).rows;
    // 7.4: support tickets with acknowledgement/resolution deadlines. SLA targets live in
    // platform_settings (sla_ack_hours, sla_resolve_hours) so compliance can tune them without a redeploy.
    const cfg = (await db.query<any>("select key, value from platform_settings where key in ('sla_ack_hours','sla_resolve_hours')")).rows;
    const num = (k: string, dflt: number) => { const r = cfg.find((x: any) => x.key === k); const v = r ? Number(typeof r.value === 'string' ? r.value : JSON.stringify(r.value)) : NaN; return Number.isFinite(v) && v > 0 ? v : dflt; };
    const ackH = num('sla_ack_hours', 24), resH = num('sla_resolve_hours', 72);
    const tickets = (await db.query<any>(
      `select t.id, st.slug, t.subject, t.category, t.priority, t.assigned_to, t.status, t.created_at, t.updated_at, t.acknowledged_at, t.resolved_at,
              (t.acknowledged_at is null and t.created_at + ($1 || ' hours')::interval < now()) as ack_overdue,
              (t.resolved_at is null and t.status not in ('resolved','closed') and t.created_at + ($2 || ' hours')::interval < now()) as resolve_overdue
       from support_tickets t join stores st on st.id=t.store_id
       order by case t.status when 'open' then 0 when 'in_progress' then 1 else 2 end, t.created_at desc limit 200`, [String(ackH), String(resH)])).rows;
    return { complaints: rows, tickets, sla: { ack_hours: ackH, resolve_hours: resH } };
  });

  // 7.4: triage a ticket - priority, assignee and status, all audit-logged. Internal access is audited too.
  app.patch('/v1/admin/support/tickets/:id', async (req, reply) => {
    if (!(await owner(req, reply))) return;
    const b = z.object({ status: z.enum(['open', 'in_progress', 'resolved', 'closed']).optional(),
      priority: z.enum(['low', 'normal', 'high', 'urgent']).optional(), assigned_to: z.string().max(60).nullable().optional() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const d = b.data, id = (req.params as any).id;
    const sets: string[] = ["updated_at=now()"], vals: unknown[] = [];
    if (d.priority) { sets.push(`priority=$${vals.push(d.priority)}`); }
    if (d.assigned_to !== undefined) { sets.push(`assigned_to=$${vals.push(d.assigned_to)}`); }
    if (d.status) {
      sets.push(`status=$${vals.push(d.status)}`);
      if (d.status === 'in_progress') sets.push('acknowledged_at=coalesce(acknowledged_at, now())');
      if (d.status === 'resolved' || d.status === 'closed') sets.push('resolved_at=coalesce(resolved_at, now())');
      if (d.status === 'open') sets.push('resolved_at=null');
    }
    if (!vals.length) return reply.code(400).send({ error: 'empty' });
    const u = await db.query(`update support_tickets set ${sets.join(',')} where id=$${vals.push(id)} returning store_id`, vals);
    if (!u.rows.length) return reply.code(404).send({ error: 'not_found' });
    await audit(u.rows[0].store_id, (req as any).userId, 'admin.ticket_update', 'support_ticket', id, d as object);
    return { ok: true };
  });

  // Integrations and webhooks: provider configuration state without any secrets, plus webhook events.
  app.get('/v1/admin/integrations', async (req, reply) => {
    if (!(await owner(req, reply))) return;
    const events = (await db.query<any>(
      "select action, entity_id, at from audit_log where action like 'payment.%' or action like 'webhook.%' order by id desc limit 100")).rows;
    return {
      providers: [
        { name: 'payments (customer gateway)', mode: process.env.PAYMENTS_MODE === 'live' ? 'live' : 'test', configured: true, note: 'test adapter; live gateway provider-blocked' },
        { name: 'cloudinary (images)', mode: process.env.CLOUDINARY_URL ? 'configured' : 'not configured', configured: !!process.env.CLOUDINARY_URL },
        { name: 'platform billing', mode: 'test', configured: true, note: 'real card charging provider-blocked' },
        { name: 'courier', mode: 'not connected', configured: false, note: 'provider-blocked' },
        { name: 'sms', mode: 'not connected', configured: false, note: 'provider-blocked' },
      ],
      webhook_events: events,
    };
  });

  // Background jobs: renewal runs and their outcomes.
  app.get('/v1/admin/jobs', async (req, reply) => {
    if (!(await owner(req, reply))) return;
    const rows = (await db.query<any>(
      "select action, entity_id, detail, at from audit_log where action like 'billing.renew%' order by id desc limit 100")).rows;
    return { jobs: [{ name: 'billing renewals', trigger: 'manual/cron (POST /v1/admin/billing/run-renewals)', runs: rows }] };
  });

  app.get('/v1/admin/audit', async (req, reply) => {
    if (!(await owner(req, reply))) return;
    const rows = (await db.query<any>('select store_id, actor_id, action, entity, entity_id, at from audit_log order by id desc limit 300')).rows;
    return { entries: rows };
  });

  app.get('/v1/admin/health', async (req, reply) => {
    if (!(await role(req, reply))) return;
    const dbNow = (await db.query<any>('select now() as n')).rows[0].n;
    return { ok: true, db_time: dbNow, uptime_seconds: Math.floor((Date.now() - startedAt.getTime()) / 1000), version: opts.version ?? 'dev', node: process.version };
  });

  app.get('/v1/admin/settings', async (req, reply) => {
    if (!(await owner(req, reply))) return;
    return { settings: (await db.query<any>('select key, value, updated_at from platform_settings order by key')).rows };
  });
  app.put('/v1/admin/settings/:key', async (req, reply) => {
    if (!(await owner(req, reply))) return;
    const b = z.object({ value: z.unknown() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const key = (req.params as any).key;
    if (!/^[a-z][a-z0-9_.]{1,60}$/.test(key)) return reply.code(400).send({ error: 'invalid_key' });
    await db.query('insert into platform_settings(key,value) values($1,$2) on conflict(key) do update set value=$2, updated_at=now()', [key, JSON.stringify(b.data.value)]);
    await audit(null, (req as any).userId, 'admin.setting', 'platform_settings', key);
    return { ok: true };
  });
}
