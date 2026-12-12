import { useMemo } from 'react';
import { useQuery } from '@tanstack/react-query';
import { api } from './api';
import { useStore } from './store';

// The kinds the server can send a seller. Kept in step with IN_APP_KINDS in the worker.
export const KINDS = ['new_order', 'payment_paid', 'payment_failed', 'low_stock', 'shipment', 'return_update', 'subscription', 'integration'] as const;
export type Kind = typeof KINDS[number];

export const KIND_LABEL: Record<string, string> = {
  new_order: 'New orders',
  payment_paid: 'Payments received',
  payment_failed: 'Failed payments',
  low_stock: 'Low stock',
  shipment: 'Shipping updates',
  return_update: 'Returns',
  subscription: 'Plan and billing',
  integration: 'Integrations',
};

// Under the switch, the plural label said its own singular back at the reader ("New orders" / "New order"),
// which is a key with a space in it, not a sentence. Each kind now says what actually arrives.
export const KIND_WHAT: Record<string, string> = {
  new_order: 'Each time a buyer places an order.',
  payment_paid: 'Money that reaches you.',
  payment_failed: 'A payment that did not go through.',
  low_stock: 'When a product or a size is running out.',
  shipment: 'When an order is marked shipped or delivered.',
  return_update: 'When a buyer sends something back.',
  subscription: 'Your plan changing, and its receipts.',
  integration: 'A connected app starting or stopping.',
};

export interface Note {
  id: number;
  kind: string;
  title: string;
  body: string;
  entity?: string | null;
  entity_id?: string | null;
  read_at?: string | null;
  created_at: string;
}

// Where a notification points, when it points anywhere at all.
export function noteLink(n: Note): string | null {
  if (!n.entity_id) return null;
  if (n.entity === 'lite_order' || n.entity === 'order') return `/orders/${n.entity_id}`;
  if (n.entity === 'variant') return `/products/${n.entity_id}`;
  if (n.entity === 'return') return '/orders';
  return null;
}

// The stored body is written by the server as "Rs 2,998". Same number, printed the way the rest of
// the dashboard prints money.
// The worker writes money the way the app prints it ("Rs 2,998"). Rewriting it here made the
// browser the only place that showed a rupee sign, which is exactly the drift item 19 is about.
export const prettyBody = (s: string) => s || '';

// The server keeps one row per delivery, so a retried write repeats the same event. Same kind, same
// entity, same words at the same instant is one notification, and it is shown once.
const sameEvent = (n: Note) => [n.kind, n.entity ?? '', n.entity_id ?? '', n.title, n.body, n.created_at].join('|');

export function dedupe(rows: Note[]): Note[] {
  const seen = new Set<string>();
  const out: Note[] = [];
  for (const n of rows) {
    const k = sameEvent(n);
    if (seen.has(k)) continue;
    seen.add(k);
    out.push(n);
  }
  return out;
}

export function useNotifications() {
  const { store } = useStore();
  const id = store?.id;
  const q = useQuery({
    queryKey: ['notifications', id], enabled: !!id, retry: 1,
    queryFn: () => api<{ notifications: Note[]; unread: number }>('GET', `/v1/stores/${id}/notifications`),
    refetchInterval: 60000,
    refetchOnWindowFocus: true,
  });
  const notes = useMemo(() => dedupe(q.data?.notifications ?? []), [q.data]);
  const unread = notes.filter((n) => !n.read_at).length;
  return { ...q, notes, unread };
}
