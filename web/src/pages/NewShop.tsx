import { useState } from 'react';
import { useQueryClient } from '@tanstack/react-query';
import { ArrowRight, Store } from 'lucide-react';
import { api } from '../lib/api';
import { useAuth } from '../lib/auth';
import { Button, Field, Input } from '../components/ui';

/** Shown when someone is signed in but has no shop yet (a fresh Google sign-in, for example).
 *  Without this the app rendered the normal shell around an empty shop, which read as broken. */
export default function NewShop() {
  const { email, signOut } = useAuth();
  const qc = useQueryClient();
  const [name, setName] = useState('');
  const [wa, setWa] = useState('91');
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);

  const digits = wa.replace(/\D/g, '');
  const nameOk = name.trim().length >= 2;
  const waOk = digits.length >= 10 && digits.length <= 15;

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!nameOk) { setErr('Give your shop a name of at least 2 letters.'); return; }
    if (!waOk) { setErr('Enter the WhatsApp number buyers should message, with the country code.'); return; }
    setBusy(true); setErr(null);
    try {
      await api('POST', '/v1/lite/stores', { name: name.trim(), whatsapp: digits });
      await qc.invalidateQueries({ queryKey: ['stores'] });
    } catch (x: any) {
      const m = String(x?.message || '');
      setErr(m.includes('already_has_store') ? 'This account already has a shop. Reloading.' : 'That did not save. Try once more.');
      if (m.includes('already_has_store')) await qc.invalidateQueries({ queryKey: ['stores'] });
    } finally { setBusy(false); }
  };

  return (
    <div className="flex min-h-screen items-center justify-center bg-bg px-6 py-12">
      <div className="w-full max-w-[420px]">
        <div className="mb-6 flex items-center gap-2">
          <span className="flex h-7 w-7 items-center justify-center rounded-[8px] bg-ink text-[13px] font-bold text-white">S</span>
          <span className="text-sm font-semibold">shopmate</span>
        </div>
        <h1 className="text-xl font-semibold tracking-[-.01em]">Set up your shop</h1>
        <p className="mt-1 text-sm text-ink2">
          {email ? `Signed in as ${email}. ` : ''}Two things and your shop page is live.
        </p>
        <form onSubmit={submit} className="mt-6 space-y-3">
          <Field label="Shop name" hint="Buyers see this at the top of your store page.">
            <Input value={name} onChange={(e) => setName(e.target.value)} placeholder="Nila Studio" maxLength={60} autoFocus />
          </Field>
          <Field label="WhatsApp number" hint="Where order messages go. Include the country code, like 919000000000.">
            <Input value={wa} onChange={(e) => setWa(e.target.value)} inputMode="tel" placeholder="919000000000" />
          </Field>
          {err && <p className="rounded-btn bg-badSoft px-3 py-2 text-xs font-medium text-bad">{err}</p>}
          <Button type="submit" variant="primary" loading={busy} className="w-full">Create my shop <ArrowRight size={14} /></Button>
        </form>
        <div className="mt-4 flex items-center gap-2 text-2xs text-mut">
          <Store size={13} /> Your store page, products and orders are all included on the free trial.
        </div>
        <button onClick={signOut} className="mt-6 text-2xs font-medium text-mut underline underline-offset-2 hover:text-ink2">
          Sign out
        </button>
      </div>
    </div>
  );
}
