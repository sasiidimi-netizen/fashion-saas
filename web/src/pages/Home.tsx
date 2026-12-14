import { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { ArrowRight, BadgeCheck, Boxes, CircleDollarSign, Clock3, ExternalLink, PackageCheck, ShoppingBag, Sparkles } from 'lucide-react';
import { api } from '../lib/api';
import { storefrontHost, useStore } from '../lib/store';
import type { Order } from '../lib/types';
import { inr, plural, when } from '../lib/format';
import { label, tone } from '../lib/status';
import { AreaChart, BarList } from '../components/chart';
import { Badge, Button, Card, CardHead, CopyField, Empty, LoadingRows, PageHead, Segmented, Skeleton, Stat, Td, Th, Table, Row } from '../components/ui';

interface Dashboard {
  week: { total_paise: number; orders: number };
  today: { total_paise: number; orders: number };
  total_orders: number; counted_orders: number;
  trend: { day: string; n: number }[];
  top_products: { title: string; qty: number }[];
  recent: { id: string; number: number; customer_name: string; total_paise: number; status: string; created_at: string }[];
  checklist: { key: string; done: boolean; optional?: boolean }[];
}
interface Sales { total_paise: number; orders: number; trend: { day: string; n: number; total_paise: number }[] }

const toneMap = { ok: 'ok', warn: 'warn', bad: 'bad', info: 'info', muted: 'muted' } as const;
const dayLabel = (iso: string) => new Date(iso + 'T00:00:00').toLocaleDateString('en-IN', { day: 'numeric', month: 'short' });

export default function Home() {
  const { store, lite, frontUrl, settings } = useStore();
  const [range, setRange] = useState<'7' | '30'>('7');
  const id = store?.id;

  const dashQ = useQuery({ queryKey: ['dashboard', id], enabled: !!id, retry: 1, retryDelay: 1200,
    queryFn: () => api<Dashboard>('GET', `/v1/stores/${id}/lite/dashboard`, undefined, { timeoutMs: 22000 }) });
  const countsQ = useQuery({ queryKey: ['orders', 'counts', id], enabled: !!id, queryFn: () => api<{ counts: Record<string, number> }>('GET', `/v1/stores/${id}/lite/orders`) });
  const counts = countsQ.data?.counts ?? {};
  const rangeQ = useQuery({
    queryKey: ['sales', id, range], enabled: !!id,
    queryFn: () => {
      const to = new Date();
      const from = new Date(Date.now() - (Number(range) - 1) * 864e5);
      const iso = (d: Date) => d.toLocaleDateString('en-CA');
      return api<Sales>('GET', `/v1/stores/${id}/lite/sales?from=${iso(from)}&to=${iso(to)}`);
    },
  });
  const prevQ = useQuery({
    queryKey: ['sales', id, 'prev', range], enabled: !!id,
    queryFn: () => {
      const to = new Date(Date.now() - Number(range) * 864e5);
      const from = new Date(Date.now() - (Number(range) * 2 - 1) * 864e5);
      const iso = (d: Date) => d.toLocaleDateString('en-CA');
      return api<Sales>('GET', `/v1/stores/${id}/lite/sales?from=${iso(from)}&to=${iso(to)}`);
    },
  });

  const d = dashQ.data;
  const s = rangeQ.data;
  const prev = prevQ.data;
  const delta = prev && s && prev.total_paise > 0 ? Math.round(((s.total_paise - prev.total_paise) / prev.total_paise) * 100) : null;
  const greeting = useMemo(() => {
    const h = new Date().getHours();
    return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
  }, []);
  const host = storefrontHost(frontUrl);

  return (
    <div className="fade-up">
      <PageHead
        title={<span className="text-2xl">{greeting}, {store?.name ?? 'there'}</span>}
        subtitle={new Date().toLocaleDateString('en-IN', { weekday: 'long', day: 'numeric', month: 'long' })}
        actions={<>
          <Link to="/products/new"><Button variant="secondary">Add product</Button></Link>
          {frontUrl && <a href={frontUrl} target="_blank" rel="noreferrer" className="lg:hidden"><Button variant="primary">View store <ExternalLink size={13} /></Button></a>}
        </>}
      />

      <div className="grid grid-cols-1 gap-4 xl:grid-cols-3">
        <div className="space-y-4 xl:col-span-2">
          <div className="grid grid-cols-2 gap-4 lg:grid-cols-4">
            <Stat label="Sales today" value={d ? inr(d.today.total_paise) : dashQ.isError ? '—' : <Skeleton className="h-6 w-20" />} hint={d ? `${d.today.orders} order${d.today.orders === 1 ? '' : 's'}` : dashQ.isError ? 'could not load' : undefined} icon={<CircleDollarSign size={15} />} />
            <Stat label={`Sales last ${range} days`} value={s ? inr(s.total_paise) : <Skeleton className="h-6 w-20" />} delta={delta} hint={delta != null ? 'vs previous' : `in the last ${range} days`} icon={<BadgeCheck size={15} />} />
            <Stat label="Orders today" value={d ? d.today.orders : dashQ.isError ? '—' : <Skeleton className="h-6 w-10" />} hint={d ? `${d.total_orders} all time` : dashQ.isError ? 'could not load' : undefined} icon={<ShoppingBag size={15} />} />
            <Stat label={`Orders last ${range} days`} value={s ? s.orders : <Skeleton className="h-6 w-10" />} hint={s && s.orders ? `avg ${inr(Math.round(s.total_paise / s.orders / 100) * 100)}` : 'no orders yet'} icon={<Boxes size={15} />} />
          </div>

          <Card>
            <CardHead
              title="Sales"
              subtitle={s ? `${inr(s.total_paise)} from ${plural(s.orders, 'order')}` : `Last ${range} days`}
              action={<div className="flex items-center gap-3">
                <Link to="/analytics" className="whitespace-nowrap text-xs font-semibold text-ink2 hover:text-ink">See report</Link>
                <Segmented value={range} onChange={setRange} options={[{ value: '7', label: '7 days' }, { value: '30', label: '30 days' }]} />
              </div>}
            />
            <div className="mt-4">
              {rangeQ.isLoading ? <Skeleton className="h-[180px] w-full rounded-lg" />
                : <AreaChart data={(s?.trend ?? []).map((t) => ({ label: dayLabel(t.day), value: t.total_paise }))} format={inr} />}
            </div>
          </Card>

          <Card pad={false}>
            <div className="flex items-center justify-between p-5 pb-3">
              <CardHead title="Recent orders" subtitle="The last five that came in" />
              <Link to="/orders" className="text-xs font-semibold text-ink2 hover:text-ink">See all <ArrowRight size={12} className="inline" /></Link>
            </div>
            {dashQ.isLoading ? <LoadingRows rows={4} /> : dashQ.isError ? (
              <Empty title="Orders did not load" body="The shop is slow to answer right now. Nothing is lost." action={<Button variant="secondary" size="sm" onClick={() => void dashQ.refetch()}>Try again</Button>} />
            ) : !d?.recent?.length ? (
              <Empty title="No orders yet" body="Share your shop link on WhatsApp and Instagram. Orders show up here as they come in." action={<Link to="/storefront"><Button variant="primary" size="sm">Get your link</Button></Link>} />
            ) : (
              <Table head={<tr><Th>Order</Th><Th>Customer</Th><Th>When</Th><Th className="text-right">Total</Th><Th>Status</Th></tr>}>
                {d.recent.map((o) => (
                  <Row key={o.id} to={`/orders/${o.id}`}>
                    <Td className="font-semibold">#{o.number}</Td>
                    <Td>{o.customer_name || 'Walk-in'}</Td>
                    <Td className="text-ink2">{when(o.created_at)}</Td>
                    <Td className="tnum text-right font-semibold">{inr(o.total_paise)}</Td>
                    <Td><Badge tone={toneMap[tone[o.status as keyof typeof tone] as keyof typeof toneMap] ?? 'muted'} dot>{label(o.status as any)}</Badge></Td>
                  </Row>
                ))}
              </Table>
            )}
          </Card>
        </div>

        <div className="space-y-4">
          <Card>
            <CardHead title="Needs you" subtitle={countsQ.isError ? 'Could not load' : `${(counts.new ?? 0) + (counts.preparing ?? 0) + (counts.ready ?? 0)} things open`} />
            <div className="mt-3 space-y-1.5">
              {[
                { k: 'new', t: 'to confirm', icon: <Clock3 size={14} /> },
                { k: 'preparing', t: 'to pack', icon: <PackageCheck size={14} /> },
                { k: 'ready', t: 'ready to hand over', icon: <Boxes size={14} /> },
              ].map((r) => (
                <Link key={r.k} to={`/orders?status=${r.k}`} className="flex items-center gap-3 rounded-btn px-2 py-2 hover:bg-surface2">
                  <span className="flex h-7 w-7 items-center justify-center rounded-lg bg-black/[.05] text-ink2">{r.icon}</span>
                  <span className="text-sm text-ink">
                    <span className="tnum font-semibold">{countsQ.isError ? '—' : (counts[r.k] ?? 0)}</span> {r.t}
                  </span>
                  <ArrowRight size={13} className="ml-auto text-mut" />
                </Link>
              ))}
            </div>
          </Card>

          <Card>
            {/* The badge and the line under it come from the store's own status, so the card cannot
                say "Live" in one place and "not published yet" in another. */}
            <CardHead
              title="Your store"
              subtitle={store?.status === 'published' ? 'Live and taking orders' : store?.status === 'paused' ? 'Paused, not taking orders' : 'Not live yet'}
              action={store?.status === 'published'
                ? <Badge tone="ok" dot>Live</Badge>
                : store?.status === 'paused' ? <Badge tone="warn" dot>Paused</Badge> : <Badge tone="muted" dot>Draft</Badge>} />
            <div className="mt-3 flex items-center gap-3">
              <span className="flex h-10 w-10 items-center justify-center overflow-hidden rounded-xl bg-surface2 text-sm font-bold text-ink2 ring-1 ring-inset ring-line">
                {settings.logo_url ? <img src={settings.logo_url} alt="" className="h-full w-full object-cover" /> : (store?.name ?? 'S').slice(0, 1)}
              </span>
              <div className="min-w-0">
                <p className="truncate text-sm font-semibold">{store?.name}</p>
                <p className="truncate text-2xs text-ink2">{host}</p>
              </div>
            </div>
            <div className="mt-3">
              {host ? <CopyField value={`https://${host}`} label="Copy store link" /> : (
                <p className="rounded-btn bg-surface2 px-3 py-2 text-2xs leading-relaxed text-ink2">
                  {store?.status === 'published'
                    ? 'Your shop is live. The link for it is not available here yet.'
                    : 'Your shop page is not published yet. It goes live on its own once you finish the storefront details.'}
                </p>
              )}
            </div>
            <div className="mt-2 flex gap-2">
              <Link to="/storefront" className="flex-1"><Button variant="secondary" size="sm" className="w-full">Edit storefront</Button></Link>
              {frontUrl && <a href={frontUrl} target="_blank" rel="noreferrer" className="flex-1"><Button variant="primary" size="sm" className="w-full">Open</Button></a>}
            </div>
          </Card>

          <Card>
            <CardHead title="Top products" subtitle="By units sold, all time" />
            <div className="mt-3">
              {dashQ.isLoading ? <Skeleton className="h-24 w-full" />
                : dashQ.isError ? <p className="text-xs text-ink2">Could not load. <button type="button" onClick={() => void dashQ.refetch()} className="font-semibold text-ink underline underline-offset-2">Try again</button></p>
                : !d?.top_products?.length ? <p className="text-xs text-ink2">Nothing sold yet. Your best sellers appear here.</p>
                : <BarList rows={(d?.top_products ?? []).map((p) => ({ label: p.title, value: p.qty }))} format={(v) => `${v}`} />}
            </div>
          </Card>

          <Card>
            <CardHead title="Finish setting up" subtitle="Buyers see a fuller shop" action={<span className="text-2xs font-semibold text-ink2">{doneCount(d)}/5</span>} />
            <div className="mt-3 space-y-1.5">
              {[
                { k: 'products', t: 'Add your first product', to: '/products/new' },
                { k: 'brand', t: 'Add your logo and cover', to: '/storefront' },
                { k: 'payments', t: 'Set how buyers pay', to: '/storefront' },
                { k: 'zones', t: 'Set your delivery areas', to: '/storefront' },
                { k: 'share', t: 'Share your store link', to: '/storefront' },
              ].map((it) => {
                const done = !!d?.checklist?.find((c) => c.key === it.k)?.done;
                return (
                  <Link key={it.k} to={it.to} className="flex items-center gap-3 rounded-btn px-1 py-1.5 hover:bg-surface2">
                    <span className={done ? 'flex h-4 w-4 items-center justify-center rounded-full bg-ok text-white' : 'h-4 w-4 rounded-full ring-1 ring-inset ring-line'}>
                      {done && <Sparkles size={9} />}
                    </span>
                    <span className={done ? 'text-xs text-mut line-through' : 'text-xs text-ink'}>{it.t}</span>
                    <ArrowRight size={12} className="ml-auto text-mut" />
                  </Link>
                );
              })}
            </div>
          </Card>
        </div>
      </div>
    </div>
  );
}

const doneCount = (d?: Dashboard) => (d?.checklist ?? []).filter((c) => c.done && !c.optional).length;
