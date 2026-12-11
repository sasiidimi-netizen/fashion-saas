// Puts the demo shop back to its known state. Guarded by a token only the reset script
// holds, because this is the one write a demo session is not allowed to make.
const WORKER = 'https://shopmate-workers.uw1o5j.workers.dev';

// title -> pieces in stock. Everything else goes back to 5. The two listed keep the demo's
// "sold out" and "running low" rows alive, so the Needs stock card always has something in it.
const BASELINE: Record<string, number> = {
  'Handloom Cotton Saree': 0,
  'Kanjivaram Silk Saree': 1,
};
const DEFAULT_STOCK = 5;

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json', 'cache-control': 'no-store' } });

export const onRequest: PagesFunction<{ DEMO_EMAIL: string; DEMO_PASSWORD: string; DEMO_STORE_ID: string; DEMO_RESET_TOKEN: string }> = async ({ request, env }) => {
  if (request.method !== 'POST') return json({ error: 'method_not_allowed' }, 405);
  if (!env.DEMO_RESET_TOKEN || request.headers.get('x-demo-reset') !== env.DEMO_RESET_TOKEN) return json({ error: 'forbidden' }, 403);
  const { DEMO_EMAIL: email, DEMO_PASSWORD: password, DEMO_STORE_ID: storeId } = env;
  if (!email || !password || !storeId) return json({ error: 'demo_not_configured' }, 503);

  const lr = await fetch(WORKER + '/v1/auth/login', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ email, password }) });
  const lj: any = await lr.json().catch(() => ({}));
  if (!lr.ok || !lj?.access_token) return json({ error: 'demo_login_failed' }, 502);
  const auth = { authorization: 'Bearer ' + lj.access_token, 'content-type': 'application/json' };

  const pr = await fetch(`${WORKER}/v1/stores/${storeId}/lite/products`, { headers: auth });
  const pj: any = await pr.json().catch(() => ({}));
  const products: any[] = Array.isArray(pj?.products) ? pj.products : [];
  if (!products.length) return json({ error: 'demo_products_missing' }, 500);

  let changed = 0;
  for (const p of products) {
    const want = BASELINE[p.title] ?? DEFAULT_STOCK;
    const has: number | null = p.size_stock ? null : p.stock;
    const okStock = has === want;
    const okSold = p.sold_out === (want === 0);
    if (okStock && okSold) continue;
    const body = p.size_stock
      ? { size_stock: Object.fromEntries(Object.keys(p.size_stock).map((s) => [s, want])) }
      : { stock: want, sold_out: want === 0 };
    const r = await fetch(`${WORKER}/v1/stores/${storeId}/lite/products/${p.id}`, { method: 'PATCH', headers: auth, body: JSON.stringify(body) });
    if (r.ok) changed++;
  }
  return json({ ok: true, store_id: storeId, products: products.length, changed });
};
