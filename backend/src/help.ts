import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { randomUUID } from 'node:crypto';
import type { Db } from './db.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;

const attachmentsSchema = z.array(z.object({ url: z.string().url().max(500), name: z.string().min(1).max(120) })).max(5).default([]);

export function registerHelp(app: FastifyInstance, db: Db, audit: Audit) {
  const B = '/v1/stores/:storeId/help';

  // Searchable help articles (any member). q searches title, body and tags.
  app.get(`${B}/articles`, async (req) => {
    const q = String((req.query as any)?.q ?? '').trim().slice(0, 100);
    if (!q) {
      const rows = (await db.query<any>('select id, title, body, tags from help_articles order by sort')).rows;
      return { articles: rows };
    }
    const words = q.toLowerCase().split(/\s+/).filter(Boolean);
    const rows = (await db.query<any>('select id, title, body, tags from help_articles')).rows;
    const scored = rows.map((a) => {
      const hay = `${a.title} ${a.body} ${(a.tags as string[]).join(' ')}`.toLowerCase();
      let score = 0;
      for (const w of words) { if (a.title.toLowerCase().includes(w)) score += 3; else if (hay.includes(w)) score += 1; }
      return { a, score };
    }).filter((x) => x.score > 0).sort((x, y) => y.score - x.score).map((x) => x.a);
    return { articles: scored };
  });

  // Ticket list for the store.
  app.get(`${B}/tickets`, async (req) => {
    const sid = (req.params as any).storeId;
    const rows = (await db.query<any>(
      `select t.id, t.subject, t.category, t.status, t.order_id, o.number as order_number,
              t.created_at, t.updated_at,
              (select count(*)::int from ticket_messages m where m.ticket_id=t.id) as message_count
       from support_tickets t left join orders o on o.id=t.order_id
       where t.store_id=$1 order by t.updated_at desc`, [sid])).rows;
    return { tickets: rows };
  });

  const createTicket = async (r: any, data: { subject: string; category: string; body: string; order_id?: string; attachments: { url: string; name: string }[] }) => {
    const sid = r.params.storeId;
    const id = randomUUID();
    await db.query('insert into support_tickets(id,store_id,user_id,subject,category,order_id) values($1,$2,$3,$4,$5,$6)',
      [id, sid, r.userId, data.subject, data.category, data.order_id ?? null]);
    await db.query('insert into ticket_messages(id,ticket_id,author_id,author_kind,body,attachments) values($1,$2,$3,$4,$5,$6)',
      [randomUUID(), id, r.userId, 'seller', data.body, JSON.stringify(data.attachments)]);
    await audit(sid, r.userId, 'support.ticket_create', 'ticket', id, { category: data.category, order: data.order_id ?? null });
    return id;
  };

  app.post(`${B}/tickets`, async (req, reply) => {
    const r = req as any;
    const b = z.object({
      subject: z.string().min(4).max(160),
      category: z.enum(['general', 'payment', 'shipping', 'other']).default('general'),
      body: z.string().min(4).max(5000),
      order_id: z.string().optional(),
      attachments: attachmentsSchema,
    }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid_body', issues: b.error.issues });
    if (b.data.order_id) {
      const o = (await db.query('select 1 from orders where id=$1 and store_id=$2', [b.data.order_id, r.params.storeId])).rows.length;
      if (!o) return reply.code(404).send({ error: 'order_not_found' });
    }
    const id = await createTicket(r, b.data);
    return reply.code(201).send({ id, status: 'open' });
  });

  // Report a payment/shipping problem tied to an order: a prefilled ticket.
  app.post(`${B}/report-problem`, async (req, reply) => {
    const r = req as any;
    const b = z.object({
      kind: z.enum(['payment', 'shipping']),
      order_id: z.string(),
      description: z.string().min(4).max(5000),
      attachments: attachmentsSchema,
    }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid_body', issues: b.error.issues });
    const o = (await db.query<any>('select number from orders where id=$1 and store_id=$2', [b.data.order_id, r.params.storeId])).rows[0];
    if (!o) return reply.code(404).send({ error: 'order_not_found' });
    const id = await createTicket(r, {
      subject: `${b.data.kind === 'payment' ? 'Payment' : 'Shipping'} problem on order #${o.number}`,
      category: b.data.kind, body: b.data.description, order_id: b.data.order_id, attachments: b.data.attachments,
    });
    return reply.code(201).send({ id, status: 'open' });
  });

  app.get(`${B}/tickets/:tid`, async (req, reply) => {
    const r = req as any;
    const t = (await db.query<any>(
      `select t.id, t.subject, t.category, t.status, t.order_id, o.number as order_number, t.created_at, t.updated_at
       from support_tickets t left join orders o on o.id=t.order_id where t.id=$1 and t.store_id=$2`, [r.params.tid, r.params.storeId])).rows[0];
    if (!t) return reply.code(404).send({ error: 'not_found' });
    const messages = (await db.query<any>(
      `select m.id, m.author_kind, coalesce(u.name, u.email, 'Support') as author, m.body, m.attachments, m.created_at
       from ticket_messages m left join users u on u.id=m.author_id where m.ticket_id=$1 order by m.created_at`, [t.id])).rows;
    return { ticket: t, messages };
  });

  app.post(`${B}/tickets/:tid/messages`, async (req, reply) => {
    const r = req as any;
    const b = z.object({ body: z.string().min(1).max(5000), attachments: attachmentsSchema }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid_body', issues: b.error.issues });
    const t = (await db.query<any>('select id, status from support_tickets where id=$1 and store_id=$2', [r.params.tid, r.params.storeId])).rows[0];
    if (!t) return reply.code(404).send({ error: 'not_found' });
    if (t.status === 'closed') return reply.code(422).send({ error: 'ticket_closed' });
    await db.query('insert into ticket_messages(id,ticket_id,author_id,author_kind,body,attachments) values($1,$2,$3,$4,$5,$6)',
      [randomUUID(), t.id, r.userId, 'seller', b.data.body, JSON.stringify(b.data.attachments)]);
    // A seller reply on a resolved ticket reopens it.
    await db.query("update support_tickets set status=case when status='resolved' then 'open' else status end, updated_at=now() where id=$1", [t.id]);
    return reply.code(201).send({ ok: true });
  });

  app.post(`${B}/tickets/:tid/close`, async (req, reply) => {
    const r = req as any;
    const x = await db.query("update support_tickets set status='closed', updated_at=now() where id=$1 and store_id=$2 and status<>'closed' returning id", [r.params.tid, r.params.storeId]);
    if (!x.rows.length) return reply.code(404).send({ error: 'not_found' });
    await audit(r.params.storeId, r.userId, 'support.ticket_close', 'ticket', r.params.tid);
    return { ok: true };
  });
}
