import { useEffect, useMemo, useRef, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowLeft, ImagePlus, Plus, Trash2, X } from 'lucide-react';
import { api, ApiError } from '../lib/api';
import { useStore } from '../lib/store';
import { inr } from '../lib/format';
import { Button, Card, CardHead, Field, Input, Modal, Skeleton, cx, useDocTitle, useToast } from '../components/ui';
import type { Product } from '../lib/types';

const SIZES = ['XS', 'S', 'M', 'L', 'XL', 'XXL'];

interface Image { id?: string; url: string; local?: File }

export function ProductEditorPage() {
  const { id } = useParams();
  const isNew = !id;
  const { store } = useStore();
  const navigate = useNavigate();
  const toast = useToast();
  const qc = useQueryClient();
  const fileRef = useRef<HTMLInputElement>(null);
  const [pid] = useState(() => id || crypto.randomUUID());
  const [images, setImages] = useState<Image[]>([]);
  const [title, setTitle] = useState('');
  const [price, setPrice] = useState('');
  const [offer, setOffer] = useState('');
  const [desc, setDesc] = useState('');
  const [category, setCategory] = useState('');
  const [hasSizes, setHasSizes] = useState(false);
  const [sizes, setSizes] = useState<string[]>([]);
  const [sizeStock, setSizeStock] = useState<Record<string, string>>({});
  const [stock, setStock] = useState('');
  const [hidden, setHidden] = useState(false);
  const [delOpen, setDelOpen] = useState(false);
  const [loaded, setLoaded] = useState(isNew);
  const [dirty, setDirty] = useState(false);
  useDocTitle([store?.name, isNew ? 'New product' : 'Edit product']);

  const productsQ = useQuery({ queryKey: ['products', store?.id], enabled: !!store, queryFn: () => api<{ products: Product[] }>('GET', `/v1/stores/${store!.id}/lite/products`) });
  const settingsQ = useQuery({ queryKey: ['settings', store?.id], enabled: !!store, queryFn: () => api<any>('GET', `/v1/stores/${store!.id}/lite/settings`) });
  const imagesQ = useQuery({ queryKey: ['images', store?.id, pid], enabled: !!store && !isNew, queryFn: () => api<{ images: { id: string; url: string; thumb_url: string }[] }>('GET', `/v1/stores/${store!.id}/products/${pid}/images`) });
  const cats: { id: string; name: string }[] = settingsQ.data?.categories ?? [];

  useEffect(() => {
    if (isNew || loaded || !productsQ.data) return;
    const p = productsQ.data.products.find((x) => x.id === id);
    if (!p) return;
    setTitle(p.title);
    setPrice(String((p.compare_at_paise ?? p.price_paise) / 100));
    setOffer(p.compare_at_paise ? String(p.price_paise / 100) : '');
    setDesc(p.description || ''); setCategory(p.category_id || '');
    const opts = Array.isArray(p.options) ? p.options : [];
    setHasSizes(opts.length > 0); setSizes(opts);
    setSizeStock(Object.fromEntries(Object.entries(p.size_stock ?? {}).map(([k, v]) => [k, String(v)])));
    setStock(p.stock != null && !opts.length ? String(p.stock) : '');
    setHidden(p.sold_out);
    setLoaded(true);
  }, [productsQ.data, isNew, loaded, id]);

  useEffect(() => {
    if (imagesQ.data && images.length === 0) setImages(imagesQ.data.images.map((i) => ({ id: i.id, url: i.thumb_url || i.url })));
  }, [imagesQ.data]);

  useEffect(() => {
    if (!dirty) return;
    const h = (e: BeforeUnloadEvent) => { e.preventDefault(); e.returnValue = ''; };
    window.addEventListener('beforeunload', h);
    return () => window.removeEventListener('beforeunload', h);
  }, [dirty]);

  const touch = () => setDirty(true);
  const listPaise = Math.round(Number(price || 0) * 100);
  const offerPaise = offer ? Math.round(Number(offer) * 100) : null;
  const pricePaise = offerPaise ?? listPaise;            // what the buyer pays
  const off = offerPaise && listPaise > offerPaise ? Math.round((1 - offerPaise / listPaise) * 100) : 0;

  const save = useMutation({
    mutationFn: async () => {
      const body: any = {
        title: title.trim(),
        price_paise: pricePaise,
        compare_at_paise: offerPaise ? listPaise : null,
        description: desc,
        options: hasSizes ? sizes : [],
        size_stock: hasSizes ? Object.fromEntries(sizes.map((s) => [s, Number(sizeStock[s] || 0)])) : null,
        stock: hasSizes ? undefined : (stock === '' ? null : Number(stock)),
        category_id: category || null,
        sold_out: hidden,
      };
      if (isNew) await api('POST', `/v1/stores/${store!.id}/lite/products`, { ...body, id: pid });
      else await api('PATCH', `/v1/stores/${store!.id}/lite/products/${pid}`, body);
      for (let i = 0; i < images.length; i++) {
        const im = images[i];
        if (!im.local) continue;
        const qs = new URLSearchParams({ order: String(i), alt: title.slice(0, 100) });
        const r = await api<{ id: string; thumb_url: string }>('POST', `/v1/stores/${store!.id}/products/${pid}/images?${qs}`, undefined, { raw: im.local, headers: { 'content-type': im.local.type || 'image/jpeg' } });
        setImages((cur) => cur.map((x) => (x === im ? { id: r.id, url: r.thumb_url } : x)));
      }
      return pid;
    },
    onSuccess: () => {
      toast(isNew ? 'Product added' : 'Changes saved', 'success');
      setDirty(false);
      void qc.invalidateQueries({ queryKey: ['products'] });
      void qc.invalidateQueries({ queryKey: ['images'] });
      navigate('/products');
    },
    onError: (e) => toast((e as ApiError).message, 'danger'),
  });

  const remove = useMutation({
    mutationFn: () => api('DELETE', `/v1/stores/${store!.id}/lite/products/${pid}`),
    onSuccess: () => { toast('Product deleted', 'success'); void qc.invalidateQueries({ queryKey: ['products'] }); navigate('/products'); },
    onError: (e) => toast((e as ApiError).message, 'danger'),
  });

  function addFiles(files: FileList | null) {
    if (!files) return;
    const room = 6 - images.length;
    const next = Array.from(files).slice(0, Math.max(0, room)).map((f) => ({ url: URL.createObjectURL(f), local: f }));
    setImages((x) => [...x, ...next]);
    touch();
  }
  async function removeImage(i: number) {
    const im = images[i];
    if (im.id) { try { await api('DELETE', `/v1/stores/${store!.id}/products/${pid}/images/${im.id}`); } catch { /* ignore */ } }
    setImages((x) => x.filter((_, k) => k !== i));
    touch();
  }
  function moveImage(i: number, dir: -1 | 1) {
    const j = i + dir;
    if (j < 0 || j >= images.length) return;
    const next = [...images];
    [next[i], next[j]] = [next[j], next[i]];
    setImages(next); touch();
  }

  const valid = title.trim().length > 0 && pricePaise > 0 && (!offerPaise || offerPaise < listPaise);

  if (!isNew && !loaded) return <div className="pt-10"><Skeleton className="h-8 w-40" /><Skeleton className="mt-4 h-64 w-full" /></div>;

  return (
    <div className="pb-24">
      <div className="flex items-center gap-3 pt-6">
        <Button size="sm" variant="ghost" onClick={() => (dirty && !confirm('You have unsaved changes. Leave without saving?') ? undefined : navigate('/products'))}><ArrowLeft size={15} /> Products</Button>
      </div>
      <div className="mb-6 mt-4 flex items-end justify-between gap-4">
        <div>
          <h1 className="text-[28px] font-semibold leading-tight tracking-[-0.02em]">{isNew ? 'New product' : title || 'Edit product'}</h1>
          <p className="mt-1 text-sm text-muted">{isNew ? 'Photos first, then the details buyers see.' : 'Changes show on your storefront right away.'}</p>
        </div>
      </div>

      <div className="grid grid-cols-[minmax(0,2fr)_minmax(0,1fr)] gap-6 max-[1100px]:grid-cols-1">
        <div className="space-y-6">
          <Card>
            <CardHead title="Photos" sub="Use your own photos. Natural light, plain background, 3:4 works best." />
            <div className="p-5">
              <div className="grid grid-cols-6 gap-3 max-[900px]:grid-cols-4">
                {images.map((im, i) => (
                  <div key={im.url + i} className="group relative aspect-[3/4] overflow-hidden rounded-md border border-line bg-paper">
                    <img src={im.url} alt="" className="h-full w-full object-cover" />
                    {i === 0 && <span className="absolute left-1 top-1 rounded bg-ink px-1 py-0.5 text-[10px] font-medium text-white">Cover</span>}
                    <div className="absolute inset-0 flex items-center justify-center gap-1 bg-ink/40 opacity-0 transition-opacity group-hover:opacity-100">
                      {i > 0 && <button onClick={() => moveImage(i, -1)} className="rounded bg-white/90 p-1 text-ink" aria-label="Move left">←</button>}
                      {i < images.length - 1 && <button onClick={() => moveImage(i, 1)} className="rounded bg-white/90 p-1 text-ink" aria-label="Move right">→</button>}
                      <button onClick={() => void removeImage(i)} className="rounded bg-white/90 p-1 text-danger" aria-label="Remove"><X size={12} /></button>
                    </div>
                  </div>
                ))}
                {images.length < 6 && (
                  <button onClick={() => fileRef.current?.click()}
                    className="flex aspect-[3/4] flex-col items-center justify-center gap-1 rounded-md border border-dashed border-line text-muted hover:border-accent/50 hover:text-accent">
                    <ImagePlus size={18} /><span className="text-[11px]">Add</span>
                  </button>
                )}
              </div>
              <input ref={fileRef} type="file" accept="image/jpeg,image/png,image/webp" multiple aria-label="Choose photos" className="sr-only" onChange={(e) => addFiles(e.target.files)} />
              <p className="mt-3 text-[12px] text-muted">{images.length}/6 photos. The first one is the cover.</p>
            </div>
          </Card>

          <Card>
            <CardHead title="Basics" />
            <div className="space-y-4 p-5">
              <Field label="Name" hint="One product per colour. Put the colour in the name.">
                <Input value={title} onChange={(e) => { setTitle(e.target.value); touch(); }} placeholder="Cotton kurta, olive" maxLength={100} />
              </Field>
              <Field label="Category">
                <select value={category} onChange={(e) => { setCategory(e.target.value); touch(); }} className="h-10 w-full rounded-md border border-line bg-card px-3 text-sm">
                  <option value="">No category</option>
                  {cats.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
                </select>
              </Field>
              <Field label="Description" hint="Optional">
                <textarea value={desc} onChange={(e) => { setDesc(e.target.value); touch(); }} rows={4} maxLength={1000}
                  className="w-full rounded-md border border-line bg-card px-3 py-2 text-sm focus:border-accent/50 focus:outline-none focus:ring-2 focus:ring-accent/25" placeholder="Fabric, fit, care." />
              </Field>
            </div>
          </Card>

          <Card>
            <CardHead title="Pricing" />
            <div className="grid grid-cols-2 gap-4 p-5">
              <Field label="Price">
                <div className="relative">
                  <span className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-sm text-muted">₹</span>
                  <Input value={price} onChange={(e) => { setPrice(e.target.value.replace(/[^\d.]/g, '')); touch(); }} inputMode="decimal" className="pl-7" placeholder="459" />
                </div>
              </Field>
              <Field label="Offer price" hint="Optional">
                <div className="relative">
                  <span className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-sm text-muted">₹</span>
                  <Input value={offer} onChange={(e) => { setOffer(e.target.value.replace(/[^\d.]/g, '')); touch(); }} inputMode="decimal" className="pl-7" placeholder="399" />
                </div>
              </Field>
              {off > 0 && <p className="col-span-2 rounded-md bg-accent-soft px-3 py-2 text-[12.5px] text-accent">Buyers see {inr(offerPaise!)} instead of {inr(listPaise)}. That is {off}% off.</p>}
              {offerPaise && offerPaise >= listPaise && <p className="col-span-2 rounded-md bg-danger-soft px-3 py-2 text-[12.5px] text-danger">The offer price must be lower than the price.</p>}
            </div>
          </Card>

          <Card>
            <CardHead title="Sizes and stock" right={
              <button onClick={() => { setHasSizes(!hasSizes); touch(); }} className={cx('flex items-center gap-2 text-[12.5px]', hasSizes ? 'text-accent' : 'text-muted')}>
                <span className={cx('relative h-5 w-9 rounded-full transition-colors', hasSizes ? 'bg-accent' : 'bg-line')}>
                  <span className={cx('absolute top-0.5 h-4 w-4 rounded-full bg-white transition-all', hasSizes ? 'left-[18px]' : 'left-0.5')} />
                </span>
                Sizes
              </button>} />
            <div className="p-5">
              {!hasSizes ? (
                <Field label="Stock" hint="Leave blank for unlimited">
                  <Input value={stock} onChange={(e) => { setStock(e.target.value.replace(/[^\d]/g, '')); touch(); }} inputMode="numeric" placeholder="Unlimited" className="max-w-[180px]" />
                </Field>
              ) : (
                <div>
                  <div className="mb-3 flex flex-wrap gap-1.5">
                    {SIZES.concat(sizes.filter((s) => !SIZES.includes(s))).map((s) => {
                      const on = sizes.includes(s);
                      return (
                        <button key={s} onClick={() => {
                          const next = on ? sizes.filter((x) => x !== s) : [...sizes, s];
                          setSizes(next);
                          setSizeStock((cur) => { const c = { ...cur }; if (on) delete c[s]; else c[s] = c[s] ?? '0'; return c; });
                          touch();
                        }} className={cx('h-8 min-w-[40px] rounded-md border px-2 text-[13px] font-medium', on ? 'border-ink bg-ink text-white' : 'border-line text-ink-2 hover:border-muted/40')}>{s}</button>
                      );
                    })}
                    <CustomSize onAdd={(v) => { if (!sizes.includes(v)) { setSizes([...sizes, v]); setSizeStock((c) => ({ ...c, [v]: '0' })); touch(); } }} />
                  </div>
                  {sizes.length === 0 ? <p className="text-[12.5px] text-muted">Pick the sizes you stock.</p> : (
                    <table className="w-full">
                      <thead><tr className="text-left text-[11px] uppercase tracking-[0.07em] text-muted"><th className="pb-2 font-medium">Size</th><th className="pb-2 font-medium">Stock</th></tr></thead>
                      <tbody>
                        {sizes.map((s) => (
                          <tr key={s} className="border-t border-line">
                            <td className="py-2 text-[13px] font-medium">{s}</td>
                            <td className="py-2">
                              <Input value={sizeStock[s] ?? ''} onChange={(e) => { setSizeStock((c) => ({ ...c, [s]: e.target.value.replace(/[^\d]/g, '') })); touch(); }}
                                inputMode="numeric" className="h-9 max-w-[120px]" placeholder="0" />
                            </td>
                          </tr>
                        ))}
                        <tr className="border-t border-line">
                          <td className="py-2 text-[13px] text-muted">Total</td>
                          <td className="py-2 text-[13px] font-medium">{sizes.reduce((a, s) => a + Number(sizeStock[s] || 0), 0)}</td>
                        </tr>
                      </tbody>
                    </table>
                  )}
                </div>
              )}
            </div>
          </Card>

          <Card>
            <CardHead title="Visibility" />
            <div className="flex items-center justify-between gap-4 p-5">
              <div>
                <p className="text-[13.5px] font-medium">{hidden ? 'Hidden from storefront' : 'Live on storefront'}</p>
                <p className="mt-0.5 text-[12.5px] text-muted">Hidden products stay off your storefront and show as sold out.</p>
              </div>
              <button onClick={() => { setHidden(!hidden); touch(); }} className={cx('relative h-6 w-11 shrink-0 rounded-full transition-colors', hidden ? 'bg-line' : 'bg-success')}>
                <span className={cx('absolute top-0.5 h-5 w-5 rounded-full bg-white transition-all', hidden ? 'left-0.5' : 'left-[22px]')} />
              </button>
            </div>
          </Card>

          {!isNew && (
            <Card className="border-danger/30">
              <div className="flex items-center justify-between gap-4 p-5">
                <div>
                  <p className="text-[13.5px] font-medium text-danger">Delete this product</p>
                  <p className="mt-0.5 text-[12.5px] text-muted">Past orders keep their record. The product page goes away.</p>
                </div>
                <Button variant="danger" size="sm" onClick={() => setDelOpen(true)}><Trash2 size={14} /> Delete</Button>
              </div>
            </Card>
          )}
        </div>

        <div className="max-[1100px]:hidden">
          <div className="sticky top-20 space-y-3">
            <p className="text-[11px] font-medium uppercase tracking-[0.08em] text-muted">Storefront preview</p>
            <div className="rounded-lg border border-line bg-card p-3">
              <div className="relative aspect-[3/4] overflow-hidden rounded-md bg-paper">
                {images[0] ? <img src={images[0].url} alt="" className="h-full w-full object-cover" /> : <div className="flex h-full items-center justify-center text-[12px] text-muted">Your cover photo</div>}
                {off > 0 && <span className="absolute right-2 top-2 rounded bg-accent px-1.5 py-0.5 text-[11px] font-semibold text-white">{off}% off</span>}
              </div>
              <p className="mt-2 text-[13.5px] font-medium">{title || 'Product name'}</p>
              <p className="text-[13px]">
                <span className="font-medium">{pricePaise ? inr(pricePaise) : '₹—'}</span>
                {off > 0 && <span className="ml-1.5 text-muted line-through">{inr(listPaise)}</span>}
              </p>
              {hasSizes && sizes.length > 0 && (
                <div className="mt-2 flex flex-wrap gap-1">
                  {sizes.map((s) => {
                    const sold = Number(sizeStock[s] || 0) === 0;
                    return <span key={s} className={cx('rounded border px-1.5 py-0.5 text-[11px]', sold ? 'border-line text-muted line-through' : 'border-ink/20 text-ink')}>{s}</span>;
                  })}
                </div>
              )}
            </div>
            <p className="text-[12px] text-muted">This is how buyers see it on your storefront.</p>
          </div>
        </div>
      </div>

      <div className="fixed inset-x-0 bottom-0 z-20 border-t border-line bg-card/95 backdrop-blur">
        <div className="mx-auto flex max-w-[1360px] items-center justify-between gap-3 px-8 py-3 max-[1199px]:px-6">
          <p className="text-[12.5px] text-muted">{dirty ? 'Unsaved changes' : isNew ? 'Nothing saved yet' : 'All changes saved'}</p>
          <div className="flex gap-2">
            <Button onClick={() => (dirty ? confirm('You have unsaved changes. Leave without saving?') && navigate('/products') : navigate('/products'))}>Cancel</Button>
            <Button variant="primary" disabled={!valid} busy={save.isPending} onClick={() => save.mutate()}>{isNew ? 'Save product' : 'Save changes'}</Button>
          </div>
        </div>
      </div>

      <Modal open={delOpen} onOpenChange={setDelOpen} title={`Delete "${title}"?`}
        footer={<><Button onClick={() => setDelOpen(false)}>Keep it</Button><Button variant="danger" busy={remove.isPending} onClick={() => remove.mutate()}>Delete product</Button></>}>
        This removes the product and its photos from your storefront. This cannot be undone.
      </Modal>
    </div>
  );
}

function CustomSize({ onAdd }: { onAdd: (v: string) => void }) {
  const [open, setOpen] = useState(false);
  const [v, setV] = useState('');
  if (!open) return <button onClick={() => setOpen(true)} className="flex h-8 items-center gap-1 rounded-md border border-dashed border-line px-2 text-[12.5px] text-muted hover:border-accent/50 hover:text-accent"><Plus size={12} /> Size</button>;
  return (
    <input autoFocus value={v} onChange={(e) => setV(e.target.value.toUpperCase())}
      onBlur={() => { if (v.trim()) onAdd(v.trim()); setOpen(false); setV(''); }}
      onKeyDown={(e) => { if (e.key === 'Enter') { if (v.trim()) onAdd(v.trim()); setOpen(false); setV(''); } if (e.key === 'Escape') { setOpen(false); setV(''); } }}
      className="h-8 w-20 rounded-md border border-accent/50 px-2 text-[13px] focus:outline-none" placeholder="Free" maxLength={20} />
  );
}
