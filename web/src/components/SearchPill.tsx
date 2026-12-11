import type { ReactNode } from 'react';
import { Search, X } from 'lucide-react';

/// The one search field, ported from the app's `SearchField` in simple_app/lib/controls.dart:
/// a 46px white pill, a magnifier, one word. Every screen that narrows a list by typing uses it,
/// so the browser cannot drift into two looks.
export function SearchPill({
  value,
  onChange,
  placeholder = 'Search',
  className = '',
  onFocus,
  autoFocus,
  clearable = true,
  trailing,
  label,
}: {
  value: string;
  onChange: (v: string) => void;
  placeholder?: string;
  className?: string;
  onFocus?: () => void;
  autoFocus?: boolean;
  clearable?: boolean;
  trailing?: ReactNode;
  label?: string;
}) {
  return (
    <div
      className={
        'flex h-[46px] items-center gap-[10px] rounded-full border border-line bg-white pl-4 pr-4 ' +
        'shadow-[0_1px_2px_rgba(26,26,26,0.04)] transition-colors focus-within:border-mut ' +
        className
      }
    >
      <Search size={19} className="shrink-0 text-mut" aria-hidden />
      <input
        value={value}
        onChange={(e) => onChange(e.target.value)}
        onFocus={onFocus}
        autoFocus={autoFocus}
        placeholder={placeholder}
        aria-label={label ?? placeholder}
        className="w-full min-w-0 bg-transparent text-[15px] leading-[1.2] text-ink placeholder:text-mut focus:outline-none"
      />
      {clearable && value ? (
        <button
          type="button"
          onClick={() => onChange('')}
          title="Clear search"
          aria-label="Clear search"
          className="shrink-0 rounded-full p-0.5 text-mut transition-colors hover:bg-surface2 hover:text-ink"
        >
          <X size={14} />
        </button>
      ) : null}
      {trailing}
    </div>
  );
}
