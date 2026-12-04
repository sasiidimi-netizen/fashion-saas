import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { Db } from './db.js';
import { THEMES } from './themes.js';
import { SECTION_INFO, sectionsFor, sectionsSchema } from './sections.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;

const cm = z.number().min(10).max(300).optional();
export const sizeRow = z.object({ size: z.string().min(1).max(12), chest_cm: cm, waist_cm: cm, hip_cm: cm, length_cm: cm, shoulder_cm: cm });
const text = (n: number) => z.string().max(n);
export const brandingSchema = z.object({
  tagline: text(140), brand_color: z.string().regex(/^#[0-9A-Fa-f]{6}$/).nullable(), contact_phone: z.string().regex(/^(|[6-9]\d{9})$/), whatsapp_number: z.string().regex(/^(|[6-9]\d{9})$/), whatsapp_order_enabled: z.boolean(), contact_email: z.union([z.literal(''), z.string().email().max(120)]),
  instagram: z.string().regex(/^(|[A-Za-z0-9._]{1,30})$/), address: text(300), announcement: text(200),
  about: text(5000), // 'About the seller' page (spec 6.9)
  theme_id: z.enum(['dawn', 'sense', 'craft', 'classic']), // storefront theme (docs/design-reference-shopify.md)
  home_layout: z.array(z.enum(['hero', 'categories', 'new_arrivals', 'about'])).min(1).max(4), // homepage section order (5.9)
  policy_shipping: text(5000), policy_returns: text(5000), policy_privacy: text(5000), policy_terms: text(5000),
  size_guide: z.array(sizeRow).max(20),
}).partial();

export function registerBranding(app: FastifyInstance, db: Db, audit: Audit) {
  // Theme picker metadata for the seller app (values only, no third-party assets).
  app.get('/v1/themes', async () => THEMES.map(({ id, name, blurb, swatch }) => ({ id, name, blurb, swatch })));
  const cols = 'about,theme_id,home_layout,tagline,brand_color,hero_url,logo_url,contact_phone,whatsapp_number,whatsapp_order_enabled,contact_email,instagram,address,announcement,policy_shipping,policy_returns,policy_privacy,policy_terms,size_guide';
  app.get('/v1/stores/:storeId/branding', async (req) => {
    const r = req as any;
    return (await db.query<any>(`select ${cols} from stores where id=$1`, [r.params.storeId])).rows[0];
  });
  app.patch('/v1/stores/:storeId/branding', async (req, reply) => {
    const r = req as any;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    const b = brandingSchema.safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    const d = b.data as Record<string, unknown>;
    const keys = Object.keys(d);
    if (!keys.length) return { ok: true };
    const sets = keys.map((k, i) => `${k}=$${i + 1}`).join(',');
    const vals = keys.map((k) => (k === 'size_guide' || k === 'home_layout' ? JSON.stringify(d[k]) : d[k]));
    await db.query(`update stores set ${sets} where id=$${keys.length + 1}`, [...vals, r.params.storeId]); // keys come from the zod schema above, never from the client
    await audit(r.params.storeId, r.userId, 'store.branding', 'store', r.params.storeId, { fields: keys });
    return { ok: true };
  });

  // Homepage sections engine: the ordered, typed section list the theme editor in
  // the seller app edits. GET returns the effective list (derived from legacy
  // branding fields when nothing is saved yet) plus picker metadata.
  app.get('/v1/stores/:storeId/sections', async (req) => {
    const r = req as any;
    const st = (await db.query<any>('select sections,home_layout from stores where id=$1', [r.params.storeId])).rows[0];
    return { sections: sectionsFor(st ?? { sections: null, home_layout: null }), types: Object.entries(SECTION_INFO).map(([type, v]) => ({ type, ...v })) };
  });
  app.put('/v1/stores/:storeId/sections', async (req, reply) => {
    const r = req as any;
    if (!['owner', 'manager'].includes(r.role)) return reply.code(403).send({ error: 'forbidden' });
    // IDs are server-generated when missing; every other field is validated strictly.
    const raw = (req.body as any)?.sections;
    if (!Array.isArray(raw)) return reply.code(400).send({ error: 'invalid' });
    const withIds = raw.map((s: any, i: number) =>
      ({ ...s, id: typeof s?.id === 'string' && s.id ? s.id : `sec-${i + 1}-${Math.random().toString(36).slice(2, 8)}` }));
    const parsed = sectionsSchema.safeParse(withIds);
    if (!parsed.success) return reply.code(400).send({ error: 'invalid', issues: parsed.error.issues });
    await db.query('update stores set sections=$1 where id=$2', [JSON.stringify(parsed.data), r.params.storeId]);
    await audit(r.params.storeId, r.userId, 'store.sections', 'store', r.params.storeId, { count: parsed.data.length });
    return { ok: true, sections: parsed.data };
  });
}
