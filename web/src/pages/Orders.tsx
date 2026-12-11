import { useMemo, useState } from 'react';
import { Link, useNavigate, useSearchParams } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowRight, Search, ShoppingBag, Truck } from 'lucide-react';
import { api } from '../lib/api';
import { useStore } from '../lib/store';
import type { Order } from '../lib/types';
import { inr, plural, when } from '../lib/format';
import { label, nextStep, tone } from '../lib/status';
import { Badge, Button, Empty, ErrorState, Input, LoadingRows, PageHead, Select, Tabs, Td, Th, Table, Row, useNarrow, useToast } from '../components/ui';
import { isDemoSession } from '../lib/demo';
import { DemoChip } from '../components/DemoChip';

const toneMap = { ok: 'ok', warn: 'warn', bad: 'bad', info: 'info', muted: 'muted' } as const;

const TABS = [
  { key: '', label: 'All' },
  { key: 'new', label: 'Pending' },
  { key: 'preparing', label: 'Confirmed' },
  { key: 'on_the_way', label: 'Shipped' },
  { key: 'delivered', label: 'Delivered' },
  { key: 'cancelled', label: 'Cancelled' },
  { key: 'returned', label: 'Returned' },
];

// The app groups "preparing" and "ready" as one Confirmed tab, so the browser matches it: the
// Packed tab is gone and its orders are counted and listed under Confirmed.
const GROUP: Record<string, string[]> = { preparing: ['preparing', 'ready'] };
const inTab = (status: string, o: Order) => (status ? (GROUP[status] ?? [status]).includes(o.status) : true);
const countOf = (counts: Record<string, number>, key: string) =>
  key ? (GROUP[key] ?? [key]).reduce((n, k) => n + (counts[k] ?? 0), 0) : 0;

export default function Orders() {
  const { store } = useStore();
  const narrow = useNarrow();
  const [params, setParams] = useSearchParams();
  const status = params.get('status') ?? '';
  const [q, setQ] = useState('');
  const [method, setMethod] = useState('');
  const nav = useNavigate();
  const qc = useQueryClient();
  const toast = useToast();

  const ordersQ = useQuery({
    queryKey: ['orders', store?.id],
    enabled: !!store,
    queryFn: () => api<{ orders: Order[]; counts: Record<string, number>; today: { orders: number; total_paise: number } }>('GET', `/v1/stores/${store!.id}/lite/orders`),
  });

  const move = useMutation({
    mutationFn: ({ id, to }: { id: string; to: string }) => api('POST', `/v1/stores/${store!.id}/lite/orders/${id}/status`, { status: to }),
    onSuccess: (_d, v) => {
      toast.push(`Order moved to ${label(v.to as any).toLowerCase()}`);
      void qc.invalidateQueries({ queryKey: ['orders'] });
      void qc.invalidateQueries({ queryKey: ['dashboard'] });
    },
    onError: (e: any) => toast.push(e?.message || 'That did not go through', 'bad'),
  });

  const all = ordersQ.data?.orders ?? [];
  const counts = ordersQ.data?.counts ?? {};
  const rows = useMemo(() => {
    const needle = q.trim().toLowerCase();
    return all
      .filter((o) => inTab(status, o) && (!method || o.method === method))
      .filter((o) => !needle || String(o.number).includes(needle) || o.customer_name.toLowerCase().includes(needle) || o.customer_phone.includes(needle));
  }, [all, status, method, q]);

  const totalCount = Object.values(counts).reduce((a, b) => a + b, 0);

  return (
    <div className="fade-up">
      <PageHead
        title="Orders"
        subtitle={ordersQ.data ? `${plural(totalCount, 'order')} all time · ${counts.new ?? 0} new` : ordersQ.isError ? 'Could not load' : 'Loading…'}
      />

      <div className="mb-4 flex min-w-0 items-center justify-between gap-3">
        <div className="min-w-0 flex-1"><Tabs items={TABS.map((t) => ({ to: t.key ? `/orders?status=${t.key}` : '/orders', label: t.label, active: status === t.key, count: t.key ? countOf(counts, t.key) : totalCount }))} /></div>
      </div>

      <div className="mb-3 flex flex-wrap items-center gap-2">
        <div className="flex h-9 w-[300px] items-center gap-2 rounded-btn bg-white px-3 ring-1 ring-inset ring-line focus-within:ring-2 focus-within:ring-ink max-[839px]:w-full">
          <Search size={15} className="text-mut" />
          <input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Order number, name or phone" className="w-full bg-transparent text-sm focus:outline-none" />
        </div>
        <Select value={method} onChange={(e) => setMethod(e.target.value)} className="w-[170px] max-[839px]:w-auto max-[839px]:flex-1">
          <option value="">All order types</option>
          <option value="delivery">Delivery</option>
          <option value="pickup">Pickup</option>
          <option value="pos">In shop</option>
        </Select>
        {(q || method) && <Button size="sm" variant="tertiary" onClick={() => { setQ(''); setMethod(''); }}>Clear</Button>}
        <div className="flex items-center gap-2 max-[839px]:ml-auto">
          <span className="whitespace-nowrap text-xs text-ink2">{rows.length === totalCount ? plural(totalCount, 'order') : `${rows.length} of ${totalCount}`}</span>
          <Button size="sm" variant="secondary" onClick={() => ordersQ.refetch()}>Refresh</Button>
        </div>
      </div>

      {ordersQ.isLoading ? (
        <div className="rounded-card bg-surface ring-1 ring-line"><LoadingRows rows={6} /></div>
      ) : ordersQ.isError ? (
        <div className="rounded-card bg-surface ring-1 ring-line">
          <ErrorState title="Orders did not load" body="The shop did not answer. Your orders are safe; this screen just could not read them." onRetry={() => void ordersQ.refetch()} busy={ordersQ.isFetching} />
        </div>
      ) : !rows.length ? (
        <div className="rounded-card bg-surface ring-1 ring-line">
          <Empty
            icon={<ShoppingBag size={20} />}
            title={all.length ? 'Nothing in this tab' : 'No orders yet'}
            body={all.length ? 'Try another status, or clear the filters.' : 'Share your store link and the first order will show up here.'}
            action={all.length ? <Button size="sm" onClick={() => { setParams({}); setQ(''); setMethod(''); }}>Show all orders</Button> : <Link to="/storefront"><Button variant="primary" size="sm">Get your store link</Button></Link>}
          />
        </div>
      ) : narrow ? (
        <div className="space-y-2">
          {rows.map((o) => {
            const step = nextStep(o.status, o.method);
            const items = o.items?.reduce((a, i) => a + i.qty, 0) ?? 0;
            const kind = o.method === 'delivery' ? 'Delivery' : o.method === 'pickup' ? 'Pickup' : 'In shop';
            return (
              <div key={o.id} className="rounded-card bg-surface p-3 ring-1 ring-line">
                <Link to={`/orders/${o.id}`} className="block">
                  <div className="flex items-start justify-between gap-3">
                    <div className="min-w-0">
                      <p className="flex items-baseline gap-2"><span className="font-semibold text-ink">#{o.number}</span><span className="text-2xs text-mut">{when(o.created_at)}</span></p>
                      <p className="mt-1 truncate text-sm font-medium text-ink">{o.customer_name || 'Walk-in'}</p>
                      <p className="text-2xs text-mut">{[kind, items ? plural(items, 'item') : null].filter(Boolean).join(' · ')}</p>
                    </div>
                    <div className="shrink-0 text-right">
                      <p className="tnum font-semibold text-ink">{inr(o.total_paise)}</p>
                      <div className="mt-1 flex items-center justify-end gap-1.5">
                        {isDemoSession() && step && <DemoChip size="sm" />}
                        <Badge tone={toneMap[tone[o.status] as keyof typeof toneMap] ?? 'muted'} dot>{label(o.status, o.method)}</Badge>
                      </div>
                    </div>
                  </div>
                </Link>
                {step && !isDemoSession() && (
                  <Button size="sm" variant="secondary" className="mt-2 w-full" loading={move.isPending && move.variables?.id === o.id}
                    onClick={() => move.mutate({ id: o.id, to: step.to })}>{step.label}</Button>
                )}
              </div>
            );
          })}
        </div>
      ) : (
        <Table head={<tr><Th>Order</Th><Th>Placed</Th><Th>Customer</Th><Th className="hidden xl:table-cell">Items</Th><Th className="text-right">Total</Th><Th>Status</Th><Th /></tr>}>
          {rows.map((o) => {
            const step = nextStep(o.status, o.method);
            return (
              <Row key={o.id} to={`/orders/${o.id}`}>
                <Td className="font-semibold">#{o.number}</Td>
                <Td className="whitespace-nowrap text-ink2">{when(o.created_at)}</Td>
                <Td>
                  <span className="block font-medium">{o.customer_name || 'Walk-in'}</span>
                  <span className="block text-2xs text-mut">{o.method === 'delivery' ? 'Delivery' : o.method === 'pickup' ? 'Pickup' : 'In shop'}</span>
                </Td>
                <Td className="hidden whitespace-nowrap text-ink2 xl:table-cell">{o.items?.length ? `${plural(o.items.reduce((a, i) => a + i.qty, 0), 'item')}` : '—'}</Td>
                <Td className="tnum text-right font-semibold">{inr(o.total_paise)}</Td>
                <Td><Badge tone={toneMap[tone[o.status] as keyof typeof toneMap] ?? 'muted'} dot>{label(o.status, o.method)}</Badge></Td>
                <Td className="text-right">
                  {step && isDemoSession() ? (
                    <DemoChip size="sm" />
                  ) : step ? (
                    <Button size="sm" variant="secondary" loading={move.isPending && move.variables?.id === o.id}
                      onClick={(e) => { e.stopPropagation(); move.mutate({ id: o.id, to: step.to }); }}>
                      {step.label.split(' ').slice(0, 2).join(' ')}
                    </Button>
                  ) : (
                    <ArrowRight size={14} className="ml-auto text-mut" />
                  )}
                </Td>
              </Row>
            );
          })}
        </Table>
      )}
      <p className="mt-3 flex items-center gap-2 text-2xs text-mut"><Truck size={12} /> Confirming an order tells the buyer on WhatsApp. Nothing is sent by itself.</p>
    </div>
  );
}
