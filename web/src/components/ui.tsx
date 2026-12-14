import {
  createContext, useCallback, useContext, useEffect, useRef, useState,
  type ButtonHTMLAttributes, type CSSProperties, type InputHTMLAttributes, type ReactNode,
  type TextareaHTMLAttributes, type SelectHTMLAttributes,
} from 'react';
import { Link, useNavigate } from 'react-router-dom';
import * as Dialog from '@radix-ui/react-dialog';
import * as SwitchPrim from '@radix-ui/react-switch';
import { Check, CloudOff, Copy, Loader2, X, Inbox } from 'lucide-react';

export const cx = (...c: (string | false | null | undefined)[]) => c.filter(Boolean).join(' ');

/** True below the 840px breakpoint, where the rail becomes a bottom bar and tables become cards. */
export function useNarrow() {
  const [narrow, setNarrow] = useState(() => typeof window !== 'undefined' && window.matchMedia('(max-width: 839px)').matches);
  useEffect(() => {
    const m = window.matchMedia('(max-width: 839px)');
    const on = () => setNarrow(m.matches);
    m.addEventListener('change', on);
    return () => m.removeEventListener('change', on);
  }, []);
  return narrow;
}

/* ---------------------------------------------------------------- buttons */

type Variant = 'primary' | 'secondary' | 'tertiary' | 'danger' | 'ghost';
type Size = 'sm' | 'md';

const base =
  'inline-flex items-center justify-center gap-2 font-semibold select-none whitespace-nowrap transition-[background,box-shadow,transform] duration-100 disabled:opacity-45 disabled:pointer-events-none';
const sizes: Record<Size, string> = { sm: 'h-8 px-3 text-xs rounded-btn', md: 'h-9 px-3.5 text-sm rounded-btn' };
const variants: Record<Variant, string> = {
  primary: 'bg-pri text-white shadow-card hover:bg-priHover active:translate-y-px',
  secondary: 'bg-white text-ink shadow-card ring-1 ring-inset ring-line hover:bg-surface2 active:translate-y-px',
  tertiary: 'bg-transparent text-ink2 hover:bg-black/[.06]',
  danger: 'bg-bad text-white hover:brightness-95 active:translate-y-px',
  ghost: 'bg-transparent text-ink hover:bg-black/[.05]',
};
export const btn = (v: Variant = 'secondary', s: Size = 'md', extra?: string) => cx(base, sizes[s], variants[v], extra);

export function Button({ variant = 'secondary', size = 'md', loading, className, children, ...p }: ButtonHTMLAttributes<HTMLButtonElement> & { variant?: Variant; size?: Size; loading?: boolean }) {
  return (
    <button {...p} disabled={p.disabled || loading} className={btn(variant, size, className)}>
      {loading && <Loader2 size={14} className="animate-spin" />}
      {children}
    </button>
  );
}

export function IconButton({ label, className, children, ...p }: ButtonHTMLAttributes<HTMLButtonElement> & { label: string }) {
  return (
    <button {...p} aria-label={label} title={label}
      className={cx('inline-flex h-8 w-8 items-center justify-center rounded-btn text-ink2 transition-colors hover:bg-black/[.06] hover:text-ink', className)}>
      {children}
    </button>
  );
}

export function Spinner({ size = 16 }: { size?: number }) { return <Loader2 size={size} className="animate-spin text-mut" />; }

/* ------------------------------------------------------------------ cards */

export function Card({ className, children, pad = true, id }: { className?: string; children: ReactNode; pad?: boolean; id?: string }) {
  return <section id={id} className={cx('rounded-card bg-surface ring-1 ring-line scroll-mt-20', pad && 'p-5', className)}>{children}</section>;
}

export function CardHead({ title, subtitle, action, className }: { title: ReactNode; subtitle?: ReactNode; action?: ReactNode; className?: string }) {
  return (
    // flex-wrap lets a wide action (a range switch, two buttons) drop under the title on a phone
    // instead of squeezing its labels onto two lines.
    <div className={cx('flex flex-wrap items-start justify-between gap-x-4 gap-y-2', className)}>
      <div className="min-w-0">
        <h2 className="text-lg font-semibold tracking-normal text-ink">{title}</h2>
        {subtitle && <p className="mt-0.5 text-xs text-ink2">{subtitle}</p>}
      </div>
      {action}
    </div>
  );
}

export function SectionLabel({ children, className }: { children: ReactNode; className?: string }) {
  return <p className={cx('text-2xs font-semibold uppercase tracking-[.06em] text-mut', className)}>{children}</p>;
}

/* ------------------------------------------------------------- page head */

export function PageHead({ title, subtitle, actions, back }: { title: ReactNode; subtitle?: ReactNode; actions?: ReactNode; back?: ReactNode }) {
  return (
    <div className="mb-5 flex flex-wrap items-end justify-between gap-4 max-[639px]:flex-col max-[639px]:items-stretch max-[639px]:gap-3">
      <div className="min-w-0">
        {back}
        <h1 className="text-2xl font-medium tracking-normal text-ink">{title}</h1>
        {subtitle && <p className="mt-1 text-sm text-ink2">{subtitle}</p>}
      </div>
      {actions && <div className="flex shrink-0 items-center gap-2 max-[639px]:w-full max-[639px]:justify-end max-[639px]:[&>*]:flex-none">{actions}</div>}
    </div>
  );
}

/* ----------------------------------------------------------------- badges */

type Tone = 'ok' | 'warn' | 'bad' | 'info' | 'muted' | 'dark';
const tones: Record<Tone, string> = {
  ok: 'bg-okSoft text-ok', warn: 'bg-warnSoft text-warn', bad: 'bg-badSoft text-bad',
  info: 'bg-infoSoft text-info', muted: 'bg-black/[.06] text-ink2', dark: 'bg-ink text-white',
};
export function Badge({ tone = 'muted', children, dot, className }: { tone?: Tone; children: ReactNode; dot?: boolean; className?: string }) {
  return (
    <span className={cx('inline-flex items-center gap-2 whitespace-nowrap rounded-full px-2 py-0.5 text-2xs font-semibold', tones[tone], className)}>
      {dot && <span className="h-1.5 w-1.5 rounded-full bg-current" />}
      {children}
    </span>
  );
}

/* ------------------------------------------------------------------- stat */

export function Stat({ label, value, hint, delta, icon }: { label: string; value: ReactNode; hint?: ReactNode; delta?: number | null; icon?: ReactNode }) {
  return (
    <div className="rounded-card bg-surface p-4 ring-1 ring-line">
      <div className="flex items-start justify-between gap-2">
        {/* two lines allowed, never an ellipsis: a clipped label reads as a bug at 1280 */}
        <p className="min-h-8 min-w-0 text-xs font-medium leading-4 text-ink2">{label}</p>
        {icon && <span className="mt-0.5 shrink-0 text-mut">{icon}</span>}
      </div>
      <p className="tnum mt-1 whitespace-nowrap text-xl font-semibold tracking-[-.01em] text-ink">{value}</p>
      <div className="flex min-h-4 items-center gap-2">
        {typeof delta === 'number' && (
          <span className={cx('text-2xs font-semibold', delta >= 0 ? 'text-ok' : 'text-bad')}>
            {delta >= 0 ? '▲' : '▼'} {Math.abs(delta)}%
          </span>
        )}
        {hint && <span className="text-2xs text-mut">{hint}</span>}
      </div>
    </div>
  );
}

/* ----------------------------------------------------------------- fields */

export function Field({ label, help, error, children, htmlFor, hint }: { label?: ReactNode; help?: ReactNode; error?: string | null; children: ReactNode; htmlFor?: string; hint?: ReactNode }) {
  return (
    <label htmlFor={htmlFor} className="block">
      {label && (
        <span className="mb-1.5 flex items-baseline justify-between gap-3">
          <span className="text-xs font-semibold text-ink">{label}</span>
          {hint && <span className="text-2xs text-mut">{hint}</span>}
        </span>
      )}
      {children}
      {error ? <span className="mt-1 block text-2xs font-medium text-bad">{error}</span>
        : help ? <span className="mt-1 block text-2xs text-mut">{help}</span> : null}
    </label>
  );
}

const fieldCls = (bad?: boolean, width = 'w-full') => cx(
  width, 'min-w-0 rounded-btn bg-white px-3 text-sm text-ink placeholder:text-mut transition-shadow',
  'ring-1 ring-inset focus:ring-2 focus:ring-inset focus:outline-none',
  bad ? 'ring-bad focus:ring-bad' : 'ring-line hover:ring-[#C9C9C9] focus:ring-ink',
);
// a caller that passes its own width class keeps it; otherwise fields fill the row
const widthOf = (className?: string) => (className && /(^|\s)(w-|max-w-|min-w-)/.test(className) ? '' : 'w-full');

export function Input({ className, bad, ...p }: InputHTMLAttributes<HTMLInputElement> & { bad?: boolean }) {
  return <input {...p} className={cx(fieldCls(bad, widthOf(className)), 'h-9', className)} />;
}
export function TextArea({ className, bad, ...p }: TextareaHTMLAttributes<HTMLTextAreaElement> & { bad?: boolean }) {
  return <textarea {...p} className={cx(fieldCls(bad, widthOf(className)), 'min-h-[88px] resize-y py-2 leading-relaxed', className)} />;
}
export function Select({ className, children, ...p }: SelectHTMLAttributes<HTMLSelectElement>) {
  return (
    <select {...p} className={cx(fieldCls(false, widthOf(className)), 'h-9 cursor-pointer appearance-none bg-[url("data:image/svg+xml;charset=utf-8,%3Csvg xmlns=\'http://www.w3.org/2000/svg\' width=\'12\' height=\'12\' viewBox=\'0 0 24 24\' fill=\'none\' stroke=\'%238A8A8A\' stroke-width=\'2.5\'%3E%3Cpath d=\'m6 9 6 6 6-6\'/%3E%3C/svg%3E")] bg-[right_10px_center] bg-no-repeat pr-8', className)}>
      {children}
    </select>
  );
}

export function Switch({ checked, onCheckedChange, label }: { checked: boolean; onCheckedChange: (v: boolean) => void; label?: string }) {
  return (
    <SwitchPrim.Root checked={checked} onCheckedChange={onCheckedChange} aria-label={label}
      className={cx('relative h-[22px] w-[38px] shrink-0 rounded-full transition-colors after:absolute after:-inset-y-[11px] after:-inset-x-[3px]', checked ? 'bg-pri' : 'bg-[#CCCCCC]')}>
      <SwitchPrim.Thumb className="block h-[18px] w-[18px] translate-x-0.5 rounded-full bg-white shadow transition-transform will-change-transform data-[state=checked]:translate-x-[18px]" />
    </SwitchPrim.Root>
  );
}

export function Segmented<T extends string>({ value, onChange, options, size = 'md' }: { value: T; onChange: (v: T) => void; options: { value: T; label: string }[]; size?: Size }) {
  return (
    <div className="inline-flex rounded-btn bg-black/[.06] p-0.5">
      {options.map((o) => (
        <button key={o.value} onClick={() => onChange(o.value)}
          className={cx('whitespace-nowrap rounded-lg font-semibold transition-all', size === 'sm' ? 'h-6 px-2 text-2xs' : 'h-8 px-2.5 text-xs',
            value === o.value ? 'bg-white text-ink shadow-[0_1px_2px_rgba(0,0,0,.12)]' : 'text-ink2 hover:text-ink')}>
          {o.label}
        </button>
      ))}
    </div>
  );
}

/* ------------------------------------------------------------------ table */

export function Table({ head, children, className }: { head: ReactNode; children: ReactNode; className?: string }) {
  return (
    <div className={cx('overflow-x-auto rounded-card bg-surface ring-1 ring-line', className)}>
      <table className="w-full border-collapse text-sm">
        <thead className="bg-surface2 text-left text-2xs font-semibold uppercase tracking-[.04em] text-mut">{head}</thead>
        <tbody className="divide-y divide-line2">{children}</tbody>
      </table>
    </div>
  );
}
export const Th = ({ children, className }: { children?: ReactNode; className?: string }) => <th className={cx('px-3 py-2.5 font-semibold xl:px-4', className)}>{children}</th>;
export const Td = ({ children, className }: { children?: ReactNode; className?: string }) => <td className={cx('px-3 py-3 align-middle text-ink xl:px-4', className)}>{children}</td>;

export function Row({ to, children, className, label }: { to?: string; children: ReactNode; className?: string; label?: string }) {
  const nav = useNavigate();
  const cls = cx('transition-colors hover:bg-surface2 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-inset focus-visible:ring-ink', to && 'cursor-pointer', className);
  if (!to) return <tr className={cls}>{children}</tr>;
  // A row that navigates on click has to be reachable from the keyboard too: it is a link that
  // happens to be drawn as a table row, so it carries the role, the tab stop and Enter.
  return (
    <tr className={cls} tabIndex={0} role="link" aria-label={label}
      onClick={(e) => { if ((e.target as HTMLElement).closest('a,button')) return; nav(to); }}
      onKeyDown={(e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); nav(to); } }}>
      {children}
    </tr>
  );
}

/* ------------------------------------------------------------ empty / load */

export function Empty({ title, body, action, icon }: { title: string; body?: string; action?: ReactNode; icon?: ReactNode }) {
  return (
    <div className="flex flex-col items-center justify-center px-6 py-14 text-center">
      <div className="mb-3 flex h-11 w-11 items-center justify-center rounded-full bg-black/[.05] text-mut">{icon ?? <Inbox size={20} />}</div>
      <p className="text-sm font-semibold text-ink">{title}</p>
      {body && <p className="mt-1 max-w-sm text-xs text-ink2">{body}</p>}
      {action && <div className="mt-4">{action}</div>}
    </div>
  );
}

/** A request that failed is not an empty shop: say what happened and give one way forward. */
export function ErrorState({ title = 'That did not load', body = 'The shop did not answer. Nothing is lost.', onRetry, busy }: { title?: string; body?: string; onRetry?: () => void; busy?: boolean }) {
  return (
    <div className="flex flex-col items-center justify-center px-6 py-14 text-center">
      <div className="mb-3 flex h-11 w-11 items-center justify-center rounded-full bg-badSoft text-bad"><CloudOff size={20} /></div>
      <p className="text-sm font-semibold text-ink">{title}</p>
      <p className="mt-1 max-w-sm text-xs text-ink2">{body}</p>
      {onRetry && <Button size="sm" className="mt-4" loading={busy} onClick={onRetry}>Try again</Button>}
    </div>
  );
}

export function Skeleton({ className, style }: { className?: string; style?: CSSProperties }) { return <div className={cx('skel', className)} style={style} />; }

export function LoadingRows({ rows = 5 }: { rows?: number }) {
  return (
    <div className="divide-y divide-line2">
      {Array.from({ length: rows }).map((_, i) => (
        <div key={i} className="flex items-center gap-4 px-4 py-3.5">
          <Skeleton className="h-9 w-9 rounded-lg" />
          <Skeleton className="h-3 w-40" />
          <Skeleton className="ml-auto h-3 w-20" />
        </div>
      ))}
    </div>
  );
}

/* ------------------------------------------------------------------ modal */

export function Modal({ open, onOpenChange, title, description, children, footer, width = 'max-w-md' }: {
  open: boolean; onOpenChange: (v: boolean) => void; title: string; description?: string; children?: ReactNode; footer?: ReactNode; width?: string;
}) {
  return (
    <Dialog.Root open={open} onOpenChange={onOpenChange}>
      <Dialog.Portal>
        <Dialog.Overlay className="fixed inset-0 z-40 bg-[#1A1A1A]/35 backdrop-blur-[1px]" />
        <Dialog.Content className={cx('pop-in fixed z-50 w-[calc(100vw-32px)] rounded-sheet bg-white p-5 shadow-pop',
          // phones get a bottom sheet: full width, rises from the bottom, scrolls inside
          // Centred with margins, not with a transform: the pop-in animation ends on `transform: none`, which
          // cancelled the translate and left every desktop dialog hanging from the middle of the screen and
          // running off the bottom. A tall dialog scrolls inside the window instead.
          'inset-0 m-auto h-fit max-h-[calc(100vh-32px)] overflow-y-auto',
          'max-[839px]:inset-x-0 max-[839px]:bottom-0 max-[839px]:top-auto max-[839px]:left-0 max-[839px]:w-full max-[839px]:max-h-[88vh] max-[839px]:translate-x-0 max-[839px]:translate-y-0 max-[839px]:overflow-y-auto max-[839px]:rounded-b-none max-[839px]:px-4 max-[839px]:pb-[calc(16px+env(safe-area-inset-bottom))]',
          width)}>
          <div className="flex items-start justify-between gap-4">
            <div>
              <Dialog.Title className="text-base font-semibold text-ink">{title}</Dialog.Title>
              {description && <Dialog.Description className="mt-1 text-xs text-ink2">{description}</Dialog.Description>}
            </div>
            <Dialog.Close asChild><IconButton label="Close"><X size={16} /></IconButton></Dialog.Close>
          </div>
          {children && <div className="mt-4">{children}</div>}
          {footer && <div className="mt-5 flex justify-end gap-2">{footer}</div>}
        </Dialog.Content>
      </Dialog.Portal>
    </Dialog.Root>
  );
}

/* ------------------------------------------------------------------ toast */

type Toast = { id: number; text: string; tone: 'ok' | 'bad' };
const ToastCtx = createContext<{ push: (text: string, tone?: 'ok' | 'bad') => void }>({ push: () => {} });
export const useToast = () => useContext(ToastCtx);

export function ToastHost({ children }: { children: ReactNode }) {
  const [items, setItems] = useState<Toast[]>([]);
  const seq = useRef(0);
  const push = useCallback((text: string, tone: 'ok' | 'bad' = 'ok') => {
    const id = ++seq.current;
    setItems((x) => [...x, { id, text, tone }]);
    setTimeout(() => setItems((x) => x.filter((i) => i.id !== id)), 3600);
  }, []);
  return (
    <ToastCtx.Provider value={{ push }}>
      {children}
      <div role="status" aria-live="polite" className="pointer-events-none fixed bottom-5 left-1/2 z-[60] flex -translate-x-1/2 flex-col items-center gap-2">
        {items.map((i) => (
          <div key={i.id} className={cx('pop-in flex items-center gap-2 rounded-btn px-3.5 py-2 text-xs font-semibold text-white shadow-pop', i.tone === 'ok' ? 'bg-ink' : 'bg-bad')}>
            {i.tone === 'ok' && <Check size={14} />} {i.text}
          </div>
        ))}
      </div>
    </ToastCtx.Provider>
  );
}

/* ------------------------------------------------------------------- misc */

export function CopyField({ value, label }: { value: string; label?: string }) {
  const [done, setDone] = useState(false);
  const copy = async () => {
    try { await navigator.clipboard.writeText(value); setDone(true); setTimeout(() => setDone(false), 1500); } catch { /* ignore */ }
  };
  return (
    <div className="flex items-center gap-2">
      <div className="flex h-9 min-w-0 flex-1 items-center rounded-btn bg-surface2 px-3 text-sm text-ink2 ring-1 ring-inset ring-line">
        <span className="truncate">{value}</span>
      </div>
      <Button size="sm" onClick={copy} aria-label={label ?? 'Copy'}>{done ? <Check size={13} /> : <Copy size={13} />}{done ? 'Copied' : 'Copy'}</Button>
    </div>
  );
}

export function Tabs({ items }: { items: { to: string; label: string; count?: number; active: boolean }[] }) {
  // One capsule that travels between tabs, 220ms ease-out quad: the phone app's pill, measured
  // off the reference recording. The old strip drew a 2px underline per tab, so during a switch
  // two marks were on screen at once and neither was the selection.
  const ref = useRef<HTMLDivElement>(null);
  const [fade, setFade] = useState<'none' | 'right' | 'left' | 'both'>('none');
  const [pill, setPill] = useState<{ l: number; w: number } | null>(null);
  const [ready, setReady] = useState(false);
  const sig = items.map((i) => (i.active ? '1' : '0') + i.label).join('|');
  const measure = useCallback(() => {
    const el = ref.current;
    if (!el) return;
    const node = el.querySelector<HTMLElement>('[data-active="1"]');
    setPill(node ? { l: node.offsetLeft, w: node.offsetWidth } : null);
    const over = el.scrollWidth - el.clientWidth;
    if (over <= 2) { setFade('none'); return; }
    const left = el.scrollLeft > 2;
    const right = el.scrollLeft < over - 2;
    setFade(left && right ? 'both' : right ? 'right' : left ? 'left' : 'none');
  }, []);
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    measure();
    const raf = requestAnimationFrame(() => setReady(true));
    el.addEventListener('scroll', measure, { passive: true });
    const ro = new ResizeObserver(measure);
    ro.observe(el);
    void document.fonts?.ready.then(measure).catch(() => {});
    return () => { cancelAnimationFrame(raf); el.removeEventListener('scroll', measure); ro.disconnect(); };
  }, [measure, sig]);
  const narrow = useNarrow();
  const nav = useNavigate();
  // Below 840 the seven status tabs do not fit one row, so narrow screens get one status picker
  // instead: same destinations, one row, nothing clipped.
  if (narrow) {
    const active = items.find((t) => t.active) ?? items[0];
    return (
      <Select value={active.to} onChange={(e) => nav(e.target.value)} aria-label="Filter by status">
        {items.map((t) => (
          <option key={t.to} value={t.to}>{t.label}{typeof t.count === 'number' ? ` (${t.count})` : ''}</option>
        ))}
      </Select>
    );
  }
  const fadeCls = fade === 'right' ? '[mask-image:linear-gradient(to_right,black_calc(100%_-_28px),transparent)]'
    : fade === 'left' ? '[mask-image:linear-gradient(to_left,black_calc(100%_-_28px),transparent)]'
    : fade === 'both' ? '[mask-image:linear-gradient(to_right,transparent,black_28px,black_calc(100%_-_28px),transparent)]'
    : '';
  return (
    <div ref={ref} className={cx('relative flex gap-1 overflow-x-auto py-0.5 [scrollbar-width:none] [&::-webkit-scrollbar]:hidden', fadeCls)}>
      {pill && (
        <span aria-hidden className="pointer-events-none absolute top-0.5 h-8 rounded-full bg-ink"
          style={{
            left: pill.l, width: pill.w,
            transition: ready ? 'left 220ms cubic-bezier(.25,.46,.45,.94), width 220ms cubic-bezier(.25,.46,.45,.94)' : 'none',
          }} />
      )}
      {items.map((t) => (
        <Link key={t.to} to={t.to} data-active={t.active ? '1' : '0'}
          aria-current={t.active ? 'page' : undefined}
          className={cx('relative z-10 flex h-9 shrink-0 items-center gap-2 rounded-full px-3.5 text-sm font-semibold max-[839px]:px-2.5',
            t.active ? 'text-white' : 'text-ink2 hover:bg-black/[.05] hover:text-ink')}>
          {t.label}
          {typeof t.count === 'number' && (
            <span className={cx('tnum rounded-full px-1.5 py-px text-2xs', t.active ? 'bg-white/20 text-white' : 'bg-black/[.06] text-ink2')}>{t.count}</span>
          )}
        </Link>
      ))}
    </div>
  );
}

// The media route serves the original: a 1200px photo for a 40px row. Decode it once at the size
// it is drawn, cache the small copy, and hand back the original if anything about that fails.
const smallCache = new Map<string, string>();
export function useSmallSrc(src: string | null | undefined, drawPx: number) {
  const want = Math.max(32, Math.round(drawPx * (typeof devicePixelRatio === 'number' ? Math.min(2, devicePixelRatio) : 1)));
  const [out, setOut] = useState<string | null>(null);
  useEffect(() => {
    if (!src) { setOut(null); return; }
    const key = `${want}:${src}`;
    const hit = smallCache.get(key);
    if (hit) { setOut(hit); return; }
    let dead = false;
    void (async () => {
      try {
        const r = await fetch(src, { mode: 'cors', cache: 'force-cache' });
        if (!r.ok) throw new Error('fetch');
        const blob = await r.blob();
        const bmp = await createImageBitmap(blob, { resizeWidth: want, resizeQuality: 'high' } as ImageBitmapOptions);
        const c = document.createElement('canvas');
        c.width = bmp.width; c.height = bmp.height;
        const ctx = c.getContext('2d');
        if (!ctx) throw new Error('ctx');
        ctx.drawImage(bmp, 0, 0);
        bmp.close?.();
        const small = await new Promise<Blob | null>((res) => c.toBlob(res, 'image/jpeg', 0.84));
        if (!small) throw new Error('blob');
        const url = URL.createObjectURL(small);
        smallCache.set(key, url);
        if (!dead) setOut(url);
      } catch { if (!dead) setOut(src); }
    })();
    return () => { dead = true; };
  }, [src, want]);
  return out;
}

export function Thumb({ src, size = 40, alt = '', rounded = 'rounded-lg' }: { src?: string | null; size?: number; alt?: string; rounded?: string }) {
  const [bad, setBad] = useState(false);
  const small = useSmallSrc(src, size);
  useEffect(() => setBad(false), [src]);
  if (!src || bad) return <div className={cx('flex items-center justify-center bg-surface2 text-mut ring-1 ring-inset ring-line', rounded)} style={{ width: size, height: size }}><Inbox size={Math.max(12, size / 3)} /></div>;
  return <img src={small ?? src} alt={alt} onError={() => setBad(true)} loading="lazy" decoding="async" className={cx('object-cover ring-1 ring-inset ring-line', rounded)} style={{ width: size, height: size }} />;
}
