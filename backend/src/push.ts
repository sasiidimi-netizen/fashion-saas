import { SignJWT, importPKCS8 } from 'jose';
import type { Db } from './db.js';

/** Sends one push to many device tokens. Returns the tokens Firebase says are dead so the caller can forget them. */
export type PushSender = (tokens: string[], title: string, body: string, data: Record<string, string>) => Promise<string[]>;

let cached: { token: string; exp: number } | null = null;

async function accessToken(sa: { client_email: string; private_key: string }): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cached && cached.exp - 120 > now) return cached.token;
  const key = await importPKCS8(sa.private_key, 'RS256');
  const jwt = await new SignJWT({ scope: 'https://www.googleapis.com/auth/firebase.messaging' })
    .setProtectedHeader({ alg: 'RS256', typ: 'JWT' }).setIssuer(sa.client_email).setSubject(sa.client_email)
    .setAudience('https://oauth2.googleapis.com/token').setIssuedAt(now).setExpirationTime(now + 3000).sign(key);
  const r = await fetch('https://oauth2.googleapis.com/token', { method: 'POST', headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: jwt }) });
  const j: any = await r.json();
  if (!r.ok || !j.access_token) throw new Error('fcm_auth_failed');
  cached = { token: j.access_token, exp: now + Number(j.expires_in ?? 3000) };
  return cached.token;
}

/** Real sender: Firebase Cloud Messaging v1. Does nothing when FCM_SERVICE_ACCOUNT is not set. */
export const fcmSender: PushSender = async (tokens, title, body, data) => {
  const raw = process.env.FCM_SERVICE_ACCOUNT;
  if (!raw || !tokens.length) return [];
  const sa = JSON.parse(raw);
  const at = await accessToken(sa);
  const dead: string[] = [];
  for (const t of tokens) {
    const r = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
      method: 'POST', headers: { authorization: 'Bearer ' + at, 'content-type': 'application/json' },
      body: JSON.stringify({ message: { token: t, notification: { title, body }, data, android: { priority: 'HIGH', notification: { channel_id: 'orders', sound: 'default' } } } }) });
    if (!r.ok) { const j: any = await r.json().catch(() => ({})); const st = j?.error?.status; if (st === 'NOT_FOUND' || st === 'UNREGISTERED') dead.push(t); }
  }
  return dead;
};

let sender: PushSender = fcmSender;
export function setPushSender(s: PushSender) { sender = s; }

/** Fire and forget: a failed push must never break an order. */
export function pushToStore(db: Db, storeId: string, title: string, body: string, data: Record<string, string> = {}) {
  void (async () => {
    try {
      if ((await db.query<any>('select lite_notify from stores where id=$1', [storeId])).rows[0]?.lite_notify === false) return;
      const tokens = (await db.query<{ token: string }>('select token from device_tokens where store_id=$1', [storeId])).rows.map((r) => r.token);
      if (!tokens.length) return;
      const dead = await sender(tokens, title, body, data);
      for (const t of dead) await db.query('delete from device_tokens where token=$1', [t]);
    } catch { /* push is best effort */ }
  })();
}
