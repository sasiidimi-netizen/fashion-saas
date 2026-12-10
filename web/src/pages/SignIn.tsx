import { useState } from 'react';
import { ArrowRight, Check } from 'lucide-react';
import { useAuth } from '../lib/auth';
import { Button, Field, Input } from '../components/ui';

export default function SignIn() {
  const { signIn, signInGoogle } = useAuth();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setBusy(true); setErr(null);
    try { await signIn(email.trim(), password); }
    catch (x: any) { setErr(x?.message || 'That did not work. Check your email and password.'); }
    finally { setBusy(false); }
  };

  return (
    <div className="grid min-h-screen lg:grid-cols-[1fr_460px]">
      <div className="relative hidden flex-col justify-between bg-rail p-10 lg:flex">
        <div className="flex items-center gap-2.5">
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
          <h2 className="text-xl font-semibold tracking-[-.01em]">Sign in</h2>
          <p className="mt-1 text-sm text-ink2">Use the same email and password as your phone app.</p>

          <form onSubmit={submit} className="mt-6 space-y-3">
            <Field label="Email">
              <Input type="email" value={email} onChange={(e) => setEmail(e.target.value)} placeholder="you@shop.com" autoComplete="email" required />
            </Field>
            <Field label="Password">
              <Input type="password" value={password} onChange={(e) => setPassword(e.target.value)} placeholder="••••••••" autoComplete="current-password" required />
            </Field>
            {err && <p className="rounded-btn bg-badSoft px-3 py-2 text-xs font-medium text-bad">{err}</p>}
            <Button type="submit" variant="primary" loading={busy} className="w-full">Sign in <ArrowRight size={14} /></Button>
          </form>

          <div className="my-4 flex items-center gap-3 text-2xs text-mut">
            <span className="h-px flex-1 bg-line" /> or <span className="h-px flex-1 bg-line" />
          </div>
          <Button variant="secondary" className="w-full" onClick={() => signInGoogle().catch((e) => setErr(e?.message || 'Google sign-in did not finish.'))}>
            Continue with Google
          </Button>
          <p className="mt-6 text-2xs leading-relaxed text-mut">
            No account yet? Create your shop in the Shopmate phone app, then sign in here with the same details.
          </p>
        </div>
      </div>
    </div>
  );
}
