import { useState } from 'react';
import { Button, Field, Input, useDocTitle } from '../components/ui';
import { useAuth } from '../lib/auth';
import { ApiError } from '../lib/api';

export function SignIn() {
  useDocTitle(['Sign in']);
  const { signIn, signInGoogle } = useAuth();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState<'' | 'email' | 'google'>('');

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setErr(''); setBusy('email');
    try { await signIn(email.trim(), password); }
    catch (x) { const e2 = x as ApiError; setErr(e2.code === 'bad_credentials' ? 'That password does not match. Try again or reset it.' : e2.message); }
    finally { setBusy(''); }
  }
  async function google() {
    setErr(''); setBusy('google');
    try { await signInGoogle(); }
    catch (x) { const e = x as Error; setErr(e.message === 'popup_blocked' ? 'Your browser blocked the Google window. Allow pop-ups and try again.' : 'Google sign-in was closed before it finished.'); }
    finally { setBusy(''); }
  }

  return (
    <div className="flex min-h-screen">
      <div className="relative hidden w-[46%] flex-col justify-between bg-ink px-14 py-12 text-paper lg:flex">
        <div className="flex items-center gap-2.5">
          <img src="/mark.svg" width={32} height={32} alt="" className="rounded-[30%]" style={{ filter: 'invert(1) brightness(1.6)' }} />
          <span className="text-[18px] font-semibold tracking-[-0.03em]">shopmate</span>
        </div>
        <div>
          <h1 className="max-w-[15ch] font-display text-[46px] leading-[1.06] tracking-[-0.01em]">Your shop, run from your laptop.</h1>
          <ul className="mt-8 space-y-3 text-[14px] text-paper/70">
            <li>Confirm, pack and ship orders in one place.</li>
            <li>Add a product with photos and sizes in two minutes.</li>
            <li>Every order, customer and product in sync with your phone.</li>
          </ul>
        </div>
        <p className="text-[12px] text-paper/40">Made for Indian fashion sellers</p>
      </div>

      <div className="flex flex-1 items-center justify-center px-6 py-12">
        <div className="w-full max-w-[360px]">
          <div className="mb-8 flex items-center gap-2.5 lg:hidden">
            <img src="/mark.svg" width={28} height={28} alt="" className="rounded-[30%]" />
            <span className="text-[17px] font-semibold tracking-[-0.03em]">shopmate</span>
          </div>
          <h2 className="text-[24px] font-semibold tracking-[-0.02em]">Sign in</h2>
          <p className="mt-1 text-[13.5px] text-muted">Welcome back. Pick up where you left off.</p>

          <form onSubmit={submit} className="mt-7 space-y-4">
            <Field label="Email">
              <Input type="email" autoComplete="email" required value={email} onChange={(e) => setEmail(e.target.value)} placeholder="you@example.com" />
            </Field>
            <Field label="Password">
              <Input type="password" autoComplete="current-password" required value={password} onChange={(e) => setPassword(e.target.value)} placeholder="••••••••" />
            </Field>
            {err && <p className="rounded-md bg-danger-soft px-3 py-2 text-[12.5px] text-danger">{err}</p>}
            <Button type="submit" variant="primary" busy={busy === 'email'} className="w-full">Sign in</Button>
          </form>

          <div className="my-5 flex items-center gap-3 text-[11px] uppercase tracking-wide text-muted/70">
            <span className="h-px flex-1 bg-line" />or<span className="h-px flex-1 bg-line" />
          </div>
          <Button onClick={google} busy={busy === 'google'} className="w-full">
            <GoogleGlyph /> Continue with Google
          </Button>
          <p className="mt-6 text-[12.5px] text-muted">Forgot your password? Ask us from the app's help chat and we will reset it.</p>
        </div>
      </div>
    </div>
  );
}

function GoogleGlyph() {
  return (
    <svg width="15" height="15" viewBox="0 0 48 48" aria-hidden>
      <path fill="#4285F4" d="M45.1 24.5c0-1.6-.1-2.8-.4-4H24v7.6h12c-.2 2-1.5 5-4.4 7l6.7 5.2c4-3.7 6.8-9.1 6.8-15.8Z" />
      <path fill="#34A853" d="M24 46c6.2 0 11.4-2 15.2-5.6l-6.7-5.2c-1.8 1.3-4.3 2.2-8.5 2.2-6.2 0-11.5-4.1-13.4-9.8l-7 5.4C7.5 40.9 15.1 46 24 46Z" />
      <path fill="#FBBC05" d="M10.6 27.6A13.7 13.7 0 0 1 9.9 24c0-1.3.2-2.5.6-3.6l-7-5.4A22 22 0 0 0 2 24c0 3.5.9 6.9 2.4 9.9l6.2-6.3Z" />
      <path fill="#EA4335" d="M24 10.2c4.3 0 7.2 1.9 8.9 3.4l6-5.9C35.3 4.2 30.2 2 24 2 15.1 2 7.5 7.1 3.5 14.4l7 5.4C12.5 14.1 17.8 10.2 24 10.2Z" />
    </svg>
  );
}
