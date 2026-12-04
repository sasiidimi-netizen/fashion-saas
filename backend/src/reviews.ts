// Product reviews (Phase 5): shoppers submit on the storefront, sellers moderate.
// Only approved reviews show on product pages.
import { randomUUID } from 'node:crypto';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { Db } from './db.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;

export const reviewSubmission = z.object({
  author: z.string().min(1).max(60),
  rating: z.number().int().min(1).max(5),
  body: z.string().max(2000).default(''),
  website: z.string().max(200).optional(), // honeypot: real visitors never fill this
}).strict();

// Public storefront endpoint: POST /public/:slug/reviews {product_id, author,
// rating, body, website?}. Spam (honeypot filled) returns ok and stores nothing.
export function registerPublicReviews(app: FastifyInstance, db: Db) {
  app.post('/public/:slug/reviews', async (req, reply) => {
    const s = (await db.query<any>('select id,status from stores where slug=$1', [(req.params as any).slug])).rows[0];
    if (!s || s.status !== 'published') return reply.code(404).send({ error: 'not_found' });
    const productId = (req.body as any)?.product_id;
    if (typeof productId !== 'string' || !productId) return reply.code(400).send({ error: 'invalid' });
    const p = (await db.query<any>("select id from products where id=$1 and store_id=$2 and status='active'", [productId, s.id])).rows[0];
    if (!p) return reply.code(404).send({ error: 'not_found' });
    const b: any = req.body ?? {};
    const res = await submitReview(db, s.id, p.id, { author: b.author, rating: b.rating, body: b.body, website: b.website });
    if (res === 'invalid') return reply.code(400).send({ error: 'invalid' });
    return { ok: true };
  });
}

export function registerReviews(app: FastifyInstance, db: Db, audit: Audit) {
  const P = '/v1/stores/:storeId/reviews';
  app.get(P, async (req) => {
    const r = req as any;
    const status = ['pending', 'approved', 'rejected'].includes((r.query as any)?.status) ? (r.query as any).status : null;
    const productId = typeof (r.query as any)?.product_id === 'string' && (r.query as any).product_id ? (r.query as any).product_id : null;
    const rows = (await db.query<any>(
      `select r.id,r.product_id,p.title as product_title,r.author,r.rating,r.body,r.status,r.created_at
       from reviews r join products p on p.id=r.product_id
       where r.store_id=$1 and ($2::text is null or r.status=$2) and ($3::text is null or r.product_id=$3)
       order by case r.status when 'pending' then 0 else 1 end, r.created_at desc limit 200`,
      [r.params.storeId, status, productId])).rows;
    const counts = (await db.query<any>('select status, count(*)::int n from reviews where store_id=$1 group by status', [r.params.storeId])).rows;
    return { reviews: rows, counts: Object.fromEntries(counts.map((c) => [c.status, c.n])) };
  });
  app.patch(P + '/:rid', async (req, reply) => {
    const r = req as any;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ status: z.enum(['approved', 'rejected', 'pending']) }).strict().safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const res = await db.query('update reviews set status=$1 where id=$2 and store_id=$3', [b.data.status, r.params.rid, r.params.storeId]);
    if (!res.rowCount) return reply.code(404).send({ error: 'not_found' });
    await audit(r.params.storeId, r.userId, 'review.moderate', 'review', r.params.rid, { status: b.data.status });
    return { ok: true };
  });
}

// Public storefront submission: validates and queues for moderation. Honeypot
// submissions are accepted silently and discarded.
export async function submitReview(db: Db, storeId: string, productId: string, payload: unknown): Promise<'ok' | 'spam' | 'invalid'> {
  const b = reviewSubmission.safeParse(payload);
  if (!b.success) return 'invalid';
  if (b.data.website) return 'spam';
  await db.query('insert into reviews (id,store_id,product_id,author,rating,body) values ($1,$2,$3,$4,$5,$6)',
    [randomUUID(), storeId, productId, b.data.author.trim(), b.data.rating, b.data.body.trim()]);
  return 'ok';
}
