import { cx } from './ui';

/**
 * The one shape for "this control is off in the demo": a quiet chip that says why,
 * never a greyed or dead-looking button. Same chip on Products and Orders.
 */
export function DemoChip({ size = 'md', className }: { size?: 'sm' | 'md'; className?: string }) {
  return (
    <span className={cx(
      'inline-flex shrink-0 items-center rounded-btn bg-surface2 px-2 text-2xs font-semibold text-mut ring-1 ring-line',
      size === 'md' ? 'h-8 px-2.5' : 'h-6',
      className,
    )}>Off in demo</span>
  );
}
