import { createContext, useCallback, useContext, useEffect, useState, type ButtonHTMLAttributes, type InputHTMLAttributes, type ReactNode } from 'react';
import * as Dialog from '@radix-ui/react-dialog';
import * as Menu from '@radix-ui/react-dropdown-menu';
import { Check, Loader2, MoreHorizontal, X } from 'lucide-react';
import { label as statusLabel, tone, type Status } from '../lib/status';

export const cx = (...c: (string | false | null | undefined)[]) => c.filter(Boolean).join(' ');

type Variant = 'primary' | 'secondary' | 'ghost' | 'danger';
const variants: Record<Variant, string> = {
  primary: 'bg-ink text-white hover:bg-ink-2 disabled:bg-ink/30',
  secondary: 'bg-card text-ink border border-line hover:border-muted/40 hover:bg-paper',
  ghost: 'text-ink-2 hover:bg-ink/[.04]',
  danger: 'bg-danger text-white hover:bg-danger/90',
};
export function Button({ variant = 'secondary', size = 'md', busy, className, children, ...rest }: ButtonHTMLAttributes<HTMLButtonElement> & { variant?: Variant; size?: 'sm' | 'md'; busy?: boolean }) {
  return (
    <button {...rest} disabled={rest.disabled || busy}
      className={cx('inline-flex items-center justify-center gap-2 rounded-md font-medium transition-colors duration-100 disabled:cursor-not-allowed disabled:opacity-60',
        size === 'sm' ? 'h-8 px-3 text-[13px]' : 'h-9 px-3.5 text-sm', variants[variant], className)}>
      {busy && <Loader2 size={14} className="animate-spin" />}
      {children}
    </button>
  );
}
export function IconButton({ className, children, ...rest }: ButtonHTMLAttributes<HTMLButtonElement>) {
  return <button {...rest} className={cx('inline-flex h-8 w-8 items-center justify-center rounded-md text-ink-2 hover:bg-ink/[.05] hover:text-ink', className)}>{children}</button>;
}
export function Input({ className, ...rest }: InputHTMLAttributes<HTMLInputElement>) {
  return <input {...rest} className={cx('h-10 w-full rounded-md border border-line bg-card px-3 text-sm text-ink placeholder:text-muted/70 focus:border-accent/50 focus:outline-none focus:ring-2 focus:ring-accent/25 disabled:bg-paper', className)} />;
}
export function Field({ label, hint, error, children }: { label: string; hint?: string; error?: string; children: ReactNode }) {
  return (
    <label className="block">
      <span className="mb-1.5 block text-[13px] font-medium text-ink-2">{label}</span>
      {children}
      {error ? <span className="mt-1 block text-[12px] text-danger">{error}</span> : hint ? <span className="mt-1 block text-[12px] text-muted">{hint}</span> : null}
    </label>
  );
}
export function Card({ className, children }: { className?: string; children: ReactNode }) {
  return <section className={cx('rounded-lg border border-line bg-card', className)}>{children}</section>;
}
export function CardHead({ title, sub, right, tone: t }: { title: string; sub?: string; right?: ReactNode; tone?: 'accent' }) {
  return (
    <div className={cx('flex items-center justify-between gap-3 rounded-t-lg border-b border-line px-5 py-3.5', t === 'accent' && 'border-transparent bg-accent-soft')}>
      <div>
        <h2 className="text-[15px] font-semibold tracking-[-0.01em] text-ink">{title}</h2>
        {sub && <p className="mt-0.5 text-[12.5px] text-muted">{sub}</p>}
      </div>
      {right}
    </div>
  );
}
export function PageHeader({ title, sub, right }: { title: string; sub?: string; right?: ReactNode }) {
  return (
    <header className="mb-6 flex items-end justify-between gap-6 pt-6">
      <div>
        <h1 className="text-[28px] font-semibold leading-tight tracking-[-0.02em] text-ink">{title}</h1>
        {sub && <p className="mt-1 text-sm text-muted">{sub}</p>}
      </div>
      {right && <div className="flex shrink-0 items-center gap-2">{right}</div>}
    </header>
  );
}

const tones = {
  warn: 'bg-warn-soft text-warn', info: 'bg-info-soft text-info', success: 'bg-success-soft text-success',
  danger: 'bg-danger-soft text-danger', muted: 'bg-ink/[.05] text-muted',
};
export function Pill({ t = 'muted', children }: { t?: keyof typeof tones; children: ReactNode }) {
  return <span className={cx('inline-flex items-center gap-1.5 rounded-full px-2 py-0.5 text-[12px] font-medium', tones[t])}><span className="h-1.5 w-1.5 rounded-full bg-current opacity-80" />{children}</span>;
}
export function StatusPill({ status, method }: { status: Status; method?: string }) {
  return <Pill t={tone[status] as any}>{statusLabel(status, method)}</Pill>;
}
export function Tag({ children }: { children: ReactNode }) {
  return <span className="inline-flex items-center rounded border border-line bg-paper px-1.5 py-0.5 text-[11px] font-medium uppercase tracking-wide text-muted">{children}</span>;
}

export function Skeleton({ className }: { className?: string }) { return <div className={cx('skel', className)} />; }
export function RowsSkeleton({ rows = 5 }: { rows?: number }) {
  return <div className="divide-y divide-line">{Array.from({ length: rows }).map((_, i) => (
    <div key={i} className="flex h-14 items-center gap-4 px-5"><Skeleton className="h-4 w-16" /><Skeleton className="h-4 flex-1" /><Skeleton className="h-4 w-20" /></div>
  ))}</div>;
}
export function Empty({ icon, title, line, action }: { icon?: ReactNode; title: string; line?: string; action?: ReactNode }) {
  return (
    <div className="flex flex-col items-center justify-center px-6 py-16 text-center">
      {icon && <div className="mb-3 flex h-11 w-11 items-center justify-center rounded-full bg-paper text-muted">{icon}</div>}
      <p className="text-[15px] font-medium text-ink">{title}</p>
      {line && <p className="mt-1 max-w-sm text-[13px] text-muted">{line}</p>}
      {action && <div className="mt-4">{action}</div>}
    </div>
  );
}
export function ErrorState({ message, retry }: { message: string; retry?: () => void }) {
  return <Empty title={message} action={retry ? <Button size="sm" onClick={retry}>Retry</Button> : undefined} />;
}

type Toast = { id: number; text: string; tone?: 'success' | 'danger' };
const ToastCtx = createContext<(text: string, tone?: 'success' | 'danger') => void>(() => {});
export const useToast = () => useContext(ToastCtx);
export function ToastHost({ children }: { children: ReactNode }) {
  const [items, setItems] = useState<Toast[]>([]);
  const push = useCallback((text: string, t?: 'success' | 'danger') => {
    const id = Date.now() + Math.random();
    setItems((x) => [...x, { id, text, tone: t }]);
    setTimeout(() => setItems((x) => x.filter((i) => i.id !== id)), 4000);
  }, []);
  return (
    <ToastCtx.Provider value={push}>
      {children}
      <div className="pointer-events-none fixed bottom-6 left-1/2 z-50 flex -translate-x-1/2 flex-col items-center gap-2">
        {items.map((t) => (
          <div key={t.id} className={cx('pointer-events-auto flex items-center gap-2 rounded-md px-3.5 py-2.5 text-[13px] shadow-pop',
            t.tone === 'danger' ? 'bg-danger text-white' : 'bg-ink text-white')}>
            {t.tone === 'success' && <Check size={14} />}{t.text}
          </div>
        ))}
      </div>
    </ToastCtx.Provider>
  );
}

export function Modal({ open, onOpenChange, title, children, footer }: { open: boolean; onOpenChange: (v: boolean) => void; title: string; children: ReactNode; footer?: ReactNode }) {
  return (
    <Dialog.Root open={open} onOpenChange={onOpenChange}>
      <Dialog.Portal>
        <Dialog.Overlay className="fixed inset-0 z-40 bg-ink/25 backdrop-blur-[1px]" />
        <Dialog.Content className="fixed left-1/2 top-1/2 z-50 w-[min(560px,calc(100vw-32px))] -translate-x-1/2 -translate-y-1/2 rounded-xl border border-line bg-card p-6 shadow-pop">
          <div className="mb-3 flex items-start justify-between gap-4">
            <Dialog.Title className="text-[17px] font-semibold tracking-[-0.01em]">{title}</Dialog.Title>
            <Dialog.Close asChild><IconButton aria-label="Close"><X size={16} /></IconButton></Dialog.Close>
          </div>
          <div className="text-[13.5px] leading-relaxed text-ink-2">{children}</div>
          {footer && <div className="mt-6 flex justify-end gap-2">{footer}</div>}
        </Dialog.Content>
      </Dialog.Portal>
    </Dialog.Root>
  );
}

export function RowMenu({ items }: { items: { label: string; onSelect?: () => void; danger?: boolean; disabled?: boolean }[] }) {
  return (
    <Menu.Root>
      <Menu.Trigger asChild><IconButton aria-label="More actions" onClick={(e) => e.stopPropagation()}><MoreHorizontal size={16} /></IconButton></Menu.Trigger>
      <Menu.Portal>
        <Menu.Content align="end" className="z-50 min-w-[190px] rounded-lg border border-line bg-card p-1 shadow-pop">
          {items.map((it) => (
            <Menu.Item key={it.label} disabled={it.disabled} onSelect={(e) => { e.preventDefault(); it.onSelect?.(); }}
              className={cx('cursor-pointer rounded px-2.5 py-1.5 text-[13px] outline-none data-[disabled]:opacity-40',
                it.danger ? 'text-danger data-[highlighted]:bg-danger-soft' : 'text-ink-2 data-[highlighted]:bg-paper data-[highlighted]:text-ink')}>
              {it.label}
            </Menu.Item>
          ))}
        </Menu.Content>
      </Menu.Portal>
    </Menu.Root>
  );
}

export function useDocTitle(parts: (string | undefined | null)[]) {
  useEffect(() => {
    document.title = parts.filter(Boolean).join(' · ') + ' · Shopmate';
  }, [parts.join('|')]);
}
