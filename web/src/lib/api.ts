export class ApiError extends Error {
  status: number; code: string;
  constructor(status: number, code: string, message?: string) { super(message || friendly(code, status)); this.status = status; this.code = code; }
}
export function friendly(code: string, status = 0): string {
  const m: Record<string, string> = {
    // There is no reset flow on either surface, so the copy must not offer one.
    bad_credentials: 'That email and password do not match. Check them and try again.',
    invalid_body: 'Please check the details and try again.',
    bad_transition: 'This order already moved on. Refresh to see its latest status.',
    not_found: 'We could not find that.',
    too_many_images: 'You can add up to 6 photos.',
    unsupported_type: 'Use a JPG, PNG or WebP photo.',
    too_large: 'That photo is too large. Try one under 8 MB.',
    compare_at_below_price: 'The offer price must be lower than the price.',
    plan_required: 'Your plan has ended. Upgrade to make changes.',
    bad_google_token: 'Google sign-in did not work. Try again.',
    forbidden: 'You do not have access to do that.',
    no_session: 'Please sign in.',
    demo_read_only: 'This is the demo shop, so changes are off. Sign in with your own shop to make them.',
  };
  if (m[code]) return m[code];
  if (code === 'timeout') return 'The server took too long to answer. Try again.';
  if (status === 0) return 'You are offline. Changes will not save until you are back.';
  return 'Something went wrong. Try again.';
}

// A request that never answers must fail, not spin: every call gets a ceiling.
const REQUEST_TIMEOUT_MS = 15000;
const BOOT_TIMEOUT_MS = 8000;
const withTimeout = (ms: number) => {
  const c = new AbortController();
  const t = setTimeout(() => c.abort(), ms);
  return { signal: c.signal, done: () => clearTimeout(t) };
};

let token = '';
let refreshing: Promise<BootResult> | null = null;
export const setToken = (t: string) => { token = t; };
export const hasToken = () => !!token;
let onLogout: () => void = () => {};
export const setOnLogout = (f: () => void) => { onLogout = f; };

// 'ok' signed in, 'none' no session (the server said so), otherwise why we could not ask.
// The reason is kept so the boot screen can say the true thing instead of guessing.
export type BootResult = 'ok' | 'none' | 'offline' | 'timeout' | 'server' | 'error';
// A cold database answers the very first request in tens of seconds, and a single slow
// answer used to land the seller on "Could not open your shop". One retry with a longer
// ceiling turns that into a slower open instead of a failure. Two attempts, then the truth.
const BOOT_ATTEMPTS_MS = [BOOT_TIMEOUT_MS, 20000];
export async function refresh(): Promise<BootResult> {
  if (!refreshing) {
    refreshing = (async (): Promise<BootResult> => {
      let last: BootResult = 'error';
      for (const ms of BOOT_ATTEMPTS_MS) {
        const to = withTimeout(ms);
        try {
          const r = await fetch('/api/v1/auth/refresh', { method: 'POST', credentials: 'same-origin', signal: to.signal });
          if (r.status === 401 || r.status === 403) { token = ''; return 'none'; }
          if (r.ok) { const j = await r.json(); token = j.access_token; return 'ok'; }
          last = r.status >= 500 ? 'server' : 'error';
          if (last === 'error') return last;
        } catch (e) { last = (e as Error)?.name === 'AbortError' ? 'timeout' : 'offline'; if (last === 'offline') return last; }
        finally { to.done(); }
      }
      return last;
    })();
    void refreshing.finally(() => { setTimeout(() => { refreshing = null; }, 0); });
  }
  return refreshing;
}

async function raw(method: string, path: string, body?: unknown, extra?: { raw?: Blob; headers?: Record<string, string>; timeoutMs?: number }): Promise<Response> {
  const headers: Record<string, string> = { ...(extra?.headers || {}) };
  if (token) headers.authorization = 'Bearer ' + token;
  let payload: BodyInit | undefined;
  if (extra?.raw) payload = extra.raw;
  else if (body !== undefined) { headers['content-type'] = 'application/json'; payload = JSON.stringify(body); }
  const to = withTimeout(extra?.timeoutMs ?? REQUEST_TIMEOUT_MS);
  try { return await fetch('/api' + path, { method, headers, body: payload, credentials: 'same-origin', signal: to.signal }); }
  catch (e) { throw new ApiError(0, (e as Error)?.name === 'AbortError' ? 'timeout' : 'offline'); }
  finally { to.done(); }
}

export async function api<T = any>(method: string, path: string, body?: unknown, extra?: { raw?: Blob; headers?: Record<string, string>; timeoutMs?: number }): Promise<T> {
  let r = await raw(method, path, body, extra);
  if (r.status === 401 && !path.startsWith('/v1/auth/')) {
    if ((await refresh()) === 'ok') r = await raw(method, path, body, extra);
    if (r.status === 401) { onLogout(); throw new ApiError(401, 'no_session'); }
  }
  if (!r.ok) {
    let code = 'error'; try { code = (await r.json()).error || code; } catch { /* ignore */ }
    throw new ApiError(r.status, code);
  }
  if (r.status === 204) return undefined as T;
  return r.json();
}
