import { useMemo, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { ArrowRight, Check, CircleAlert, Copy, ExternalLink, PackageX, Share2, Sparkles, Store } from 'lucide-react';
import { api } from '../lib/api';
import { useStore, planLabel, storefrontHost } from '../lib/store';
import { inr, when, dayKey } from '../lib/format';
import { Button, Card, CardHead, Empty, ErrorState, RowsSkeleton, Skeleton, StatusPill, cx, useDocTitle, useToast } from '../components/ui';
import type { Order, Product } from '../lib/types';

type Range = 'today' | '7d' | '30d';

function rangeDates(r: Range) {
  const ist = (d: Date) => d.toLocaleDateString('en-CA', { timeZone: 'Asia/Kolkata' });
  const now = new Date();
  const back = (n: number) => ist(new Date(now.getTime() - n * 86400000));
  if (r === 'today') return { from: back(0), to: back(0), prevFrom: back(1), prevTo: back(1) };
  if (r === '7d') return { from: back(6), to: back(0), prevFrom: back(13), prevTo: back(7) };
  return { from: back(29), to: back(0), prevFrom: back(59), prevTo: back(30) };
}

export function HomePage() {
  const { store, plan, settings, frontUrl } = useStore();
  const navigate = useNavigate();
  const toast = useToast();
  const [range, setRange] = useState<Range>('7d');
  useDocTitle([store?.name, 'Home']);

  const ordersQ = useQuery({ queryKey: ['orders', store?.id], enabled: !!store, queryFn: () => api<{ orders: Order[]; counts: Record<string, number> }>('GET', `/v1/stores/${store!.id}/lite/orders`) });
  const productsQ = useQuery({ queryKey: ['products', store?.id], enabled: !!store, queryFn: () => api<{ products: Product[] }>('GET', `/v1/stores/${store!.id}/lite/products`) });
  const dashQ = useQuery({ queryKey: ['dashboard', store?.id], enabled: !!store, queryFn: () => api<any>('GET', `/v1/stores/${store!.id}/lite/dashboard`) });

  const d = rangeDates(range);
  const chartFrom = range === 'today' ? rangeDates('7d').from : d.from;
  const salesQ = useQuery({ queryKey: ['sales', store?.id, chartFrom, d.to], enabled: !!store, queryFn: () => api<any>('GET', `/v1/stores/${store!.id}/lite/sales?from=${chartFrom}&to=${d.to}`) });
  const prevQ = useQuery({ queryKey: ['sales', store?.id, 'prev', d.prevFrom, d.prevTo], enabled: !!store, queryFn: () => api<any>('GET', `/v1/stores/${store!.id}/lite/sales?from=${d.prevFrom}&to=${d.prevTo}`) });

  const orders = ordersQ.data?.orders ?? [];
  const counts = ordersQ.data?.counts ?? {};
  const products = productsQ.data?.products ?? [];
  const outOfStock = products.filter((p) => p.sold_out || (p.stock ?? 1) === 0).length;

  const todayRow = range === 'today' ? (salesQ.data?.trend ?? []).at(-1) : null;
  const total = range === 'today' ? todayRow?.total_paise ?? 0 : salesQ.data?.total_paise ?? 0;
  const orderCount = range === 'today' ? todayRow?.n ?? 0 : salesQ.data?.orders ?? 0;
  const prev = prevQ.data?.total_paise ?? 0;
  const delta = prev > 0 ? Math.round(((total - prev) / prev) * 100) : null;
  const aov = orderCount ? Math.round(total / orderCount) : 0;

  const byTitle = useMemo(() => {
    const m = new Map<string, Product>();
    products.forEach((p) => { m.set(p.id, p); m.set(p.title, p); });
    return m;
  }, [products]);

  const best = useMemo(() => {
    const from = new Date(d.from + 'T00:00:00+05:30').getTime();
    const tally = new Map<string, { title: string; qty: number; revenue: number }>();
    orders.filter((o) => !['cancelled', 'returned'].includes(o.status) && new Date(o.created_at).getTime() >= from)
      .forEach((o) => o.items.forEach((it) => {
        const cur = tally.get(it.title) ?? { title: it.title, qty: 0, revenue: 0 };
        cur.qty += it.qty; cur.revenue += it.qty * it.unit_price_paise;
        tally.set(it.title, cur);
      }));
    return [...tally.values()].sort((a, b) => b.qty - a.qty).slice(0, 5);
  }, [orders, d.from]);

  const needs = [
    { n: counts.new ?? 0, text: (n: number) => `${n} order${n === 1 ? '' : 's'} to confirm`, action: 'Confirm orders', to: '/orders?status=new' },
    { n: counts.preparing ?? 0, text: (n: number) => `${n} order${n === 1 ? '' : 's'} to pack`, action: 'Pack orders', to: '/orders?status=preparing' },
    { n: outOfStock, text: (n: number) => `${n} product${n === 1 ? ' is' : 's are'} out of stock`, action: 'Restock', to: '/products?stock=out' },
  ].filter((x) => x.n > 0);

  const url = storefrontHost(frontUrl);
  const pl = planLabel(plan);

  const copy = () => { void navigator.clipboard.writeText('https://' + url.replace(/^https?:\/\//, '')); toast('Store link copied', 'success'); };

  return (
    <div className="grid grid-cols-[minmax(0,2fr)_minmax(0,1fr)] gap-6 pt-6 max-[1100px]:grid-cols-1">
      <div className="space-y-6">
        <div>
          <h1 className="text-[28px] font-semibold leading-tight tracking-[-0.02em]">Good {greeting()}, {(store?.name ?? '').split(' ')[0]}</h1>
          <p className="mt-1 text-sm text-muted">Here is what needs you, and how the shop is doing.</p>
        </div>

        <Card>
          <CardHead tone="accent" title="Needs you" right={<span className="text-[11px] font-medium uppercase tracking-[0.08em] text-accent/70">{needs.length ? `${needs.length} thing${needs.length === 1 ? '' : 's'}` : 'All clear'}</span>} />
          {ordersQ.isLoading ? <RowsSkeleton rows={2} /> : ordersQ.isError ? <ErrorState message="Could not load what needs you" retry={() => ordersQ.refetch()} /> : needs.length === 0 ? (
            <div className="flex items-center gap-3 px-5 py-4 text-[13.5px] text-ink-2">
              <span className="flex h-7 w-7 items-center justify-center rounded-full bg-success-soft text-success"><Check size={15} /></span>
              Nothing needs you right now. New orders appear here.
            </div>
          ) : (
            <ul className="divide-y divide-line">
              {needs.map((row) => (
                <li key={row.action} className="flex items-center justify-between gap-4 px-5 py-3">
                  <span className="flex items-center gap-3 text-[13.5px] text-ink-2">
                    <span className="flex h-7 w-7 items-center justify-center rounded-full bg-paper text-ink-2">
                      {row.action === 'Restock' ? <PackageX size={15} /> : <CircleAlert size={15} />}
                    </span>
                    {row.text(row.n)}
                  </span>
                  <Button size="sm" onClick={() => navigate(row.to)}>{row.action}</Button>
                </li>
              ))}
            </ul>
          )}
        </Card>

        <Card>
          <div className="flex items-start justify-between gap-4 px-5 pt-5">
            <div>
              <p className="text-[11px] font-medium uppercase tracking-[0.08em] text-muted">{range === 'today' ? 'Today' : range === '7d' ? 'Last 7 days' : 'Last 30 days'}</p>
              {salesQ.isLoading ? <Skeleton className="mt-2 h-11 w-40" /> : (
                <p className="mt-1 text-[40px] font-semibold leading-none tracking-[-0.03em]">{inr(total)}</p>
              )}
              <p className="mt-2 text-[12.5px] text-muted">
                {delta === null ? 'No sales in the previous period to compare' : (
                  <span className={delta >= 0 ? 'text-success' : 'text-danger'}>{delta >= 0 ? '↑' : '↓'} {Math.abs(delta)}% {range === 'today' ? 'than yesterday' : 'than the previous period'}</span>
                )}
              </p>
            </div>
            <div className="flex rounded-md border border-line p-0.5">
              {(['today', '7d', '30d'] as Range[]).map((r) => (
                <button key={r} onClick={() => setRange(r)}
                  className={cx('rounded px-2.5 py-1 text-[12.5px] font-medium transition-colors', range === r ? 'bg-ink text-white' : 'text-muted hover:text-ink')}>
                  {r === 'today' ? 'Today' : r === '7d' ? '7 days' : '30 days'}
                </button>
              ))}
            </div>
          </div>
          <div className="px-5 pb-2 pt-6">
            {salesQ.isLoading ? <Skeleton className="h-[132px] w-full" /> : <Chart data={salesQ.data?.trend ?? []} range={range} />}
          </div>
          <div className="grid grid-cols-3 divide-x divide-line border-t border-line">
            {[['Orders', String(orderCount)], ['Average order', inr(aov)], ['Range', range === 'today' ? 'Today' : range === '7d' ? '7 days' : '30 days']].map(([k, v]) => (
              <div key={k} className="px-5 py-3">
                <p className="text-[11px] uppercase tracking-[0.08em] text-muted">{k}</p>
                <p className="mt-0.5 text-[15px] font-medium">{v}</p>
              </div>
            ))}
          </div>
        </Card>

        <Card>
          <CardHead title="Recent orders" right={<Button size="sm" variant="ghost" onClick={() => navigate('/orders')}>See all orders <ArrowRight size={14} /></Button>} />
          {ordersQ.isLoading ? <RowsSkeleton /> : orders.length === 0 ? (
            <Empty icon={<Share2 size={18} />} title="No orders yet" line="Share your store link to get your first one." action={<Button size="sm" onClick={() => navigate('/products')}>See products</Button>} />
          ) : (
            <ul className="divide-y divide-line">
              {orders.slice(0, 5).map((o) => (
                <li key={o.id}>
                  <Link to={`/orders/${o.id}`} className="flex h-14 items-center gap-4 px-5 hover:bg-paper">
                    <span className="w-14 text-[13px] font-medium">#{o.number}</span>
                    <span className="min-w-0 flex-1 truncate text-[13.5px]">{o.customer_name || 'Buyer'}</span>
                    <span className="flex items-center gap-1">
                      {o.items.slice(0, 2).map((it, i) => {
                        const p = byTitle.get(it.product_id) ?? byTitle.get(it.title);
                        return p?.thumb_url
                          ? <img key={i} src={p.thumb_url} alt="" className="h-6 w-6 rounded object-cover" />
                          : <span key={i} className="h-6 w-6 rounded bg-paper" />;
                      })}
                      <span className="ml-1 text-[12.5px] text-muted">{o.items.reduce((a, i) => a + i.qty, 0)} item{o.items.reduce((a, i) => a + i.qty, 0) === 1 ? '' : 's'}</span>
                    </span>
                    <span className="w-20 text-right text-[13.5px] font-medium">{inr(o.total_paise)}</span>
                    <span className="w-24"><StatusPill status={o.status} method={o.method} /></span>
                    <span className="w-24 text-right text-[12.5px] text-muted">{when(o.created_at)}</span>
                  </Link>
                </li>
              ))}
            </ul>
          )}
        </Card>

        <Card>
          <CardHead title="Best sellers" sub={range === 'today' ? 'Today' : range === '7d' ? 'Last 7 days' : 'Last 30 days'} />
          {ordersQ.isLoading ? <RowsSkeleton rows={3} /> : best.length === 0 ? (
            <Empty icon={<Sparkles size={18} />} title="Your best sellers appear here after your first order." />
          ) : (
            <ul className="divide-y divide-line">
              {best.map((b) => {
                const p = byTitle.get(b.title);
                const max = best[0].qty || 1;
                return (
                  <li key={b.title} className="flex items-center gap-3 px-5 py-3">
                    {p?.thumb_url ? <img src={p.thumb_url} alt="" className="h-10 w-10 rounded object-cover" /> : <span className="h-10 w-10 rounded bg-paper" />}
                    <span className="min-w-0 flex-1">
                      <span className="block truncate text-[13.5px] font-medium">{b.title}</span>
                      <span className="mt-1 block h-1 w-full max-w-[180px] overflow-hidden rounded-full bg-paper">
                        <span className="block h-full rounded-full bg-accent/70" style={{ width: `${(b.qty / max) * 100}%` }} />
                      </span>
                    </span>
                    <span className="w-16 text-right text-[12.5px] text-muted">{b.qty} sold</span>
                    <span className="w-20 text-right text-[13.5px] font-medium">{inr(b.revenue)}</span>
                  </li>
                );
              })}
            </ul>
          )}
        </Card>
      </div>

      <div className="space-y-6">
        <Card>
          <div className="aspect-[16/9] w-full overflow-hidden rounded-t-lg bg-paper">
            {settings.hero_url ? <img src={settings.hero_url} alt="" className="h-full w-full object-cover" />
              : <div className="flex h-full items-center justify-center"><img src="/mark.svg" width={40} height={40} alt="" className="rounded-[30%] opacity-25" /></div>}
          </div>
          <div className="p-5">
            <div className="flex items-center justify-between gap-2">
              <h2 className="truncate text-[16px] font-semibold">{store?.name}</h2>
              {settings.paused ? <span className="rounded-full bg-warn-soft px-2 py-0.5 text-[12px] font-medium text-warn">Paused</span>
                : <span className="rounded-full bg-success-soft px-2 py-0.5 text-[12px] font-medium text-success">Live</span>}
            </div>
            <button onClick={copy} className="mt-2 flex w-full items-center justify-between gap-2 rounded-md border border-line px-2.5 py-2 text-left text-[12.5px] text-ink-2 hover:border-muted/40">
              <span className="truncate">{url || 'Store link'}</span><Copy size={14} className="shrink-0 text-muted" />
            </button>
            <div className="mt-3 flex gap-2">
              {url && <a href={'https://' + url.replace(/^https?:\/\//, '')} target="_blank" rel="noreferrer" className="flex-1">
                <Button className="w-full">Open store <ExternalLink size={14} /></Button>
              </a>}
            </div>
          </div>
        </Card>

        <SetupCard checklist={dashQ.data?.checklist} orders={dashQ.data?.total_orders ?? 0} products={products.length} />

        <Card className="p-5">
          <div className="flex items-center gap-2 text-muted"><Store size={15} /><p className="text-[11px] font-medium uppercase tracking-[0.08em]">Plan</p></div>
          <p className="mt-2 text-[15px] font-semibold">{pl.name}</p>
          {pl.note && <p className="mt-0.5 text-[13px] text-muted">{pl.note}</p>}
          <p className="mt-2 text-[12.5px] leading-relaxed text-muted">Every feature is on while your trial runs. Upgrade from the Shopmate app when you are ready.</p>
        </Card>
      </div>
    </div>
  );
}

function greeting() {
  const h = Number(new Date().toLocaleString('en-GB', { hour: '2-digit', timeZone: 'Asia/Kolkata' }).slice(0, 2));
  return h < 12 ? 'morning' : h < 17 ? 'afternoon' : 'evening';
}

function Chart({ data, range }: { data: { day: string; n: number; total_paise: number }[]; range: Range }) {
  const [hover, setHover] = useState<number | null>(null);
  const max = Math.max(1, ...data.map((d) => d.total_paise));
  if (!data.length) return <div className="h-[132px] rounded-md border border-dashed border-line" />;
  return (
    <div>
      <div className="relative flex h-[132px] items-end gap-[3px]">
        {data.map((d, i) => {
          const h = Math.max(3, (d.total_paise / max) * 118);
          const isToday = d.day === dayKey(new Date().toISOString());
          return (
            <div key={d.day} className="group relative flex-1" onMouseEnter={() => setHover(i)} onMouseLeave={() => setHover(null)}>
              <div className={cx('w-full rounded-t-[3px] transition-colors', d.total_paise ? (isToday ? 'bg-accent' : 'bg-ink/80 group-hover:bg-accent/80') : 'bg-line')} style={{ height: h }} />
              {hover === i && (
                <div className="pointer-events-none absolute bottom-full left-1/2 z-10 mb-2 -translate-x-1/2 whitespace-nowrap rounded-md bg-ink px-2 py-1 text-[11.5px] text-white shadow-pop">
                  {new Date(d.day + 'T12:00:00').toLocaleDateString('en-IN', { day: 'numeric', month: 'short' })} · {inr(d.total_paise)} · {d.n} order{d.n === 1 ? '' : 's'}
                </div>
              )}
            </div>
          );
        })}
      </div>
      <div className="mt-2 flex justify-between text-[11.5px] text-muted">
        <span>{new Date(data[0].day + 'T12:00:00').toLocaleDateString('en-IN', { day: 'numeric', month: 'short' })}</span>
        <span>{new Date(data[Math.floor((data.length - 1) / 2)].day + 'T12:00:00').toLocaleDateString('en-IN', { day: 'numeric', month: 'short' })}</span>
        <span>Today</span>
      </div>
    </div>
  );
}

function SetupCard({ checklist, orders, products }: { checklist?: { key: string; done: boolean }[]; orders: number; products: number }) {
  const done = (k: string) => !!checklist?.find((c) => c.key === k)?.done;
  const steps = [
    { k: 'brand', label: 'Add your logo and cover', to: '/products' },
    { k: 'products', label: 'Add your first product', to: '/products/new' },
    { k: 'zones', label: 'Set up delivery', to: '/products' },
    { k: 'share', label: 'Share your store link', to: '/' },
    { k: 'first', label: 'Get your first order', to: '/' },
  ].map((s) => ({ ...s, done: s.k === 'first' ? orders > 0 : s.k === 'products' ? products > 0 : done(s.k) }));
  const n = steps.filter((s) => s.done).length;
  if (n === steps.length) return null;
  return (
    <Card>
      <div className="flex items-center justify-between px-5 py-3.5">
        <h2 className="text-[15px] font-semibold">Finish setting up</h2>
        <span className="text-[12.5px] text-muted">{n}/{steps.length}</span>
      </div>
      <div className="h-1 bg-paper"><div className="h-full bg-accent transition-all" style={{ width: `${(n / steps.length) * 100}%` }} /></div>
      <ul className="divide-y divide-line">
        {steps.map((s) => (
          <li key={s.k}>
            <Link to={s.to} className="flex items-center gap-3 px-5 py-2.5 text-[13px] hover:bg-paper">
              <span className={cx('flex h-5 w-5 items-center justify-center rounded-full border', s.done ? 'border-success bg-success text-white' : 'border-line text-transparent')}><Check size={12} /></span>
              <span className={cx('flex-1', s.done ? 'text-muted line-through' : 'text-ink-2')}>{s.label}</span>
              {!s.done && <ArrowRight size={14} className="text-muted" />}
            </Link>
          </li>
        ))}
      </ul>
    </Card>
  );
}
