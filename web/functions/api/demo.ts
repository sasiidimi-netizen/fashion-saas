// One-tap look at the demo shop. The account and the shop are fixed here, server-side:
// nothing in the request can choose an email, a password or a store.
const WORKER = 'https://shopmate-workers.uw1o5j.workers.dev';
const RT_COOKIE = 'sm_rt';
const DEMO_COOKIE = 'sm_demo';
const MAX_AGE = 60 * 60 * 24 * 30;

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json', 'cache-control': 'no-store' } });

export const onRequest: PagesFunction<{ DEMO_EMAIL: string; DEMO_PASSWORD: string; DEMO_STORE_ID: string }> = async ({ request, env }) => {
  if (request.method !== 'POST') return json({ error: 'method_not_allowed' }, 405);
  const email = env.DEMO_EMAIL, password = env.DEMO_PASSWORD, storeId = env.DEMO_STORE_ID;
  if (!email || !password || !storeId) return json({ error: 'demo_not_configured' }, 503);

  const lr = await fetch(WORKER + '/v1/auth/login', {
    method: 'POST', headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ email, password }),
  });
  const lj: any = await lr.json().catch(() => ({}));
  if (!lr.ok || !lj?.refresh_token || !lj?.access_token) return json({ error: 'demo_login_failed' }, 502);

  // The demo shop must be one this account is a member of. The id comes from the environment.
  const sr = await fetch(WORKER + '/v1/stores', { headers: { authorization: 'Bearer ' + lj.access_token } });
  const sj: any = await sr.json().catch(() => ({}));
  const owns = Array.isArray(sj?.stores) && sj.stores.some((s: any) => s.id === storeId);
  if (!owns) return json({ error: 'demo_store_not_found' }, 500);

  const h = new Headers({ 'content-type': 'application/json', 'cache-control': 'no-store' });
  h.append('set-cookie', `${RT_COOKIE}=${encodeURIComponent(lj.refresh_token)}; Path=/api; HttpOnly; Secure; SameSite=Lax; Max-Age=${MAX_AGE}`);
  // The proxy reads this to refuse every write from a demo session.
  h.append('set-cookie', `${DEMO_COOKIE}=1; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=${MAX_AGE}`);
  return new Response(JSON.stringify({ ok: true, store_id: storeId }), { status: 200, headers: h });
};
