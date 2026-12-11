// Same-origin proxy to the Shopmate worker. Keeps the refresh token in an httpOnly cookie so the page never holds it.
const WORKER = 'https://shopmate-workers.uw1o5j.workers.dev';
const COOKIE = 'sm_rt';
const AUTH = new Set(['v1/auth/login', 'v1/auth/google', 'v1/auth/refresh', 'v1/auth/register']);

function readCookie(req: Request, name: string): string {
  const m = (req.headers.get('cookie') || '').split(/;\s*/).find((c) => c.startsWith(name + '='));
  return m ? decodeURIComponent(m.slice(name.length + 1)) : '';
}
const setCookie = (v: string, maxAge: number) => `${COOKIE}=${encodeURIComponent(v)}; Path=/api; HttpOnly; Secure; SameSite=Lax; Max-Age=${maxAge}`;
// The demo flag lives for 30 days, so signing in has to take it off: otherwise a seller who ever
// opened the demo would find every change refused as "demo_read_only" in their own shop.
const clearDemo = 'sm_demo=; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=0';
const SIGNED_IN = new Set(['v1/auth/login', 'v1/auth/google', 'v1/auth/register', 'v1/auth/signout']);

export const onRequest: PagesFunction = async ({ request, params }) => {
  const parts = ([] as string[]).concat((params.path as string[] | string) || []);
  const path = parts.join('/');
  const url = new URL(request.url);

  if (path === 'v1/auth/signout') {
    const h = new Headers({ 'content-type': 'application/json' });
    h.append('set-cookie', setCookie('', 0));
    h.append('set-cookie', clearDemo);
    return new Response(JSON.stringify({ ok: true }), { headers: h });
  }

  // A demo session reads everything and writes nothing: the demo shop is a public front
  // door, so no stranger can change it, message a buyer or file a payment reference.
  const isDemo = readCookie(request, 'sm_demo') === '1';
  const method = request.method.toUpperCase();
  // Signing in, refreshing the session and signing out are not shop writes: a demo visitor
  // must still be able to sign into their own shop from the demo.
  const AUTH_PATHS = new Set(['v1/auth/refresh', 'v1/auth/login', 'v1/auth/google', 'v1/auth/register', 'v1/auth/otp/send', 'v1/auth/signout']);
  if (isDemo && !['GET', 'HEAD', 'OPTIONS'].includes(method) && !AUTH_PATHS.has(path)) {
    return new Response(JSON.stringify({ error: 'demo_read_only' }), { status: 403, headers: { 'content-type': 'application/json' } });
  }

  const headers = new Headers();
  for (const h of ['authorization', 'content-type', 'accept']) { const v = request.headers.get(h); if (v) headers.set(h, v); }
  let body: BodyInit | null = request.method === 'GET' || request.method === 'HEAD' ? null : request.body;

  if (path === 'v1/auth/refresh') {
    const rt = readCookie(request, COOKIE);
    if (!rt) return new Response(JSON.stringify({ error: 'no_session' }), { status: 401, headers: { 'content-type': 'application/json' } });
    body = JSON.stringify({ refresh_token: rt });
    headers.set('content-type', 'application/json');
  }

  const res = await fetch(WORKER + '/' + path + url.search, { method: request.method, headers, body, redirect: 'manual' });

  if (AUTH.has(path)) {
    const text = await res.text();
    const out = new Headers({ 'content-type': 'application/json', 'cache-control': 'no-store' });
    try {
      const j = JSON.parse(text);
      if (res.ok && j.refresh_token) {
        out.append('set-cookie', setCookie(j.refresh_token, 60 * 60 * 24 * 30));
        if (SIGNED_IN.has(path)) out.append('set-cookie', clearDemo);
        delete j.refresh_token;
        return new Response(JSON.stringify(j), { status: res.status, headers: out });
      }
      if (res.status === 401 && path === 'v1/auth/refresh') out.append('set-cookie', setCookie('', 0));
      return new Response(JSON.stringify(j), { status: res.status, headers: out });
    } catch { return new Response(text, { status: res.status, headers: out }); }
  }

  const out = new Headers(res.headers);
  out.set('cache-control', 'no-store');
  out.delete('set-cookie');
  return new Response(res.body, { status: res.status, headers: out });
};
