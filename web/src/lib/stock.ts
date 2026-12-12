import type { Product } from './types';

/**
 * Low stock means this many or fewer left (but at least 1). Same number the phone app uses,
 * per size for size-tracked products, on the total for the rest.
 */
export const LOW_STOCK_MAX = 2;

const SIZE_ORDER = ['XS', 'S', 'M', 'L', 'XL', 'XXL', 'Free'];

export type IssueKind = 'out' | 'partial' | 'low';

export interface StockIssue {
  p: Product;
  /** out: nothing left to sell, or marked sold out by hand. partial: some tracked sizes at 0. low: 1..LOW_STOCK_MAX left. */
  kind: IssueKind;
  /** Tracked sizes with 0 left, in the product's own size order. */
  outSizes: string[];
  /** Tracked sizes with 1..LOW_STOCK_MAX left. */
  lowSizes: [string, number][];
  sizeTracked: boolean;
  /** Short human line, e.g. "S, M sold out" or "Only 2 left". */
  summary: string;
}

/** The order the product form shows sizes in: the known list first, custom sizes after. */
export function sizeOrderOf(p: Product): string[] {
  const opts = p.options ?? [];
  return [...SIZE_ORDER.filter((s) => opts.includes(s)), ...opts.filter((o) => !SIZE_ORDER.includes(o))];
}

function summaryOf(kind: IssueKind, p: Product, outSizes: string[], lowSizes: [string, number][], sizeTracked: boolean): string {
  if (kind === 'low') {
    if (sizeTracked && lowSizes.length) return `${lowSizes.map(([s]) => s).join(', ')} running low`;
    const n = p.stock ?? 0;
    return `Only ${n} left`;
  }
  return sizeTracked && outSizes.length ? `${outSizes.join(', ')} sold out` : 'Sold out';
}

/**
 * Groups the product list into stock problems: fully sold out first, then sizes gone,
 * then running low. Products with no problem are left out. A size that was never
 * tracked is never treated as sold out.
 */
export function stockIssues(list: Product[]): StockIssue[] {
  const out: StockIssue[] = [];
  for (const p of list) {
    const ss = p.size_stock;
    if (ss) {
      const order = sizeOrderOf(p);
      const outSizes = order.filter((s) => ss[s] === 0);
      const lowSizes = order.filter((s) => (ss[s] ?? 0) >= 1 && (ss[s] ?? 0) <= LOW_STOCK_MAX).map((s) => [s, ss[s]] as [string, number]);
      const kind: IssueKind | null = p.sold_out ? 'out' : outSizes.length ? 'partial' : lowSizes.length ? 'low' : null;
      if (kind) out.push({ p, kind, outSizes, lowSizes, sizeTracked: true, summary: summaryOf(kind, p, outSizes, lowSizes, true) });
    } else if (p.sold_out) {
      out.push({ p, kind: 'out', outSizes: [], lowSizes: [], sizeTracked: false, summary: 'Sold out' });
    } else if (p.stock != null && p.stock >= 1 && p.stock <= LOW_STOCK_MAX) {
      out.push({ p, kind: 'low', outSizes: [], lowSizes: [], sizeTracked: false, summary: summaryOf('low', p, [], [], false) });
    }
  }
  const rank: Record<IssueKind, number> = { out: 0, partial: 1, low: 2 };
  return out.sort((a, b) => rank[a.kind] - rank[b.kind]);
}
