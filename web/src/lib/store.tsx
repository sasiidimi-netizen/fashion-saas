import { createContext, useContext, type ReactNode } from 'react';
import { useQuery } from '@tanstack/react-query';
import { api } from './api';
import { useAuth } from './auth';

export interface Store { id: string; slug: string; name: string; status: string; role: string }
export interface Plan { code: string; state: string; days_left: number; trial_days: number; locked: boolean; enforced: boolean }
export interface Lite { store?: { id: string; name: string; slug: string; logo_url?: string | null }; plan?: Plan; front_url?: string | null; taps_7d?: number; [k: string]: any }
export interface Settings { name?: string; tagline?: string; logo_url?: string | null; hero_url?: string | null; paused?: boolean; whatsapp?: string; whatsapp_full?: string | null; categories?: { id: string; name: string; position: number }[]; [k: string]: any }

interface StoreValue {
  store: Store | null;
  lite: Lite;
  plan: Plan | null;
  settings: Settings;
  frontUrl: string;
  stores: Store[];
  ready: boolean;
  error: unknown;
}
const Ctx = createContext<StoreValue>({ store: null, lite: {}, plan: null, settings: {}, frontUrl: '', stores: [], ready: false, error: null });
export const useStore = () => useContext(Ctx);

export function StoreProvider({ children }: { children: ReactNode }) {
  const { signedIn } = useAuth();
  const storesQ = useQuery({ queryKey: ['stores'], enabled: signedIn, queryFn: () => api<{ stores: Store[] }>('GET', '/v1/stores') });
  const store = storesQ.data?.stores?.[0] ?? null;
  const liteQ = useQuery({ queryKey: ['lite', store?.id], enabled: !!store, queryFn: () => api<Lite>('GET', `/v1/stores/${store!.id}/lite`) });
  const setQ = useQuery({ queryKey: ['settings', store?.id], enabled: !!store, queryFn: () => api<Settings>('GET', `/v1/stores/${store!.id}/lite/settings`) });
  const lite = liteQ.data ?? {};
  return (
    <Ctx.Provider value={{
      store, lite, plan: liteQ.data?.plan ?? null, settings: setQ.data ?? {},
      frontUrl: liteQ.data?.front_url ?? '', stores: storesQ.data?.stores ?? [],
      ready: storesQ.isFetched && (!store || liteQ.isFetched), error: storesQ.error,
    }}>
      {children}
    </Ctx.Provider>
  );
}

export function planLabel(plan: Plan | null): { name: string; note: string } {
  if (!plan) return { name: 'Plan', note: '' };
  if (plan.state === 'trial') return { name: 'Free trial', note: plan.days_left > 0 ? `${plan.days_left} day${plan.days_left === 1 ? '' : 's'} left` : 'Trial ended' };
  if (plan.state === 'active') return { name: 'Shopmate plan', note: 'Active' };
  if (plan.state === 'expired') return { name: 'Plan ended', note: 'Read only' };
  return { name: plan.state, note: '' };
}
export const storefrontHost = (frontUrl: string) => frontUrl.replace(/^https?:\/\//, '').replace(/\/$/, '');
