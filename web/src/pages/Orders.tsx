import { useMemo, useState } from 'react';
import { Link, useNavigate, useSearchParams } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { ChevronLeft, ChevronRight, Search, Share2 } from 'lucide-react';
import { api, ApiError } from '../lib/api';
import { useStore } from '../lib/store';
import { inr, when } from '../lib/format';
import { STATUSES, label, nextStep, canCancel, type Status } from '../lib/status';
import { Button, Card, Empty, ErrorState, Input, PageHeader, RowsSkeleton, StatusPill, Tag, cx, useDocTitle, useToast, Modal } from '../components/ui';
import type { Order, Product } from '../lib/types';

const TABS: { key: string; label: string }[] = [
  { key: 'all', label: 'All' }, { key: 'new', label: 'Pending' }, { key: 'preparing', label: 'Confirmed' },
  { key: 'ready', label: 'Packed' }, { key: 'on_the_way', label: 'Shipped' }, { key: 'delivered', label: 'Delivered' },
  { key: 'cancelled', label: 'Cancelled' }, { key: 'returned', label: 'Returned' },
];
const PAGE = 25;

export function OrdersPage() {
  const { store } = useStore();
  const [params, setParams] = useSearchParams();
  const navigate = useNavigate();
  const toast = useToast();
  const qc = useQueryClient();
  const [page, setPage] = useState(0);
  const [cancel, setCancel] = useState<Order | null>(null);
  useDocTitle([store?.name, 'Orders']);

  const status = params.get('status') || 'all';
  const q = params.get('q') || '';
  const days = params.get('days') || 'all';
  const sort = params.get('sort') || 'newest';

  const set = (k: string, v: string) => {
    const next = new URLSearchParams(params);
    v && v !== 'all' ? next.set(k, v) : next.delete(k);
    setParams(next, { replace: true });
    setPage(0);
  };

  const ordersQ = useQuery({ queryKey: ['orders', store?.id], enabled: !!store, queryFn: () => api<{ orders: Order[]; counts: Record<string, number> }>('GET', `/v1/stores/${store!.id}/lite/orders`) });
  const productsQ = useQuery({ queryKey: ['products', store?.id], enabled: !!store, queryFn: () => api<{ products: Product[] }>('GET', `/v1/stores/${store!.id}/lite/products`) });

  const thumbs = useMemo(() => {
    const m = new Map<string, string>();
    (productsQ.data?.products ?? []).forEach((p) => { if (p.thumb_url) { m.set(p.id, p.thumb_url); m.set(p.title, p.thumb_url); } });
    return m;
  }, [productsQ.data]);

  const counts = ordersQ.data?.counts ?? {};
  const all = ordersQ.data?.orders ?? [];

  const rows = useMemo(() => {
    let list = all;
    if (status !== 'all') list = list.filter((o) => o.status === status);
    if (q.trim()) {
      const s = q.trim().toLowerCase();
      list = list.filter((o) => String(o.number).includes(s) || (o.customer_name || '').toLowerCase().includes(s) || (o.customer_phone || '').includes(s));
    }
    if (days !== 'all') {
      const from = Date.now() - Number(days) * 86400000;
      list = list.filter((o) => new Date(o.created_at).getTime() >= from);
    }
    if (sort === 'oldest') list = [...list].sort((a, b) => +new Date(a.created_at) - +new Date(b.created_at));
    if (sort === 'value') list = [...list].sort((a, b) => b.total_paise - a.total_paise);
    return list;
  }, [all, status, q, days, sort]);

  const totalAll = Object.values(counts).reduce((a, b) => a + b, 0);
  const paged = rows.slice(page * PAGE, page * PAGE + PAGE);

  const move = useMutation({
    mutationFn: ({ o, to, reason }: { o: Order; to: Status; reason?: string }) =>
      api('POST', `/v1/stores/${store!.id}/lite/orders/${o.id}/status`, { status: to, ...(reason ? { reason } : {}) }),
    onSuccess: (_d, v) => {
      toast(`Order #${v.o.number} · ${label(v.to, v.o.method).toLowerCase()}`, 'success');
      void qc.invalidateQueries({ queryKey: ['orders'] });
      void qc.invalidateQueries({ queryKey: ['order'] });
      void qc.invalidateQueries({ queryKey: ['dashboard'] });
    },
    onError: (e) => toast((e as ApiError).message, 'danger'),
  });

  return (
    <div>
      <PageHeader title="Orders" sub="Every order from your storefront." />
      <Card>
        <div className="flex gap-1 overflow-x-auto overflow-y-hidden border-b border-line px-3 [scrollbar-width:none] [&::-webkit-scrollbar]:hidden">
          {TABS.map((t) => {
            const n = t.key === 'all' ? totalAll : counts[t.key] ?? 0;
            const active = status === t.key;
            return (
              <button key={t.key} onClick={() => set('status', t.key)}
                className={cx('relative flex items-center gap-1.5 whitespace-nowrap px-3 py-3 text-[13.5px] font-medium transition-colors', active ? 'text-ink' : 'text-muted hover:text-ink-2')}>
                {t.label}
                <span className={cx('rounded-full px-1.5 py-0.5 text-[11px]', active ? 'bg-ink text-white' : 'bg-paper text-muted')}>{n}</span>
                {active && <span className="absolute inset-x-2 -bottom-px h-0.5 rounded-t bg-accent" />}
              </button>
            );
          })}
        </div>

        <div className="flex flex-wrap items-center gap-2 border-b border-line px-5 py-3">
          <div className="relative min-w-[220px] flex-1">
            <Search size={15} className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-muted" />
            <Input value={q} onChange={(e) => set('q', e.target.value)} placeholder="Search order number, name or phone" className="h-9 pl-9" />
          </div>
          <Select value={days} onChange={(v) => set('days', v)} options={[['all', 'All time'], ['1', 'Today'], ['7', 'Last 7 days'], ['30', 'Last 30 days']]} />
          <Select value={sort} onChange={(v) => set('sort', v)} options={[['newest', 'Newest first'], ['oldest', 'Oldest first'], ['value', 'Highest value']]} />
        </div>

        {ordersQ.isLoading ? <RowsSkeleton rows={6} /> : ordersQ.isError ? <ErrorState message="Could not load orders" retry={() => ordersQ.refetch()} /> : rows.length === 0 ? (
          <Empty icon={<Share2 size={18} />}
            title={all.length === 0 ? 'No orders yet' : `No ${status === 'all' ? '' : label(status as Status).toLowerCase() + ' '}orders`}
            line={all.length === 0 ? 'Share your store link to get your first one.' : 'New orders land here the moment a customer checks out.'}
            action={all.length === 0 ? <Button size="sm" onClick={() => navigate('/products')}>See products</Button> : <Button size="sm" variant="ghost" onClick={() => setParams(new URLSearchParams(), { replace: true })}>View all orders</Button>} />
        ) : (
          <>
            <table className="w-full border-collapse">
              <thead>
                <tr className="border-b border-line text-left text-[11px] uppercase tracking-[0.07em] text-muted">
                  <th className="py-2.5 pl-5 pr-3 font-medium">Order</th>
                  <th className="px-3 py-2.5 font-medium">Customer</th>
                  <th className="px-3 py-2.5 font-medium">Items</th>
                  <th className="px-3 py-2.5 text-right font-medium">Total</th>
                  <th className="px-3 py-2.5 font-medium">Fulfilment</th>
                  <th className="px-3 py-2.5 font-medium">Status</th>
                  <th className="px-3 py-2.5 font-medium">Placed</th>
                  <th className="py-2.5 pl-3 pr-5 text-right font-medium">Action</th>
                </tr>
              </thead>
              <tbody>
                {paged.map((o) => {
                  const nx = nextStep(o.status, o.method);
                  const nItems = o.items.reduce((a, i) => a + i.qty, 0);
                  return (
                    <tr key={o.id} className="group h-14 cursor-pointer border-b border-line last:border-0 hover:bg-paper" onClick={() => navigate(`/orders/${o.id}`)}>
                      <td className="py-2 pl-5 pr-3 text-[13.5px] font-medium">#{o.number}</td>
                      <td className="px-3 py-2">
                        <div className="text-[13.5px] text-ink">{o.customer_name || 'Buyer'}</div>
                        <div className="text-[12px] text-muted">{o.customer_phone}</div>
                      </td>
                      <td className="px-3 py-2">
                        <div className="flex items-center gap-1.5">
                          {o.items.slice(0, 2).map((it, i) => (thumbs.get(it.product_id) ?? thumbs.get(it.title))
                            ? <img key={i} src={thumbs.get(it.product_id) ?? thumbs.get(it.title)} alt="" className="h-7 w-7 rounded object-cover" />
                            : <span key={i} className="h-7 w-7 rounded bg-paper" />)}
                          <span className="text-[12.5px] text-muted">{nItems} item{nItems === 1 ? '' : 's'}</span>
                        </div>
                      </td>
                      <td className="px-3 py-2 text-right text-[13.5px] font-medium">{inr(o.total_paise)}</td>
                      <td className="px-3 py-2 text-[13px] text-ink-2">{o.method === 'delivery' ? 'Delivery' : 'Pickup'}</td>
                      <td className="px-3 py-2"><StatusPill status={o.status} method={o.method} /></td>
                      <td className="px-3 py-2 text-[12.5px] text-muted">{when(o.created_at)}</td>
                      <td className="py-2 pl-3 pr-5 text-right" onClick={(e) => e.stopPropagation()}>
                        {nx ? <Button size="sm" onClick={() => move.mutate({ o, to: nx.to })} busy={move.isPending && move.variables?.o.id === o.id}>{nx.label}</Button>
                          : <Link to={`/orders/${o.id}`} className="text-[12.5px] text-muted hover:text-ink">Open</Link>}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
            <div className="flex items-center justify-between px-5 py-3 text-[12.5px] text-muted">
              <span>Showing {page * PAGE + 1} to {Math.min(rows.length, (page + 1) * PAGE)} of {rows.length}</span>
              <div className="flex items-center gap-1">
                <Button size="sm" variant="ghost" disabled={page === 0} onClick={() => setPage((p) => p - 1)}><ChevronLeft size={14} /> Previous</Button>
                <Button size="sm" variant="ghost" disabled={(page + 1) * PAGE >= rows.length} onClick={() => setPage((p) => p + 1)}>Next <ChevronRight size={14} /></Button>
              </div>
            </div>
          </>
        )}
      </Card>

      <Modal open={!!cancel} onOpenChange={(v) => !v && setCancel(null)} title={cancel ? `Cancel order #${cancel.number}?` : ''}
        footer={<><Button onClick={() => setCancel(null)}>Keep order</Button><Button variant="danger" onClick={() => { if (cancel) move.mutate({ o: cancel, to: 'cancelled', reason: 'Customer asked' }); setCancel(null); }}>Cancel order</Button></>}>
        The stock goes back and the buyer is told. This cannot be undone.
      </Modal>
    </div>
  );
}

function Select({ value, onChange, options }: { value: string; onChange: (v: string) => void; options: [string, string][] }) {
  return (
    <select value={value} onChange={(e) => onChange(e.target.value)}
      className="h-9 rounded-md border border-line bg-card px-2.5 text-[13px] text-ink-2 focus:border-accent/50 focus:outline-none focus:ring-2 focus:ring-accent/25">
      {options.map(([v, l]) => <option key={v} value={v}>{l}</option>)}
    </select>
  );
}
