// PARKED, not routed. The worker's notifications module answers 403 not_in_lite_plan for a
// lite-plan store, and every shop on this app is lite, so this page has no data source yet.
// It is finished and waiting on a small read-only lite endpoint; see docs/notifications.md.
import { useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import {
  AlertCircle, Bell, CheckCheck, CircleDollarSign, Package, Plug, RefreshCw, RotateCcw,
  ShoppingBag, Sparkles, Truck,
} from 'lucide-react';
import { api } from '../lib/api';
import { useStore } from '../lib/store';
import { dayKey, when } from '../lib/format';
import { Badge, Button, Card, CardHead, Empty, LoadingRows, PageHead, Segmented, Switch, useToast } from '../components/ui';
import { KINDS, KIND_LABEL, KIND_ONE, noteLink, prettyBody, useNotifications, type Note } from '../lib/notifications';

const ICON: Record<string, any> = {
  new_order: ShoppingBag,
  payment_paid: CircleDollarSign,
  payment_failed: AlertCircle,
  low_stock: Package,
  shipment: Truck,
  return_update: RotateCcw,
  subscription: Sparkles,
  integration: Plug,
};

const dayName = (iso: string) => {
  const k = dayKey(iso);
  const today = dayKey(new Date().toISOString());
  const yday = dayKey(new Date(Date.now() - 864e5).toISOString());
  if (k === today) return 'Today';
  if (k === yday) return 'Yesterday';
  return new Date(iso).toLocaleDateString('en-IN', { day: 'numeric', month: 'long' });
};

export default function Notifications() {
  const { store } = useStore();
  const id = store?.id;
  const nav = useNavigate();
  const qc = useQueryClient();
  const toast = useToast();
  const [tab, setTab] = useState<'all' | 'unread'>('all');
  const { notes, unread, isLoading, isError, refetch, isFetching } = useNotifications();

  const prefsQ = useQuery({
    queryKey: ['notification-prefs', id], enabled: !!id,
    queryFn: () => api<{ kinds: string[]; disabled: string[] }>('GET', `/v1/stores/${id}/notification-prefs`),
  });
  const off = prefsQ.data?.disabled ?? [];

  const readOne = useMutation({
    mutationFn: (note: Note) => api('POST', `/v1/stores/${id}/notifications/${note.id}/read`),
    onSuccess: () => { void qc.invalidateQueries({ queryKey: ['notifications', id] }); },
  });
  const readAll = useMutation({
    mutationFn: () => api('POST', `/v1/stores/${id}/notifications/read-all`),
    onSuccess: () => {
      toast.push('All notifications marked as read.');
      void qc.invalidateQueries({ queryKey: ['notifications', id] });
    },
    onError: (e: any) => toast.push(e?.message ?? 'Could not mark them read. Try again.', 'bad'),
  });
  const setKind = useMutation({
    mutationFn: (next: Record<string, boolean>) => api('PUT', `/v1/stores/${id}/notification-prefs`, { prefs: next }),
    onSuccess: () => { void qc.invalidateQueries({ queryKey: ['notification-prefs', id] }); },
    onError: (e: any) => toast.push(e?.message ?? 'Could not save that. Try again.', 'bad'),
  });

  const shown = useMemo(() => (tab === 'unread' ? notes.filter((n) => !n.read_at) : notes), [notes, tab]);

  const groups = useMemo(() => {
    const out: { day: string; rows: Note[] }[] = [];
    for (const n of shown) {
      const day = dayName(n.created_at);
      const last = out[out.length - 1];
      if (last && last.day === day) last.rows.push(n);
      else out.push({ day, rows: [n] });
    }
    return out;
  }, [shown]);

  const open = (n: Note) => {
    if (!n.read_at) readOne.mutate(n);
    const to = noteLink(n);
    if (to) nav(to);
  };

  const toggle = (kind: string, on: boolean) => {
    const next: Record<string, boolean> = {};
    for (const k of KINDS) next[k] = k === kind ? on : !off.includes(k);
    setKind.mutate(next);
  };

  return (
    <div>
      <PageHead
        title="Notifications"
        subtitle={unread ? `${unread} unread` : 'You are all caught up.'}
        actions={
          <>
            <Button size="sm" variant="secondary" onClick={() => void refetch()} loading={isFetching}><RefreshCw size={13} /> Refresh</Button>
            <Button size="sm" variant="secondary" disabled={!unread || readAll.isPending} loading={readAll.isPending} onClick={() => readAll.mutate()}>
              <CheckCheck size={13} /> Mark all read
            </Button>
          </>
        }
      />

      <div className="mb-3 flex items-center justify-between gap-2">
        <Segmented value={tab} onChange={setTab} options={[{ value: 'all', label: `All${notes.length ? ` (${notes.length})` : ''}` }, { value: 'unread', label: `Unread${unread ? ` (${unread})` : ''}` }]} />
      </div>

      {isLoading ? (
        <div className="rounded-card bg-surface shadow-card ring-1 ring-line"><LoadingRows rows={5} /></div>
      ) : isError ? (
        <div className="rounded-card bg-surface shadow-card ring-1 ring-line">
          <Empty icon={<AlertCircle size={20} />} title="Could not load your notifications" body="Nothing is lost. Try again in a moment."
            action={<Button size="sm" onClick={() => void refetch()}>Try again</Button>} />
        </div>
      ) : !shown.length ? (
        <div className="rounded-card bg-surface shadow-card ring-1 ring-line">
          <Empty icon={<Bell size={20} />} title={tab === 'unread' ? 'Nothing unread' : 'Nothing yet'}
            body={tab === 'unread' ? 'Every notification has been read.' : 'New orders, low stock and returns show up here as they happen.'} />
        </div>
      ) : (
        <div className="space-y-4">
          {groups.map((g) => (
            <div key={g.day}>
              <p className="mb-1.5 px-1 text-2xs font-semibold uppercase tracking-[.08em] text-mut">{g.day}</p>
              <div className="overflow-hidden rounded-card bg-surface shadow-card ring-1 ring-line">
                {g.rows.map((n, i) => {
                  const Icon = ICON[n.kind] ?? Bell;
                  const to = noteLink(n);
                  const unreadRow = !n.read_at;
                  return (
                    <button key={n.id} onClick={() => open(n)}
                      className={`flex w-full items-start gap-3 px-3 py-3 text-left transition-colors hover:bg-surface2 ${i ? 'border-t border-line' : ''} ${unreadRow ? 'bg-white' : ''}`}>
                      <span className={`mt-0.5 flex h-9 w-9 shrink-0 items-center justify-center rounded-lg ${unreadRow ? 'bg-ink text-white' : 'bg-surface2 text-ink2'}`}>
                        <Icon size={15} />
                      </span>
                      <span className="min-w-0 flex-1">
                        <span className="flex items-center gap-2">
                          <span className={`truncate text-sm ${unreadRow ? 'font-semibold text-ink' : 'font-medium text-ink2'}`}>{n.title}</span>
                          {unreadRow && <span className="h-1.5 w-1.5 shrink-0 rounded-full bg-pri" />}
                        </span>
                        {n.body && <span className="mt-0.5 block truncate text-xs text-ink2">{prettyBody(n.body)}</span>}
                      </span>
                      <span className="flex shrink-0 items-center gap-2 pt-0.5">
                        <span className="text-2xs text-mut">{when(n.created_at)}</span>
                        {to && <span className="text-2xs font-semibold text-mut">Open</span>}
                      </span>
                    </button>
                  );
                })}
              </div>
            </div>
          ))}
        </div>
      )}

      <Card className="mt-5">
        <CardHead title="What reaches you" subtitle="Turn a kind off and it stops arriving on this shop. Everything else keeps coming." />
        <div className="divide-y divide-line">
          {KINDS.map((k) => (
            <div key={k} className="flex items-center justify-between gap-3 py-2.5">
              <div className="min-w-0">
                <p className="text-sm font-medium text-ink">{KIND_LABEL[k]}</p>
                <p className="text-2xs text-mut">{KIND_ONE[k]}</p>
              </div>
              <Switch checked={!off.includes(k)} onCheckedChange={(v) => toggle(k, v)} label={KIND_LABEL[k]} />
            </div>
          ))}
        </div>
        {prefsQ.isError && <p className="mt-2 text-2xs text-bad">Could not load these settings. Reload the page to try again.</p>}
        <p className="mt-3 flex items-center gap-1.5 text-2xs text-mut"><Badge tone="muted">Note</Badge> These are the shop's own alerts. Nothing here messages a buyer.</p>
      </Card>
    </div>
  );
}
