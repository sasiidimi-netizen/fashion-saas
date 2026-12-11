#!/usr/bin/env node
// Puts the demo shop back to its known state: Handloom Cotton Saree sold out, Kanjivaram Silk
// Saree down to 1, everything else back to 5. The token is the one in the Pages environment.
//
//   node scripts/demo-reset.mjs
//
// Token file: /downloads/keys/demo-reset.txt (also stored as DEMO_RESET_TOKEN in the Pages
// project "shopmate-app"). Without it, nothing happens.
import { readFileSync } from 'node:fs';

const URL_BASE = process.env.SHOPMATE_URL || 'https://shopmate-app.pages.dev';
const tokenPath = process.env.DEMO_RESET_TOKEN_FILE || '/downloads/keys/demo-reset.txt';
let token = process.env.DEMO_RESET_TOKEN || '';
if (!token) {
  try { token = readFileSync(tokenPath, 'utf8').trim(); } catch { /* reported below */ }
}
if (!token) {
  console.error(`No reset token. Put it in ${tokenPath} or set DEMO_RESET_TOKEN.`);
  process.exit(1);
}

const r = await fetch(`${URL_BASE}/api/demo-reset`, { method: 'POST', headers: { 'x-demo-reset': token } });
const body = await r.json().catch(() => ({}));
if (!r.ok || !body?.ok) {
  console.error(`Reset failed: ${r.status} ${body?.error || ''}`.trim());
  process.exit(1);
}
console.log(`Demo shop reset: ${body.products} products, ${body.changed} changed.`);
