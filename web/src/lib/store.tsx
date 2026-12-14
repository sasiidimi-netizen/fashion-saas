import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { useQuery } from '@tanstack/react-query';
import { api } from './api';
import { useAuth } from './auth';

export interface Store { id: string; slug: string; name: string; status: string; role: string }
export interface Plan { code: string; state: string; days_left: number; trial_days: number; locked: boolean; enforced: boolean; subscribe?: boolean; price_paise?: number }
export interface Lite { store?: { id: string; name: string; slug: string; logo_url?: string | null }; plan?: Plan; front_url?: string | null; taps_7d?: number; [k: string]: any }
export interface Settings { name?: string; tagline?: string; logo_url?: string | null; hero_url?: string | null; paused?: boolean; whatsapp?: string; whatsapp_full?: string | null; categories?: { id: string; name: string; position: number }[]; [k: string]: any }

interface StoreValue {
  store: Store | null;
  lite: Lite;
  plan: Plan | null;
  settings: Settings;
  frontUrl: string;
  stores: Store[];
  selectStore: (id: string) => void;
  ready: boolean;
  error: unknown;
  retryStores: () => void;
  liteError: unknown;
  retryLite: () => void;
}
const Ctx = createContext<StoreValue>({ store: null, lite: {}, plan: null, settings: {}, frontUrl: '', stores: [], selectStore: () => {}, ready: false, error: null, retryStores: () => {}, liteError: null, retryLite: () => {} });
export const useStore = () => useContext(Ctx);

export function StoreProvider({ children }: { children: ReactNode }) {
  const { signedIn } = useAuth();
  // The shop list is cached so a reload does not sit through two serial round trips before any page data starts:
  // with the last known shop on screen, every page query fires alongside the refresh instead of after it.
  const cachedStores = useMemo<Store[]>(() => { try { return JSON.parse(localStorage.getItem('sm_stores') || '[]'); } catch { return []; } }, []);
  const storesQ = useQuery({
    queryKey: ['stores'], enabled: signedIn, staleTime: 0,
    initialData: cachedStores.length ? { stores: cachedStores } : undefined,
    queryFn: () => api<{ stores: Store[] }>('GET', '/v1/stores'),
  });
  const stores = storesQ.data?.stores ?? [];
  useEffect(() => { if (stores.length) { try { localStorage.setItem('sm_stores', JSON.stringify(stores)); } catch { /* private mode */ } } }, [stores]);
  // One shop is the normal case; when an account runs more than one, the picker in the sidebar keeps the choice
  // across reloads and every query below is keyed by the chosen store, so switching refetches the right shop.
  const [picked, setPicked] = useState<string>(() => { try { return localStorage.getItem('sm_store') || ''; } catch { return ''; } });
  const store = stores.find((s) => s.id === picked) ?? stores[0] ?? null;
  useEffect(() => {
    if (!store) return;
    if (store.id !== picked) setPicked(store.id);
    try { localStorage.setItem('sm_store', store.id); } catch { /* private mode */ }
  }, [store, picked]);
  const selectStore = useCallback((id: string) => {
    setPicked(id);
    try { localStorage.setItem('sm_store', id); } catch { /* private mode */ }
  }, []);
  const liteQ = useQuery({ queryKey: ['lite', store?.id], enabled: !!store, queryFn: () => api<Lite>('GET', `/v1/stores/${store!.id}/lite`) });
  const setQ = useQuery({ queryKey: ['settings', store?.id], enabled: !!store, queryFn: () => api<Settings>('GET', `/v1/stores/${store!.id}/lite/settings`) });
  const lite = liteQ.data ?? {};
  return (
    <Ctx.Provider value={{
      store, lite, plan: liteQ.data?.plan ?? null, settings: setQ.data ?? {},
      frontUrl: liteQ.data?.front_url ?? '', stores, selectStore,
      ready: storesQ.isFetched, error: storesQ.error,
      retryStores: () => { void storesQ.refetch(); },
      // A plan read that failed is not a plan that is loading: pages that show plan figures need to be
      // able to say so and offer the retry, instead of a row of dashes that never fills in.
      liteError: liteQ.error,
      retryLite: () => { void liteQ.refetch(); },
    }}>
      {children}
    </Ctx.Provider>
  );
}

// `?planlock=trial|choose` shows the lock screens on a plan that is not actually locked,
// so a preview frame and its sidebar line agree. Absent in normal use.
export function planLockPreview(): 'trial' | 'choose' | null {
  if (typeof location === 'undefined') return null;
  const v = new URLSearchParams(location.search).get('planlock');
  return v === 'trial' || v === 'choose' ? v : null;
}

export function planLabel(plan: Plan | null): { name: string; note: string } {
  if (!plan) return { name: 'Plan', note: '' };
  // a locked plan always says so here, whatever the raw state is
  if (plan.enforced && plan.locked) return { name: 'Plan ended', note: 'Shop paused' };
  const preview = planLockPreview();
  if (preview === 'choose') return { name: 'Plan ended', note: 'Shop paused' };
  if (plan.state === 'trial') return { name: 'Free trial', note: plan.days_left > 0 ? `${plan.days_left} day${plan.days_left === 1 ? '' : 's'} left` : 'Trial ended' };
  if (plan.state === 'active') return { name: 'Shopmate plan', note: 'Active' };
  if (plan.state === 'expired') return { name: 'Plan ended', note: 'Read only' };
  if (plan.state === 'pending') return { name: 'Free trial', note: 'Starting up' };
  // never show a raw internal state to a seller
  return { name: 'Free trial', note: '' };
}
export const storefrontHost = (frontUrl: string) => frontUrl.replace(/^https?:\/\//, '').replace(/\/$/, '');
