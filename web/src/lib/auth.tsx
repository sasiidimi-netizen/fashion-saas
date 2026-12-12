import { createContext, useContext, useEffect, useState, type ReactNode, useCallback, useRef } from 'react';
import { api, refresh, setOnLogout, setToken } from './api';

const CLIENT_ID = '145145962264-c7vl53hulgosqlgog835iq5g1gdn9793.apps.googleusercontent.com';
// Where Google sends the popup back to. It must be this origin: the popup posts its result to the window
// that opened it, and a message sent to a different origin is dropped, which left the button hanging until
// it timed out on every domain except production.
const REDIRECT = () => `${window.location.origin}/g.html`;

interface AuthValue {
  ready: boolean;
  signedIn: boolean;
  bootFailed: boolean;
  bootReason: string;
  retryBoot(): Promise<void>;
  email: string;
  signIn(email: string, password: string): Promise<void>;
  signUp(email: string, password: string, name: string, otp: string): Promise<void>;
  sendCode(email: string): Promise<void>;
  signInGoogle(): Promise<void>;
  signOut(): void;
}
const Ctx = createContext<AuthValue>(null as any);
export const useAuth = () => useContext(Ctx);

function b64url(s: string) {
  const b = s.replace(/-/g, '+').replace(/_/g, '/');
  return JSON.parse(decodeURIComponent(escape(atob(b + '='.repeat((4 - (b.length % 4)) % 4)))));
}

export function AuthProvider({ children }: { children: ReactNode }) {
  const [ready, setReady] = useState(false);
  const [signedIn, setSignedIn] = useState(false);
  const [bootFailed, setBootFailed] = useState(false);
  const [bootReason, setBootReason] = useState('offline');
  const [email, setEmail] = useState('');

  const boot = useCallback(async () => {
    setBootFailed(false);
    const r = await refresh();
    if (r !== 'ok' && r !== 'none') { setBootReason(r); setBootFailed(true); setSignedIn(false); }
    else setSignedIn(r === 'ok');
    setReady(true);
  }, []);
  const retryBoot = useCallback(async () => { setReady(false); await boot(); }, [boot]);

  useEffect(() => {
    setOnLogout(() => { setSignedIn(false); setToken(''); });
    void boot();
  }, [boot]);

  const signIn = useCallback(async (mail: string, password: string) => {
    const r = await api<{ access_token: string }>('POST', '/v1/auth/login', { email: mail, password });
    setToken(r.access_token); setEmail(mail); setSignedIn(true);
  }, []);

  const sendCode = useCallback(async (mail: string) => {
    await api('POST', '/v1/auth/otp/send', { email: mail.trim().toLowerCase() });
  }, []);

  const signUp = useCallback(async (mail: string, password: string, name: string, otp: string) => {
    const clean = mail.trim().toLowerCase();
    const r = await api<{ access_token: string }>('POST', '/v1/auth/register', { email: clean, password, name: name.trim(), otp });
    setToken(r.access_token); setEmail(clean); setSignedIn(true);
  }, []);

  const signInGoogle = useCallback(async () => {
    const nonce = Math.random().toString(36).slice(2);
    const url = 'https://accounts.google.com/o/oauth2/v2/auth?' + new URLSearchParams({
      client_id: CLIENT_ID, redirect_uri: REDIRECT(), response_type: 'id_token', scope: 'openid email profile', nonce, prompt: 'select_account',
    });
    const w = window.open(url, 'shopmate-google', 'width=480,height=640');
    if (!w) throw new Error('Your browser blocked the Google window. Allow pop-ups and try again, or sign in with your email and password.');
    const idToken = await new Promise<string>((resolve, reject) => {
      const timer = setTimeout(() => { window.removeEventListener('message', onMsg); reject(new Error('Google did not answer. Try again, or sign in with your email and password.')); }, 90000);
      function onMsg(e: MessageEvent) {
        if (e.source !== w) return;
        const d = String(e.data || '');
        if (!d.startsWith('shopmate-google:')) return;
        const hash = new URLSearchParams(d.slice('shopmate-google:'.length));
        const t = hash.get('id_token');
        clearTimeout(timer); window.removeEventListener('message', onMsg);
        t ? resolve(t) : reject(new Error('The Google window closed before it finished. Try again, or sign in with your email and password.'));
      }
      window.addEventListener('message', onMsg);
      // a window reports closed for a moment while it navigates; only believe it after the popup has had time to load
      const openedAt = Date.now();
      const poll = setInterval(() => { if (w.closed && Date.now() - openedAt > 1500) { clearInterval(poll); clearTimeout(timer); window.removeEventListener('message', onMsg); reject(new Error('The Google window closed before it finished. Try again, or sign in with your email and password.')); } }, 500);
    });
    const r = await api<{ access_token: string }>('POST', '/v1/auth/google', { id_token: idToken });
    setToken(r.access_token);
    try { setEmail(b64url(idToken.split('.')[1]).email || ''); } catch { /* ignore */ }
    setSignedIn(true);
  }, []);

  const signOut = useCallback(() => {
    void fetch('/api/v1/auth/signout', { method: 'POST', credentials: 'same-origin' });
    try { localStorage.removeItem('sm_demo'); } catch { /* private mode */ }
    setToken(''); setSignedIn(false); setEmail('');
  }, []);

  return <Ctx.Provider value={{ ready, signedIn, bootFailed, bootReason, retryBoot, email, signIn, signUp, sendCode, signInGoogle, signOut }}>{children}</Ctx.Provider>;
}
