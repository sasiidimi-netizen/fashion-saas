import { useState } from 'react';
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { Check, CreditCard, KeyRound, LogOut, QrCode, Receipt, Store } from 'lucide-react';
import { api, ApiError } from '../lib/api';
import { useAuth } from '../lib/auth';
import { planLabel, storefrontHost, useStore } from '../lib/store';
import { UPI_VPA, upiReady } from '../lib/upi';
import { inr, plural, when } from '../lib/format';
import { Badge, Button, Card, CardHead, Field, Input, Modal, PageHead, Skeleton, useToast } from '../components/ui';
import { PayByUpi } from '../components/PayByUpi';

const EVENT_LABEL: Record<string, string> = {
  trial_started: 'Trial started', trial_ended: 'Trial ended', renewed: 'Plan renewed', plan_renewed: 'Plan renewed',
  payment_approved: 'Payment approved', payment_rejected: 'Payment rejected', expired: 'Plan ended', cancelled: 'Plan cancelled', past_due: 'Payment overdue',
};

export default function Account() {
  const { store, plan, lite, frontUrl } = useStore();
  const host = storefrontHost(frontUrl);
  const { signOut, email } = useAuth();
  const toast = useToast();
  const qc = useQueryClient();
  const [cur, setCur] = useState('');
  const [next, setNext] = useState('');
  const [confirm, setConfirm] = useState('');

  const pl = planLabel(plan);
  // Nothing on this page may print a zero it has not read yet: Rs 0 a month and "none yet" are
  // answers, and until the shop answers they are not true.
  const liteReady = Object.keys(lite ?? {}).length > 0;
  // plan.receipts is a list of plan events, not money. Real receipts are the payments the worker returns.
  const planEvents: { type?: string; at?: string }[] = (lite as any)?.plan?.receipts ?? [];
  const payments: any[] = (lite as any)?.payments ?? [];
  const upi = (lite as any)?.pay?.upi_id as string | undefined;
  // The plan's own price, from the server. Falls back to the plan payload, never to a literal.
  const planAmount = Number((lite as any)?.pay?.amount_paise ?? (lite as any)?.plan?.price_paise ?? 0);
  const planVpa = (upi || UPI_VPA).trim();
  const planPayable = liteReady && planAmount > 0 && upiReady(planVpa);
  const payee = (lite as any)?.pay?.payee as string | undefined;
  const [copied, setCopied] = useState(false);
  const [upiOpen, setUpiOpen] = useState(false);

  const changePw = useMutation({
    mutationFn: () => api('POST', '/v1/account/password', { current: cur, next }),
    onSuccess: () => { toast.push('Password changed'); setCur(''); setNext(''); setConfirm(''); },
    onError: (e: any) => toast.push((e as ApiError).message || 'Could not change the password', 'bad'),
  });

  const mismatch = !!next && !!confirm && next !== confirm;
  const canSave = cur.length > 0 && next.length >= 10 && next === confirm;

  return (
    <div className="fade-up">
      <PageHead title="Settings" subtitle={`${store?.name ?? ''} · the same login as the phone app`} />


      <div className="grid grid-cols-1 items-start gap-4 lg:grid-cols-2">
        <Card>
          <CardHead title="Plan" subtitle="Shopmate for one shop" action={<Badge tone={plan?.state === 'active' ? 'ok' : plan?.state === 'expired' ? 'bad' : 'warn'} dot>{pl.name}</Badge>} />
          <div className="mt-3 space-y-2 text-sm">
            <div className="flex justify-between gap-4"><span className="text-ink2">Status</span><span className="font-medium">{pl.note || 'Trial'}</span></div>
            <div className="flex justify-between gap-4"><span className="text-ink2">{plan?.state === 'trial' ? 'Trial ends' : 'Renews'}</span><span className="font-medium">{plan && (plan as any).renews_at ? when((plan as any).renews_at) : '—'}</span></div>
            <div className="flex justify-between gap-4"><span className="text-ink2">Plan price</span><span className="tnum font-medium">{liteReady ? `${inr((lite as any)?.plan?.price_paise ?? 0)} / month` : '—'}</span></div>
          </div>

          <div className="mt-4 border-t border-line pt-3">
            <div className="flex items-center justify-between">
              <h3 className="flex items-center gap-2 text-xs font-semibold text-ink"><Receipt size={13} className="text-mut" /> Receipts</h3>
              <span className="text-2xs text-mut">{!liteReady ? 'loading' : payments.length ? plural(payments.length, 'receipt') : 'none yet'}</span>
            </div>
            {payments.length ? (
              <div className="mt-2 space-y-1.5">
                {payments.slice(0, 5).map((r: any, i: number) => (
                  <div key={r.id ?? i} className="flex items-center justify-between gap-2 rounded-btn bg-surface2 px-2.5 py-1.5 text-xs">
                    <span className="flex min-w-0 items-center gap-2 text-ink2">
                      <CreditCard size={12} className="shrink-0" />
                      <span className="truncate">{when(r.decided_at || r.created_at)}</span>
                      {r.upi_ref ? <span className="truncate text-mut">· {r.upi_ref}</span> : null}
                    </span>
                    <span className="tnum shrink-0 font-semibold">{inr(r.amount_paise ?? 0)}</span>
                    <Badge tone={r.status === 'approved' ? 'ok' : r.status === 'rejected' ? 'bad' : 'warn'}>{r.status === 'approved' ? 'paid' : r.status === 'rejected' ? 'rejected' : 'waiting'}</Badge>
                  </div>
                ))}
              </div>
            ) : !liteReady ? (
              <div className="mt-2 space-y-1.5"><Skeleton className="h-6 w-full" /><Skeleton className="h-6 w-2/3" /></div>
            ) : (
              <p className="mt-2 rounded-btn bg-surface2 p-3 text-2xs leading-relaxed text-ink2">
                No payments yet, so there is nothing to receipt. {plan?.state === 'trial' && (plan as any).renews_at ? `Your trial runs until ${when((plan as any).renews_at)}. ` : ''}
                When a plan payment is confirmed, the date, amount and reference appear here.
              </p>
            )}
            {/* Paying the plan: the same UPI step as an order, for every seller. The amount is the plan's
                own price from the server, never a number typed here. */}
            {planPayable ? (
              <div className="mt-3 rounded-btn bg-surface2 p-3">
                <div className="flex items-center justify-between gap-3">
                  <div className="min-w-0">
                    <p className="text-2xs text-ink2">Pay {inr(planAmount)} by UPI</p>
                    <p className="mt-0.5 truncate select-all text-sm font-semibold text-ink">{planVpa}{payee ? `  (${payee})` : ''}</p>
                  </div>
                  <button onClick={() => { void navigator.clipboard?.writeText(planVpa); setCopied(true); window.setTimeout(() => setCopied(false), 1500); }}
                    className="shrink-0 rounded-btn bg-white px-2.5 py-1 text-2xs font-semibold text-ink2 ring-1 ring-inset ring-line transition-colors hover:bg-surface2 hover:text-ink">
                    {copied ? 'Copied' : 'Copy'}
                  </button>
                </div>
                <Button variant="primary" className="mt-2.5 w-full" onClick={() => setUpiOpen(true)}><QrCode size={13} /> Pay by UPI</Button>
              </div>
            ) : null}
          </div>

        </Card>

        <div className="space-y-4">
        <Card>
          <CardHead title="Password" subtitle="Same login as the phone app" action={<KeyRound size={15} className="text-mut" />} />
          <div className="mt-3 space-y-2.5">
            <Field label="Current password"><Input type="password" value={cur} onChange={(e) => setCur(e.target.value)} autoComplete="current-password" /></Field>
            <Field label="New password" help="At least 10 characters" error={!!next && next.length < 10 ? 'Use at least 10 characters' : null}><Input type="password" value={next} onChange={(e) => setNext(e.target.value)} autoComplete="new-password" /></Field>
            <Field label="Repeat new password" error={mismatch ? 'The two passwords do not match' : null}><Input type="password" value={confirm} onChange={(e) => setConfirm(e.target.value)} autoComplete="new-password" /></Field>
            <Button variant="primary" disabled={!canSave} loading={changePw.isPending} onClick={() => changePw.mutate()}><Check size={13} /> Change password</Button>
          </div>
        </Card>

        <Card>
          <CardHead title="Account" action={<Store size={15} className="text-mut" />} />
          <div className="mt-3 space-y-2 text-sm">
            <div className="flex justify-between gap-4"><span className="text-ink2">Signed in on</span><span className="truncate font-medium">{email || 'this device'}</span></div>
            <div className="flex justify-between gap-4"><span className="text-ink2">Shop</span><span className="truncate font-medium">{store?.name}</span></div>
            <div className="flex justify-between gap-4"><span className="text-ink2">Store link</span>{frontUrl ? <a href={frontUrl} target="_blank" rel="noreferrer" className="truncate font-medium underline decoration-line underline-offset-2 hover:text-ink">{host}</a> : <span className="truncate font-medium">{liteReady ? 'Not published yet' : '—'}</span>}</div>
          </div>
          <Button variant="secondary" className="mt-4" onClick={signOut}><LogOut size={13} /> Sign out</Button>
        </Card>
        </div>
      </div>

      <Modal open={upiOpen} onOpenChange={setUpiOpen} title="Pay by UPI" description="Scan this with any UPI app, or open the app on this device.">
        <PayByUpi amountPaise={planAmount} note="Shopmate plan" vpa={planVpa} payee={payee} what="plan" />
      </Modal>
    </div>
  );
}
