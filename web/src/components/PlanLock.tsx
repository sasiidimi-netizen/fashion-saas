import { useState } from 'react';
import { Link } from 'react-router-dom';
import { Lock, Store as StoreIcon, Shirt, ShoppingBag, Tag, Sparkles } from 'lucide-react';
import { api } from '../lib/api';
import { useStore, planLockPreview } from '../lib/store';
import { inr } from '../lib/format';
import { Button, useToast } from './ui';

/**
 * What a seller sees instead of Orders, Products and the storefront when their plan has run out.
 * Settings stays open: that is where they pay, sign out or delete the shop.
 * Two screens, the same two the phone app has: the trial start, and choosing a plan after it ends.
 */
export default function PlanLock() {
  const { store, plan, lite } = useStore();
  const toast = useToast();
  const [busy, setBusy] = useState(false);
  const price = (plan as any)?.price_paise ?? (lite as any)?.plan?.price_paise ?? 0;
  const setup = (plan as any)?.setup_paise ?? (lite as any)?.plan?.setup_paise ?? 200;
  const trialDays = (plan as any)?.trial_days ?? (lite as any)?.plan?.trial_days ?? 7;
  const canSubscribe = !!(plan as any)?.subscribe;
  const preview = planLockPreview();
  const trial = preview === 'trial' || (preview !== 'choose' && plan?.state === 'pending' && canSubscribe);

  async function subscribe() {
    if (!store) return;
    setBusy(true);
    try {
      const r = await api<{ checkout_url?: string; upi_intent?: Record<string, string>; mode?: string }>(
        'POST', `/v1/stores/${store.id}/billing/subscribe`, {},
      );
      const intent = r?.upi_intent?.DEFAULT ?? '';
      const url = intent.startsWith('upi://') || intent.startsWith('https://') ? intent : (r?.checkout_url ?? '');
      if (url) {
        window.open(url, '_blank', 'noopener');
        toast.push(r?.mode === 'test' ? 'Test mode: no real money moves.' : 'Approve the payment in your UPI app, then come back.', 'ok');
      } else {
        toast.push('Online payment is not available right now. Use the payment option in Settings.', 'bad');
      }
    } catch {
      toast.push('Online payment is not available right now. Use the payment option in Settings.', 'bad');
    } finally {
      setBusy(false);
    }
  }

  const chips = (
    <div className="relative mx-auto mb-6 flex h-24 w-full max-w-[300px] items-center justify-center">
      <div className="absolute left-1/2 top-1/2 h-24 w-24 -translate-x-1/2 -translate-y-1/2 rounded-full bg-ink/[.04]" />
      <span className="absolute left-2 top-1 flex h-14 w-14 rotate-[-10deg] items-center justify-center rounded-full bg-surface text-ink2 shadow-card ring-1 ring-line"><Shirt size={24} /></span>
      <span className="absolute right-2 top-0 flex h-11 w-11 rotate-[8deg] items-center justify-center rounded-full bg-surface text-ink2 shadow-card ring-1 ring-line"><ShoppingBag size={19} /></span>
      <span className="absolute bottom-1 left-8 flex h-9 w-9 rotate-[16deg] items-center justify-center rounded-full bg-surface text-ink2 shadow-card ring-1 ring-line"><Tag size={15} /></span>
      <span className="absolute bottom-2 right-9 flex h-7 w-7 items-center justify-center rounded-full bg-surface2 text-mut ring-1 ring-line"><Sparkles size={12} /></span>
      <span className="relative flex h-20 w-20 items-center justify-center rounded-full bg-surface text-ink2 shadow-card ring-1 ring-line"><Lock size={32} /></span>
    </div>
  );

  return (
    <div className="mx-auto flex min-h-[calc(100vh-9rem)] max-w-[560px] flex-col justify-center py-8">
      <div className="rounded-card bg-surface p-7 text-center shadow-card ring-1 ring-line sm:p-9">
        {chips}
        {trial ? (
          <>
            <h1 className="text-2xl font-semibold tracking-tight text-ink sm:text-[28px]">
              Try Shopmate <span className="text-ok">free</span>
            </h1>
            <p className="mx-auto mt-2 max-w-[42ch] text-sm leading-relaxed text-ink2">
              Add your products, share your link and take your first orders.
            </p>
            <div className="mt-5 rounded-btn bg-surface2/60 px-3.5 py-3 text-left text-xs leading-relaxed text-ink2 ring-1 ring-line">
              <span className="font-semibold text-ink">{inr(setup)} today</span> is a one-time setup charge, not a subscription.
              {' '}Your first {trialDays} days are free{price > 0 ? `, then ${inr(price)} a month` : ''}. Cancel any time.
            </div>
            <Button variant="primary" className="mt-4 w-full" loading={busy} onClick={() => void subscribe()}>
              Start with {inr(setup)}
            </Button>
            <p className="mt-3 text-2xs text-mut">Your products and orders stay yours.</p>
          </>
        ) : (
          <>
            <h1 className="text-2xl font-semibold tracking-tight text-ink sm:text-[28px]">Choose a plan</h1>
            <p className="mx-auto mt-2 max-w-[44ch] text-sm leading-relaxed text-ink2">
              Your free period has ended. Pick a plan to open your shop again. Your products and orders are safe.
            </p>
            <div className="mt-6 flex items-center gap-3 rounded-card bg-surface2/60 p-4 text-left ring-1 ring-line">
              <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-surface text-ink2 ring-1 ring-line"><StoreIcon size={19} /></div>
              <div className="min-w-0 flex-1">
                <p className="text-sm font-semibold text-ink">Shopmate</p>
                <p className="text-2xs text-mut">Your online shop</p>
              </div>
              {price > 0 && <p className="tnum shrink-0 text-sm font-semibold text-ink">{inr(price)}<span className="text-2xs font-normal text-mut">/mo</span></p>}
            </div>
            {canSubscribe && (
              <Button variant="primary" className="mt-4 w-full" loading={busy} onClick={() => void subscribe()}>
                Subscribe online
              </Button>
            )}
            <Link to="/account" className="mt-2 block">
              <Button variant="secondary" className="w-full">Continue to payment</Button>
            </Link>
          </>
        )}
      </div>
    </div>
  );
}
