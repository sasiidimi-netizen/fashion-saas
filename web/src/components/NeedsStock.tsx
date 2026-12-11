import { useState } from 'react';
import { useQueryClient } from '@tanstack/react-query';
import { AlertTriangle, ChevronDown, Minus, Plus } from 'lucide-react';
import { api } from '../lib/api';
import { useStore } from '../lib/store';
import { inr } from '../lib/format';
import { sizeOrderOf, type StockIssue } from '../lib/stock';
import { Badge, Button, Card, Thumb, useToast, cx } from './ui';
import { isDemoSession, DEMO_OFF } from '../lib/demo';

/**
 * The rows a seller acts on: what is out, what has sizes gone, what is running low,
 * each with a restock panel that sets the count and saves it. Mirrors the phone app's
 * stock rows, on the page where the products are.
 */
export default function NeedsStock({ issues }: { issues: StockIssue[] }) {
  const { store } = useStore();
  const qc = useQueryClient();
  const toast = useToast();
  const [collapsed, setCollapsed] = useState(false);
  const [open, setOpen] = useState<string | null>(null);
  const [draft, setDraft] = useState<Record<string, number>>({});
  const [busy, setBusy] = useState(false);
  const demo = isDemoSession();

  const outs = issues.filter((i) => i.kind !== 'low').length;
  const lows = issues.length - outs;
  const sub = [outs ? `${outs} sold out` : '', lows ? `${lows} running low` : '', demo ? 'read-only demo' : ''].filter(Boolean).join(' · ');

  function openPanel(i: StockIssue) {
    if (open === i.p.id) { setOpen(null); return; }
    const next: Record<string, number> = {};
    if (i.sizeTracked) for (const s of sizeOrderOf(i.p)) next[s] = i.p.size_stock?.[s] ?? 0;
    else next.total = i.p.stock ?? 0;
    setDraft(next);
    setOpen(i.p.id);
  }

  const bump = (key: string, by: number) => setDraft((d) => ({ ...d, [key]: Math.max(0, (d[key] ?? 0) + by) }));

  async function save(i: StockIssue) {
    if (!store) return;
    setBusy(true);
    try {
      const body = i.sizeTracked
        ? { size_stock: Object.fromEntries(sizeOrderOf(i.p).map((s) => [s, draft[s] ?? 0])) }
        : { stock: draft.total ?? 0 };
      await api('PATCH', `/v1/stores/${store.id}/lite/products/${i.p.id}`, body);
      toast.push('Stock updated', 'ok');
      setOpen(null);
      void qc.invalidateQueries({ queryKey: ['products'] });
      void qc.invalidateQueries({ queryKey: ['dashboard'] });
      void qc.invalidateQueries({ queryKey: ['lite'] });
    } catch (e: any) {
      toast.push(e?.message || 'Could not save the stock. Try again.', 'bad');
    } finally {
      setBusy(false);
    }
  }

  const stepper = (key: string, count: number, label?: string) => (
    <div className={cx('flex items-center rounded-btn bg-surface ring-1 ring-line', label ? 'justify-between gap-1 px-1.5 py-1' : 'w-[124px] justify-between px-1 py-1', count === 0 && 'ring-bad/30 bg-badSoft/40')}>
      {label && <span className={cx('pl-1 text-2xs font-semibold', count === 0 ? 'text-bad' : 'text-ink2')}>{label}</span>}
      <div className={cx('flex items-center', label && 'ml-auto')}>
        <button type="button" aria-label={`One less${label ? ' ' + label : ''}`} onClick={() => bump(key, -1)}
          className="flex h-6 w-6 items-center justify-center rounded-btn text-ink2 transition-colors hover:bg-black/[.06] disabled:opacity-30" disabled={count === 0}>
          <Minus size={12} />
        </button>
        <input inputMode="numeric" aria-label={`${label ?? 'Stock'} in stock`} value={count}
          onChange={(e) => setDraft((d) => ({ ...d, [key]: Math.max(0, Number(e.target.value.replace(/\D/g, '') || 0)) }))}
          className="tnum w-7 bg-transparent text-center text-xs font-semibold text-ink focus:outline-none" />
        <button type="button" aria-label={`One more${label ? ' ' + label : ''}`} onClick={() => bump(key, 1)}
          className="flex h-6 w-6 items-center justify-center rounded-btn text-ink2 transition-colors hover:bg-black/[.06]">
          <Plus size={12} />
        </button>
      </div>
    </div>
  );

  return (
    <Card pad={false} className="mb-3 overflow-hidden">
      <button type="button" onClick={() => setCollapsed((c) => !c)} className="flex w-full items-center gap-3 p-3.5 text-left transition-colors hover:bg-surface2/60 sm:p-4">
        <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-warnSoft text-warn"><AlertTriangle size={17} /></span>
        <span className="min-w-0 flex-1">
          <span className="block text-sm font-semibold text-ink">Needs stock</span>
          <span className="block text-2xs text-mut">{sub}</span>
        </span>
        <Badge tone="warn">{issues.length}</Badge>
        <ChevronDown size={15} className={cx('shrink-0 text-mut transition-transform', collapsed && '-rotate-90')} />
      </button>

      {!collapsed && (
        <div className="divide-y divide-line2 border-t border-line2">
          {issues.map((i) => {
            const sizes = i.sizeTracked ? sizeOrderOf(i.p) : [];
            const isOpen = open === i.p.id;
            return (
              <div key={i.p.id} className="px-3.5 py-3 sm:px-4">
                <div className="flex items-center gap-3">
                  <Thumb src={i.p.thumb_url} size={40} alt={i.p.title} />
                  <div className="min-w-0 flex-1">
                    <p className="truncate text-sm font-medium text-ink">{i.p.title}</p>
                    <p className="mt-0.5 truncate text-2xs text-mut">{i.summary} · {inr(i.p.price_paise)}</p>
                  </div>
                  <Badge tone={i.kind === 'low' ? 'warn' : 'bad'} className="max-[639px]:hidden">
                    {i.kind === 'out' ? 'Sold out' : i.kind === 'partial' ? 'Sizes gone' : 'Low'}
                  </Badge>
                  {!isOpen && (demo ? (
                    // The reason sits on the control itself: a greyed button with a tooltip says nothing on a phone.
                    <span className="inline-flex h-8 shrink-0 items-center rounded-btn bg-surface2 px-2.5 text-2xs font-semibold text-mut ring-1 ring-line">Off in demo</span>
                  ) : (
                    <Button size="sm" variant="secondary" onClick={() => openPanel(i)}>Restock</Button>
                  ))}
                </div>

                {isOpen && (
                  <div className="mt-3 rounded-btn bg-surface2/70 p-3 ring-1 ring-line">
                    <p className="text-2xs font-semibold text-ink2">{i.sizeTracked ? 'Pieces in stock, by size' : 'Pieces in stock'}</p>
                    {i.sizeTracked ? (
                      <div className="mt-2 grid grid-cols-3 gap-2 sm:grid-cols-6">
                        {sizes.map((s) => <div key={s}>{stepper(s, draft[s] ?? 0, s)}</div>)}
                      </div>
                    ) : (
                      <div className="mt-2">{stepper('total', draft.total ?? 0)}</div>
                    )}
                    <div className="mt-3 flex items-center gap-2">
                      <Button size="sm" variant="primary" loading={busy} onClick={() => void save(i)}>Save stock</Button>
                      <Button size="sm" variant="tertiary" onClick={() => setOpen(null)}>Cancel</Button>
                      <span className="ml-auto hidden text-2xs text-mut sm:block">Sets what you have now</span>
                    </div>
                  </div>
                )}
              </div>
            );
          })}
        </div>
      )}
    </Card>
  );
}
