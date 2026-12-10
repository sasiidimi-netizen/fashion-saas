export class ApiError extends Error {
  status: number; code: string;
  constructor(status: number, code: string, message?: string) { super(message || friendly(code, status)); this.status = status; this.code = code; }
}
export function friendly(code: string, status = 0): string {
  const m: Record<string, string> = {
    bad_credentials: 'That password does not match. Try again or reset it.',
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
  };
  if (m[code]) return m[code];
  if (status === 0) return 'You are offline. Changes will not save until you are back.';
  return 'Something went wrong. Try again.';
}

let token = '';
let refreshing: Promise<boolean> | null = null;
export const setToken = (t: string) => { token = t; };
export const hasToken = () => !!token;
let onLogout: () => void = () => {};
export const setOnLogout = (f: () => void) => { onLogout = f; };

export async function refresh(): Promise<boolean> {
  if (!refreshing) {
    refreshing = (async () => {
      try {
        const r = await fetch('/api/v1/auth/refresh', { method: 'POST', credentials: 'same-origin' });
        if (!r.ok) { token = ''; return false; }
        const j = await r.json(); token = j.access_token; return true;
      } catch { return false; } finally { setTimeout(() => { refreshing = null; }, 0); }
    })();
  }
  return refreshing;
}

async function raw(method: string, path: string, body?: unknown, extra?: { raw?: Blob; headers?: Record<string, string> }): Promise<Response> {
  const headers: Record<string, string> = { ...(extra?.headers || {}) };
  if (token) headers.authorization = 'Bearer ' + token;
  let payload: BodyInit | undefined;
  if (extra?.raw) payload = extra.raw;
  else if (body !== undefined) { headers['content-type'] = 'application/json'; payload = JSON.stringify(body); }
  try { return await fetch('/api' + path, { method, headers, body: payload, credentials: 'same-origin' }); }
  catch { throw new ApiError(0, 'offline'); }
}

export async function api<T = any>(method: string, path: string, body?: unknown, extra?: { raw?: Blob; headers?: Record<string, string> }): Promise<T> {
  let r = await raw(method, path, body, extra);
  if (r.status === 401 && !path.startsWith('/v1/auth/')) {
    if (await refresh()) r = await raw(method, path, body, extra);
    if (r.status === 401) { onLogout(); throw new ApiError(401, 'no_session'); }
  }
  if (!r.ok) {
    let code = 'error'; try { code = (await r.json()).error || code; } catch { /* ignore */ }
    throw new ApiError(r.status, code);
  }
  if (r.status === 204) return undefined as T;
  return r.json();
}
