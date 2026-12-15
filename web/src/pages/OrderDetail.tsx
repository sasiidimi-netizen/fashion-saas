import { useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowLeft, Check, MapPin, MessageCircle, Phone, RotateCcw, StickyNote, Truck, X } from 'lucide-react';
import { api } from '../lib/api';
import { useStore } from '../lib/store';
import type { Order } from '../lib/types';
import { inr, phoneShow, plural, when } from '../lib/format';
import { CANCEL_REASONS, canCancel, canReturn, label, nextStep, tone } from '../lib/status';
import { Badge, Button, Card, CardHead, Empty, ErrorState, Field, Input, Modal, PageHead, Select, Skeleton, useToast } from '../components/ui';

const toneMap = { ok: 'ok', warn: 'warn', bad: 'bad', info: 'info', muted: 'muted' } as const;

export default function OrderDetail() {
  const { id } = useParams();
  const { store } = useStore();
  const qc = useQueryClient();
  const toast = useToast();
  const nav = useNavigate();
  const [cancelOpen, setCancelOpen] = useState(false);
  const [reason, setReason] = useState(CANCEL_REASONS[0]);
  const [shipOpen, setShipOpen] = useState(false);
  const [courier, setCourier] = useState('');
  const [tracking, setTracking] = useState('');

  const orderQ = useQuery({
    queryKey: ['order', id], enabled: !!store && !!id,
    queryFn: () => api<Order>('GET', `/v1/stores/${store!.id}/lite/orders/${id}`),
  });

  const move = useMutation({
    mutationFn: (body: { status: string; reason?: string; courier?: string; tracking?: string }) =>
      api('POST', `/v1/stores/${store!.id}/lite/orders/${id}/status`, body),
    onSuccess: (_d, v) => {
      toast.push(`Order is now ${label(v.status as any).toLowerCase()}`);
      void qc.invalidateQueries({ queryKey: ['order', id] });
      void qc.invalidateQueries({ queryKey: ['orders'] });
      void qc.invalidateQueries({ queryKey: ['dashboard'] });
      setCancelOpen(false); setShipOpen(false);
    },
    onError: (e: any) => toast.push(e?.message || 'That did not go through', 'bad'),
  });

  const o = orderQ.data;
  // The wait is drawn as the page that is coming: a back link, a title with its chip, the two action
  // buttons, then the items card and the summary column in their real places. One grey rectangle told the
  // seller nothing about what was loading and moved everything when the data landed.
  if (orderQ.isLoading) return (
    <div aria-busy="true" aria-label="Loading order">
      {/* Same sticky block and the same margins as the loaded header, so nothing jumps down when the order
          arrives. PageHead's own mb-5 is reproduced here for the same reason. */}
      <div className="sticky top-14 z-[5] -mx-3 -mt-6 mb-4 border-b border-line bg-bg px-3 pb-2.5 pt-3 sm:-mx-6 sm:px-6">
        <Skeleton className="mb-2 h-4 w-14" />
        <div className="mb-5 flex flex-wrap items-end justify-between gap-4 max-[639px]:flex-col max-[639px]:items-stretch max-[639px]:gap-3">
          <div className="space-y-2">
            <Skeleton className="h-8 w-28" />
            <Skeleton className="mt-1 h-5 w-52" />
          </div>
          <div className="flex shrink-0 items-center gap-2 max-[639px]:w-full max-[639px]:justify-end">
            <Skeleton className="h-9 w-24 rounded-full" />
            <Skeleton className="h-9 w-32 rounded-full" />
          </div>
        </div>
      </div>
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-3">
        <div className="lg:col-span-2">
          <div className="overflow-hidden rounded-card bg-surface ring-1 ring-line">
            <div className="space-y-2 p-5 pb-3">
              <Skeleton className="h-4 w-16" />
              <Skeleton className="h-3 w-12" />
            </div>
            <div className="divide-y divide-line2 border-t border-line">
              {[0, 1, 2].map((n) => (
                <div key={n} className="flex items-center gap-4 px-5 py-3">
                  <div className="min-w-0 flex-1 space-y-1.5">
                    <Skeleton className="h-3.5 w-2/5" />
                    <Skeleton className="h-2.5 w-16" />
                  </div>
                  <Skeleton className="h-3 w-6" />
                  <Skeleton className="h-3 w-14" />
                  <Skeleton className="h-3 w-16" />
                </div>
              ))}
            </div>
            <div className="space-y-2 border-t border-line px-5 py-3">
              <Skeleton className="h-3 w-full" />
              <Skeleton className="h-3 w-full" />
              <Skeleton className="h-4 w-full" />
            </div>
          </div>
        </div>
        <div className="space-y-4">
          <div className="space-y-3 rounded-card bg-surface p-5 ring-1 ring-line">
            <Skeleton className="h-4 w-20" />
            <Skeleton className="h-3 w-full" />
            <Skeleton className="h-3 w-3/4" />
            <Skeleton className="h-9 w-full rounded-full" />
          </div>
        </div>
      </div>
    </div>
  );
  // A request that failed is not a deleted order. Saying "not found" here would send the seller
  // looking for a lost sale that is still there.
  if (orderQ.isError) return <div className="rounded-card bg-surface ring-1 ring-line"><ErrorState title="This order did not load" body="The shop did not answer. The order is still there." onRetry={() => void orderQ.refetch()} busy={orderQ.isFetching} /></div>;
  if (!o) return <Empty title="Order not found" body="It may have been deleted." action={<Link to="/orders"><Button>Back to orders</Button></Link>} />;

  const step = nextStep(o.status, o.method);
  const subtotal = (o.items ?? []).reduce((a, i) => a + i.unit_price_paise * i.qty, 0);
  const wa = o.customer_phone ? `https://wa.me/${o.customer_phone.replace(/\D/g, '')}` : '';

  return (
    <div className="fade-up">
      <div className="sticky top-14 z-[5] -mx-3 -mt-6 mb-4 border-b border-line bg-bg px-3 pb-2.5 pt-3 sm:-mx-6 sm:px-6">
      <Link to="/orders" className="mb-2 inline-flex items-center gap-1 text-xs font-semibold text-ink2 hover:text-ink"><ArrowLeft size={13} /> Orders</Link>
      <PageHead
        title={<span className="flex items-center gap-2">#{o.number} <Badge tone={toneMap[tone[o.status] as keyof typeof toneMap] ?? 'muted'} dot>{label(o.status, o.method)}</Badge></span>}
        subtitle={`${when(o.created_at)} · ${o.method === 'delivery' ? 'Delivery' : o.method === 'pickup' ? 'Pickup' : 'In shop'} · ${inr(o.total_paise)}`}
        actions={<>
          {canReturn(o.status) && <Button variant="secondary" onClick={() => move.mutate({ status: 'returned' })}><RotateCcw size={13} /> Returned</Button>}
          {canCancel(o.status) && <Button variant="secondary" onClick={() => setCancelOpen(true)}><X size={13} /> Cancel</Button>}
          {step && (
            <Button variant="primary" loading={move.isPending}
              onClick={() => (step.to === 'on_the_way' ? setShipOpen(true) : move.mutate({ status: step.to }))}>
              <Check size={14} /> {step.label}
            </Button>
          )}
        </>}
      />
      </div>

      <div className="grid grid-cols-1 gap-4 lg:grid-cols-3">
        <div className="space-y-4 lg:col-span-2">
          <Card pad={false}>
            <div className="p-5 pb-2"><CardHead title="Items" subtitle={plural((o.items ?? []).reduce((a, i) => a + i.qty, 0), 'item')} /></div>
            <table className="w-full text-sm">
              <thead className="bg-surface2 text-left text-2xs font-semibold uppercase tracking-[.04em] text-mut">
                <tr>
                  <th className="px-5 py-2 font-semibold">Item</th>
                  <th className="whitespace-nowrap px-2 py-2 text-right font-semibold">Qty</th>
                  <th className="whitespace-nowrap px-2 py-2 text-right font-semibold">Price</th>
                  <th className="whitespace-nowrap px-5 py-2 text-right font-semibold">Amount</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-line2">
                {(o.items ?? []).map((i, n) => (
                  <tr key={n}>
                    <td className="px-5 py-3">
                      <p className="font-medium text-ink">{i.title}</p>
                      <p className="text-2xs text-mut">{[i.option && `Size ${i.option}`, i.color].filter(Boolean).join(' · ') || 'One size'}</p>
                    </td>
                    <td className="tnum whitespace-nowrap px-2 py-3 text-right text-ink2">×{i.qty}</td>
                    <td className="tnum whitespace-nowrap px-2 py-3 text-right text-ink2">{inr(i.unit_price_paise)}</td>
                    <td className="tnum whitespace-nowrap px-5 py-3 text-right font-semibold">{inr(i.unit_price_paise * i.qty)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
            <div className="space-y-1.5 border-t border-line px-5 py-3 text-sm">
              <div className="flex justify-between text-ink2"><span>Items</span><span className="tnum">{inr(subtotal)}</span></div>
              <div className="flex justify-between text-ink2"><span>{o.method === 'delivery' ? `Delivery${o.zone_name && o.zone_name !== 'Delivery' ? ` · ${o.zone_name}` : ''}` : o.method === 'pickup' ? 'Pickup' : 'In shop'}</span><span className="tnum">{o.delivery_fee_paise ? inr(o.delivery_fee_paise) : 'Free'}</span></div>
              <div className="flex justify-between border-t border-line pt-2 text-base font-semibold"><span>Total</span><span className="tnum">{inr(o.total_paise)}</span></div>
            </div>
          </Card>

          {o.method === 'delivery' && (
            <Card>
              <CardHead title="Delivery address" action={<MapPin size={15} className="text-mut" />} />
              <p className="mt-2 whitespace-pre-line text-sm leading-relaxed text-ink">{o.address || 'No address saved'}</p>
            </Card>
          )}

          {o.note && (
            <Card>
              <CardHead title="Buyer's note" action={<StickyNote size={15} className="text-mut" />} />
              <p className="mt-2 whitespace-pre-line text-sm text-ink">{o.note}</p>
            </Card>
          )}
        </div>

        <div className="space-y-4 lg:sticky lg:top-40 lg:self-start">
          <Card>
            <CardHead title="Customer" />
            <p className="mt-2 text-sm font-semibold">{o.customer_name || 'Walk-in'}</p>
            <p className="text-xs text-ink2">{phoneShow(o.customer_phone) || 'No phone'}</p>
            <div className="mt-3 flex gap-2">
              {wa && <a href={wa} target="_blank" rel="noreferrer" className="flex-1"><Button size="sm" className="w-full"><MessageCircle size={13} /> WhatsApp</Button></a>}
              {o.customer_phone && <a href={`tel:${o.customer_phone}`} className="flex-1"><Button size="sm" className="w-full"><Phone size={13} /> Call</Button></a>}
            </div>
          </Card>

          {o.method === 'delivery' && (o.courier || o.tracking) && (
            // The courier and tracking are typed in the ship dialog and saved on the order, but nothing
            // ever showed them again, so the only copy was the seller's own WhatsApp message. Show what
            // was saved, and make the tracking easy to copy.
            <Card>
              <CardHead title="Shipping" action={<Truck size={15} className="text-mut" />} />
              <div className="mt-2 space-y-2 text-sm">
                {o.courier && <div className="flex justify-between gap-4"><span className="text-ink2">Courier</span><span className="font-medium">{o.courier}</span></div>}
                {o.tracking && (
                  <div className="flex items-center justify-between gap-4">
                    <span className="text-ink2">Tracking</span>
                    <span className="flex min-w-0 items-center gap-2">
                      <span className="tnum truncate font-medium">{o.tracking}</span>
                      <Button size="sm" variant="tertiary" onClick={async () => {
                        try { await navigator.clipboard.writeText(o.tracking as string); toast.push('Tracking number copied'); }
                        catch { toast.push('Could not copy. Select the number and copy it.', 'bad'); }
                      }}>Copy</Button>
                    </span>
                  </div>
                )}
              </div>
            </Card>
          )}

          <Card>
            <CardHead title="Timeline" />
            <ol className="mt-3 space-y-3">
              {[
                { t: 'Order placed', at: o.created_at },
                { t: 'Confirmed', at: (o as any).confirmed_at },
                { t: 'Shipped', at: o.shipped_at },
                { t: 'Delivered', at: o.delivered_at },
                { t: 'Returned', at: o.returned_at },
              ].filter((x) => x.at).map((x, i, arr) => (
                <li key={x.t} className="flex gap-3">
                  <span className="mt-0.5 flex h-4 w-4 shrink-0 items-center justify-center rounded-full bg-ink text-white">
                    {i === arr.length - 1 ? <Check size={9} /> : <span className="h-1.5 w-1.5 rounded-full bg-white" />}
                  </span>
                  <div>
                    <p className="text-xs font-medium text-ink">{x.t}</p>
                    <p className="text-2xs text-mut">{when(x.at)}</p>
                  </div>
                </li>
              ))}
              {o.status === 'cancelled' && (
                <li className="flex gap-3">
                  <span className="mt-0.5 flex h-4 w-4 items-center justify-center rounded-full bg-bad text-white"><X size={9} /></span>
                  <div>
                    <p className="text-xs font-medium text-ink">Cancelled</p>
                    <p className="text-2xs text-mut">{o.cancel_reason || 'No reason given'}</p>
                  </div>
                </li>
              )}
            </ol>
          </Card>

          {step && (
            <Card className="bg-surface2">
              <CardHead title="What happens next" subtitle={step.help} />
            </Card>
          )}
        </div>
      </div>

      <Modal open={cancelOpen} onOpenChange={setCancelOpen} title="Cancel this order?"
        description="The stock goes back to your shelf. The buyer is told on WhatsApp."
        footer={<>
          <Button onClick={() => setCancelOpen(false)}>Keep order</Button>
          <Button variant="danger" loading={move.isPending} onClick={() => move.mutate({ status: 'cancelled', reason })}>Cancel order</Button>
        </>}>
        <Field label="Why?">
          <Select value={reason} onChange={(e) => setReason(e.target.value)}>
            {CANCEL_REASONS.map((r) => <option key={r} value={r}>{r}</option>)}
          </Select>
        </Field>
      </Modal>

      <Modal open={shipOpen} onOpenChange={setShipOpen} title="Mark as shipped"
        description="Courier and tracking are optional. Send the tracking on WhatsApp after this."
        footer={<>
          <Button onClick={() => setShipOpen(false)}>Back</Button>
          <Button variant="primary" loading={move.isPending} onClick={() => move.mutate({ status: 'on_the_way', courier: courier || undefined, tracking: tracking || undefined })}>Mark shipped</Button>
        </>}>
        <div className="space-y-3">
          <Field label="Courier"><Input value={courier} onChange={(e) => setCourier(e.target.value)} placeholder="India Post, Delhivery…" /></Field>
          <Field label="Tracking number"><Input value={tracking} onChange={(e) => setTracking(e.target.value)} placeholder="Optional" /></Field>
        </div>
      </Modal>

      <button className="sr-only" onClick={() => nav('/orders')}>back</button>
    </div>
  );
}
