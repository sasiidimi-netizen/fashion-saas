import { useMemo, useState } from 'react';
import { Link, useNavigate, useSearchParams } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { LayoutGrid, List, Package, Plus, Search } from 'lucide-react';
import { api, ApiError } from '../lib/api';
import { useStore } from '../lib/store';
import { inr, when } from '../lib/format';
import { Button, Card, Empty, ErrorState, Input, Modal, PageHeader, RowsSkeleton, Skeleton, Tag, cx, useDocTitle, useToast } from '../components/ui';
import type { Product } from '../lib/types';

const TABS = [
  { key: 'all', label: 'All' }, { key: 'out', label: 'Out of stock' }, { key: 'low', label: 'Low stock' },
];

export function ProductsPage() {
  const { store } = useStore();
  const [params, setParams] = useSearchParams();
  const navigate = useNavigate();
  const toast = useToast();
  const qc = useQueryClient();
  const [del, setDel] = useState<Product | null>(null);
  useDocTitle([store?.name, 'Products']);

  const tab = params.get('stock') || 'all';
  const q = params.get('q') || '';
  const cat = params.get('category') || 'all';
  const sort = params.get('sort') || 'newest';
  const view = params.get('view') || 'table';

  const set = (k: string, v: string) => {
    const next = new URLSearchParams(params);
    v && v !== 'all' ? next.set(k, v) : next.delete(k);
    setParams(next, { replace: true });
  };

  const productsQ = useQuery({ queryKey: ['products', store?.id], enabled: !!store, queryFn: () => api<{ products: Product[] }>('GET', `/v1/stores/${store!.id}/lite/products`) });
  const settingsQ = useQuery({ queryKey: ['settings', store?.id], enabled: !!store, queryFn: () => api<any>('GET', `/v1/stores/${store!.id}/lite/settings`) });
  const cats: { id: string; name: string }[] = settingsQ.data?.categories ?? [];

  const all = productsQ.data?.products ?? [];
  const rows = useMemo(() => {
    let list = all;
    if (tab === 'out') list = list.filter((p) => p.sold_out || (p.stock ?? 1) === 0);
    if (tab === 'low') list = list.filter((p) => !p.sold_out && typeof p.stock === 'number' && p.stock > 0 && p.stock <= 3);
    if (cat !== 'all') list = list.filter((p) => p.category_id === cat);
    if (q.trim()) list = list.filter((p) => p.title.toLowerCase().includes(q.trim().toLowerCase()));
    if (sort === 'price') list = [...list].sort((a, b) => b.price_paise - a.price_paise);
    if (sort === 'name') list = [...list].sort((a, b) => a.title.localeCompare(b.title));
    return list;
  }, [all, tab, cat, q, sort]);

  const toggle = useMutation({
    mutationFn: (p: Product) => api('PATCH', `/v1/stores/${store!.id}/lite/products/${p.id}`, { sold_out: !p.sold_out }),
    onSuccess: () => { void qc.invalidateQueries({ queryKey: ['products'] }); },
    onError: (e) => toast((e as ApiError).message, 'danger'),
  });
  const remove = useMutation({
    mutationFn: (p: Product) => api('DELETE', `/v1/stores/${store!.id}/lite/products/${p.id}`),
    onSuccess: () => { toast('Product deleted', 'success'); setDel(null); void qc.invalidateQueries({ queryKey: ['products'] }); },
    onError: (e) => toast((e as ApiError).message, 'danger'),
  });

  const catName = (id: string | null) => cats.find((c) => c.id === id)?.name ?? 'No category';
  const live = all.filter((p) => !p.sold_out).length;

  return (
    <div>
      <PageHeader title="Products" sub={`${all.length} product${all.length === 1 ? '' : 's'}, ${live} live`}
        right={<Button variant="primary" onClick={() => navigate('/products/new')}><Plus size={15} /> Add product</Button>} />

      <Card>
        <div className="flex items-center justify-between gap-2 border-b border-line px-3">
          <div className="flex gap-1">
            {TABS.map((t) => {
              const n = t.key === 'all' ? all.length
                : t.key === 'out' ? all.filter((p) => p.sold_out || (p.stock ?? 1) === 0).length
                  : all.filter((p) => !p.sold_out && typeof p.stock === 'number' && p.stock > 0 && p.stock <= 3).length;
              const active = tab === t.key;
              return (
                <button key={t.key} onClick={() => set('stock', t.key)}
                  className={cx('relative flex items-center gap-1.5 px-3 py-3 text-[13.5px] font-medium', active ? 'text-ink' : 'text-muted hover:text-ink-2')}>
                  {t.label}<span className={cx('rounded-full px-1.5 py-0.5 text-[11px]', active ? 'bg-ink text-white' : 'bg-paper text-muted')}>{n}</span>
                  {active && <span className="absolute inset-x-2 -bottom-px h-0.5 rounded-t bg-accent" />}
                </button>
              );
            })}
          </div>
          <div className="flex rounded-md border border-line p-0.5">
            <button onClick={() => set('view', 'table')} aria-label="Table view" className={cx('rounded p-1.5', view === 'table' ? 'bg-ink text-white' : 'text-muted hover:text-ink')}><List size={15} /></button>
            <button onClick={() => set('view', 'grid')} aria-label="Grid view" className={cx('rounded p-1.5', view === 'grid' ? 'bg-ink text-white' : 'text-muted hover:text-ink')}><LayoutGrid size={15} /></button>
          </div>
        </div>

        <div className="flex flex-wrap items-center gap-2 border-b border-line px-5 py-3">
          <div className="relative min-w-[220px] flex-1">
            <Search size={15} className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-muted" />
            <Input value={q} onChange={(e) => set('q', e.target.value)} placeholder="Search products" className="h-9 pl-9" />
          </div>
          <select value={cat} onChange={(e) => set('category', e.target.value)} className="h-9 rounded-md border border-line bg-card px-2.5 text-[13px] text-ink-2">
            <option value="all">All categories</option>
            {cats.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
          </select>
          <select value={sort} onChange={(e) => set('sort', e.target.value)} className="h-9 rounded-md border border-line bg-card px-2.5 text-[13px] text-ink-2">
            <option value="newest">Newest</option><option value="price">Price</option><option value="name">Name</option>
          </select>
        </div>

        {productsQ.isLoading ? <RowsSkeleton rows={6} /> : productsQ.isError ? <ErrorState message="Could not load products" retry={() => productsQ.refetch()} /> : rows.length === 0 ? (
          <Empty icon={<Package size={18} />} title={all.length === 0 ? 'No products yet. Add your first product.' : 'Nothing here'}
            line={all.length === 0 ? 'Photos, a price and sizes. Two minutes.' : 'Try another filter.'}
            action={<Button size="sm" variant="primary" onClick={() => navigate('/products/new')}><Plus size={14} /> Add product</Button>} />
        ) : view === 'grid' ? (
          <div className="grid grid-cols-4 gap-4 p-5 max-[1300px]:grid-cols-3 max-[900px]:grid-cols-2">
            {rows.map((p) => (
              <Link key={p.id} to={`/products/${p.id}`} className="group">
                <div className="relative aspect-[3/4] overflow-hidden rounded-lg border border-line bg-paper">
                  {p.image_url ? <img src={p.image_url} alt="" className="h-full w-full object-cover transition-transform duration-200 group-hover:scale-[1.02]" />
                    : <div className="flex h-full items-center justify-center text-muted"><Package size={22} /></div>}
                  {(p.sold_out || (p.stock ?? 1) === 0) && <span className="absolute left-2 top-2 rounded bg-card/95 px-1.5 py-0.5 text-[11px] font-medium text-danger">Sold out</span>}
                  {!p.sold_out && typeof p.stock === 'number' && p.stock <= 3 && p.stock > 0 && <span className="absolute left-2 top-2 rounded bg-card/95 px-1.5 py-0.5 text-[11px] font-medium text-warn">Only {p.stock} left</span>}
                </div>
                <p className="mt-2 truncate text-[13.5px] font-medium">{p.title}</p>
                <p className="text-[13px] text-muted">
                  {inr(p.price_paise)}{p.compare_at_paise ? <span className="ml-1.5 line-through opacity-70">{inr(p.compare_at_paise)}</span> : null}
                </p>
              </Link>
            ))}
          </div>
        ) : (
          <table className="w-full">
            <thead>
              <tr className="border-b border-line text-left text-[11px] uppercase tracking-[0.07em] text-muted">
                <th className="py-2.5 pl-5 pr-3 font-medium">Product</th>
                <th className="px-3 py-2.5 font-medium">Category</th>
                <th className="px-3 py-2.5 text-right font-medium">Price</th>
                <th className="px-3 py-2.5 text-right font-medium">Stock</th>
                <th className="px-3 py-2.5 font-medium">Status</th>
                <th className="px-3 py-2.5 font-medium">Added</th>
                <th className="py-2.5 pl-3 pr-5 text-right font-medium"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map((p) => {
                const sizes = p.size_stock ? Object.entries(p.size_stock) : [];
                const out = p.sold_out || (p.stock ?? 1) === 0;
                const off = p.compare_at_paise && p.compare_at_paise > p.price_paise ? Math.round((1 - p.price_paise / p.compare_at_paise) * 100) : 0;
                return (
                  <tr key={p.id} className="h-16 cursor-pointer border-b border-line last:border-0 hover:bg-paper" onClick={() => navigate(`/products/${p.id}`)}>
                    <td className="py-2 pl-5 pr-3">
                      <div className="flex items-center gap-3">
                        {p.thumb_url ? <img src={p.thumb_url} alt="" className="h-11 w-11 rounded object-cover" /> : <span className="flex h-11 w-11 items-center justify-center rounded bg-paper text-muted"><Package size={16} /></span>}
                        <div className="min-w-0">
                          <p className="truncate text-[13.5px] font-medium">{p.title}</p>
                          <p className="text-[12px] text-muted">{sizes.length ? `${sizes.length} sizes` : 'One size'}{p.image_count ? ` · ${p.image_count} photo${p.image_count === 1 ? '' : 's'}` : ''}</p>
                        </div>
                      </div>
                    </td>
                    <td className="px-3 py-2 text-[13px] text-ink-2">{catName(p.category_id)}</td>
                    <td className="px-3 py-2 text-right">
                      <span className="text-[13.5px] font-medium">{inr(p.price_paise)}</span>
                      {off > 0 && <span className="ml-1.5 text-[12px] text-muted line-through">{inr(p.compare_at_paise)}</span>}
                      {off > 0 && <span className="ml-1.5 rounded bg-success-soft px-1 py-0.5 text-[11px] font-medium text-success">-{off}%</span>}
                    </td>
                    <td className="px-3 py-2 text-right text-[13px]">
                      {out ? <span className="text-danger">Sold out</span> : sizes.length ? (
                        <span title={sizes.map(([k, v]) => `${k}: ${v}`).join(', ')} className="cursor-help border-b border-dotted border-muted/50">{p.stock} total</span>
                      ) : <span>{p.stock ?? 'Unlimited'}</span>}
                    </td>
                    <td className="px-3 py-2">
                      {out ? <span className="inline-flex items-center gap-1.5 rounded-full bg-danger-soft px-2 py-0.5 text-[12px] font-medium text-danger"><span className="h-1.5 w-1.5 rounded-full bg-current" />Sold out</span>
                        : <span className="inline-flex items-center gap-1.5 rounded-full bg-success-soft px-2 py-0.5 text-[12px] font-medium text-success"><span className="h-1.5 w-1.5 rounded-full bg-current" />Live</span>}
                    </td>
                    <td className="px-3 py-2 text-[12.5px] text-muted">{when(p.created_at)}</td>
                    <td className="py-2 pl-3 pr-5 text-right" onClick={(e) => e.stopPropagation()}>
                      <div className="flex items-center justify-end gap-1">
                        <Button size="sm" variant="ghost" onClick={() => toggle.mutate(p)}>{p.sold_out ? 'Show' : 'Hide'}</Button>
                        <Button size="sm" variant="ghost" className="text-danger hover:bg-danger-soft" onClick={() => setDel(p)}>Delete</Button>
                      </div>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        )}
      </Card>

      <Modal open={!!del} onOpenChange={(v) => !v && setDel(null)} title={del ? `Delete "${del.title}"?` : ''}
        footer={<><Button onClick={() => setDel(null)}>Keep it</Button><Button variant="danger" busy={remove.isPending} onClick={() => del && remove.mutate(del)}>Delete product</Button></>}>
        The photos and the product page go with it. Past orders keep their record.
      </Modal>
    </div>
  );
}
