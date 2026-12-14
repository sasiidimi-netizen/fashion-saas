import { useEffect, useId, useRef, useState } from 'react';

export interface Point { label: string; value: number }

/** Sales area chart: honest straight segments, y labels, hover readout. */
export function AreaChart({ data, height = 200, format, className }: { data: Point[]; height?: number; format: (v: number) => string; className?: string }) {
  const id = useId().replace(/:/g, '');
  const [hover, setHover] = useState<number | null>(null);
  // Measure the container so one viewBox unit is one CSS pixel. The svg used to be a fixed
  // 760-unit box scaled to fit, which shrank 9px axis type to about 4px on a phone.
  const wrap = useRef<HTMLDivElement>(null);
  const [cw, setCw] = useState(0);
  useEffect(() => {
    const el = wrap.current;
    if (!el) return;
    setCw(el.clientWidth);
    const ro = new ResizeObserver(() => setCw(el.clientWidth));
    ro.observe(el);
    return () => ro.disconnect();
  }, []);
  const W = Math.max(280, cw || 760), H = height, padL = 68, padR = 10, padT = 14, padB = 30;
  const peak = Math.max(0, ...data.map((d) => d.value));
  const max = peak || 1;
  const plotW = W - padL - padR, plotH = H - padT - padB;
  const x = (i: number) => padL + (data.length > 1 ? (i / (data.length - 1)) * plotW : plotW / 2);
  const y = (v: number) => padT + (1 - v / max) * plotH;

  if (!data.length) return <div className="flex h-[180px] items-center justify-center text-xs text-mut">No data for this range</div>;

  const line = data.map((d, i) => `${i ? 'L' : 'M'} ${x(i).toFixed(1)} ${y(d.value).toFixed(1)}`).join(' ');
  const area = `${line} L ${x(data.length - 1).toFixed(1)} ${y(0)} L ${x(0).toFixed(1)} ${y(0)} Z`;
  // with no sales at all, one flat ₹0 label beats a ₹0.01 tick from rounding
  const ticks = peak ? [0, 0.5, 1].map((f) => Math.round(max * f)) : [0];
  // Which x labels get drawn, decided in pixels rather than by "every Nth point". Walking from the
  // last point leftwards and keeping a label only when it clears the previous one by 72px means the
  // last label can never be drawn on top of its neighbour, whatever the width or the range is.
  const labelIdx: number[] = [];
  for (let i = data.length - 1; i >= 0; i--) {
    if (!labelIdx.length || x(labelIdx[labelIdx.length - 1]) - x(i) >= 72) labelIdx.push(i);
  }
  labelIdx.reverse();

  return (
    <div className={className} ref={wrap}>
      <div className="relative">
        <svg viewBox={`0 0 ${W} ${H}`} width="100%" height={H} role="img" aria-label="Sales over time"
          onMouseLeave={() => setHover(null)}
          onMouseMove={(e) => {
            const r = (e.currentTarget as SVGSVGElement).getBoundingClientRect();
            const rel = ((e.clientX - r.left) / r.width) * W;
            const i = Math.round(((rel - padL) / plotW) * (data.length - 1));
            setHover(Math.max(0, Math.min(data.length - 1, i)));
          }}>
          <defs>
            <linearGradient id={`g${id}`} x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#0D0D0D" stopOpacity="0.10" />
              <stop offset="100%" stopColor="#0D0D0D" stopOpacity="0.01" />
            </linearGradient>
          </defs>
          {ticks.map((t, i) => (
            <g key={i}>
              <line x1={padL} x2={W - padR} y1={y(t)} y2={y(t)} stroke="#E8E8E8" strokeWidth={1} />
              <text x={padL - 10} y={y(t) + 4} textAnchor="end" fontSize={11} fill="#5E5E5E" style={{ fontVariantNumeric: 'tabular-nums' }}>
                {format(t)}
              </text>
            </g>
          ))}
          <path d={area} fill={`url(#g${id})`} />
          <path d={line} fill="none" stroke="#0D0D0D" strokeWidth={2} strokeLinejoin="round" strokeLinecap="round" vectorEffect="non-scaling-stroke" />
          {labelIdx.map((i) => (
            <text key={data[i].label + i} x={x(i)} y={H - 8} textAnchor={i === 0 ? 'start' : i === data.length - 1 ? 'end' : 'middle'} fontSize={12} fill="#6E6E6E">
              {data[i].label}
            </text>
          ))}
          {hover !== null && (
            <g>
              <line x1={x(hover)} x2={x(hover)} y1={padT} y2={y(0)} stroke="#C9C9C9" strokeWidth={1} strokeDasharray="3 3" vectorEffect="non-scaling-stroke" />
              <circle cx={x(hover)} cy={y(data[hover].value)} r={3.5} fill="#fff" stroke="#0D0D0D" strokeWidth={2} />
            </g>
          )}
        </svg>
        {hover !== null && (
          <div className="pointer-events-none absolute top-0 z-10 whitespace-nowrap rounded-btn bg-ink px-2 py-1 text-2xs font-semibold text-white shadow-pop"
            style={{ left: `calc(${(x(hover) / W) * 100}% - 52px)` }}>
            {format(data[hover].value)} · {data[hover].label}
          </div>
        )}
      </div>
    </div>
  );
}

/** Horizontal bar list for top products and status breakdowns. */
export function BarList({ rows, format }: { rows: { label: string; value: number; sub?: string }[]; format?: (v: number) => string }) {
  const max = Math.max(1, ...rows.map((r) => r.value));
  // The bar is a meter, not a slab: the leader sits at 72% so a tie (every product on 1) reads as
  // six equal measures instead of six full-width blocks, and the count carries the emphasis.
  const CAP = 72;
  if (!rows.length) return <p className="py-6 text-center text-xs text-mut">Nothing here yet</p>;
  return (
    <div className="space-y-2.5">
      {rows.map((r) => (
        <div key={r.label}>
          <div className="mb-1 flex items-baseline justify-between gap-3 text-xs">
            <span className="truncate font-medium capitalize text-ink">{r.label}</span>
            <span className="tnum shrink-0 font-semibold text-ink">{format ? format(r.value) : r.value}{r.sub ? <span className="ml-1 font-normal text-mut">{r.sub}</span> : null}</span>
          </div>
          <div className="h-1.5 overflow-hidden rounded-full bg-line/60">
            <div className="h-full rounded-full bg-ink/25" style={{ width: `${Math.max(4, (r.value / max) * CAP)}%` }} />
          </div>
        </div>
      ))}
    </div>
  );
}
