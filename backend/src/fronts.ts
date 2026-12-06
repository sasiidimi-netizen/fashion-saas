import { spawn } from 'node:child_process';
import { mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import type { FastifyInstance } from 'fastify';
import type { Db } from './db.js';

// Static storefront mirrors on surge.sh. FRONTS_JSON maps a store slug to one public
// domain or a list of them, e.g. {"adidi-6bf2":["adidishop.surge.sh","adidi.surge.sh"]}.
// When a seller changes anything under /v1/stores/:id/lite/*, the store's snapshot is
// rebuilt and republished to every mapped domain (debounced).
// No env, no-op: with FRONTS_JSON or SURGE_TOKEN missing the server behaves exactly as before.

export type Fronts = Record<string, string | string[]>;

// One slug can mirror to several surge domains; a bare string means one.
export function frontDomains(v: string | string[] | undefined): string[] {
  if (Array.isArray(v)) return v.filter((d) => typeof d === 'string' && d.length > 0);
  return typeof v === 'string' && v ? [v] : [];
}

export function frontsFromEnv(env: NodeJS.ProcessEnv = process.env): Fronts {
  try {
    const v = JSON.parse(env.FRONTS_JSON || '{}');
    return v && typeof v === 'object' && !Array.isArray(v) ? v as Fronts : {};
  } catch { return {}; }
}

const esc = (s: unknown) => String(s ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

// Same bridge + SEO injection as the standalone snapshot script: the page's own API
// calls are rerouted to the backend origin, and the head gets canonical/og/JSON-LD.
export function injectFront(html: string, data: any, origin: string, pageUrl: string): string {
  const st = data.store, prods = data.products || [];
  const desc = (st.about || st.tagline || `${st.name} - shop online on WhatsApp`).replace(/\s+/g, ' ').trim().slice(0, 160);
  const bridge = `<script>(function(){var O=${JSON.stringify(origin)};
function fix(u){return (typeof u==='string'&&u.charAt(0)==='/')?O+u:u;}
var of=window.fetch;window.fetch=function(i,x){return of.call(this,fix(i),x);};
var oo=window.XMLHttpRequest.prototype.open;window.XMLHttpRequest.prototype.open=function(m,u){var a=[].slice.call(arguments);a[1]=fix(u);return oo.apply(this,a);};
var ob=navigator.sendBeacon?navigator.sendBeacon.bind(navigator):null;if(ob){navigator.sendBeacon=function(u,d){return ob(fix(u),d);}};
})();</script>`;
  const ld = {
    '@context': 'https://schema.org', '@type': 'Store', name: st.name, url: pageUrl,
    ...(st.logo ? { image: st.logo } : {}), ...(st.address ? { address: st.address } : {}),
    makesOffer: prods.slice(0, 30).map((p: any) => ({
      '@type': 'Offer', itemOffered: { '@type': 'Product', name: p.title, ...(p.images?.[0] ? { image: p.images[0].full } : {}) },
      priceCurrency: 'INR', price: (p.price_paise / 100).toFixed(2),
      availability: p.sold_out ? 'https://schema.org/OutOfStock' : 'https://schema.org/InStock',
    })),
  };
  const seo = [
    `<link rel="canonical" href="${esc(pageUrl)}">`,
    `<meta name="description" content="${esc(desc)}">`,
    `<meta name="robots" content="index,follow">`,
    `<meta property="og:type" content="website">`,
    `<meta property="og:url" content="${esc(pageUrl)}">`,
    `<meta property="og:description" content="${esc(desc)}">`,
    `<script type="application/ld+json">${JSON.stringify(ld)}</script>`,
  ].join('\n');
  return html.replace('<head>', '<head>\n' + bridge + '\n' + seo);
}

async function runSurge(dir: string, domain: string, env: NodeJS.ProcessEnv): Promise<void> {
  const bin = join(process.cwd(), 'node_modules', '.bin', 'surge');
  await new Promise<void>((resolve, reject) => {
    const p = spawn(bin, [dir, domain], { env: { ...env, SURGE_LOGIN: env.SURGE_LOGIN!, SURGE_TOKEN: env.SURGE_TOKEN! }, stdio: ['ignore', 'pipe', 'pipe'] });
    let err = '';
    p.stderr.on('data', (d) => { err += String(d); });
    p.on('error', reject);
    p.on('close', (code) => (code === 0 ? resolve() : reject(new Error(`surge exited ${code}: ${err.slice(-200)}`))));
  });
}

export async function refreshFront(db: Db, slug: string, env: NodeJS.ProcessEnv = process.env): Promise<{ published?: string[]; skipped?: string }> {
  const domains = frontDomains(frontsFromEnv(env)[slug]);
  if (!domains.length) return { skipped: 'no_front' };
  if (!env.SURGE_LOGIN || !env.SURGE_TOKEN) return { skipped: 'no_surge_credentials' };
  const origin = (env.PUBLIC_BASE_URL || 'https://fashion-saas.onrender.com').replace(/\/$/, '');
  const page = await fetch(`${origin}/s/${encodeURIComponent(slug)}`);
  if (!page.ok) throw new Error(`store page ${page.status}`);
  const html = await page.text();
  const res = await fetch(`${origin}/public/${encodeURIComponent(slug)}/lite-store`);
  if (!res.ok) throw new Error(`store data ${res.status}`);
  const data = await res.json();
  const published: string[] = [];
  for (const domain of domains) {
    const out = injectFront(html, data, origin, `https://${domain}/`);
    const dir = mkdtempSync(join(tmpdir(), 'front-'));
    writeFileSync(join(dir, 'index.html'), out);
    writeFileSync(join(dir, '200.html'), out);
    writeFileSync(join(dir, 'CNAME'), domain);
    await runSurge(dir, domain, env);
    published.push(`https://${domain}/`);
  }
  return { published };
}

export function registerFrontHooks(app: FastifyInstance, db: Db, opts: { debounceMs?: number; refresh?: (db: Db, slug: string) => Promise<unknown> } = {}) {
  const debounceMs = opts.debounceMs ?? 60_000;
  const refresh = opts.refresh ?? refreshFront;
  const timers = new Map<string, NodeJS.Timeout>();
  const dirty = (slug: string) => {
    if (!frontDomains(frontsFromEnv()[slug]).length) return;
    const t = timers.get(slug);
    if (t) clearTimeout(t);
    timers.set(slug, setTimeout(() => {
      timers.delete(slug);
      refresh(db, slug).catch((e) => app.log?.error?.({ err: String(e) }, 'front refresh failed'));
    }, debounceMs));
  };
  app.addHook('onResponse', async (req, reply) => {
    if (req.method === 'GET' || reply.statusCode >= 300) return;
    const m = /^\/v1\/stores\/([^/]+)\/lite\//.exec(req.url.split('?')[0]);
    if (!m) return;
    const slug = (await db.query<any>('select slug from stores where id=$1', [m[1]])).rows[0]?.slug;
    if (slug) dirty(slug);
  });
  return { dirty };
}
