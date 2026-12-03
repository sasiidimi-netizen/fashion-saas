import { releaseCoupon } from './coupons.js';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { createHmac, randomUUID, timingSafeEqual } from 'node:crypto';
import type { Db } from './db.js';
import { notify, customerMessage } from './notifications.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;

export interface PaymentEvent { id: string; type: 'payment.succeeded' | 'payment.failed'; payment_ref: string; amount_paise: number; }
/** Provider adapter. Real gateways (Razorpay, Stripe, ...) are provider-blocked: they need merchant KYC and live keys.
 *  Only the test-mode adapter below is wired; a real adapter implements this same interface. */
export interface PaymentProvider {
  name: string;
  createIntent(o: { orderId: string; amount_paise: number }): { provider_ref: string; checkout_url: string };
  verifyWebhook(rawBody: string, signatureHeader: string | undefined, nowMs?: number): PaymentEvent; // throws on bad signature
  refund(p: { provider_ref: string; amount_paise: number }): { provider_ref: string };
}

const TOLERANCE_S = 300;
/** Test-mode provider. Signature scheme: header "t=<unix>,v1=<hex hmac-sha256 of `${t}.${rawBody}`>", 5 minute tolerance. */
export function testProvider(secret: string): PaymentProvider & { sign(rawBody: string, nowMs?: number): string } {
  const sign = (raw: string, nowMs = Date.now()) => {
    const t = Math.floor(nowMs / 1000);
    return `t=${t},v1=${createHmac('sha256', secret).update(`${t}.${raw}`).digest('hex')}`;
  };
  return {
    name: 'testpay', sign,
    createIntent: (o) => { const ref = 'tp_' + randomUUID().replace(/-/g, '').slice(0, 20); return { provider_ref: ref, checkout_url: `/public/testpay/pay/${ref}` }; },
    verifyWebhook(raw, header, nowMs = Date.now()) {
      const m = /^t=(\d+),v1=([0-9a-f]{64})$/.exec(header ?? '');
      if (!m) throw new Error('bad_signature');
      if (Math.abs(nowMs / 1000 - Number(m[1])) > TOLERANCE_S) throw new Error('stale_signature');
      const want = createHmac('sha256', secret).update(`${m[1]}.${raw}`).digest();
      const got = Buffer.from(m[2], 'hex');
      if (got.length !== want.length || !timingSafeEqual(got, want)) throw new Error('bad_signature');
      return z.object({ id: z.string().min(1), type: z.enum(['payment.succeeded', 'payment.failed']), payment_ref: z.string(), amount_paise: z.number().int().positive() }).parse(JSON.parse(raw));
    },
    refund: () => ({ provider_ref: 'rf_' + randomUUID().replace(/-/g, '').slice(0, 20) }),
  };
}

export async function createPayment(db: Db, provider: PaymentProvider, storeId: string, orderId: string, amount: number) {
  const intent = provider.createIntent({ orderId, amount_paise: amount });
  const id = randomUUID();
  await db.query('insert into payments(id,store_id,order_id,provider,provider_ref,amount_paise) values($1,$2,$3,$4,$5,$6)', [id, storeId, orderId, provider.name, intent.provider_ref, amount]);
  return { payment_id: id, provider: provider.name, ...intent };
}

/** Release stock reserved by online orders that were never paid within the hold window. */
export async function expireUnpaidOrders(db: Db, holdMinutes = 30) {
  return db.transaction(async (tx) => {
    const old = (await tx.query<any>(
      `select id,store_id from orders where payment_method='online' and payment_status='pending' and status='new' and created_at < now() - ($1 || ' minutes')::interval for update`, [String(holdMinutes)])).rows;
    for (const o of old) await cancelAndRelease(tx, o.id, o.store_id, 'failed');
    return old.length;
  });
}
async function cancelAndRelease(tx: any, orderId: string, storeId: string, payStatus: string) {
  const u = await tx.query("update orders set status='cancelled', payment_status=$3 where id=$1 and store_id=$2 and status='new' returning id", [orderId, storeId, payStatus]);
  if (!u.rows.length) return;
  const its = (await tx.query('select variant_id,qty from order_items where order_id=$1', [orderId])).rows;
  for (const i of its) await tx.query('update variants set reserved=reserved-$1 where id=$2 and store_id=$3 and reserved>=$1', [i.qty, i.variant_id, storeId]);
  await tx.query("insert into order_events(order_id,store_id,from_status,to_status) values($1,$2,'new','cancelled')", [orderId, storeId]);
  await releaseCoupon(tx, orderId);
}

export function registerPayments(app: FastifyInstance, db: Db, audit: Audit, provider: PaymentProvider & { sign?: (raw: string) => string }, opts: { simulator: boolean }) {
  // Webhook: raw body is needed for the signature, so this plugin parses JSON as a string.
  app.register(async (inst) => {
    inst.addContentTypeParser('application/json', { parseAs: 'string' }, (_r, body, done) => done(null, body));
    inst.post('/webhooks/testpay', async (req, reply) => {
      const raw = String(req.body ?? '');
      let ev: PaymentEvent;
      try { ev = provider.verifyWebhook(raw, req.headers['x-testpay-signature'] as string | undefined); }
      catch (e: any) { return reply.code(e?.name === 'ZodError' || e instanceof SyntaxError ? 400 : 401).send({ error: e?.message === 'stale_signature' ? 'stale_signature' : (e?.name === 'ZodError' || e instanceof SyntaxError) ? 'invalid' : 'bad_signature' }); }
      const out = await handleEvent(db, provider.name, ev);
      if (out.applied) {
        await audit(out.storeId ?? null, null, 'payment.' + ev.type.split('.')[1], 'payment', out.paymentId ?? null, { event: ev.id });
        if (out.storeId) await notify(db, out.storeId, ev.type === 'payment.succeeded' ? 'payment_paid' : 'payment_failed',
          ev.type === 'payment.succeeded' ? 'Payment received' : 'Payment failed', `₹${(ev.amount_paise / 100).toFixed(2)} · ${ev.payment_ref}`, 'payment', out.paymentId ?? undefined);
      }
      return reply.code(200).send({ ok: true, duplicate: !out.applied && out.duplicate === true });
    });
  });

  if (opts.simulator) {
    // Test mode only: stands in for the provider's hosted checkout page by sending a correctly signed webhook.
    app.post('/public/testpay/simulate/:ref', async (req, reply) => {
      const b = z.object({ outcome: z.enum(['succeeded', 'failed']) }).safeParse(req.body);
      if (!b.success) return reply.code(400).send({ error: 'invalid' });
      const ref = (req.params as any).ref;
      const p = (await db.query<any>('select amount_paise from payments where provider_ref=$1', [ref])).rows[0];
      if (!p) return reply.code(404).send({ error: 'not_found' });
      const raw = JSON.stringify({ id: 'evt_' + randomUUID(), type: 'payment.' + b.data.outcome, payment_ref: ref, amount_paise: Number(p.amount_paise) });
      const res = await app.inject({ method: 'POST', url: '/webhooks/testpay', payload: raw, headers: { 'content-type': 'application/json', 'x-testpay-signature': (provider as any).sign(raw) } });
      return reply.code(res.statusCode).send(res.json());
    });
  }

  app.post('/v1/stores/:storeId/orders/:id/refund', async (req, reply) => {
    const r = req as any; const sid = r.params.storeId, id = r.params.id;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ amount_paise: z.number().int().positive().optional(), reason: z.string().max(200).default('') }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const out = await db.transaction(async (tx) => {
      const p = (await tx.query<any>(`select p.* from payments p join orders o on o.id=p.order_id where o.id=$1 and o.store_id=$2 and p.status='paid' for update of p`, [id, sid])).rows[0];
      if (!p) return { code: 409, body: { error: 'not_paid' } };
      const left = Number(p.amount_paise) - Number(p.refunded_paise);
      if (left <= 0) return { code: 409, body: { error: 'already_refunded' } };
      const amt = b.data.amount_paise ?? left;
      if (amt > left) return { code: 422, body: { error: 'exceeds_paid', refundable_paise: left } };
      const rf = provider.refund({ provider_ref: p.provider_ref, amount_paise: amt });
      const rid = randomUUID();
      await tx.query('insert into refunds(id,store_id,payment_id,amount_paise,provider_ref,reason,actor_id) values($1,$2,$3,$4,$5,$6,$7)', [rid, sid, p.id, amt, rf.provider_ref, b.data.reason, r.userId]);
      await tx.query('update payments set refunded_paise=refunded_paise+$1 where id=$2', [amt, p.id]);
      const full = amt === left;
      if (full) await tx.query("update orders set payment_status='refunded' where id=$1", [id]);
      return { code: 201, body: { refund_id: rid, amount_paise: amt, order_payment_status: full ? 'refunded' : 'paid', refundable_paise: left - amt }, audit: { rid, amt } };
    });
    if (out.code === 201) {
      await audit(sid, r.userId, 'payment.refund', 'order', id, (out as any).audit);
      const o = (await db.query<any>('select number, customer_phone, store_id from orders where id=$1', [id])).rows[0];
      if (o) {
        const sn = (await db.query<any>('select name from stores where id=$1', [o.store_id])).rows[0]?.name ?? '';
        await customerMessage(db, o.store_id, o.customer_phone, 'refund', { store: sn, number: o.number, amount: '₹' + (Number((out as any).audit?.amount_paise ?? 0) / 100).toFixed(2) });
      }
    }
    return reply.code(out.code).send(out.body);
  });
}

async function handleEvent(db: Db, provider: string, ev: PaymentEvent): Promise<{ applied: boolean; duplicate?: boolean; storeId?: string; paymentId?: string }> {
  return db.transaction(async (tx) => {
    const ins = await tx.query('insert into webhook_events(provider,event_id,type) values($1,$2,$3) on conflict do nothing returning event_id', [provider, ev.id, ev.type]);
    if (!ins.rows.length) return { applied: false, duplicate: true };
    const p = (await tx.query<any>('select * from payments where provider=$1 and provider_ref=$2 for update', [provider, ev.payment_ref])).rows[0];
    if (!p) return { applied: false };
    if (ev.type === 'payment.succeeded') {
      if (Number(p.amount_paise) !== ev.amount_paise) return { applied: false }; // amount mismatch: never mark paid
      if (p.status === 'paid') return { applied: false };
      const o = (await tx.query<any>('select status from orders where id=$1 for update', [p.order_id])).rows[0];
      if (o.status === 'cancelled') return { applied: false }; // paid after hold expired: needs manual refund, not auto-revival
      await tx.query("update payments set status='paid', paid_at=now() where id=$1", [p.id]);
      await tx.query("update orders set payment_status='paid' where id=$1", [p.order_id]);
    } else {
      if (p.status !== 'created') return { applied: false };
      await tx.query("update payments set status='failed' where id=$1", [p.id]);
      await cancelAndRelease(tx, p.order_id, p.store_id, 'failed');
    }
    return { applied: true, storeId: p.store_id, paymentId: p.id };
  });
}
