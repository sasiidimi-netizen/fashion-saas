import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { randomUUID } from 'node:crypto';
import type { Db } from './db.js';
import { notify } from './notifications.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;

// Documented expiry policy (also returned by the API and shown in the app):
// renewal fails -> 'grace' for GRACE_DAYS with full access -> 'expired': the store becomes
// READ-ONLY (all data, orders and the storefront stay visible; nothing is ever deleted for
// failed billing). Paying or moving back to a working plan restores full access instantly.
export const GRACE_DAYS = 7;
export const EXPIRY_POLICY = `If a renewal payment fails, the store keeps full access for ${GRACE_DAYS} days (grace period). After that it becomes read-only: products, orders and the storefront stay visible, but nothing can be added or changed until billing is fixed. Data and orders are never deleted because of billing.`;

const READONLY_MSG = { error: 'subscription_readonly', policy: EXPIRY_POLICY };

export async function subOf(db: Db, storeId: string) {
  return (await db.query<any>(
    `select s.*, p.code as plan_code, p.name as plan_name, p.price_paise, p.entitlements
     from subscriptions s join plans p on p.id=s.plan_id where s.store_id=$1`, [storeId])).rows[0];
}

// Lazily move a subscription forward: grace period over -> expired (read-only).
export async function refreshStatus(db: Db, sub: any) {
  if (sub.status === 'grace' && sub.grace_until && new Date(sub.grace_until) <= new Date()) {
    await db.query("update subscriptions set status='expired' where id=$1", [sub.id]);
    sub.status = 'expired';
  }
  // Lite: trial or paid month ran out -> read-only until the platform admin marks a UPI payment received.
  if (sub.plan_code === 'lite' && sub.status === 'active' && sub.renews_at && new Date(sub.renews_at) <= new Date()) {
    await db.query("update subscriptions set status='expired' where id=$1", [sub.id]);
    sub.status = 'expired';
  }
  if (sub.status === 'cancelled' && sub.renews_at && new Date(sub.renews_at) <= new Date()) {
    await db.query("update subscriptions set status='expired' where id=$1", [sub.id]);
    sub.status = 'expired';
  }
  return sub;
}

function proration(sub: any, newPrice: number) {
  // Exact, explainable math: unused days of the current paid period are credited at the old
  // daily rate; the new plan is charged for the same remaining days at its daily rate.
  const now = Date.now();
  const end = sub.renews_at ? new Date(sub.renews_at).getTime() : now;
  const daysLeft = Math.max(0, Math.ceil((end - now) / 86400000));
  const credit = Math.floor((sub.price_paise / 30) * daysLeft);
  const charge = Math.floor((newPrice / 30) * daysLeft);
  return { daysLeft, credit_paise: credit, charge_paise: charge, due_now_paise: Math.max(0, charge - credit) };
}

export function registerBilling(app: FastifyInstance, db: Db, audit: Audit, opts: { chargeSucceeds?: boolean } = {}) {
  const P = '/v1/stores/:storeId/billing';

  // Read-only enforcement + entitlement limits, applied to every store write route.
  app.addHook('preHandler', async (req, reply) => {
    // Public storefront order placement stops too when a store is read-only; browsing stays up.
    const slug = (req.params as any)?.slug;
    if (slug && req.method === 'POST' && /^\/(public\/[^/]+\/(orders|quote))/.test(req.url)) {
      const s = (await db.query<any>('select id from stores where slug=$1', [slug])).rows[0];
      if (s) {
        const sub = await refreshStatus(db, await subOf(db, s.id));
        if (sub?.status === 'expired') return reply.code(402).send(READONLY_MSG);
      }
      return;
    }
    const sid = (req.params as any)?.storeId;
    if (!sid || !(req as any).role) return; // auth hook did not resolve a store membership
    const sub = await refreshStatus(db, await subOf(db, sid));
    if (!sub) return;
    (req as any).sub = sub;
    if (req.method !== 'GET' && !req.url.includes('/billing')) {
      if (sub.status === 'expired') return reply.code(402).send(READONLY_MSG);
      // entitlement limits (plan data, changeable without redeploy)
      const e = sub.entitlements as any;
      if (req.method === 'POST' && /\/products\/?$/.test(req.url) && e.max_products != null) {
        const c = (await db.query<any>("select count(*)::int as n from products where store_id=$1 and (status<>'archived' or $2::boolean=false)", [sid, sub.plan_code === 'lite'])).rows[0].n;
        if (c >= e.max_products) return reply.code(402).send({ error: 'plan_limit', limit: 'max_products', max: e.max_products, plan: sub.plan_code });
      }
      if (req.method === 'POST' && /\/staff\/invites\/?$/.test(req.url) && e.max_staff != null) {
        const c = (await db.query<any>("select (select count(*) from memberships where store_id=$1) + (select count(*) from staff_invites where store_id=$1 and status='pending') as n", [sid])).rows[0];
        if (Number(c.n) >= e.max_staff) return reply.code(402).send({ error: 'plan_limit', limit: 'max_staff', max: e.max_staff, plan: sub.plan_code });
      }
    }
  });

  const subJson = (s: any) => ({
    plan: { code: s.plan_code, name: s.plan_name, price_paise: s.price_paise, entitlements: s.entitlements },
    status: s.status, started_at: s.started_at, renews_at: s.renews_at, grace_until: s.grace_until,
    cancelled_at: s.cancelled_at, scheduled_plan: s.scheduled_plan_id ?? null, expiry_policy: EXPIRY_POLICY,
  });

  // Current plan, features/limits, renewal date, billing history, payment status.
  app.get(P, async (req) => {
    const sid = (req.params as any).storeId;
    const sub = await refreshStatus(db, await subOf(db, sid));
    const invoices = (await db.query<any>(
      'select id, kind, amount_paise, status, period_start, period_end, note, created_at, paid_at from billing_invoices where store_id=$1 order by created_at desc limit 50', [sid])).rows;
    return { subscription: subJson(sub), invoices };
  });

  app.get(`${P}/plans`, async () => ({
    plans: (await db.query<any>('select code, name, price_paise, entitlements, sort from plans where active and code<>\'lite\' order by sort, price_paise')).rows,
  }));

  // Preview the exact effect of a plan change without committing it (for the confirm sheet).
  app.get(`${P}/change-preview`, async (req, reply) => {
    const r = req as any, sid = r.params.storeId;
    const q = z.object({ plan_code: z.string() }).safeParse(req.query);
    if (!q.success) return reply.code(400).send({ error: 'invalid' });
    const sub = await subOf(db, sid);
    const plan = (await db.query<any>("select * from plans where code=$1 and active and code<>'lite'", [q.data.plan_code])).rows[0];
    if (!plan) return reply.code(404).send({ error: 'plan_not_found' });
    if (plan.id === sub.plan_id) return reply.code(409).send({ error: 'already_on_plan' });
    const isUpgrade = plan.price_paise > sub.price_paise;
    if (isUpgrade || sub.price_paise === 0) {
      const pro = (sub.price_paise === 0 || !sub.renews_at)
        ? { daysLeft: 30, credit_paise: 0, charge_paise: plan.price_paise, due_now_paise: plan.price_paise }
        : proration(sub, plan.price_paise);
      return { effective: 'immediate', proration: pro, mode: 'test',
        explanation: `Effective immediately. ${pro.daysLeft} days on ${plan.name} cost Rs${(pro.charge_paise / 100).toFixed(2)}${pro.credit_paise ? `, minus Rs${(pro.credit_paise / 100).toFixed(2)} credit for unused ${sub.plan_name} days` : ''}. Due now: Rs${(pro.due_now_paise / 100).toFixed(2)} (test mode, no real charge).` };
    }
    return { effective: 'at_renewal', effective_date: sub.renews_at,
      explanation: `${plan.name} starts on ${sub.renews_at ? new Date(sub.renews_at).toISOString().slice(0, 10) : 'the next renewal date'}, when the current paid period ends. You keep ${sub.plan_name} features until then and pay nothing now.` };
  });

  // Upgrade: effective immediately, prorated with the exact math returned. Downgrade: scheduled
  // for the renewal date so the seller keeps what they paid for. Free-plan changes apply at once.
  app.post(`${P}/change-plan`, async (req, reply) => {
    const r = req as any, sid = r.params.storeId;
    if (r.role !== 'owner') return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ plan_code: z.string() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const sub = await subOf(db, sid);
    if (sub.status === 'expired' && b.data.plan_code === sub.plan_code) return reply.code(409).send({ error: 'pay_balance_first' });
    const plan = (await db.query<any>("select * from plans where code=$1 and active and code<>'lite'", [b.data.plan_code])).rows[0];
    if (!plan) return reply.code(404).send({ error: 'plan_not_found' });
    if (plan.id === sub.plan_id) return reply.code(409).send({ error: 'already_on_plan' });

    const isUpgrade = plan.price_paise > sub.price_paise;
    if (isUpgrade || sub.price_paise === 0) {
      // free -> paid starts a fresh 30-day period at full price; paid -> higher plan prorates
      const pro = (sub.price_paise === 0 || !sub.renews_at)
        ? { daysLeft: 30, credit_paise: 0, charge_paise: plan.price_paise, due_now_paise: plan.price_paise }
        : proration(sub, plan.price_paise);
      const now = new Date();
      const renews = plan.price_paise === 0 ? null : new Date(now.getTime() + 30 * 86400000);
      await db.transaction(async (tx) => {
        if (pro.due_now_paise > 0) {
          await tx.query('insert into billing_invoices(id,store_id,subscription_id,kind,amount_paise,status,period_start,period_end,note,paid_at) values($1,$2,$3,$4,$5,$6,$7,$8,$9,now())',
            [randomUUID(), sid, sub.id, 'proration', pro.due_now_paise, opts.chargeSucceeds === false ? 'failed' : 'paid', now, renews, `Prorated ${plan.name}: ${pro.daysLeft} days left, credit Rs${(pro.credit_paise / 100).toFixed(2)}, charge Rs${(pro.charge_paise / 100).toFixed(2)}`]);
          if (opts.chargeSucceeds === false) throw Object.assign(new Error('charge_failed'), { code: 402 });
        }
        await tx.query('update subscriptions set plan_id=$1, scheduled_plan_id=null, status=$2, renews_at=$3, grace_until=null, cancelled_at=null, cancel_reason=null where id=$4',
          [plan.id, 'active', renews, sub.id]);
      });
      await audit(sid, r.userId, 'billing.change_plan', 'subscription', sub.id, { to: plan.code, effective: 'immediate', proration: pro });
      return { ok: true, effective: 'immediate', effective_date: now.toISOString(), renews_at: renews, proration: pro,
        explanation: `Effective immediately. ${pro.daysLeft} unused days on ${sub.plan_name} are credited (Rs${(pro.credit_paise / 100).toFixed(2)}) against ${plan.name} for the same days (Rs${(pro.charge_paise / 100).toFixed(2)}). Due now: Rs${(pro.due_now_paise / 100).toFixed(2)}. Renewal date: ${renews ? renews.toISOString().slice(0, 10) : 'none (free plan)'}.` };
    }
    // downgrade: scheduled at the end of the paid period
    await db.query('update subscriptions set scheduled_plan_id=$1 where id=$2', [plan.id, sub.id]);
    await audit(sid, r.userId, 'billing.change_plan', 'subscription', sub.id, { to: plan.code, effective: 'at_renewal', renews_at: sub.renews_at });
    return { ok: true, effective: 'at_renewal', effective_date: sub.renews_at,
      explanation: `${plan.name} starts on ${new Date(sub.renews_at).toISOString().slice(0, 10)}, when the current paid period ends. You keep ${sub.plan_name} features until then and are not charged anything now.` };
  });

  // Cancel with a clear, confirmed consequence. Access continues to the paid-through date;
  // after that the store goes read-only. Nothing is deleted.
  app.post(`${P}/cancel`, async (req, reply) => {
    const r = req as any, sid = r.params.storeId;
    if (r.role !== 'owner') return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ confirm: z.literal(true), reason: z.string().max(300).optional() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'confirmation_required' });
    const sub = await subOf(db, sid);
    if (sub.status === 'cancelled') return reply.code(409).send({ error: 'already_cancelled' });
    const until = sub.renews_at;
    await db.query("update subscriptions set status='cancelled', cancelled_at=now(), cancel_reason=$1, scheduled_plan_id=null where id=$2", [b.data.reason ?? null, sub.id]);
    await audit(sid, r.userId, 'billing.cancel', 'subscription', sub.id, { access_until: until });
    return { ok: true, access_until: until,
      consequence: until
        ? `Subscription cancelled. Full access continues until ${new Date(until).toISOString().slice(0, 10)} (already paid for). After that the store becomes read-only. Your products, orders and customer data are never deleted.`
        : 'Subscription cancelled. The store is on the free plan with no paid period, so access is unchanged.' };
  });

  // Pay a pending/failed invoice with the platform's test-mode billing provider (real card
  // charging is provider-blocked on the free tier; the adapter simulates the outcome).
  app.post(`${P}/pay`, async (req, reply) => {
    const r = req as any, sid = r.params.storeId;
    if (r.role !== 'owner') return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ invoice_id: z.string() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const inv = (await db.query<any>('select * from billing_invoices where id=$1 and store_id=$2', [b.data.invoice_id, sid])).rows[0];
    if (!inv) return reply.code(404).send({ error: 'not_found' });
    if (inv.status === 'paid') return reply.code(409).send({ error: 'already_paid' });
    if (opts.chargeSucceeds === false) return reply.code(402).send({ error: 'charge_failed', mode: 'test' });
    await db.transaction(async (tx) => {
      await tx.query("update billing_invoices set status='paid', paid_at=now() where id=$1", [inv.id]);
      // a paid renewal invoice reactivates the store
      if (inv.kind === 'charge') await tx.query("update subscriptions set status='active', grace_until=null, renews_at=now()+interval '30 days' where id=$1", [inv.subscription_id]);
    });
    await audit(sid, r.userId, 'billing.pay', 'billing_invoice', inv.id, { amount_paise: inv.amount_paise, mode: 'test' });
    return { ok: true, status: 'paid', mode: 'test' };
  });

  // Renewal runner (would be a daily cron in production; admin-triggered here). Charges due
  // subscriptions through the test adapter; failure starts the grace period.
  async function runRenewals() {
    const due = (await db.query<any>(
      "select s.*, p.price_paise from subscriptions s join plans p on p.id=s.plan_id where s.status in ('active','grace') and s.renews_at is not null and s.renews_at<=now()")).rows;
    const out: any[] = [];
    for (const s of due) {
      if (s.status === 'grace') continue; // already failed once; grace expiry handled lazily
      const invId = randomUUID();
      const okCharge = opts.chargeSucceeds !== false;
      await db.transaction(async (tx) => {
        await tx.query('insert into billing_invoices(id,store_id,subscription_id,kind,amount_paise,status,period_start,period_end,note,paid_at) values($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)',
          [invId, s.store_id, s.id, 'charge', s.price_paise, okCharge ? 'paid' : 'failed', s.renews_at, new Date(new Date(s.renews_at).getTime() + 30 * 86400000), 'Monthly renewal', okCharge ? new Date() : null]);
        if (okCharge) {
          // apply a scheduled downgrade at the same time
          await tx.query("update subscriptions set renews_at=now()+interval '30 days', plan_id=coalesce(scheduled_plan_id,plan_id), scheduled_plan_id=null where id=$1", [s.id]);
        } else {
          await tx.query("update subscriptions set status='grace', grace_until=now()+make_interval(days=>$2) where id=$1", [s.id, GRACE_DAYS]);
        }
      });
      await audit(s.store_id, null, okCharge ? 'billing.renew' : 'billing.renew_failed', 'subscription', s.id, { invoice: invId, amount_paise: s.price_paise });
      await notify(db, s.store_id, 'subscription', okCharge ? 'Subscription renewed' : 'Renewal payment failed',
        okCharge ? `Charged ₹${(s.price_paise / 100).toFixed(2)}` : `Full access for ${GRACE_DAYS} more days. Pay the failed invoice to avoid read-only mode.`, 'subscription', s.id);
      out.push({ store_id: s.store_id, invoice: invId, ok: okCharge });
    }
    return out;
  }

  // ---- platform admin: plans and entitlements are data, editable without a redeploy ----
  const admin = async (req: any, reply: any) => {
    const u = (await db.query<any>('select is_platform_admin from users where id=$1', [req.userId])).rows[0];
    if (!u?.is_platform_admin) { reply.code(403).send({ error: 'platform_admin_required' }); return false; }
    return true;
  };
  app.get('/v1/admin/plans', async (req, reply) => {
    if (!(await admin(req, reply))) return;
    return { plans: (await db.query<any>('select * from plans order by sort, price_paise')).rows };
  });
  app.post('/v1/admin/plans', async (req, reply) => {
    if (!(await admin(req, reply))) return;
    const b = z.object({ code: z.string().regex(/^[a-z][a-z0-9_]{1,30}$/), name: z.string().min(2).max(60), price_paise: z.number().int().min(0), entitlements: z.record(z.string(), z.unknown()).default({}), sort: z.number().int().default(0) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const id = 'plan_' + randomUUID();
    try {
      await db.query('insert into plans(id,code,name,price_paise,entitlements,sort) values($1,$2,$3,$4,$5,$6)', [id, b.data.code, b.data.name, b.data.price_paise, JSON.stringify(b.data.entitlements), b.data.sort]);
    } catch { return reply.code(409).send({ error: 'code_taken' }); }
    await audit(null, (req as any).userId, 'admin.plan_create', 'plan', id, { code: b.data.code });
    return reply.code(201).send({ id, ...b.data });
  });
  app.patch('/v1/admin/plans/:code', async (req, reply) => {
    if (!(await admin(req, reply))) return;
    const b = z.object({ name: z.string().min(2).max(60).optional(), price_paise: z.number().int().min(0).optional(), entitlements: z.record(z.string(), z.unknown()).optional(), active: z.boolean().optional(), sort: z.number().int().optional() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const d = b.data as Record<string, unknown>, keys = Object.keys(d);
    if (!keys.length) return reply.code(400).send({ error: 'empty' });
    const u = await db.query(`update plans set ${keys.map((k, i) => `${k}=$${i + 1}`).join(',')} where code=$${keys.length + 1} returning id`,
      [...keys.map((k) => k === 'entitlements' ? JSON.stringify(d[k]) : d[k]), (req.params as any).code]);
    if (!u.rows.length) return reply.code(404).send({ error: 'not_found' });
    await audit(null, (req as any).userId, 'admin.plan_update', 'plan', u.rows[0].id, { code: (req.params as any).code, fields: keys });
    return { ok: true };
  });
  app.post('/v1/admin/billing/run-renewals', async (req, reply) => {
    if (!(await admin(req, reply))) return;
    return { processed: await runRenewals() };
  });
}
