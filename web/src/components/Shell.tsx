import { useEffect, useState } from 'react';
import { Link, NavLink, Outlet, useLocation } from 'react-router-dom';
import { ChevronDown, ExternalLink, Home, Package, ReceiptText, LogOut, HelpCircle, Copy } from 'lucide-react';
import * as Menu from '@radix-ui/react-dropdown-menu';
import * as Tooltip from '@radix-ui/react-tooltip';
import { useAuth } from '../lib/auth';
import { useStore, planLabel, storefrontHost } from '../lib/store';
import { cx, IconButton, useToast } from './ui';
import { useQuery } from '@tanstack/react-query';
import { api } from '../lib/api';
import type { Order, Product } from '../lib/types';

const NAV = [
  { group: 'Overview', items: [{ to: '/', label: 'Home', icon: Home, end: true }] },
  { group: 'Sell', items: [{ to: '/orders', label: 'Orders', icon: ReceiptText }, { to: '/products', label: 'Products', icon: Package }] },
];

function useWide(px: number) {
  const [wide, setWide] = useState(() => window.innerWidth >= px);
  useEffect(() => {
    const on = () => setWide(window.innerWidth >= px);
    window.addEventListener('resize', on);
    return () => window.removeEventListener('resize', on);
  }, [px]);
  return wide;
}

function Mark({ size = 28 }: { size?: number }) {
  return <img src="/mark.svg" width={size} height={size} alt="" className="shrink-0 rounded-[30%]" />;
}

export function Shell() {
  const { store, plan, frontUrl } = useStore();
  const { signOut, email } = useAuth();
  const wide = useWide(1200);
  const toast = useToast();
  const loc = useLocation();
  const url = storefrontHost(frontUrl);
  const pl = planLabel(plan);

  const isActive = (to: string, end?: boolean) => (end ? loc.pathname === to : loc.pathname === to || loc.pathname.startsWith(to + '/'));

  const nav = (
    <nav className="flex-1 overflow-y-auto px-3 py-3">
      {NAV.map((g) => (
        <div key={g.group} className="mb-4">
          {wide && <p className="mb-1.5 px-2 text-[11px] font-medium uppercase tracking-[0.08em] text-muted/80">{g.group}</p>}
          {g.items.map((it) => {
            const active = isActive(it.to, (it as any).end);
            return (
              <Tooltip.Provider key={it.to} delayDuration={300}>
                <Tooltip.Root>
                  <Tooltip.Trigger asChild>
                    <NavLink to={it.to} aria-current={active ? 'page' : undefined}
                      className={cx('relative mb-0.5 flex h-9 items-center rounded-md text-[13.5px] font-medium transition-colors',
                        wide ? 'gap-2.5 px-2.5' : 'justify-center',
                        active ? 'bg-accent-soft text-accent' : 'text-ink-2 hover:bg-ink/[.04] hover:text-ink')}>
                      {active && <span className="absolute left-0 top-1/2 h-5 w-[3px] -translate-y-1/2 rounded-r bg-accent" />}
                      <it.icon size={18} strokeWidth={1.9} className="shrink-0" />
                      {wide && it.label}
                    </NavLink>
                  </Tooltip.Trigger>
                  {!wide && <Tooltip.Portal><Tooltip.Content side="right" sideOffset={8} className="z-50 rounded-md bg-ink px-2 py-1 text-[12px] text-white shadow-pop">{it.label}</Tooltip.Content></Tooltip.Portal>}
                </Tooltip.Root>
              </Tooltip.Provider>
            );
          })}
        </div>
      ))}
    </nav>
  );

  return (
    <div className="flex min-h-full">
      <aside className={cx('fixed inset-y-0 left-0 z-30 flex flex-col border-r border-line bg-card', wide ? 'w-[248px]' : 'w-[72px]')}>
        <div className={cx('flex h-14 items-center border-b border-line', wide ? 'gap-2.5 px-4' : 'justify-center')}>
          <Link to="/" className="flex items-center gap-2.5" aria-label="Shopmate home">
            <Mark />
            {wide && <span className="text-[17px] font-semibold tracking-[-0.03em]">shopmate</span>}
          </Link>
        </div>

        {wide && (
          <div className="border-b border-line px-3 py-3">
            <Menu.Root>
              <Menu.Trigger asChild>
                <button className="flex w-full items-center justify-between gap-2 rounded-md px-2 py-1.5 text-left hover:bg-paper">
                  <span className="min-w-0">
                    <span className="block truncate text-[14px] font-semibold text-ink">{store?.name ?? 'Your store'}</span>
                    <span className="block truncate text-[12px] text-muted">{url || 'Storefront'}</span>
                  </span>
                  <ChevronDown size={15} className="shrink-0 text-muted" />
                </button>
              </Menu.Trigger>
              <Menu.Portal>
                <Menu.Content align="start" className="z-50 min-w-[220px] rounded-lg border border-line bg-card p-1 shadow-pop">
                  <Menu.Item onSelect={() => { if (url) { void navigator.clipboard.writeText('https://' + url.replace(/^https?:\/\//, '')); toast('Store link copied', 'success'); } }}
                    className="flex cursor-pointer items-center gap-2 rounded px-2.5 py-1.5 text-[13px] text-ink-2 outline-none data-[highlighted]:bg-paper">
                    <Copy size={14} /> Copy store link
                  </Menu.Item>
                  {url && <Menu.Item asChild>
                    <a href={'https://' + url.replace(/^https?:\/\//, '')} target="_blank" rel="noreferrer" className="flex cursor-pointer items-center gap-2 rounded px-2.5 py-1.5 text-[13px] text-ink-2 outline-none data-[highlighted]:bg-paper">
                      <ExternalLink size={14} /> View storefront
                    </a>
                  </Menu.Item>}
                </Menu.Content>
              </Menu.Portal>
            </Menu.Root>
          </div>
        )}

        {nav}

        <div className="border-t border-line p-3">
          {wide && (
            <div className="mb-2 rounded-md border border-line bg-paper px-2.5 py-2">
              <p className="text-[12.5px] font-medium text-ink">{pl.name}</p>
              <p className="mt-0.5 text-[11.5px] text-muted">{pl.note || 'Every feature included'}</p>
            </div>
          )}
          <Menu.Root>
            <Menu.Trigger asChild>
              <button className={cx('flex w-full items-center gap-2 rounded-md p-1.5 text-left hover:bg-paper', !wide && 'justify-center')}>
                <span className="flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-ink text-[12px] font-semibold text-white">
                  {(email || store?.name || 'S').slice(0, 1).toUpperCase()}
                </span>
                {wide && <span className="min-w-0 flex-1 truncate text-[12.5px] text-ink-2">{email || 'Signed in'}</span>}
                {wide && <ChevronDown size={14} className="text-muted" />}
              </button>
            </Menu.Trigger>
            <Menu.Portal>
              <Menu.Content side="top" align="start" className="z-50 min-w-[200px] rounded-lg border border-line bg-card p-1 shadow-pop">
                <Menu.Item onSelect={signOut} className="flex cursor-pointer items-center gap-2 rounded px-2.5 py-1.5 text-[13px] text-ink-2 outline-none data-[highlighted]:bg-paper">
                  <LogOut size={14} /> Sign out
                </Menu.Item>
              </Menu.Content>
            </Menu.Portal>
          </Menu.Root>
        </div>
      </aside>

      <div className={cx('flex min-h-full flex-1 flex-col', wide ? 'pl-[248px]' : 'pl-[72px]')}>
        <header className="sticky top-0 z-20 flex h-14 items-center justify-between gap-4 border-b border-line bg-paper/95 px-6 backdrop-blur">
          <Breadcrumb path={loc.pathname} />
          <div className="flex items-center gap-1">
            <IconButton aria-label="Help"><HelpCircle size={17} /></IconButton>
          </div>
        </header>
        <main className="mx-auto w-full max-w-[1360px] flex-1 px-8 pb-16 max-[1199px]:px-6">
          <Outlet />
        </main>
      </div>
    </div>
  );
}

function Breadcrumb({ path }: { path: string }) {
  const { store } = useStore();
  const parts = path.split('/').filter(Boolean);
  const oid = parts[0] === 'orders' ? parts[1] : undefined;
  const pid = parts[0] === 'products' && parts[1] !== 'new' ? parts[1] : undefined;
  const orderQ = useQuery({ queryKey: ['order', store?.id, oid], enabled: !!store && !!oid, queryFn: () => api<Order>('GET', `/v1/stores/${store!.id}/lite/orders/${oid}`) });
  const prodQ = useQuery({ queryKey: ['products', store?.id], enabled: !!store && !!pid, queryFn: () => api<{ products: Product[] }>('GET', `/v1/stores/${store!.id}/lite/products`) });

  if (!parts.length) return <span className="text-[13px] text-muted">{new Date().toLocaleDateString('en-IN', { weekday: 'long', day: 'numeric', month: 'long' })}</span>;
  const names: Record<string, string> = { orders: 'Orders', products: 'Products', new: 'New product' };
  const label = (p: string, i: number) => {
    if (i === 0) return names[p] ?? p;
    if (oid) return orderQ.data ? `Order #${orderQ.data.number}` : 'Order';
    if (pid) return prodQ.data?.products.find((x) => x.id === pid)?.title ?? 'Product';
    return 'Details';
  };
  return (
    <div className="flex items-center gap-1.5 text-[13px]">
      {parts.map((p, i) => (
        <span key={i} className="flex items-center gap-1.5">
          {i > 0 && <span className="text-line">/</span>}
          <span className={cx('max-w-[280px] truncate', i === parts.length - 1 ? 'font-medium text-ink' : 'text-muted')}>{label(p, i)}</span>
        </span>
      ))}
    </div>
  );
}
