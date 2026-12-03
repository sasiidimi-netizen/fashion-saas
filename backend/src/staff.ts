import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { randomUUID, randomBytes, createHash } from 'node:crypto';
import type { Db } from './db.js';

type Audit = (store: string | null, actor: string | null, action: string, entity: string, id: string | null, detail?: object) => Promise<unknown>;
const sha = (s: string) => createHash('sha256').update(s).digest('hex');
const normPhone = (p: string) => p.replace(/\D/g, '').replace(/^91(?=\d{10}$)/, '');

// Permission preview. This map is the documented contract shown in the app BEFORE an invite is
// sent; it mirrors the checks enforced in each module (catalog/orders/returns/coupons/customers/
// reports/branding/media/settings). Keep it in sync when those checks change.
export const PERMISSIONS: Record<string, { label: string; can: string[]; cannot: string[] }> = {
  owner: {
    label: 'Store owner',
    can: ['Everything a manager can do', 'Invite and remove staff and managers, change their roles', 'Refunds', 'Store settings and publishing', 'Billing and subscription', 'Export customer data and anonymise customers', 'View the privileged-action log'],
    cannot: ['Be removed or demoted by anyone else (ultimate control)'],
  },
  manager: {
    label: 'Manager',
    can: ['Add and edit products, categories and prices', 'View orders and update order status', 'Manage returns and exchanges', 'Create and manage discounts', 'View full customer profiles and notes', 'View reports and analytics', 'Edit branding and storefront', 'Invite staff (not managers)'],
    cannot: ['Refunds', 'Store settings and publishing', 'Export or anonymise customer data', 'Billing', 'Remove or demote managers', 'View the privileged-action log'],
  },
  staff: {
    label: 'Staff',
    can: ['View orders, products and returns', 'Upload product photos', 'View the customer list (phone and email masked)'],
    cannot: ['Change order status or issue refunds', 'Add or edit products and prices', 'Create discounts', 'See full customer contact details, profiles or notes', 'View reports and analytics', 'Edit branding or settings', 'Invite or remove anyone'],
  },
};

const INVITE_DAYS = 7;

export function registerStaff(app: FastifyInstance, db: Db, audit: Audit) {
  const P = '/v1/stores/:storeId/staff';
  const canManage = (r: any, targetRole: string) => r.role === 'owner' || (r.role === 'manager' && targetRole === 'staff');
  const expireStale = async (sid: string) =>
    db.query("update staff_invites set status='expired' where store_id=$1 and status='pending' and expires_at<=now()", [sid]);

  // Permission preview before sending an invite (any member can read; used by the invite sheet).
  app.get(`${P}/roles`, async () => ({ roles: PERMISSIONS }));

  // Members with last login and active sessions, plus open invites.
  app.get(P, async (req) => {
    const r = req as any, sid = r.params.storeId;
    await expireStale(sid);
    const members = (await db.query<any>(
      `select m.user_id, m.role, u.name, u.email, u.phone, u.last_login_at,
              (select count(*)::int from refresh_tokens rt where rt.user_id=m.user_id and rt.revoked_at is null and rt.expires_at>now()) as active_sessions
       from memberships m join users u on u.id=m.user_id
       where m.store_id=$1 order by case m.role when 'owner' then 0 when 'manager' then 1 else 2 end, u.email`, [sid])).rows;
    const invites = (await db.query<any>(
      `select id, contact, contact_type, role, status, invited_by, created_at, expires_at, accepted_at
       from staff_invites where store_id=$1 order by created_at desc limit 100`, [sid])).rows;
    return { members, invites };
  });

  // Invite by email or phone. Delivery of the invite link by email/SMS is provider-blocked
  // (free tier, no paid sender); the inviter shares the accept link manually.
  app.post(`${P}/invites`, async (req, reply) => {
    const r = req as any, sid = r.params.storeId;
    const b = z.object({ contact: z.string().min(3).max(120), role: z.enum(['manager', 'staff']) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid', issues: b.error.issues });
    if (!canManage(r, b.data.role)) return reply.code(403).send({ error: 'forbidden' });
    const isEmail = b.data.contact.includes('@');
    const contact = isEmail ? b.data.contact.toLowerCase().trim() : normPhone(b.data.contact);
    if (isEmail && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(contact)) return reply.code(400).send({ error: 'invalid_email' });
    if (!isEmail && !/^\d{10}$/.test(contact)) return reply.code(400).send({ error: 'invalid_phone' });
    // already a member?
    const dup = isEmail
      ? await db.query('select 1 from memberships m join users u on u.id=m.user_id where m.store_id=$1 and u.email=$2', [sid, contact])
      : await db.query('select 1 from memberships m join users u on u.id=m.user_id where m.store_id=$1 and u.phone=$2', [sid, contact]);
    if (dup.rows.length) return reply.code(409).send({ error: 'already_member' });
    const id = randomUUID(), token = randomBytes(24).toString('hex');
    try {
      await db.query(
        `insert into staff_invites(id,store_id,contact,contact_type,role,token_hash,expires_at,invited_by)
         values($1,$2,$3,$4,$5,$6,now()+interval '${INVITE_DAYS} days',$7)`,
        [id, sid, contact, isEmail ? 'email' : 'phone', b.data.role, sha(token), r.userId]);
    } catch (e: any) {
      if (String(e?.constraint).includes('staff_invites_open')) return reply.code(409).send({ error: 'invite_pending' });
      throw e;
    }
    await audit(sid, r.userId, 'staff.invite', 'staff_invite', id, { contact_type: isEmail ? 'email' : 'phone', role: b.data.role });
    return reply.code(201).send({ id, contact, role: b.data.role, expires_in_days: INVITE_DAYS, accept_token: token, delivery: 'manual_share (email/SMS sending is provider-blocked)' });
  });

  app.post(`${P}/invites/:inviteId/revoke`, async (req, reply) => {
    const r = req as any, { storeId: sid, inviteId } = r.params;
    const inv = (await db.query<any>('select id,role,status from staff_invites where id=$1 and store_id=$2', [inviteId, sid])).rows[0];
    if (!inv) return reply.code(404).send({ error: 'not_found' });
    if (!canManage(r, inv.role)) return reply.code(403).send({ error: 'forbidden' });
    const u = await db.query("update staff_invites set status='revoked' where id=$1 and status='pending' returning id", [inviteId]);
    if (!u.rows.length) return reply.code(409).send({ error: 'not_pending', status: inv.status });
    await audit(sid, r.userId, 'staff.invite_revoke', 'staff_invite', inviteId);
    return { ok: true };
  });

  // Accept an invite. The signed-in user's email/phone must match the invited contact.
  app.post('/v1/staff/accept', async (req, reply) => {
    const r = req as any;
    const b = z.object({ token: z.string().min(10) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const inv = (await db.query<any>("select * from staff_invites where token_hash=$1 and status='pending'", [sha(b.data.token)])).rows[0];
    if (!inv) return reply.code(404).send({ error: 'invite_not_found' });
    if (new Date(inv.expires_at) <= new Date()) {
      await db.query("update staff_invites set status='expired' where id=$1", [inv.id]);
      return reply.code(410).send({ error: 'invite_expired' });
    }
    const u = (await db.query<any>('select email, phone from users where id=$1', [r.userId])).rows[0];
    const match = inv.contact_type === 'email' ? u.email === inv.contact : (u.phone && normPhone(u.phone) === inv.contact);
    if (!match) return reply.code(403).send({ error: 'contact_mismatch', needed: inv.contact_type });
    try {
      await db.transaction(async (tx) => {
        await tx.query('insert into memberships(store_id,user_id,role) values($1,$2,$3)', [inv.store_id, r.userId, inv.role]);
        await tx.query("update staff_invites set status='accepted', accepted_by=$1, accepted_at=now() where id=$2 and status='pending'", [r.userId, inv.id]);
      });
    } catch (e: any) {
      if (String(e?.constraint).includes('memberships_pkey')) return reply.code(409).send({ error: 'already_member' });
      throw e;
    }
    await audit(inv.store_id, r.userId, 'staff.accept', 'staff_invite', inv.id, { role: inv.role });
    return { ok: true, store_id: inv.store_id, role: inv.role };
  });

  // Change a member's role. Owner only; the owner's own role can never change.
  app.patch(`${P}/:userId`, async (req, reply) => {
    const r = req as any, { storeId: sid, userId } = r.params;
    if (r.role !== 'owner') return reply.code(403).send({ error: 'forbidden' });
    const b = z.object({ role: z.enum(['manager', 'staff']) }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const m = (await db.query<any>('select role from memberships where store_id=$1 and user_id=$2', [sid, userId])).rows[0];
    if (!m) return reply.code(404).send({ error: 'not_found' });
    if (m.role === 'owner') return reply.code(409).send({ error: 'owner_immutable' });
    await db.query('update memberships set role=$1 where store_id=$2 and user_id=$3', [b.data.role, sid, userId]);
    await audit(sid, r.userId, 'staff.role_change', 'membership', userId, { from: m.role, to: b.data.role });
    return { ok: true };
  });

  // Revoke access. Owner removes anyone but the owner; manager removes staff only.
  app.delete(`${P}/:userId`, async (req, reply) => {
    const r = req as any, { storeId: sid, userId } = r.params;
    const m = (await db.query<any>('select role from memberships where store_id=$1 and user_id=$2', [sid, userId])).rows[0];
    if (!m) return reply.code(404).send({ error: 'not_found' });
    if (m.role === 'owner') return reply.code(409).send({ error: 'owner_immutable' });
    if (!canManage(r, m.role)) return reply.code(403).send({ error: 'forbidden' });
    await db.query('delete from memberships where store_id=$1 and user_id=$2', [sid, userId]);
    await audit(sid, r.userId, 'staff.remove', 'membership', userId, { role: m.role });
    return { ok: true };
  });

  // Own profile (needed to set the phone number a phone invite matches against).
  app.get('/v1/me', async (req) => {
    const u = (await db.query<any>('select id, email, name, phone, last_login_at from users where id=$1', [(req as any).userId])).rows[0];
    return u;
  });
  app.patch('/v1/me', async (req, reply) => {
    const b = z.object({ name: z.string().max(100).optional(), phone: z.string().max(20).optional() }).safeParse(req.body);
    if (!b.success) return reply.code(400).send({ error: 'invalid' });
    const d = b.data, uid = (req as any).userId;
    if (d.phone !== undefined) {
      const p = normPhone(d.phone);
      if (!/^\d{10}$/.test(p)) return reply.code(400).send({ error: 'invalid_phone' });
      await db.query('update users set phone=$1 where id=$2', [p, uid]);
    }
    if (d.name !== undefined) await db.query('update users set name=$1 where id=$2', [d.name, uid]);
    return { ok: true };
  });
}
