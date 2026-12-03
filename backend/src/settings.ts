import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { randomUUID, createHash } from 'node:crypto';
import argon2 from 'argon2';
import type { Db } from './db.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;
const sha = (s: string) => createHash('sha256').update(s).digest('hex');

export interface IntegrationStatus { cloudinary: boolean; paymentsMode: string; }

const DOMAIN_RE = /^(?=.{1,253}$)([a-z0-9](-?[a-z0-9])*\.)+[a-z]{2,}$/;

export function registerSettings(app: FastifyInstance, db: Db, audit: Audit, integ: IntegrationStatus) {
  // ---- Account and security -------------------------------------------------
  app.get('/v1/account', async (req) => {
    const uid = (req as any).userId;
    const u = (await db.query<any>('select id, email, name, created_at from users where id=$1', [uid])).rows[0];
    const sessions = (await db.query<any>(
      'select id, created_at, expires_at from refresh_tokens where user_id=$1 and revoked_at is null and expires_at>now() order by created_at desc', [uid])).rows;
    return { account: u, sessions };
  });

  app.put('/v1/account', async (req, reply) => {
    const b = z.object({ name: z.string().min(1).max(100) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid_body', issues: b.error.issues });
    await db.query('update users set name=$1 where id=$2', [b.data.name, (req as any).userId]);
    return { ok: true };
  });

  app.post('/v1/account/password', async (req, reply) => {
    const b = z.object({ current: z.string(), next: z.string().min(10).max(200) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid_body', issues: b.error.issues });
    const uid = (req as any).userId;
    const u = (await db.query<any>('select password_hash from users where id=$1', [uid])).rows[0];
    if (!u || !(await argon2.verify(u.password_hash, b.data.current))) return reply.code(401).send({ error: 'bad_credentials' });
    await db.query('update users set password_hash=$1 where id=$2', [await argon2.hash(b.data.next), uid]);
    // Sign out every other session after a password change.
    await db.query('update refresh_tokens set revoked_at=now() where user_id=$1 and revoked_at is null', [uid]);
    await audit(null, uid, 'account.password_change', 'user', uid);
    return { ok: true, note: 'All sessions signed out. Log in again with the new password.' };
  });

  app.delete('/v1/account/sessions/:sid', async (req, reply) => {
    const uid = (req as any).userId; const sid = (req.params as any).sid;
    const r = await db.query('update refresh_tokens set revoked_at=now() where id=$1 and user_id=$2 and revoked_at is null returning id', [sid, uid]);
    if (!r.rows.length) return reply.code(404).send({ error: 'not_found' });
    await audit(null, uid, 'account.session_revoke', 'user', uid, { session: sid });
    return { ok: true };
  });

  // ---- Store settings (owner only for writes) -------------------------------
  const P = '/v1/stores/:storeId/settings';
  app.get(P, async (req) => {
    const sid = (req.params as any).storeId;
    const s = (await db.query<any>(
      `select name, slug, business_category, operating_model, contact_phone, pickup_address, pickup_confirmed,
              shipping_flat_paise, cod_fee_paise, cod_enabled, gstin, invoice_prefix, tax_pct, status, serviceable_pincodes
       from stores where id=$1`, [sid])).rows[0];
    return { settings: s };
  });

  // ---- Domains --------------------------------------------------------------
  const D = '/v1/stores/:storeId/domains';
  app.get(D, async (req) => {
    const rows = (await db.query<any>('select id, domain, status, note, created_at from store_domains where store_id=$1 order by created_at', [(req.params as any).storeId])).rows;
    return { domains: rows };
  });
  app.post(D, async (req, reply) => {
    const r = req as any;
    if (r.role !== 'owner') return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ domain: z.string().max(253) }).safeParse(req.body);
    if (!b.success || !DOMAIN_RE.test(b.data.domain.toLowerCase())) return reply.code(400).send({ error: 'invalid_domain' });
    const sid = r.params.storeId;
    const count = Number((await db.query<any>('select count(*) c from store_domains where store_id=$1', [sid])).rows[0].c);
    if (count >= 3) return reply.code(422).send({ error: 'too_many_domains', max: 3 });
    const domain = b.data.domain.toLowerCase();
    const clash = (await db.query('select 1 from store_domains where domain=$1', [domain])).rows.length;
    if (clash) return reply.code(409).send({ error: 'domain_taken' });
    const id = randomUUID();
    const note = 'Pending verification. Custom-domain DNS automation is not connected yet (test mode); the platform team verifies domains manually.';
    await db.query('insert into store_domains(id,store_id,domain,status,note) values($1,$2,$3,$4,$5)', [id, sid, domain, 'pending', note]);
    await audit(sid, r.userId, 'store.domain_add', 'domain', id, { domain });
    return reply.code(201).send({ id, domain, status: 'pending', note });
  });
  app.delete(`${D}/:did`, async (req, reply) => {
    const r = req as any;
    if (r.role !== 'owner') return reply.code(403).send({ error: 'forbidden' });
    const x = await db.query('delete from store_domains where id=$1 and store_id=$2 returning id', [r.params.did, r.params.storeId]);
    if (!x.rows.length) return reply.code(404).send({ error: 'not_found' });
    await audit(r.params.storeId, r.userId, 'store.domain_remove', 'domain', r.params.did);
    return { ok: true };
  });

  // ---- Integrations: read-only status of the provider adapters. Never expose keys. ----
  app.get('/v1/stores/:storeId/integrations', async () => ({
    integrations: [
      { key: 'payments', label: 'Online payments (UPI/cards)', status: integ.paymentsMode === 'live' ? 'connected' : 'test_mode',
        note: integ.paymentsMode === 'live' ? 'Live gateway connected.' : 'Test gateway active. A live payment gateway needs provider approval.' },
      { key: 'courier', label: 'Courier and shipping labels', status: 'not_connected', note: 'Courier integration is pending a provider account. Tracking numbers are entered manually for now.' },
      { key: 'sms', label: 'SMS alerts', status: 'not_connected', note: 'SMS provider not connected; customer messages are queued and logged.' },
      { key: 'whatsapp', label: 'WhatsApp messages', status: 'not_connected', note: 'WhatsApp Business provider not connected; customer messages are queued and logged.' },
      { key: 'images', label: 'Image storage', status: integ.cloudinary ? 'connected' : 'test_mode',
        note: integ.cloudinary ? 'Cloudinary connected.' : 'In-memory test storage (images are not kept across restarts).' },
      { key: 'email', label: 'Transactional email', status: 'not_connected', note: 'Email provider not connected; emails are queued and logged.' },
    ],
  }));

  // ---- Privacy and data export (owner only) ----------------------------------
  app.get('/v1/stores/:storeId/export', async (req, reply) => {
    const r = req as any;
    if (r.role !== 'owner') return reply.code(403).send({ error: 'forbidden' });
    const sid = r.params.storeId;
    const q = (sql: string) => db.query(sql, [sid]).then((x) => x.rows);
    const [store] = await q('select id, name, slug, business_category, operating_model, contact_phone, pickup_address, shipping_flat_paise, cod_fee_paise, cod_enabled, gstin, invoice_prefix, tax_pct, status, created_at from stores where id=$1');
    const products = await q('select * from products where store_id=$1');
    const variants = await q('select v.* from variants v join products p on p.id=v.product_id where p.store_id=$1');
    const images = await q('select i.* from product_images i join products p on p.id=i.product_id where p.store_id=$1');
    const orders = await q('select * from orders where store_id=$1 and anonymised_at is null');
    const items = await q('select i.* from order_items i join orders o on o.id=i.order_id where o.store_id=$1');
    const coupons = await q('select * from coupons where store_id=$1');
    const returns = await q('select * from returns where store_id=$1');
    await audit(sid, r.userId, 'store.export', 'store', sid);
    return { exported_at: new Date().toISOString(), store, products, variants, images, orders, items, coupons, returns };
  });
}
