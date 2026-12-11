import { useMemo, useState } from 'react';
import { Link } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { ChevronRight, LayoutGrid, List, Package, Plus, Search, X } from 'lucide-react';
import { api } from '../lib/api';
import { useStore } from '../lib/store';
import type { Product } from '../lib/types';
import { inr } from '../lib/format';
import { Badge, Button, Empty, ErrorState, Input, LoadingRows, PageHead, Segmented, Select, Table, Td, Th, Row, Thumb, Skeleton, useNarrow, useSmallSrc } from '../components/ui';
import NeedsStock from '../components/NeedsStock';
import { stockIssues } from '../lib/stock';

export default function Products() {
  const { store } = useStore();
  const [q, setQ] = useState('');
  const [cat, setCat] = useState('');
  const [sort, setSort] = useState<'new' | 'price' | 'stock'>('new');
  const [view, setView] = useState<'table' | 'grid'>('table');
  const narrow = useNarrow();
  const effectiveView = narrow ? 'grid' : view;

  const productsQ = useQuery({ queryKey: ['products', store?.id], enabled: !!store, queryFn: () => api<{ products: Product[]; max: number }>('GET', `/v1/stores/${store!.id}/lite/products`) });
  const settingsQ = useQuery({ queryKey: ['settings', store?.id], enabled: !!store, queryFn: () => api<any>('GET', `/v1/stores/${store!.id}/lite/settings`) });
  const cats: { id: string; name: string }[] = settingsQ.data?.categories ?? [];

  const rows = useMemo(() => {
    const needle = q.trim().toLowerCase();
    const list = (productsQ.data?.products ?? [])
      .filter((p) => !needle || p.title.toLowerCase().includes(needle))
      .filter((p) => !cat || (cat === 'none' ? !p.category_id : p.category_id === cat));
    return [...list].sort((a, b) => (sort === 'price' ? b.price_paise - a.price_paise : sort === 'stock' ? (a.stock ?? 9999) - (b.stock ?? 9999) : +new Date(b.created_at) - +new Date(a.created_at)));
  }, [productsQ.data, q, cat, sort]);

  const all = productsQ.data?.products ?? [];
  const issues = stockIssues(all);
  const stockTone = (p: Product) => (p.sold_out ? 'bad' : p.stock == null ? 'muted' : p.stock === 0 ? 'bad' : p.stock <= 3 ? 'warn' : 'ok') as 'bad' | 'muted' | 'warn' | 'ok';
  const stockText = (p: Product) => (p.sold_out ? 'Sold out' : p.stock == null ? 'Not tracked' : p.stock === 0 ? 'Out of stock' : `${p.stock} in stock`);

  return (
    <div className="fade-up">
      <PageHead
        title="Products"
        subtitle={productsQ.data ? `${all.length} product${all.length === 1 ? '' : 's'}${issues.length ? ` · ${issues.length} need${issues.length === 1 ? 's' : ''} restocking` : ''}` : productsQ.isError ? 'Could not load' : 'Loading…'}
        actions={<Link to="/products/new"><Button variant="primary"><Plus size={14} /> Add product</Button></Link>}
      />

      {issues.length > 0 && <NeedsStock issues={issues} />}

      <div className="mb-3 flex flex-wrap items-center gap-2 rounded-card bg-surface p-2 ring-1 ring-line">
        <div className="flex h-9 w-full basis-full items-center gap-2 rounded-btn bg-white px-3 ring-1 ring-inset ring-line focus-within:ring-2 focus-within:ring-ink sm:w-auto sm:basis-0 sm:flex-1">
          <Search size={15} className="shrink-0 text-mut" />
          <input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search products" className="w-full min-w-0 bg-transparent text-sm focus:outline-none" />
          {q && (
            <button onClick={() => setQ('')} title="Clear search" className="shrink-0 rounded-full p-0.5 text-mut transition-colors hover:bg-surface2 hover:text-ink">
              <X size={13} />
            </button>
          )}
        </div>
        <div className="flex w-full gap-2 sm:w-auto">
        <Select value={cat} onChange={(e) => setCat(e.target.value)} className="h-9 min-w-0 flex-1 sm:w-[168px] sm:flex-none">
          <option value="">All categories</option>
          {cats.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
          <option value="none">Uncategorised</option>
        </Select>
        <Select value={sort} onChange={(e) => setSort(e.target.value as any)} className="h-9 min-w-0 flex-1 sm:w-[168px] sm:flex-none">
          <option value="new">Newest first</option>
          <option value="price">Price, high to low</option>
          <option value="stock">Lowest stock</option>
        </Select>
        </div>
        <div className="ml-auto shrink-0 max-[839px]:hidden">
          <Segmented value={view} onChange={setView} options={[{ value: 'table', label: 'List' }, { value: 'grid', label: 'Grid' }]} />
        </div>
      </div>

      {productsQ.isLoading ? (
        <div className="rounded-card bg-surface ring-1 ring-line"><LoadingRows rows={5} /></div>
      ) : productsQ.isError ? (
        <div className="rounded-card bg-surface ring-1 ring-line">
          <ErrorState title="Products did not load" body="The shop did not answer. Your products are safe; this screen just could not read them." onRetry={() => void productsQ.refetch()} busy={productsQ.isFetching} />
        </div>
      ) : !rows.length ? (
        <div className="rounded-card bg-surface ring-1 ring-line">
          <Empty icon={<Package size={20} />} title={all.length ? 'Nothing matches' : 'No products yet'}
            body={all.length ? 'Try another search or category.' : 'Add your first product with a photo and a price. It shows on your store page in a minute.'}
            action={all.length ? <Button size="sm" onClick={() => { setQ(''); setCat(''); }}>Clear filters</Button> : <Link to="/products/new"><Button variant="primary" size="sm"><Plus size={13} /> Add product</Button></Link>} />
        </div>
      ) : effectiveView === 'table' ? (
        <Table head={<tr><Th>Product</Th><Th>Category</Th><Th className="text-right">Price</Th><Th>Stock</Th><Th className="text-right">Actions</Th></tr>}>
          {rows.map((p) => (
            <Row key={p.id} to={`/products/${p.id}`}>
              <Td>
                <div className="flex items-center gap-3">
                  <Thumb src={p.thumb_url} size={40} alt={p.title} />
                  <div className="min-w-0">
                    <p className="truncate font-medium text-ink">{p.title}</p>
                    <p className="text-2xs text-mut">{p.image_count ? `${p.image_count} photo${p.image_count === 1 ? '' : 's'}` : 'No photo yet'}{p.size_stock ? ` · ${Object.keys(p.size_stock).length} sizes` : ''}</p>
                  </div>
                </div>
              </Td>
              <Td className="text-ink2">{cats.find((c) => c.id === p.category_id)?.name ?? '—'}</Td>
              <Td className="tnum text-right">
                <span className="font-semibold">{inr(p.price_paise)}</span>
                {p.compare_at_paise ? <span className="ml-1.5 text-2xs text-mut line-through">{inr(p.compare_at_paise)}</span> : null}
              </Td>
              <Td><Badge tone={stockTone(p)}>{stockText(p)}</Badge></Td>
              <Td className="text-right"><Link to={`/products/${p.id}`} className="inline-flex items-center gap-1 rounded-btn px-2 py-1 text-xs font-semibold text-ink2 ring-1 ring-line transition-colors hover:bg-surface2 hover:text-ink">Edit <ChevronRight size={12} /></Link></Td>
            </Row>
          ))}
        </Table>
      ) : (
        <div className="grid grid-cols-2 gap-3 sm:gap-4 lg:grid-cols-4">
          {rows.map((p) => (
            <Link key={p.id} to={`/products/${p.id}`} className="group overflow-hidden rounded-card bg-surface ring-1 ring-line transition-colors hover:ring-[#C9C9C9]">
              <div className="aspect-[4/3] bg-surface2 sm:aspect-[4/5]">
                <GridPhoto src={p.thumb_url} alt={p.title} />
              </div>
              <div className="p-2.5 sm:p-3">
                <p className="line-clamp-2 text-sm font-medium leading-5 text-ink">{p.title}</p>
                <div className="mt-1 flex items-center justify-between">
                  <span className="tnum text-sm font-semibold">{inr(p.price_paise)}</span>
                  <Badge tone={stockTone(p)}>{stockText(p)}</Badge>
                </div>
              </div>
            </Link>
          ))}
        </div>
      )}
      <p className="mt-3 text-2xs text-mut">Photos show on your store page within a minute of saving.</p>
    </div>
  );
}

/** Grid tile photo: decoded once at tile width, never the original 1200px, and it keeps its frame. */
function GridPhoto({ src, alt }: { src?: string | null; alt: string }) {
  const small = useSmallSrc(src, 320);
  if (!src) return <div className="flex h-full w-full items-center justify-center bg-surface2 text-mut"><Package size={22} /></div>;
  return <img src={small ?? src} alt={alt} loading="lazy" decoding="async" className="h-full w-full bg-surface2 object-cover" onError={(e) => { (e.currentTarget as HTMLImageElement).style.visibility = 'hidden'; }} />;
}
