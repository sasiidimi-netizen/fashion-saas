import { useEffect, useMemo, useRef, useState, type ReactNode } from 'react';
import { Link, NavLink, useLocation, useNavigate } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import {
  Bell, Box, Check, ChevronDown, ExternalLink, Home, LogOut, Package, Search, Settings,
  ShoppingBag, Store, ArrowUpRight, Sparkles,
} from 'lucide-react';
import { api } from '../lib/api';
import { inr } from '../lib/format';
import { planLabel, storefrontHost, useStore } from '../lib/store';
import { useAuth } from '../lib/auth';
import { Badge, cx, IconButton } from './ui';
import type { Order, Product } from '../lib/types';
import { isDemoSession } from '../lib/demo';
import { useNotifications } from '../lib/notifications';

// The rail lists only what the phone app has: Home, Orders, Products, Storefront, Settings.
const nav = [
  { group: 'Overview', items: [{ to: '/', label: 'Home', icon: Home }, { to: '/notifications', label: 'Notifications', icon: Bell }] },
  { group: 'Sell', items: [{ to: '/orders', label: 'Orders', icon: ShoppingBag }, { to: '/products', label: 'Products', icon: Package }] },
  { group: 'Store', items: [{ to: '/storefront', label: 'Storefront', icon: Store }, { to: '/account', label: 'Settings', icon: Settings }] },
];

function NavItem({ to, label, icon: Icon, count }: { to: string; label: string; icon: any; count?: number }) {
  return (
    <NavLink to={to} end={to === '/'} title={label}
      className={({ isActive }) => cx(
        'group flex h-9 items-center gap-3 rounded-btn px-2.5 text-sm transition-colors max-[1023px]:justify-center max-[1023px]:px-0',
        isActive ? 'bg-railHi font-semibold text-white' : 'font-medium text-railMut hover:bg-white/[.06] hover:text-white',
      )}>
      <span className="relative flex shrink-0 items-center justify-center">
        <Icon size={16} className="opacity-90" />
        {!!count && count > 0 && <span className="absolute -right-1 -top-0.5 hidden h-1.5 w-1.5 rounded-full bg-amber-400 max-[1023px]:block" />}
      </span>
      <span className="truncate max-[1023px]:hidden">{label}</span>
      {!!count && count > 0 && (
        <span className="ml-auto rounded-full bg-white/15 px-1.5 py-px text-2xs font-semibold text-white max-[1023px]:hidden">{count}</span>
      )}
    </NavLink>
  );
}

function QuickSearch() {
  const [q, setQ] = useState('');
  const [open, setOpen] = useState(false);
  const box = useRef<HTMLDivElement>(null);
  const nav = useNavigate();
  const { store } = useStore();

  const ordersQ = useQuery({ queryKey: ['search-orders', store?.id], enabled: !!store && open, queryFn: () => api<{ orders: Order[] }>('GET', `/v1/stores/${store!.id}/lite/orders`) });
  const productsQ = useQuery({ queryKey: ['search-products', store?.id], enabled: !!store && open, queryFn: () => api<{ products: Product[] }>('GET', `/v1/stores/${store!.id}/lite/products`) });

  useEffect(() => {
    const onDown = (e: MouseEvent) => { if (!box.current?.contains(e.target as Node)) setOpen(false); };
    const onKey = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); setOpen(true); }
      if (e.key === 'Escape') setOpen(false);
    };
    document.addEventListener('mousedown', onDown);
    document.addEventListener('keydown', onKey);
    return () => { document.removeEventListener('mousedown', onDown); document.removeEventListener('keydown', onKey); };
  }, []);

  const needle = q.trim().toLowerCase();
  const orders = (ordersQ.data?.orders ?? []).filter((o) => !needle || String(o.number).includes(needle) || o.customer_name.toLowerCase().includes(needle) || o.customer_phone.includes(needle)).slice(0, 5);
  const products = (productsQ.data?.products ?? []).filter((p) => !needle || p.title.toLowerCase().includes(needle)).slice(0, 5);
  const nothing = !!needle && !orders.length && !products.length && ordersQ.isFetched && productsQ.isFetched;

  const go = (to: string) => { setOpen(false); setQ(''); nav(to); };

  return (
    <div ref={box} className="relative w-[320px] max-[639px]:w-[132px]">
      <div className="flex h-9 items-center gap-2 rounded-btn bg-white px-3 shadow-card ring-1 ring-inset ring-line focus-within:ring-2 focus-within:ring-ink">
        <Search size={15} className="text-mut" />
        <input value={q} onFocus={() => setOpen(true)} onChange={(e) => { setQ(e.target.value); setOpen(true); }}
          placeholder="Search orders and products" className="w-full bg-transparent text-sm text-ink placeholder:text-mut focus:outline-none" />
        <kbd className="rounded border border-line px-1 text-2xs text-mut max-[839px]:hidden">⌘K</kbd>
      </div>
      {open && (
        <div className="pop-in absolute left-0 right-0 top-11 z-30 overflow-hidden rounded-card bg-white p-1.5 shadow-pop ring-1 ring-line">
          {!needle && <p className="px-2.5 py-2 text-2xs text-mut">Type an order number, a customer name or a product.</p>}
          {orders.length > 0 && <p className="px-2.5 pb-1 pt-2 text-2xs font-semibold uppercase tracking-wide text-mut">Orders</p>}
          {orders.map((o) => (
            <button key={o.id} onClick={() => go(`/orders/${o.id}`)} className="flex w-full items-center gap-2 rounded-btn px-2.5 py-2 text-left text-sm hover:bg-surface2">
              <span className="tnum font-semibold text-ink">#{o.number}</span>
              <span className="truncate text-ink2">{o.customer_name || 'Walk-in'}</span>
              <span className="tnum ml-auto text-xs text-mut">{inr(o.total_paise)}</span>
            </button>
          ))}
          {products.length > 0 && <p className="px-2.5 pb-1 pt-2 text-2xs font-semibold uppercase tracking-wide text-mut">Products</p>}
          {products.map((p) => (
            <button key={p.id} onClick={() => go(`/products/${p.id}`)} className="flex w-full items-center gap-2 rounded-btn px-2.5 py-2 text-left text-sm hover:bg-surface2">
              <Box size={14} className="text-mut" />
              <span className="truncate text-ink">{p.title}</span>
            </button>
          ))}
          {nothing && <p className="px-2.5 py-3 text-xs text-mut">Nothing matches that.</p>}
        </div>
      )}
    </div>
  );
}

export function Shell({ children }: { children: ReactNode }) {
  const { store, plan, frontUrl, lite, stores, selectStore } = useStore();
  const { signOut } = useAuth();
  const loc = useLocation();
  const [menu, setMenu] = useState(false);

  const ordersQ = useQuery({
    queryKey: ['orders', 'counts', store?.id], enabled: !!store,
    queryFn: () => api<{ counts: Record<string, number> }>('GET', `/v1/stores/${store!.id}/lite/orders`),
  });
  const counts = ordersQ.data?.counts ?? {};
  const { unread } = useNotifications();
  const needsYou = (counts.new ?? 0) + (counts.preparing ?? 0) + (counts.ready ?? 0);
  const pl = planLabel(plan);
  // Until the shop answers, the rail must not claim the plan is fine: "All features on" is a fact,
  // not a placeholder.
  const planKnown = !!plan;
  const host = storefrontHost(frontUrl);

  useEffect(() => { setMenu(false); }, [loc.pathname]);
  const title = useMemo(() => {
    if (loc.pathname === '/') return 'Home';
    const seg = loc.pathname.split('/')[1] ?? '';
    return seg.charAt(0).toUpperCase() + seg.slice(1);
  }, [loc.pathname]);

  return (
    <div className="flex min-h-screen bg-bg">
      <aside className="fixed inset-y-0 left-0 z-20 flex w-[236px] flex-col bg-rail px-3 py-4 max-[1023px]:w-[68px] max-[1023px]:px-2 max-[839px]:hidden">
        <Link to="/" title="Shopmate" className="flex items-center gap-3 rounded-btn px-1.5 py-1 max-[1023px]:justify-center max-[1023px]:px-0">
          <span className="flex h-7 w-7 items-center justify-center rounded-[8px] bg-white text-[13px] font-bold text-ink">S</span>
          <span className="text-sm font-semibold tracking-[-.01em] text-white max-[1023px]:hidden">shopmate</span>
        </Link>

        <button onClick={() => setMenu((v) => !v)} title={store?.name ?? 'Your store'}
          className="mt-3 flex items-center gap-2 rounded-btn px-2 py-2 text-left hover:bg-white/[.06] max-[1023px]:justify-center max-[1023px]:px-0">
          <span className="flex h-7 w-7 shrink-0 items-center justify-center overflow-hidden rounded-lg bg-white/10 text-2xs font-bold text-white">
            {lite?.store?.logo_url ? <img src={lite.store.logo_url} alt="" className="h-full w-full object-cover" /> : (store?.name ?? 'S').slice(0, 1)}
          </span>
          <span className="min-w-0 flex-1 max-[1023px]:hidden">
            <span className="block truncate text-xs font-semibold text-white">{store?.name ?? 'Your store'}</span>
            <span title={host} className="block select-text text-[10px] leading-tight tracking-[-0.01em] text-railMut">{host}</span>
          </span>
          <ChevronDown size={14} className={cx('text-railMut transition-transform max-[1023px]:hidden', menu && 'rotate-180')} />
        </button>
        {menu && (
          <div className="pop-in mt-1 rounded-card bg-white p-1.5 shadow-pop max-[1023px]:absolute max-[1023px]:left-[60px] max-[1023px]:top-[92px] max-[1023px]:z-30 max-[1023px]:w-56">
            {stores.length > 1 && (
              <>
                <p className="px-2.5 pb-1 pt-1 text-2xs font-semibold uppercase tracking-wide text-mut">Your shops</p>
                {stores.map((s) => (
                  <button key={s.id} onClick={() => { selectStore(s.id); setMenu(false); }}
                    className="flex w-full items-center gap-2 rounded-btn px-2.5 py-2 text-left text-xs font-medium text-ink hover:bg-surface2">
                    <span className="flex h-5 w-5 shrink-0 items-center justify-center rounded-lg bg-rail text-2xs font-bold text-white">{(s.name || 'S').slice(0, 1)}</span>
                    <span className="min-w-0 flex-1 truncate">{s.name}</span>
                    {s.id === store?.id && <Check size={13} className="shrink-0 text-ink" />}
                  </button>
                ))}
                <div className="my-1 h-px bg-line" />
              </>
            )}
            <a href={frontUrl || '#'} target="_blank" rel="noreferrer"
              className="flex items-center gap-2 rounded-btn px-2.5 py-2 text-xs font-medium text-ink hover:bg-surface2">
              <ExternalLink size={13} /> Open your store
            </a>
            <Link to="/storefront" className="flex items-center gap-2 rounded-btn px-2.5 py-2 text-xs font-medium text-ink hover:bg-surface2">
              <Store size={13} /> Storefront settings
            </Link>
          </div>
        )}

        <nav className="mt-4 flex-1 space-y-4 overflow-y-auto">
          {nav.map((g) => (
            <div key={g.group}>
              <p className="mb-1 px-2.5 text-2xs font-semibold uppercase tracking-[.08em] text-white/35 max-[1023px]:hidden">{g.group}</p>
              <div className="space-y-0.5">
                {g.items.map((it) => (
                  <NavItem key={it.to} to={it.to} label={it.label} icon={it.icon} count={it.to === '/orders' ? needsYou : it.to === '/notifications' ? unread : undefined} />
                ))}
              </div>
            </div>
          ))}
        </nav>

        <div className="mt-3 rounded-card bg-white/[.06] p-3 max-[1023px]:hidden">
          <div className="flex items-center gap-2 text-2xs font-semibold text-white">
            <Sparkles size={12} /> {pl.name}
          </div>
          <p className="mt-0.5 text-2xs text-railMut">{!planKnown ? '—' : pl.note || 'All features on'}</p>
          <Link to="/account" className="-my-1 mt-1 flex min-h-[24px] items-center gap-1 py-1 text-2xs font-semibold text-white hover:underline">
            Manage plan <ArrowUpRight size={11} />
          </Link>
        </div>
        <button onClick={signOut} title="Sign out" className="mt-2 flex items-center gap-2 rounded-btn px-2.5 py-2 text-2xs font-medium text-railMut hover:bg-white/[.06] hover:text-white max-[1023px]:justify-center max-[1023px]:px-0">
          <LogOut size={13} /> <span className="max-[1023px]:hidden">Sign out</span>
        </button>
      </aside>

      <div className="ml-[236px] flex min-h-screen min-w-0 flex-1 flex-col max-[1023px]:ml-[68px] max-[839px]:ml-0">
        <header className="sticky top-0 z-10 flex h-14 items-center gap-3 border-b border-line bg-bg/85 px-6 backdrop-blur max-[839px]:hidden">
          {isDemoSession() && (
            <span className="inline-flex h-7 items-center gap-1.5 rounded-full bg-warnSoft px-2.5 text-2xs font-semibold text-warn">
              <Store size={12} /> Demo shop · read-only
            </span>
          )}
          <div className="ml-auto flex items-center gap-2">
            <Link to="/notifications" title={unread ? `${unread} unread notifications` : 'Notifications'}
              className="relative inline-flex h-9 w-9 shrink-0 items-center justify-center rounded-btn bg-white text-ink shadow-card ring-1 ring-inset ring-line hover:bg-surface2">
              <Bell size={15} />
              {!!unread && <span className="absolute -right-1 -top-1 flex h-4 min-w-4 items-center justify-center rounded-full bg-ink px-1 text-[10px] font-bold leading-none text-white">{unread > 9 ? '9+' : unread}</span>}
            </Link>
            {frontUrl && (
              <a href={frontUrl} target="_blank" rel="noreferrer"
                className="inline-flex h-9 shrink-0 items-center gap-2 whitespace-nowrap rounded-btn bg-white px-3 text-sm font-semibold text-ink shadow-card ring-1 ring-inset ring-line hover:bg-surface2 max-[839px]:hidden">
                <span className="hidden lg:inline">View store</span> <ExternalLink size={13} className="text-mut" />
              </a>
            )}
          </div>
        </header>
        {/* Below 840 the rail and the header are gone, so the shop and the bell live in one bar:
            without it the Notifications screen has no way in on a phone. */}
        <header className="sticky top-0 z-10 hidden h-12 items-center gap-2 border-b border-line bg-bg/90 px-3 backdrop-blur max-[839px]:flex">
          <span className="flex h-6 w-6 shrink-0 items-center justify-center overflow-hidden rounded-lg bg-rail text-[10px] font-bold text-white">
            {lite?.store?.logo_url ? <img src={lite.store.logo_url} alt="" className="h-full w-full object-cover" /> : (store?.name ?? 'S').slice(0, 1)}
          </span>
          <span className="min-w-0 flex-1 truncate text-sm font-semibold text-ink">{store?.name ?? 'Your shop'}</span>
          <Link to="/notifications" title={unread ? `${unread} unread notifications` : 'Notifications'}
            className="relative inline-flex h-9 w-9 shrink-0 items-center justify-center rounded-btn bg-white text-ink shadow-card ring-1 ring-inset ring-line">
            <Bell size={16} />
            {!!unread && <span className="absolute -right-1 -top-1 flex h-4 min-w-4 items-center justify-center rounded-full bg-ink px-1 text-[10px] font-bold leading-none text-white">{unread > 9 ? '9+' : unread}</span>}
          </Link>
        </header>
        {isDemoSession() && (
          <div className="flex items-center justify-center gap-1.5 border-b border-warnSoft bg-warnSoft py-1.5 text-2xs font-semibold text-warn min-[840px]:hidden">
            <Store size={12} /> Demo shop · read-only
          </div>
        )}
        <main className="mx-auto w-full max-w-[1280px] flex-1 px-6 py-6 max-[839px]:px-3 max-[839px]:pb-[calc(6rem+env(safe-area-inset-bottom))]">{children}</main>
      </div>

      {/* Below 840 the rail is gone: the phone app's four destinations live in a bottom bar. */}
      <nav className="fixed inset-x-0 bottom-0 z-20 hidden border-t border-line bg-surface pb-[env(safe-area-inset-bottom)] max-[839px]:flex">
        {[
          { to: '/', label: 'Home', icon: Home },
          { to: '/orders', label: 'Orders', icon: ShoppingBag },
          { to: '/products', label: 'Products', icon: Package },
          { to: '/account', label: 'Settings', icon: Settings },
        ].map((it) => (
          <NavLink key={it.to} to={it.to} end={it.to === '/'}
            className={({ isActive }) => cx('flex min-w-0 flex-1 flex-col items-center gap-1 px-1 py-2 text-2xs font-medium transition-colors', isActive ? 'text-ink' : 'text-mut')}>
            <it.icon size={19} className="shrink-0" />
            <span className="w-full truncate text-center leading-tight">{it.label}</span>
          </NavLink>
        ))}
      </nav>
    </div>
  );
}
