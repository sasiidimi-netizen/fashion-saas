import { useEffect, useRef, useState, type ReactNode } from 'react';

export type StripTab = { id: string; label: string };

/// The one tab strip, ported from the app's `TabStrip` in simple_app/lib/controls.dart:
/// a row that scrolls sideways, the selected tab in a hairline grey pill in bold ink, the rest
/// plain. No counters, no icons. The strip only says which slice of the list you are looking at.
export function TabStrip({
  tabs,
  selected,
  onSelect,
  className = '',
  trailing,
}: {
  tabs: StripTab[];
  selected: string;
  onSelect: (id: string) => void;
  className?: string;
  trailing?: ReactNode;
}) {
  // A strip that runs past the edge should read as continuing, not as a tab sliced in half:
  // fade whichever side has more tabs beyond it. The mask follows the background, so it works
  // on any surface colour.
  const ref = useRef<HTMLDivElement>(null);
  const [edges, setEdges] = useState({ start: false, end: false });
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    const update = () => setEdges({
      start: el.scrollLeft > 2,
      end: el.scrollLeft + el.clientWidth < el.scrollWidth - 2,
    });
    update();
    el.addEventListener('scroll', update, { passive: true });
    const ro = new ResizeObserver(update);
    ro.observe(el);
    return () => { el.removeEventListener('scroll', update); ro.disconnect(); };
  }, [tabs.length]);
  const fade = 28;
  const mask = edges.start && edges.end
    ? `linear-gradient(to right, transparent 0, #000 ${fade}px, #000 calc(100% - ${fade}px), transparent 100%)`
    : edges.end
      ? `linear-gradient(to right, #000 calc(100% - ${fade}px), transparent 100%)`
      : edges.start
        ? `linear-gradient(to right, transparent 0, #000 ${fade}px)`
        : undefined;

  return (
    <div
      ref={ref}
      role="tablist"
      style={mask ? { maskImage: mask, WebkitMaskImage: mask } : undefined}
      className={'-mx-1 flex h-11 items-center gap-1 overflow-x-auto px-1 ' + className}
    >
      {tabs.map((t) => {
        const on = t.id === selected;
        return (
          <button
            key={t.id}
            type="button"
            role="tab"
            aria-selected={on}
            onClick={() => onSelect(t.id)}
            className={
              'shrink-0 whitespace-nowrap rounded-full px-[14px] py-[9px] text-[15px] tracking-[-0.1px] ' +
              'transition-colors ' +
              (on ? 'bg-line font-bold text-ink' : 'text-mut hover:text-ink')
            }
          >
            {t.label}
          </button>
        );
      })}
      {trailing}
    </div>
  );
}
