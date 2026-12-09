import { useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowLeft, Copy, MessageCircle, Phone, Printer, Truck } from 'lucide-react';
import { api, ApiError } from '../lib/api';
import { useStore } from '../lib/store';
import { inr, when, phoneShow, plural } from '../lib/format';
import { CANCEL_REASONS, canCancel, canReturn, label, nextStep, type Status } from '../lib/status';
import { Button, Card, CardHead, ErrorState, Field, Input, Modal, PageHeader, RowsSkeleton, StatusPill, cx, useDocTitle, useToast } from '../components/ui';
import type { Order, Product } from '../lib/types';

export function OrderDetailPage() {
  const { id } = useParams();
  const { store, settings } = useStore();
  const qc = useQueryClient();
  const navigate = useNavigate();
  const toast = useToast();
  const [shipOpen, setShipOpen] = useState(false);
  const [cancelOpen, setCancelOpen] = useState(false);
  const [reason, setReason] = useState(CANCEL_REASONS[0]);
  const [courier, setCourier] = useState('');
  const [tracking, setTracking] = useState('');

  const orderQ = useQuery({ queryKey: ['order', store?.id, id], enabled: !!store && !!id, queryFn: () => api<Order>('GET', `/v1/stores/${store!.id}/lite/orders/${id}`) });
  const productsQ = useQuery({ queryKey: ['products', store?.id], enabled: !!store, queryFn: () => api<{ products: Product[] }>('GET', `/v1/stores/${store!.id}/lite/products`) });
  const o = orderQ.data;
  useDocTitle([store?.name, o ? `Order #${o.number}` : 'Order']);

  const thumbs = new Map<string, string>();
  (productsQ.data?.products ?? []).forEach((p) => { if (p.thumb_url) { thumbs.set(p.id, p.thumb_url); thumbs.set(p.title, p.thumb_url); } });

  const move = useMutation({
    mutationFn: (v: { to: Status; reason?: string; courier?: string; tracking?: string }) =>
      api('POST', `/v1/stores/${store!.id}/lite/orders/${id}/status`, { status: v.to, ...v }),
    onSuccess: (_d, v) => {
      toast(`Order marked ${label(v.to, o?.method).toLowerCase()}`, 'success');
      void qc.invalidateQueries({ queryKey: ['order'] });
      void qc.invalidateQueries({ queryKey: ['orders'] });
      void qc.invalidateQueries({ queryKey: ['dashboard'] });
      setShipOpen(false); setCancelOpen(false);
    },
    onError: (e) => toast((e as ApiError).message, 'danger'),
  });

  if (orderQ.isLoading) return <div className="pt-6"><RowsSkeleton rows={6} /></div>;
  if (orderQ.isError || !o) return <div className="pt-10"><ErrorState message="Could not load this order" retry={() => orderQ.refetch()} /></div>;

  const nx = nextStep(o.status, o.method);
  const pickup = o.method !== 'delivery';
  const subtotal = o.items.reduce((a, i) => a + i.qty * i.unit_price_paise, 0);
  const wa = o.customer_phone ? `https://wa.me/${o.customer_phone.replace(/\D/g, '').replace(/^(?!91)/, '91')}?text=${encodeURIComponent(`Hi ${o.customer_name || ''}, about your order #${o.number} from ${store?.name}:`)}` : '';
  const steps = ([
    { label: 'Placed', at: o.created_at },
    { label: 'Confirmed', at: o.confirmed_at ?? (['preparing', 'ready', 'on_the_way', 'delivered'].includes(o.status) ? o.updated_at : null) },
    pickup ? { label: 'Ready for pickup', at: o.status === 'ready' ? o.updated_at : o.status === 'delivered' ? o.delivered_at : null }
      : { label: 'Packed', at: o.status === 'ready' ? o.updated_at : o.status === 'on_the_way' || o.status === 'delivered' ? o.shipped_at : null },
    pickup ? null : { label: 'Shipped', at: o.shipped_at ?? (o.status === 'delivered' ? o.updated_at : null) },
    { label: pickup ? 'Picked up' : 'Delivered', at: o.delivered_at ?? (o.status === 'delivered' ? o.updated_at : null) },
  ].filter(Boolean)) as { label: string; at?: string | null }[];
  const dead = o.status === 'cancelled' || o.status === 'returned';


  return (
    <div>
      <div className="flex items-center gap-3 pt-6">
        <Button size="sm" variant="ghost" onClick={() => navigate('/orders')}><ArrowLeft size={15} /> Orders</Button>
      </div>
      <PageHeader title={`Order #${o.number}`} sub={`Placed ${when(o.created_at)}`}
        right={<>
          <StatusPill status={o.status} method={o.method} />
          <Button onClick={() => printSlip(o, store?.name || '')}><Printer size={15} /> Print slip</Button>
        </>} />

      <div className="grid grid-cols-[minmax(0,2fr)_minmax(0,1fr)] gap-6 max-[1100px]:grid-cols-1">
        <div className="space-y-6">
          <Card className="px-5 py-4">
            <ol className="flex items-start">
              {steps.map((s, i) => {
                const done = !!s.at;
                const cur = done && !steps[i + 1]?.at && !dead;
                return (
                  <li key={s.label} className="flex flex-1 items-start">
                    <div className="flex flex-col items-center">
                      <span className={cx('flex h-6 w-6 items-center justify-center rounded-full border text-[11px]',
                        done ? (cur ? 'border-accent bg-accent text-white' : 'border-ink bg-ink text-white') : 'border-line bg-card text-muted')}>{i + 1}</span>
                      <span className={cx('mt-2 text-center text-[12px] font-medium', done ? 'text-ink' : 'text-muted')}>{s.label}</span>
                      <span className="mt-0.5 text-center text-[11px] text-muted">{s.at ? when(s.at) : ''}</span>
                    </div>
                    {i < steps.length - 1 && <span className={cx('mt-3 h-px flex-1', steps[i + 1].at ? 'bg-ink' : 'bg-line')} />}
                  </li>
                );
              })}
            </ol>
            {dead && (
              <p className="mt-4 rounded-md bg-danger-soft px-3 py-2 text-[12.5px] text-danger">
                {o.status === 'cancelled' ? `Cancelled${o.cancel_reason ? `: ${o.cancel_reason}` : ''} on ${when(o.updated_at)}` : `Returned on ${when(o.returned_at ?? o.updated_at)}`}
              </p>
            )}
          </Card>

          <Card>
            <CardHead title="Items" sub={plural(o.items.reduce((a, i) => a + i.qty, 0), 'item')} />
            <table className="w-full">
              <tbody>
                {o.items.map((it, i) => (
                  <tr key={i} className="border-b border-line last:border-0">
                    <td className="py-3 pl-5 pr-3">
                      <div className="flex items-center gap-3">
                        {(thumbs.get(it.product_id) ?? thumbs.get(it.title)) ? <img src={thumbs.get(it.product_id) ?? thumbs.get(it.title)} alt="" className="h-11 w-11 rounded object-cover" /> : <span className="h-11 w-11 rounded bg-paper" />}
                        <div>
                          <p className="text-[13.5px] font-medium">{it.title}</p>
                          <p className="text-[12px] text-muted">{[it.option, it.color].filter(Boolean).join(' · ') || 'One size'}</p>
                        </div>
                      </div>
                    </td>
                    <td className="px-3 py-3 text-right text-[13px] text-muted">×{it.qty}</td>
                    <td className="px-3 py-3 text-right text-[13px] text-ink-2">{inr(it.unit_price_paise)}</td>
                    <td className="py-3 pl-3 pr-5 text-right text-[13.5px] font-medium">{inr(it.qty * it.unit_price_paise)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
            <dl className="space-y-1.5 border-t border-line px-5 py-3.5 text-[13px]">
              <div className="flex justify-between"><dt className="text-muted">Subtotal</dt><dd>{inr(subtotal)}</dd></div>
              <div className="flex justify-between"><dt className="text-muted">Delivery fee</dt><dd>{o.delivery_fee_paise ? inr(o.delivery_fee_paise) : 'Free'}</dd></div>
              <div className="flex justify-between border-t border-line pt-2 text-[15px] font-semibold"><dt>Total</dt><dd>{inr(o.total_paise)}</dd></div>
            </dl>
          </Card>

          <Card>
            <CardHead title="Customer and delivery" />
            <div className="grid grid-cols-2 gap-6 px-5 py-4 max-[700px]:grid-cols-1">
              <div>
                <p className="text-[13.5px] font-medium">{o.customer_name || 'Buyer'}</p>
                <p className="mt-0.5 text-[13px] text-muted">{phoneShow(o.customer_phone)}</p>
                <div className="mt-3 flex flex-wrap gap-2">
                  {o.customer_phone && <a href={`tel:${o.customer_phone}`}><Button size="sm"><Phone size={14} /> Call</Button></a>}
                  {wa && <a href={wa} target="_blank" rel="noreferrer"><Button size="sm"><MessageCircle size={14} /> WhatsApp</Button></a>}
                  {o.address && <Button size="sm" onClick={() => { void navigator.clipboard.writeText(`${o.customer_name}\n${o.customer_phone}\n${o.address}`); toast('Address copied', 'success'); }}><Copy size={14} /> Copy address</Button>}
                </div>
              </div>
              <div className="text-[13px] leading-relaxed text-ink-2">
                <p className="mb-1 text-[11px] uppercase tracking-[0.08em] text-muted">{pickup ? 'Pickup' : 'Deliver to'}</p>
                {o.address ? <p className="whitespace-pre-line">{o.address}</p> : <p className="text-muted">{pickup ? 'Buyer collects at the shop' : 'No address on this order'}</p>}
                {o.zone_name && <p className="mt-1 text-muted">{o.zone_name}</p>}
                {o.note && <p className="mt-2 rounded-md bg-paper px-2.5 py-2 text-[12.5px]">Note from buyer: {o.note}</p>}
              </div>
            </div>
          </Card>
        </div>

        <div className="space-y-6">
          <Card className="p-5">
            <p className="text-[11px] font-medium uppercase tracking-[0.08em] text-muted">Next step</p>
            {nx ? (
              <>
                <p className="mt-1.5 text-[15px] font-semibold">{nx.label}</p>
                <p className="mt-1 text-[12.5px] leading-relaxed text-muted">{nx.help}</p>
                <Button variant="primary" className="mt-3 w-full" onClick={() => (nx.to === 'on_the_way' ? setShipOpen(true) : move.mutate({ to: nx.to }))} busy={move.isPending}>
                  {nx.label}
                </Button>
              </>
            ) : (
              <p className="mt-1.5 text-[13.5px] text-muted">{o.status === 'delivered' ? 'This order is complete.' : 'No action left on this order.'}</p>
            )}
            <div className="mt-4 space-y-2 border-t border-line pt-4">
              {o.status === 'on_the_way' && (
                <Button size="sm" className="w-full" onClick={() => setShipOpen(true)}><Truck size={14} /> Add courier and tracking</Button>
              )}
              {canReturn(o.status) && <Button size="sm" className="w-full" onClick={() => move.mutate({ to: 'returned' })}>Mark returned</Button>}
              {canCancel(o.status) && <Button size="sm" variant="ghost" className="w-full text-danger hover:bg-danger-soft" onClick={() => setCancelOpen(true)}>Cancel order</Button>}
            </div>
          </Card>

          <Card className="p-5">
            <p className="text-[11px] font-medium uppercase tracking-[0.08em] text-muted">Order</p>
            <dl className="mt-2 space-y-2 text-[13px]">
              <div className="flex justify-between"><dt className="text-muted">Number</dt><dd>#{o.number}</dd></div>
              <div className="flex justify-between"><dt className="text-muted">Fulfilment</dt><dd>{pickup ? 'Pickup' : 'Delivery'}</dd></div>
              <div className="flex justify-between"><dt className="text-muted">Items</dt><dd>{o.items.reduce((a, i) => a + i.qty, 0)}</dd></div>
              {o.courier && <div className="flex justify-between"><dt className="text-muted">Courier</dt><dd>{o.courier}</dd></div>}
              {o.tracking && <div className="flex justify-between"><dt className="text-muted">Tracking</dt><dd className="font-mono text-[12px]">{o.tracking}</dd></div>}
            </dl>
            <Link to={`/orders`} className="mt-4 block text-[12.5px] text-accent hover:underline">Back to orders</Link>
          </Card>

          <Card className="p-5">
            <p className="text-[11px] font-medium uppercase tracking-[0.08em] text-muted">Shop</p>
            <p className="mt-1.5 text-[13.5px]">{store?.name}</p>
            <p className="text-[12.5px] text-muted">{settings.whatsapp_full || ''}</p>
          </Card>
        </div>
      </div>

      <Modal open={shipOpen} onOpenChange={setShipOpen} title={`Mark order #${o.number} shipped`}
        footer={<><Button onClick={() => setShipOpen(false)}>Cancel</Button><Button variant="primary" busy={move.isPending} onClick={() => move.mutate({ to: 'on_the_way', courier, tracking })}>Mark shipped</Button></>}>
        <p className="mb-4">The buyer gets a notification. Send the tracking link on WhatsApp after this.</p>
        <div className="space-y-3">
          <Field label="Courier"><Input value={courier} onChange={(e) => setCourier(e.target.value)} placeholder="Delhivery, India Post, local" /></Field>
          <Field label="Tracking number" hint="Optional"><Input value={tracking} onChange={(e) => setTracking(e.target.value)} placeholder="AWB or reference" /></Field>
        </div>
      </Modal>

      <Modal open={cancelOpen} onOpenChange={setCancelOpen} title={`Cancel order #${o.number}?`}
        footer={<><Button onClick={() => setCancelOpen(false)}>Keep order</Button><Button variant="danger" busy={move.isPending} onClick={() => move.mutate({ to: 'cancelled', reason })}>Cancel order</Button></>}>
        <p className="mb-3">The stock goes back and the buyer is told. Pick a reason.</p>
        <div className="space-y-1.5">
          {CANCEL_REASONS.map((r) => (
            <label key={r} className={cx('flex cursor-pointer items-center gap-2 rounded-md border px-3 py-2 text-[13px]', reason === r ? 'border-accent bg-accent-soft' : 'border-line')}>
              <input type="radio" name="reason" checked={reason === r} onChange={() => setReason(r)} className="accent-accent" />{r}
            </label>
          ))}
        </div>
      </Modal>
    </div>
  );
}

function printSlip(o: Order, storeName: string) {
  const w = window.open('', '_blank', 'width=760,height=900');
  if (!w) return;
  const esc = (v: string) => v.replace(/[&<>]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' }[c] as string));
  const rows = o.items.map((it) => `<tr><td>${esc(it.title)}<div class="m">${esc([it.option, it.color].filter(Boolean).join(' · ') || 'One size')}</div></td><td class="r">${it.qty}</td><td class="r">${inr(it.unit_price_paise)}</td></tr>`).join('');
  w.document.write(`<!doctype html><html><head><meta charset="utf-8"><title>Packing slip #${o.number}</title><style>
    *{box-sizing:border-box}body{font:13px/1.5 -apple-system,Segoe UI,Roboto,sans-serif;color:#16151A;margin:0;padding:32px}
    h1{font-size:20px;margin:0 0 2px}.m{color:#6E6B78;font-size:11.5px}.row{display:flex;justify-content:space-between;gap:24px;margin-bottom:24px}
    table{width:100%;border-collapse:collapse;margin-top:8px}th{text-align:left;font-size:11px;text-transform:uppercase;letter-spacing:.06em;color:#6E6B78;border-bottom:1px solid #E7E3DE;padding:6px 0}
    td{padding:8px 0;border-bottom:1px solid #E7E3DE;vertical-align:top}.r{text-align:right}hr{border:0;border-top:1px solid #E7E3DE;margin:16px 0}
    .box{border:1px solid #E7E3DE;border-radius:8px;padding:12px 14px;max-width:280px}
  </style></head><body>
    <div class="row"><div><h1>${esc(storeName)}</h1><div class="m">Packing slip</div></div><div style="text-align:right"><div style="font-weight:600">Order #${o.number}</div><div class="m">${esc(when(o.created_at))}</div></div></div>
    <div class="row"><div class="box"><div class="m">Deliver to</div><div style="font-weight:600">${esc(o.customer_name || 'Buyer')}</div><div>${esc(phoneShow(o.customer_phone))}</div><div style="white-space:pre-line">${esc(o.address || (o.method === 'delivery' ? '' : 'Pickup at the shop'))}</div></div>
    <div class="m">${o.items.reduce((a, i) => a + i.qty, 0)} item(s)${o.note ? `<br>Note: ${esc(o.note)}` : ''}</div></div>
    <table><thead><tr><th>Item</th><th class="r">Qty</th><th class="r">Price</th></tr></thead><tbody>${rows}</tbody></table>
    <hr><div style="display:flex;justify-content:flex-end;gap:32px"><span class="m">Total</span><strong>${inr(o.total_paise)}</strong></div>
    <p class="m" style="margin-top:32px">Thank you for shopping with ${esc(storeName)}.</p>
    <script>window.onload=function(){window.print()}<\/script>
  </body></html>`);
  w.document.close();
  }
