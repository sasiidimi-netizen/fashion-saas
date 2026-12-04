// Custom pages (seller-authored content pages like "Our story") and editable
// navigation menus (header/drawer + footer). Layout values only.
import { randomUUID } from 'node:crypto';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { Db } from './db.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;

const pageInput = z.object({
  title: z.string().min(1).max(120),
  body: z.string().max(20000).default(''),
  published: z.boolean().default(true),
}).strict();

export const menuItem = z.object({
  label: z.string().min(1).max(40),
  url: z.string().max(300).regex(/^(\/|https:\/\/)/, 'links must start with / or https://'),
}).strict();
export const menusSchema = z.object({
  header: z.array(menuItem).max(20),
  footer: z.array(menuItem).max(20),
}).strict();

export const slugify = (t: string) => {
  const h = t.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 60).replace(/-+$/g, '');
  return h || 'page';
};

export function registerPages(app: FastifyInstance, db: Db, audit: Audit) {
  const P = '/v1/stores/:storeId/pages';
  app.get(P, async (req) => {
    const r = req as any;
    return { pages: (await db.query('select id,title,handle,body,published,sort,created_at,updated_at from pages where store_id=$1 order by sort,created_at', [r.params.storeId])).rows };
  });
  app.post(P, async (req, reply) => {
    const r = req as any;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    const b = pageInput.safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const base = slugify(b.data.title);
    let handle = base;
    for (let i = 2; ; i++) {
      const dupe = await db.query('select 1 from pages where store_id=$1 and handle=$2', [r.params.storeId, handle]);
      if (!dupe.rows.length) break;
      handle = `${base}-${i}`;
    }
    const row = (await db.query<any>('insert into pages (id,store_id,title,handle,body,published) values ($1,$2,$3,$4,$5,$6) returning id,title,handle,body,published,sort,created_at,updated_at',
      [randomUUID(), r.params.storeId, b.data.title, handle, b.data.body, b.data.published])).rows[0];
    await audit(r.params.storeId, r.userId, 'page.create', 'page', row.id, { handle });
    return reply.code(201).send(row);
  });
  app.patch(P + '/:pid', async (req, reply) => {
    const r = req as any;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    const b = pageInput.partial().safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const d = b.data as Record<string, unknown>;
    const keys = Object.keys(d);
    if (!keys.length) return { ok: true };
    const sets = keys.map((k, i) => `${k}=$${i + 1}`).join(',');
    const res = await db.query(`update pages set ${sets}, updated_at=now() where id=$${keys.length + 1} and store_id=$${keys.length + 2}`, [...keys.map((k) => d[k]), r.params.pid, r.params.storeId]); // keys come from the zod schema above, never from the client
    if (!res.rowCount) return reply.code(404).send({ error: 'not_found' });
    await audit(r.params.storeId, r.userId, 'page.update', 'page', r.params.pid, { fields: keys });
    return { ok: true };
  });
  app.delete(P + '/:pid', async (req, reply) => {
    const r = req as any;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    const res = await db.query('delete from pages where id=$1 and store_id=$2', [r.params.pid, r.params.storeId]);
    if (!res.rowCount) return reply.code(404).send({ error: 'not_found' });
    await audit(r.params.storeId, r.userId, 'page.delete', 'page', r.params.pid, {});
    return { ok: true };
  });

  // Navigation menus. An empty array means "no custom items"; when both menus are
  // empty the storefront keeps its built-in links, so existing stores never change.
  app.get('/v1/stores/:storeId/menus', async (req) => {
    const r = req as any;
    const m = (await db.query<any>('select menus from stores where id=$1', [r.params.storeId])).rows[0]?.menus;
    const parsed = menusSchema.safeParse(m);
    return parsed.success ? parsed.data : { header: [], footer: [] };
  });
  app.put('/v1/stores/:storeId/menus', async (req, reply) => {
    const r = req as any;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    const b = menusSchema.safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    await db.query('update stores set menus=$1 where id=$2', [JSON.stringify(b.data), r.params.storeId]);
    await audit(r.params.storeId, r.userId, 'store.menus', 'store', r.params.storeId, { header: b.data.header.length, footer: b.data.footer.length });
    return { ok: true };
  });
}
