import Fastify from 'fastify';
import { z } from 'zod';
import argon2 from 'argon2';
import { SignJWT, jwtVerify } from 'jose';
import { randomUUID, createHash, randomBytes } from 'node:crypto';
import type { Db } from './db.js';
import { readFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { registerCatalog } from './catalog.js';
import { registerOrders } from './orders.js';
import { registerReports } from './reports.js';
import { registerStaff } from './staff.js';
import { registerBilling } from './billing.js';
import { registerLite } from './lite.js';
import { registerAdmin } from './admin.js';
import { registerNotifications } from './notifications.js';
import { registerSettings } from './settings.js';
import { registerHelp } from './help.js';
import { registerInventory } from './inventory.js';
import { registerCustomers } from './customers.js';
import { registerCoupons } from './coupons.js';
import { registerReturns } from './returns.js';
import { registerBranding } from './branding.js';
import { registerPages } from './pages.js';
import { registerPublicReviews, registerReviews } from './reviews.js';
import { registerDrafts } from './drafts.js';
import { registerStorefront } from './storefront.js';
import { registerPayments, testProvider } from './payments.js';
import { RateLimiter, defaultRules, rateLimitHook } from './ratelimit.js';
import { registerMedia, cloudinaryFromUrl, type MediaProvider } from './media.js';
import { registerFrontHooks } from './fronts.js';

const sha = (s: string) => createHash('sha256').update(s).digest('hex');

export async function buildApp(db: Db, opts: { jwtSecret: string; paymentSecret?: string; paymentSimulator?: boolean; media?: MediaProvider | null; billingChargeSucceeds?: boolean; rateLimit?: boolean; frontDebounceMs?: number; frontRefresh?: (db: Db, slug: string) => Promise<unknown> }) {
  const app = Fastify({ logger: false, trustProxy: (_addr: string, hop: number) => hop < 3 });
  app.addHook('onSend', async (_req, reply) => { reply.header('x-content-type-options', 'nosniff'); reply.header('referrer-policy', 'strict-origin-when-cross-origin'); });
  // Buyer storefront snapshots on static hosts (surge.sh) call the public store API cross-origin.
  // Only /public/* gets CORS; those are unauthenticated guest endpoints by design.
  app.addHook('onSend', async (req, reply) => { if (req.url.startsWith('/public/')) reply.header('access-control-allow-origin', '*'); });
  app.options('/public/*', async (_req, reply) => {
    reply.header('access-control-allow-origin', '*');
    reply.header('access-control-allow-methods', 'GET,POST,OPTIONS');
    reply.header('access-control-allow-headers', 'content-type,idempotency-key');
    reply.header('access-control-max-age', '86400');
    return reply.code(204).send();
  });
  // The phone app used to send "content-type: json" on DELETE calls that have no body; Fastify answers 400 to that. Drop the header when there is no body.
  app.addHook('onRequest', async (req) => {
    if (req.method === 'DELETE' && !req.headers['transfer-encoding'] && (req.headers['content-length'] === undefined || req.headers['content-length'] === '0')) delete req.headers['content-type'];
  });
  if (opts.rateLimit) app.addHook('onRequest', rateLimitHook(new RateLimiter(), defaultRules));
  registerFrontHooks(app, db, { debounceMs: opts.frontDebounceMs, refresh: opts.frontRefresh }); // static surge.sh mirrors; no-op unless FRONTS_JSON and SURGE_TOKEN are set
  const key = new TextEncoder().encode(opts.jwtSecret);
  const audit = (store_id: string | null, actor: string | null, action: string, entity: string, entity_id: string | null, detail: object = {}) =>
    db.query('insert into audit_log(store_id,actor_id,action,entity,entity_id,detail) values($1,$2,$3,$4,$5,$6)', [store_id, actor, action, entity, entity_id, JSON.stringify(detail)]);

  async function issue(userId: string) {
    const access = await new SignJWT({}).setSubject(userId).setProtectedHeader({ alg: 'HS256' }).setExpirationTime('15m').sign(key);
    const refresh = randomBytes(32).toString('hex');
    await db.query('insert into refresh_tokens(id,user_id,token_hash,expires_at) values($1,$2,$3,now()+interval \'30 days\')', [randomUUID(), userId, sha(refresh)]);
    return { access_token: access, refresh_token: refresh };
  }

  // Auth: every /v1/stores/:storeId/* route resolves membership on the server.
  app.decorateRequest('userId', null);
  app.addHook('preHandler', async (req, reply) => {
    if (req.url.startsWith('/v1/auth/') || req.url === '/health' || req.url.startsWith('/public/') || req.url.startsWith('/webhooks/') || req.url.startsWith('/s/') || req.url.startsWith('/c/') || req.url === '/robots.txt' || req.url === '/favicon.ico' || req.url === '/admin' || req.url.startsWith('/app') || req.url.startsWith('/static/')) return;
    const h = req.headers.authorization;
    if (!h?.startsWith('Bearer ')) return reply.code(401).send({ error: 'unauthorized' });
    try {
      const { payload } = await jwtVerify(h.slice(7), key);
      (req as any).userId = payload.sub;
    } catch { return reply.code(401).send({ error: 'unauthorized' }); }
    const sid = (req.params as any)?.storeId;
    if (sid) {
      const m = await db.query<{ role: string }>('select role from memberships where store_id=$1 and user_id=$2', [sid, (req as any).userId]);
      // 404 not 403: do not reveal other tenants' existence
      if (!m.rows.length) return reply.code(404).send({ error: 'not_found' });
      (req as any).role = m.rows[0].role;
    }
  });

  const web = join(dirname(fileURLToPath(import.meta.url)), '..', 'web');
  const page = (f: string, type: string) => async (_r: any, reply: any) => reply.header('content-type', type).header('cache-control', 'no-cache').send(readFileSync(join(web, f)));
  app.get('/app', page('seller.html', 'text/html; charset=utf-8'));
  app.get('/admin', page('admin.html', 'text/html; charset=utf-8'));
  app.get('/static/common.css', page('common.css', 'text/css'));
  app.get('/health', async () => ({ ok: true }));

  app.post('/v1/auth/register', async (req, reply) => {
    const b = z.object({ email: z.string().email(), password: z.string().min(10).max(200), name: z.string().max(100).default('') }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const email = b.data.email.toLowerCase();
    const id = randomUUID();
    try {
      await db.query('insert into users(id,email,password_hash,name) values($1,$2,$3,$4)', [id, email, await argon2.hash(b.data.password), b.data.name]);
    } catch { return reply.code(409).send({ error: 'email_taken' }); }
    await audit(null, id, 'user.register', 'user', id);
    return reply.code(201).send({ user_id: id, ...(await issue(id)) });
  });

  app.post('/v1/auth/login', async (req, reply) => {
    const b = z.object({ email: z.string().email(), password: z.string() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const r = await db.query<{ id: string; password_hash: string }>('select id,password_hash from users where email=$1', [b.data.email.toLowerCase()]);
    const u = r.rows[0];
    if (!u || !(await argon2.verify(u.password_hash, b.data.password))) return reply.code(401).send({ error: 'bad_credentials' });
    await db.query('update users set last_login_at=now() where id=$1', [u.id]);
    return issue(u.id);
  });

  app.post('/v1/auth/refresh', async (req, reply) => {
    const b = z.object({ refresh_token: z.string() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    // rotate: revoke old, issue new. A token that was just rotated still works for 20 seconds, because the phone app can send two
    // refreshes at the same moment (two screens loading). A token revoked any other way (password change, sign out) never works.
    const r = await db.query<{ id: string; user_id: string }>(
      "update refresh_tokens set revoked_at=coalesce(revoked_at,now()), rotated_at=coalesce(rotated_at,now()) where token_hash=$1 and expires_at>now() and (revoked_at is null or (rotated_at is not null and rotated_at > now()-interval '20 seconds')) returning id,user_id", [sha(b.data.refresh_token)]);
    if (!r.rows.length) return reply.code(401).send({ error: 'invalid_refresh' });
    return issue(r.rows[0].user_id);
  });

  app.post('/v1/stores', async (req, reply) => {
    const b = z.object({ name: z.string().min(2).max(80), slug: z.string().regex(/^[a-z0-9](?:[a-z0-9-]{1,38})[a-z0-9]$/) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const uid = (req as any).userId as string;
    const id = randomUUID();
    try {
      await db.transaction(async (tx) => {
        await tx.query('insert into stores(id,slug,name,created_by) values($1,$2,$3,$4)', [id, b.data.slug, b.data.name, uid]);
        await tx.query("insert into memberships(store_id,user_id,role) values($1,$2,'owner')", [id, uid]);
        await tx.query("insert into subscriptions(id,store_id,plan_id,status) values($1,$2,'plan_free','active')", ['sub_' + id, id]);
      });
    } catch { return reply.code(409).send({ error: 'slug_taken' }); }
    await audit(id, uid, 'store.create', 'store', id, { slug: b.data.slug });
    return reply.code(201).send({ id, slug: b.data.slug, name: b.data.name, role: 'owner' });
  });

  app.get('/v1/stores', async (req) => {
    const r = await db.query('select s.id,s.slug,s.name,s.status,m.role from stores s join memberships m on m.store_id=s.id where m.user_id=$1 order by s.created_at', [(req as any).userId]);
    return { stores: r.rows };
  });

  app.get('/v1/slug-check', async (req, reply) => {
    const q = z.object({ slug: z.string().regex(/^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$/) }).safeParse(req.query);
    if (!q.success) return reply.code(400).send({ error: 'invalid' });
    const r = await db.query('select 1 from stores where slug=$1', [q.data.slug]);
    return { available: r.rows.length === 0 };
  });

  app.get('/v1/stores/:storeId', async (req) => {
    const r = await db.query('select id,slug,name,status,lite,currency,shipping_flat_paise,cod_enabled,cod_fee_paise,business_category,operating_model,pickup_address,pickup_confirmed,wizard_progress,contact_phone,policy_returns,policy_shipping from stores where id=$1', [(req.params as any).storeId]);
    return r.rows[0];
  });

  app.get('/v1/stores/:storeId/audit', async (req, reply) => {
    if ((req as any).role !== 'owner') return reply.code(403).send({ error: 'forbidden' });
    const r = await db.query('select action,entity,entity_id,actor_id,at from audit_log where store_id=$1 order by id desc limit 200', [(req.params as any).storeId]);
    return { entries: r.rows };
  });

  registerLite(app, db, audit);
  registerCatalog(app, db, audit);
  const provider = testProvider(opts.paymentSecret ?? process.env.PAYMENT_WEBHOOK_SECRET ?? opts.jwtSecret + ':testpay');
  registerOrders(app, db, audit, provider);
  registerPages(app, db, audit);
  registerReviews(app, db, audit);
  registerPublicReviews(app, db);
  registerDrafts(app, db, audit);
  registerBranding(app, db, audit);
  registerReturns(app, db, audit, provider);
  registerCoupons(app, db, audit);
  registerCustomers(app, db, audit);
  registerReports(app, db);
  registerStaff(app, db, audit);
  registerBilling(app, db, audit, { chargeSucceeds: opts.billingChargeSucceeds });
  registerAdmin(app, db, audit);
  registerNotifications(app, db, audit);
  const media = opts.media !== undefined ? opts.media : (process.env.CLOUDINARY_URL ? cloudinaryFromUrl(process.env.CLOUDINARY_URL) : null);
  registerSettings(app, db, audit, { cloudinary: media?.name === 'cloudinary', paymentsMode: process.env.PAYMENTS_MODE === 'live' ? 'live' : 'test' });
  registerHelp(app, db, audit);
  registerInventory(app, db, audit);
  registerStorefront(app, db, { simulator: opts.paymentSimulator ?? process.env.PAYMENTS_MODE !== 'live' });
  registerMedia(app, db, audit, media);
  app.decorate('media', media as any);
  registerPayments(app, db, audit, provider, { simulator: opts.paymentSimulator ?? process.env.PAYMENTS_MODE !== 'live' });
  return app;
}
