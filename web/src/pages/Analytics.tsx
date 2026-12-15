import { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { ArrowRight, Boxes, CircleDollarSign, ShoppingBag, Users } from 'lucide-react';
import { api } from '../lib/api';
import { useStore } from '../lib/store';
import { inr, plural } from '../lib/format';
import { STATUSES, label } from '../lib/status';
import { AreaChart, BarList } from '../components/chart';
import { Badge, Button, Card, CardHead, Empty, ErrorState, PageHead, Segmented, Skeleton, Stat } from '../components/ui';

interface Sales { total_paise: number; orders: number; trend: { day: string; n: number; total_paise: number }[] }
interface Dash { week: { total_paise: number; orders: number }; today: { total_paise: number; orders: number }; total_orders: number; top_products: { title: string; qty: number }[] }
interface Cust { customers: { phone: string; name: string; orders: number; total_paise: number; last_order: string }[] }

const dayLabel = (iso: string) => new Date(iso + 'T00:00:00').toLocaleDateString('en-IN', { day: 'numeric', month: 'short' });
const iso = (d: Date) => d.toLocaleDateString('en-CA');

export default function Analytics() {
  const { store } = useStore();
  const [range, setRange] = useState<'7' | '30' | '90'>('30');
  const id = store?.id;

  const rangeQ = useQuery({
    queryKey: ['sales', id, range], enabled: !!id,
    queryFn: () => {
      const to = new Date();
      const from = new Date(Date.now() - (Number(range) - 1) * 864e5);
      return api<Sales>('GET', `/v1/stores/${id}/lite/sales?from=${iso(from)}&to=${iso(to)}`);
    },
  });
  const prevQ = useQuery({
    queryKey: ['sales', id, 'prev', range], enabled: !!id,
    queryFn: () => {
      const to = new Date(Date.now() - Number(range) * 864e5);
      const from = new Date(Date.now() - (Number(range) * 2 - 1) * 864e5);
      return api<Sales>('GET', `/v1/stores/${id}/lite/sales?from=${iso(from)}&to=${iso(to)}`);
    },
  });
  const dashQ = useQuery({ queryKey: ['dashboard', id], enabled: !!id, queryFn: () => api<Dash>('GET', `/v1/stores/${id}/lite/dashboard`) });
  const countsQ = useQuery({ queryKey: ['orders', 'counts', id], enabled: !!id, queryFn: () => api<{ counts: Record<string, number> }>('GET', `/v1/stores/${id}/lite/orders`) });
  const custQ = useQuery({ queryKey: ['customers', id], enabled: !!id, queryFn: () => api<Cust>('GET', `/v1/stores/${id}/lite/customers`) });

  const s = rangeQ.data;
  const prev = prevQ.data;
  const aov = s && s.orders ? Math.round(s.total_paise / s.orders / 100) * 100 : 0;
  const prevAov = prev && prev.orders ? Math.round(prev.total_paise / prev.orders / 100) * 100 : 0;
  const pct = (a: number, b: number) => (b > 0 ? Math.round(((a - b) / b) * 100) : null);
  const repeat = useMemo(() => {
    const c = custQ.data?.customers ?? [];
    if (!c.length) return null;
    const back = c.filter((x) => x.orders > 1).length;
    return { pct: Math.round((back / c.length) * 100), back, total: c.length };
  }, [custQ.data]);
  const counts = countsQ.data?.counts ?? {};
  // Two database states share one word: preparing and ready are both "Confirmed" to a seller. Listing them
  // raw drew Confirmed twice with different counts, while the Orders tabs show one Confirmed. Group by the
  // word the seller reads, in the same order the status list uses.
  const statusRows = useMemo(() => {
    const by = new Map<string, number>();
    for (const k of STATUSES) {
      const n = Number(counts[k] ?? 0);
      if (!n) continue;
      const l = label(k);
      by.set(l, (by.get(l) ?? 0) + n);
    }
    return [...by.entries()].map(([l, v]) => ({ label: l, value: v }));
  }, [countsQ.data]);

  return (
    <div className="fade-up">
      <PageHead
        title="Analytics"
        subtitle={s ? `${inr(s.total_paise)} from ${plural(s.orders, 'order')} in the last ${range} days` : rangeQ.isError ? 'Could not load' : 'Loading…'}
        actions={<Segmented value={range} onChange={setRange} options={[{ value: '7', label: '7 days' }, { value: '30', label: '30 days' }, { value: '90', label: '90 days' }]} />}
      />

      <div className="grid grid-cols-2 gap-4 lg:grid-cols-4">
        <Stat label="Sales" value={s ? inr(s.total_paise) : <Skeleton className="h-6 w-24" />} delta={s && prev ? pct(s.total_paise, prev.total_paise) : null} hint={`vs previous ${range} days`} icon={<CircleDollarSign size={15} />} />
        <Stat label="Orders" value={s ? s.orders : <Skeleton className="h-6 w-10" />} delta={s && prev ? pct(s.orders, prev.orders) : null} hint="cancelled not counted" icon={<ShoppingBag size={15} />} />
        <Stat label="Average order" value={aov ? inr(aov) : '—'} delta={aov && prevAov ? pct(aov, prevAov) : null} hint="per order" icon={<Boxes size={15} />} />
        <Stat label="Repeat buyers" value={repeat == null ? '—' : `${repeat.pct}%`} hint={repeat ? `${repeat.back} of ${plural(repeat.total, 'buyer')} · all time` : ''} icon={<Users size={15} />} />
      </div>

      <div className="mt-4 grid grid-cols-1 gap-4 xl:grid-cols-3">
        <Card className="xl:col-span-2">
          <CardHead title="Sales over time" subtitle={`Last ${range} days · IST`} />
          <div className="mt-4">
            {rangeQ.isLoading ? <Skeleton className="h-[220px] w-full rounded-lg" />
              : rangeQ.isError ? <ErrorState title="Sales did not load" body="The shop did not answer just now." onRetry={() => void rangeQ.refetch()} busy={rangeQ.isFetching} />
              : <AreaChart height={220} data={(s?.trend ?? []).map((t) => ({ label: dayLabel(t.day), value: t.total_paise }))} format={inr} />}
          </div>
          <div className="mt-3 grid grid-cols-3 gap-3 border-t border-line pt-3 text-center">
            {[
              { l: 'Best day', v: s ? inr(Math.max(0, ...(s.trend ?? []).map((t) => t.total_paise))) : '—' },
              // Every number in this strip describes the range picked above it. Average day is the
              // range's sales spread over its days; the last cell counts the days that had a sale.
              { l: 'Average day', v: s && (s.trend ?? []).length ? inr(Math.round(s.total_paise / (s.trend ?? []).length / 100) * 100) : '—' },
              { l: 'Days with a sale', v: s ? plural((s.trend ?? []).filter((t) => t.n > 0).length, 'day') : '—' },
            ].map((x) => (
              <div key={x.l}>
                <p className="tnum text-sm font-semibold">{x.v}</p>
                <p className="text-2xs text-mut">{x.l}</p>
              </div>
            ))}
          </div>
        </Card>

        <Card>
          <CardHead title="Orders by status" subtitle="All time" />
          <div className="mt-3">
            {countsQ.isLoading ? <BarSkeleton rows={3} />
              : countsQ.isError ? <p className="text-xs text-ink2">Could not load. <button type="button" onClick={() => void countsQ.refetch()} className="font-semibold text-ink underline underline-offset-2">Try again</button></p>
              : statusRows.length ? <BarList rows={statusRows} /> : <Empty title="No orders yet" body="Once orders come in they show here." />}
          </div>
          <Link to="/orders" className="mt-4 inline-flex min-h-[32px] items-center gap-1 text-xs font-semibold text-ink2 hover:text-ink">See orders <ArrowRight size={12} /></Link>
        </Card>
      </div>

      <div className="mt-4 grid grid-cols-1 gap-4 xl:grid-cols-2">
        <Card>
          <CardHead title="Top products" subtitle="By units sold, all time" />
          <div className="mt-3">
            {dashQ.isLoading ? <BarSkeleton rows={5} />
              : dashQ.isError ? <p className="text-xs text-ink2">Could not load. <button type="button" onClick={() => void dashQ.refetch()} className="font-semibold text-ink underline underline-offset-2">Try again</button></p>
              : <BarList rows={(dashQ.data?.top_products ?? []).map((p) => ({ label: p.title, value: p.qty }))} format={(v) => `${v} sold`} />}
          </div>
        </Card>
        <Card>
          <CardHead title="Best customers" subtitle="By what they have spent" action={<Link to="/customers" className="-my-2 inline-flex min-h-[32px] items-center px-1 text-xs font-semibold text-ink2 hover:text-ink">All</Link>} />
          <div className="mt-3 space-y-2">
            {(custQ.data?.customers ?? []).slice(0, 5).map((c) => (
              <div key={c.phone} className="flex items-center gap-3 rounded-btn px-1 py-1.5">
                <span className="flex h-7 w-7 items-center justify-center rounded-full bg-black/[.06] text-2xs font-semibold text-ink2">{(c.name || 'W').slice(0, 1).toUpperCase()}</span>
                <div className="min-w-0">
                  <p className="truncate text-sm font-medium">{c.name || 'Walk-in'}</p>
                  <p className="text-2xs text-mut">{plural(c.orders, 'order')}</p>
                </div>
                <span className="tnum ml-auto text-sm font-semibold">{inr(c.total_paise)}</span>
              </div>
            ))}
            {custQ.isError && <p className="text-xs text-ink2">Could not load. <button type="button" onClick={() => void custQ.refetch()} className="font-semibold text-ink underline underline-offset-2">Try again</button></p>}
            {custQ.isFetched && !custQ.isError && !(custQ.data?.customers ?? []).length && <p className="text-xs text-mut">No customers yet.</p>}
          </div>
        </Card>
      </div>
    </div>
  );
}

/** Loading bars that occupy the same height as the bar list they replace. */
function BarSkeleton({ rows = 4 }: { rows?: number }) {
  return (
    <div className="space-y-2.5" aria-hidden>
      {Array.from({ length: rows }).map((_, i) => (
        <div key={i}>
          <div className="flex items-center justify-between gap-3">
            <Skeleton className="h-3" style={{ width: `${58 - i * 7}%` }} />
            <Skeleton className="h-3 w-6" />
          </div>
          <Skeleton className="mt-1.5 h-1.5 rounded-full" style={{ width: `${86 - i * 13}%` }} />
        </div>
      ))}
    </div>
  );
}
