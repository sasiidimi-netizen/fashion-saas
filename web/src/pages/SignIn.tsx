import { useState } from 'react';
import { ArrowRight, Check } from 'lucide-react';
import { useAuth } from '../lib/auth';
import { Button, Field, Input } from '../components/ui';
import { markDemo } from '../lib/demo';

export default function SignIn() {
  const { signIn, signUp, sendCode, signInGoogle } = useAuth();
  const [mode, setMode] = useState<'in' | 'up'>('in');
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [code, setCode] = useState('');
  const [codeSent, setCodeSent] = useState(false);
  const [sending, setSending] = useState(false);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const [note, setNote] = useState<string | null>(null);
  const [demoBusy, setDemoBusy] = useState(false);
  const [demoErr, setDemoErr] = useState<string | null>(null);
  // Google gets its own slot. It used to share the form's, so a closed Google window left a red line
  // sitting directly above the Sign in button, and the next thing anyone typed looked like a failure.
  const [googleErr, setGoogleErr] = useState<string | null>(null);

  // The account and the shop are decided on the server; nothing here chooses either.
  const openDemo = async () => {
    setDemoBusy(true); setDemoErr(null);
    try {
      const r = await fetch('/api/demo', { method: 'POST' });
      const j: any = await r.json().catch(() => ({}));
      if (!r.ok || !j?.ok) { setDemoErr('The demo is not available right now.'); setDemoBusy(false); return; }
      markDemo(true);
      try { if (j.store_id) localStorage.setItem('sm_store', j.store_id); } catch { /* private mode */ }
      window.location.href = '/';
    } catch {
      setDemoErr('The demo is not available right now.');
      setDemoBusy(false);
    }
  };

  const flip = (next: 'in' | 'up') => {
    setMode(next); setErr(null); setNote(null); setGoogleErr(null); setCodeSent(false); setCode('');
  };

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setBusy(true); setErr(null); setNote(null); setGoogleErr(null);
    try {
      if (mode === 'in') await signIn(email.trim(), password);
      else await signUp(email, password, name, code.replace(/\D/g, ''));
    } catch (x: any) {
      const m = String(x?.code || x?.message || '');
      if (m.includes('otp_required') || m.includes('otp_expired') || m.includes('otp_wrong') || m.includes('otp_locked')) {
        setErr(m.includes('otp_expired') ? 'That code has expired. Send a new one.' : m.includes('otp_wrong') ? 'That code does not match. Check the email and try again.' : m.includes('otp_locked') ? 'Too many tries on that code. Send a new one.' : 'Enter the six-digit code from your email.');
      } else if (m.includes('email_taken')) {
        setErr('That email already has a shop. Sign in instead.');
      } else if (m.includes('invalid')) {
        setErr('Use a password of at least 10 characters and a real email.');
      } else {
        setErr(x?.message || 'That did not work. Check your email and password.');
      }
    } finally { setBusy(false); }
  };

  const requestCode = async () => {
    setSending(true); setErr(null); setNote(null);
    try {
      await sendCode(email);
      setCodeSent(true);
      setNote(`Code sent to ${email.trim()}. It works for 10 minutes.`);
    } catch (x: any) {
      const m = String(x?.code || x?.message || '');
      setErr(m.includes('email_taken') ? 'That email already has a shop. Sign in instead.' : m.includes('otp_wait') ? 'A code went out a moment ago. Wait 45 seconds, then send again.' : m.includes('otp_limit') ? 'Six codes in an hour is the limit. Try again in a little while.' : 'The code did not send. Check the email address and try again.');
    } finally { setSending(false); }
  };

  return (
    <div className="grid min-h-screen lg:grid-cols-[1fr_460px]">
      <div className="relative hidden flex-col justify-between bg-rail p-10 lg:flex">
        <div className="flex items-center gap-3">
          <span className="flex h-7 w-7 items-center justify-center rounded-[8px] bg-white text-[13px] font-bold text-ink">S</span>
          <span className="text-sm font-semibold text-white">shopmate</span>
        </div>
        <div className="max-w-md">
          <h1 className="text-3xl font-semibold leading-tight tracking-[-.02em] text-white">Your shop, run from one screen.</h1>
          <p className="mt-3 text-sm leading-relaxed text-railMut">
            Orders, products, stock and the money that came in, all in the same place your phone app keeps them.
          </p>
          <ul className="mt-6 space-y-2.5">
            {['Confirm and pack orders in two taps', 'Add a product with photos in under a minute', 'See what sold, and what is running out'].map((t) => (
              <li key={t} className="flex items-center gap-2 text-sm text-white/85"><Check size={15} className="text-white/60" /> {t}</li>
            ))}
          </ul>
        </div>
        <p className="text-2xs text-white/35">Made for shops that sell on WhatsApp and Instagram.</p>
      </div>

      <div className="flex items-center justify-center bg-surface px-6 py-12">
        <div className="w-full max-w-[340px]">
          <div className="mb-6 flex items-center gap-2 lg:hidden">
            <span className="flex h-7 w-7 items-center justify-center rounded-[8px] bg-ink text-[13px] font-bold text-white">S</span>
            <span className="text-sm font-semibold">shopmate</span>
          </div>
          <h2 className="text-xl font-semibold tracking-[-.01em]">{mode === 'in' ? 'Sign in' : 'Create your shop'}</h2>
          <p className="mt-1 text-sm text-ink2">
            {mode === 'in' ? 'Use the same email and password as your phone app.' : 'Your store link is ready as soon as you finish.'}
          </p>

          <form onSubmit={submit} className="mt-6 space-y-3">
            {mode === 'up' && (
              <Field label="Shop name">
                <Input value={name} onChange={(e) => setName(e.target.value)} placeholder="Nila Studio" autoComplete="organization" required />
              </Field>
            )}
            <Field label="Email">
              <Input type="email" value={email} onChange={(e) => setEmail(e.target.value)} placeholder="you@shop.com" autoComplete="email" required />
            </Field>
            <Field label="Password">
              <Input type="password" value={password} onChange={(e) => setPassword(e.target.value)} placeholder={mode === 'up' ? 'At least 10 characters' : '••••••••'} autoComplete={mode === 'up' ? 'new-password' : 'current-password'} minLength={mode === 'up' ? 10 : undefined} required />
            </Field>
            {mode === 'up' && (
              <>
                <div className="flex items-end gap-2">
                  <div className="flex-1">
                    <Field label="Code from your email">
                      <Input value={code} onChange={(e) => setCode(e.target.value)} placeholder="6 digits" inputMode="numeric" maxLength={6} required />
                    </Field>
                  </div>
                  <Button type="button" variant="secondary" loading={sending} onClick={requestCode} disabled={!email.includes('@')} className="mb-[1px]">
                    {codeSent ? 'Send again' : 'Send code'}
                  </Button>
                </div>
                {note && <p className="rounded-btn bg-okSoft px-3 py-2 text-xs font-medium text-ok">{note}</p>}
              </>
            )}
            {err && <p className="rounded-btn bg-badSoft px-3 py-2 text-xs font-medium text-bad">{err}</p>}
            <Button type="submit" variant="primary" loading={busy} className="w-full">
              {mode === 'in' ? 'Sign in' : 'Create shop'} <ArrowRight size={14} />
            </Button>
          </form>

          <div className="my-4 flex items-center gap-3 text-2xs text-mut">
            <span className="h-px flex-1 bg-line" /> or <span className="h-px flex-1 bg-line" />
          </div>
          <Button variant="secondary" className="w-full" onClick={() => { setGoogleErr(null); signInGoogle().catch((e) => setGoogleErr(e?.message || 'Google sign-in did not finish. Use your email and password below.')); }}>
            Continue with Google
          </Button>
          {googleErr && <p className="mt-2 rounded-btn bg-badSoft px-3 py-2 text-xs font-medium text-bad">{googleErr}</p>}

          {/* The demo is only drawn where the server says the demo account is configured and its
              password authenticates. A button that answers 502 is worse than no button: he opens
              this screen first, and a dead control on it reads as a broken product. Builds set
              VITE_DEMO=on only after the pair has been proven against the worker. */}
          {import.meta.env.VITE_DEMO === 'on' && (
            <div className="mt-6 rounded-card border border-dashed border-line bg-surface2/50 p-3.5">
              <p className="text-2xs font-semibold uppercase tracking-[.08em] text-mut">Demo</p>
              <p className="mt-1 text-2xs leading-relaxed text-ink2">Look around a sample shop with sample orders in it. It is read-only: nothing you do there is saved.</p>
              <Button variant="secondary" size="sm" className="mt-2.5 w-full" loading={demoBusy} onClick={() => void openDemo()}>Open the demo shop</Button>
              {demoErr && <p className="mt-2 text-2xs font-medium text-bad">{demoErr}</p>}
            </div>
          )}
          <p className="mt-6 text-2xs leading-relaxed text-mut">
            {mode === 'in' ? (
              <>New here? <button type="button" onClick={() => flip('up')} className="font-medium text-ink underline underline-offset-2">Create your shop</button>, or start in the Shopmate phone app and sign in here with the same details.</>
            ) : (
              <>Already selling? <button type="button" onClick={() => flip('in')} className="font-medium text-ink underline underline-offset-2">Sign in</button> with the same details as your phone app.</>
            )}
          </p>
        </div>
      </div>
    </div>
  );
}
