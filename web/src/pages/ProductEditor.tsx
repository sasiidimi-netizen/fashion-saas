import { useEffect, useMemo, useRef, useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowLeft, CloudOff, ImagePlus, Plus, Trash2, X } from 'lucide-react';
import { api, ApiError } from '../lib/api';
import { useStore } from '../lib/store';
import type { Product } from '../lib/types';
import { inr } from '../lib/format';
import { Badge, Button, ErrorState, Card, CardHead, Field, Input, Modal, PageHead, Select, Switch, TextArea, useToast } from '../components/ui';

type Img = { id?: string; url: string; local?: File };

export default function ProductEditor() {
  const { id } = useParams();
  const isNew = !id;
  const { store } = useStore();
  const nav = useNavigate();
  const qc = useQueryClient();
  const toast = useToast();
  const fileRef = useRef<HTMLInputElement>(null);

  const [pid] = useState(() => id || crypto.randomUUID());
  const [images, setImages] = useState<Img[]>([]);
  const [title, setTitle] = useState('');
  const [listPrice, setListPrice] = useState('');
  const [offer, setOffer] = useState('');
  const [desc, setDesc] = useState('');
  const [category, setCategory] = useState('');
  const [hasSizes, setHasSizes] = useState(false);
  const [sizes, setSizes] = useState<string[]>([]);
  // The size waiting to be removed. Removing one is the only way stock can disappear, so it asks first and
  // says how many pieces go with it.
  const [removing, setRemoving] = useState<string | null>(null);
  const [sizeStock, setSizeStock] = useState<Record<string, string>>({});
  const [stock, setStock] = useState('');
  const [colors, setColors] = useState<string[]>([]);
  const [colorDraft, setColorDraft] = useState('');
  const [catDraft, setCatDraft] = useState('');
  const [catBusy, setCatBusy] = useState(false);
  const [sizeDraft, setSizeDraft] = useState('');
  const [soldOut, setSoldOut] = useState(false);
  const [delOpen, setDelOpen] = useState(false);
  const [loaded, setLoaded] = useState(isNew);
  const [dirty, setDirty] = useState(false);

  const productsQ = useQuery({ queryKey: ['products', store?.id], enabled: !!store, queryFn: () => api<{ products: Product[] }>('GET', `/v1/stores/${store!.id}/lite/products`) });
  const settingsQ = useQuery({ queryKey: ['settings', store?.id], enabled: !!store, queryFn: () => api<any>('GET', `/v1/stores/${store!.id}/lite/settings`) });
  const imagesQ = useQuery({ queryKey: ['images', store?.id, pid], enabled: !!store && !isNew, queryFn: () => api<{ images: { id: string; url: string; thumb_url: string }[] }>('GET', `/v1/stores/${store!.id}/products/${pid}/images`) });
  const cats: { id: string; name: string }[] = settingsQ.data?.categories ?? [];

  useEffect(() => {
    if (isNew || loaded || !productsQ.data) return;
    const p = productsQ.data.products.find((x) => x.id === id);
    if (!p) return;
    setTitle(p.title);
    setListPrice(String((p.compare_at_paise ?? p.price_paise) / 100));
    setOffer(p.compare_at_paise ? String(p.price_paise / 100) : '');
    setDesc(p.description || '');
    setCategory(p.category_id || '');
    const opts = Array.isArray(p.options) ? p.options : [];
    setHasSizes(opts.length > 0);
    setSizes(opts);
    setSizeStock(Object.fromEntries(Object.entries(p.size_stock ?? {}).map(([k, v]) => [k, String(v)])));
    setStock(p.stock != null && !opts.length ? String(p.stock) : '');
    setColors(Array.isArray(p.colors) ? p.colors : []);
    setSoldOut(p.sold_out);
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
  const listPaise = Math.round(Number(listPrice || 0) * 100);
  const offerPaise = offer ? Math.round(Number(offer) * 100) : null;
  const pricePaise = offerPaise ?? listPaise;
  const off = offerPaise && listPaise > offerPaise ? Math.round((1 - offerPaise / listPaise) * 100) : 0;
  const sizeTotal = useMemo(() => sizes.reduce((a, s) => a + Number(sizeStock[s] || 0), 0), [sizes, sizeStock]);
  // How much stock the size being removed carries, so the question can state the consequence.
  const removingStock = removing ? Number(sizeStock[removing] || 0) : 0;
  const confirmRemove = () => {
    if (!removing) return;
    setSizes((x) => x.filter((y) => y !== removing));
    setSizeStock((m) => { const next = { ...m }; delete next[removing]; return next; });
    setRemoving(null);
    touch();
  };
  const valid = title.trim().length > 0 && pricePaise > 0 && (!offerPaise || offerPaise < listPaise);

  const save = useMutation({
    mutationFn: async () => {
      const body: any = {
        title: title.trim(),
        price_paise: pricePaise,
        compare_at_paise: offerPaise ? listPaise : null,
        description: desc,
        options: hasSizes ? sizes : [],
        colors,
        size_stock: hasSizes ? Object.fromEntries(sizes.map((s) => [s, Number(sizeStock[s] || 0)])) : null,
        stock: hasSizes ? undefined : stock === '' ? null : Number(stock),
        category_id: category || null,
        sold_out: soldOut,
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
      toast.push(isNew ? 'Product added' : 'Changes saved');
      setDirty(false);
      void qc.invalidateQueries({ queryKey: ['products'] });
      void qc.invalidateQueries({ queryKey: ['images'] });
      void qc.invalidateQueries({ queryKey: ['dashboard'] });
      nav('/products');
    },
    onError: (e: any) => toast.push((e as ApiError).message || 'Could not save', 'bad'),
  });

  const remove = useMutation({
    mutationFn: () => api('DELETE', `/v1/stores/${store!.id}/lite/products/${pid}`),
    onSuccess: () => { toast.push('Product deleted'); void qc.invalidateQueries({ queryKey: ['products'] }); nav('/products'); },
    onError: (e: any) => toast.push((e as ApiError).message || 'Could not delete', 'bad'),
  });

  const addFiles = (files: FileList | null) => {
    if (!files) return;
    const room = 6 - images.length;
    setImages((x) => [...x, ...Array.from(files).slice(0, Math.max(0, room)).map((f) => ({ url: URL.createObjectURL(f), local: f }))]);
    touch();
  };
  const removeImage = async (i: number) => {
    const im = images[i];
    if (im.id) { try { await api('DELETE', `/v1/stores/${store!.id}/products/${pid}/images/${im.id}`); } catch { /* ignore */ } }
    setImages((x) => x.filter((_, k) => k !== i));
    touch();
  };
  const moveImage = (i: number, dir: -1 | 1) => {
    const j = i + dir;
    if (j < 0 || j >= images.length) return;
    const next = [...images];
    [next[i], next[j]] = [next[j], next[i]];
    setImages(next);
    touch();
  };

  const addSize = () => {
    const v = sizeDraft.trim().toUpperCase();
    if (!v || sizes.includes(v)) { setSizeDraft(''); return; }
    setSizes((s) => [...s, v]);
    setSizeStock((m) => ({ ...m, [v]: m[v] ?? '0' }));
    setSizeDraft('');
    touch();
  };
  // A seller adding their first product has no categories yet, and the dropdown alone leaves them stuck
  // ("No category" is the only option). This creates one here and selects it.
  const addCategory = async () => {
    const v = catDraft.trim();
    if (!v || !store) return;
    setCatBusy(true);
    try {
      const c = await api<{ id: string; name: string }>('POST', `/v1/stores/${store.id}/lite/categories`, { name: v });
      await qc.invalidateQueries({ queryKey: ['settings', store.id] });
      setCategory(c.id);
      setCatDraft('');
      touch();
    } catch (e: any) {
      const m = String(e?.message || '');
      if (m.includes('exists')) {
        await qc.invalidateQueries({ queryKey: ['settings', store.id] });
        const hit = cats.find((c) => c.name.toLowerCase() === v.toLowerCase());
        if (hit) setCategory(hit.id);
      }
      setCatDraft('');
    } finally { setCatBusy(false); }
  };
  const addColor = () => {
    const v = colorDraft.trim();
    if (!v || colors.includes(v)) { setColorDraft(''); return; }
    setColors((c) => [...c, v]);
    setColorDraft('');
    touch();
  };

  // An editor that opens blank because the product never arrived is a trap: type a title and save
  // and you have created a second product instead of editing the first.
  if (!isNew && !loaded && productsQ.isFetched) {
    const failed = productsQ.isError || !productsQ.data?.products.some((x) => x.id === id);
    return (
      <div className="fade-up">
        <Link to="/products" className="mb-3 inline-flex items-center gap-1 text-xs font-semibold text-ink2 hover:text-ink"><ArrowLeft size={13} /> Products</Link>
        <div className="rounded-card bg-surface ring-1 ring-line">
          <ErrorState
            title={failed ? 'This product did not load' : 'Loading the product'}
            body={failed ? 'Editing stays closed so a save cannot create a duplicate. The product itself is untouched.' : 'One moment.'}
            onRetry={failed ? () => void productsQ.refetch() : undefined}
            busy={productsQ.isFetching}
          />
        </div>
      </div>
    );
  }

  return (
    <div className="fade-up">
      <Link to="/products" className="mb-3 inline-flex items-center gap-1 text-xs font-semibold text-ink2 hover:text-ink"><ArrowLeft size={13} /> Products</Link>
      <PageHead
        title={isNew ? 'Add product' : title || 'Edit product'}
        subtitle={isNew ? 'One photo and a price is enough to start selling' : dirty ? 'Unsaved changes' : 'Saved'}
        actions={<>
          {!isNew && <Button variant="secondary" onClick={() => setDelOpen(true)}><Trash2 size={13} /> Delete</Button>}
          <Link to="/products"><Button variant="tertiary">Cancel</Button></Link>
          <Button variant="primary" disabled={!valid} loading={save.isPending} onClick={() => save.mutate()}>{isNew ? 'Add product' : 'Save changes'}</Button>
        </>}
      />

      <div className="grid grid-cols-1 gap-4 xl:grid-cols-3">
        <div className="space-y-4 xl:col-span-2">
          <Card>
            <CardHead title="Photos" subtitle="First photo is the cover. Up to 6." />
            <div className="mt-3 flex flex-wrap gap-3">
              {imagesQ.isError && !images.length && (
                <p className="mb-2 flex items-center gap-2 rounded-btn bg-badSoft px-3 py-2 text-2xs font-medium text-bad">
                  <CloudOff size={13} /> The photos did not load. Saving will not touch them; reload this page before adding or removing any.
                </p>
              )}
              {images.map((im, i) => (
                <div key={i} className="group relative h-[124px] w-[100px] overflow-hidden rounded-lg ring-1 ring-line">
                  <img src={im.url} alt="" className="h-full w-full object-cover" />
                  {i === 0 && <span className="absolute left-1 top-1 rounded-full bg-ink px-1.5 py-0.5 text-2xs font-semibold text-white">Cover</span>}
                  <div className="absolute inset-x-0 bottom-0 flex justify-center gap-1 bg-gradient-to-t from-black/55 to-transparent p-1 opacity-0 transition-opacity group-hover:opacity-100">
                    <button onClick={() => moveImage(i, -1)} disabled={i === 0} className="rounded bg-white/90 px-1.5 text-2xs font-semibold disabled:opacity-40">←</button>
                    <button onClick={() => moveImage(i, 1)} disabled={i === images.length - 1} className="rounded bg-white/90 px-1.5 text-2xs font-semibold disabled:opacity-40">→</button>
                    <button onClick={() => removeImage(i)} className="rounded bg-white/90 px-1.5 text-2xs font-semibold text-bad">✕</button>
                  </div>
                </div>
              ))}
              {images.length < 6 && (
                <button onClick={() => fileRef.current?.click()}
                  className="flex h-[124px] w-[100px] flex-col items-center justify-center gap-1 rounded-lg border border-dashed border-line text-mut transition-colors hover:border-ink hover:text-ink">
                  <ImagePlus size={18} /><span className="text-2xs font-semibold">Add photo</span>
                </button>
              )}
              <input ref={fileRef} type="file" accept="image/*" multiple hidden onChange={(e) => addFiles(e.target.files)} />
            </div>
          </Card>

          <Card>
            <CardHead title="Details" />
            <div className="mt-3 space-y-3">
              <Field label="Product name" hint={`${title.length}/100`}>
                <Input value={title} maxLength={100} onChange={(e) => { setTitle(e.target.value); touch(); }} placeholder="Cotton kurta set" />
              </Field>
              <Field label="Description" help="What it is, the fabric, the fit. Buyers read this before they ask." hint={`${desc.length}/1000`}>
                <TextArea value={desc} maxLength={1000} rows={4} onChange={(e) => { setDesc(e.target.value); touch(); }} placeholder="Soft cotton, hand block print, comes with a dupatta." />
              </Field>
              <Field label="Category" help={settingsQ.isError ? 'Categories did not load, so this stays as it is.' : undefined}>
                <Select value={category} disabled={settingsQ.isError} onChange={(e) => { setCategory(e.target.value); touch(); }}>
                  {settingsQ.isError
                    ? <option value={category}>{category ? 'Keeping the current category' : 'Could not load categories'}</option>
                    : <option value="">No category</option>}
                  {!settingsQ.isError && cats.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
                </Select>
              </Field>
              {!settingsQ.isError && (
                <Field label={cats.length ? 'New category' : 'No categories yet'} hint={cats.length ? 'Add one without leaving this page.' : 'Add your first one here, then it is picked above.'}>
                  <div className="flex gap-2">
                    <Input value={catDraft} onChange={(e) => setCatDraft(e.target.value)} placeholder="Kurtis, Sarees…" maxLength={40}
                      onKeyDown={(e) => { if (e.key === 'Enter') { e.preventDefault(); void addCategory(); } }} />
                    <Button variant="secondary" onClick={() => void addCategory()} loading={catBusy}>Add</Button>
                  </div>
                </Field>
              )}
            </div>
          </Card>

          <Card>
            <CardHead title="Price" subtitle="Set an offer price to show a strikethrough on your store" />
            <div className="mt-3 grid grid-cols-2 gap-3">
              <Field label="Price" help="What the buyer pays, in rupees">
                <Input inputMode="decimal" value={offer || listPrice} onChange={(e) => { if (offer) setOffer(e.target.value); else setListPrice(e.target.value); touch(); }} placeholder="899" />
              </Field>
              <Field label="Compare at" help="The original price, optional" hint={off ? `${off}% off` : undefined}>
                <Input inputMode="decimal" value={offer ? listPrice : ''} onChange={(e) => { const v = e.target.value; setListPrice(v); setOffer(v ? offer || String(pricePaise / 100) : ''); touch(); }} placeholder="1299" />
              </Field>
            </div>
            {offer && Number(offer) >= Number(listPrice) && <p className="mt-2 text-2xs font-medium text-bad">The offer price has to be lower than the compare-at price.</p>}
            <p className="mt-2 text-2xs text-mut">Buyer sees {inr(pricePaise)}{off ? ` instead of ${inr(listPaise)}` : ''}.</p>
          </Card>

          <Card>
            <CardHead title="Sizes and stock" action={<Switch checked={hasSizes} onCheckedChange={(v) => { setHasSizes(v); touch(); }} label="Track sizes" />} />
            {hasSizes ? (
              <div className="mt-3">
                {/* The sizes a clothing shop actually sells, one tap each. Typing is still there for
                    anything else (a 32, a "M/L", a free size). */}
                <div className="flex flex-wrap gap-1.5">
                  {['XS', 'S', 'M', 'L', 'XL', 'XXL', 'Free'].map((s) => {
                    const on = sizes.includes(s);
                    return (
                      <button key={s} type="button"
                        onClick={() => (on ? setRemoving(s) : (setSizes((x) => [...x, s]), touch()))}
                        aria-pressed={on}
                        title={on ? `Remove ${s}` : `Add ${s}`}
                        className={on
                          ? 'inline-flex h-8 min-w-[46px] items-center justify-center gap-1 rounded-full bg-ink px-3 text-xs font-semibold text-white transition-colors hover:bg-bad'
                          : 'inline-flex h-8 min-w-[46px] items-center justify-center rounded-full bg-surface2 px-3 text-xs font-semibold text-ink transition-colors hover:bg-black/[.06]'}>
                        {s}{on && <X size={11} className="opacity-70" />}
                      </button>
                    );
                  })}
                </div>
                <div className="mt-2 flex gap-2">
                  <Input value={sizeDraft} onChange={(e) => setSizeDraft(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && addSize()} placeholder="Another size" className="max-w-[220px]" />
                  <Button onClick={addSize}><Plus size={13} /> Add size</Button>
                </div>
                <div className="mt-3 space-y-1.5">
                  {sizes.map((s) => (
                    <div key={s} className="flex items-center gap-2 rounded-btn bg-surface2 px-2.5 py-1.5 ring-1 ring-inset ring-line">
                      <span className="w-16 text-sm font-semibold">{s}</span>
                      <Input inputMode="numeric" value={sizeStock[s] ?? ''} onChange={(e) => { setSizeStock((m) => ({ ...m, [s]: e.target.value.replace(/\D/g, '') })); touch(); }} className="h-8 w-24" placeholder="0" />
                      <span className="text-2xs text-mut">in stock</span>
                      <button onClick={() => setRemoving(s)} title={`Remove ${s}`} aria-label={`Remove ${s}`} className="ml-auto inline-flex h-7 w-7 items-center justify-center rounded-btn text-mut transition-colors hover:bg-badSoft hover:text-bad"><X size={14} /></button>
                    </div>
                  ))}
                  {!sizes.length && <p className="text-2xs text-mut">Add the sizes you sell. Stock is counted per size.</p>}
                </div>
                <p className="mt-2 text-2xs text-mut">Total {sizeTotal} pieces. A size at 0 shows sold out on the store.</p>
              </div>
            ) : (
              <div className="mt-3 max-w-[240px]">
                <Field label="Stock" help="Leave empty if you do not track it">
                  <Input inputMode="numeric" value={stock} onChange={(e) => { setStock(e.target.value.replace(/\D/g, '')); touch(); }} placeholder="10" />
                </Field>
              </div>
            )}
          </Card>

          <Card>
            <CardHead title="Colours" subtitle="Optional. Buyers pick one on the store." />
            <div className="mt-3 flex flex-wrap gap-2">
              {colors.map((c) => (
                <span key={c} className="inline-flex items-center gap-1 rounded-full bg-surface2 px-2.5 py-1 text-xs font-medium ring-1 ring-inset ring-line">
                  {c}<button onClick={() => { setColors((x) => x.filter((y) => y !== c)); touch(); }} className="text-mut hover:text-bad"><X size={11} /></button>
                </span>
              ))}
            </div>
            <div className="mt-2 flex max-w-[280px] gap-2">
              <Input value={colorDraft} onChange={(e) => setColorDraft(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && addColor()} placeholder="Black, Maroon…" />
              <Button onClick={addColor}>Add</Button>
            </div>
          </Card>
        </div>

        <div className="space-y-4">
          <Card>
            <CardHead title="Preview" subtitle="How it looks on your store" />
            <div className="mt-3 overflow-hidden rounded-lg ring-1 ring-line">
              <div className="aspect-[4/5] bg-surface2">
                {images[0] ? <img src={images[0].url} alt="" className="h-full w-full object-cover" /> : <div className="flex h-full items-center justify-center text-2xs text-mut">Your cover photo</div>}
              </div>
              <div className="p-3">
                <p className="truncate text-sm font-medium">{title || 'Product name'}</p>
                <p className="mt-0.5 text-sm">
                  <span className="font-semibold">{inr(pricePaise)}</span>
                  {off ? <span className="ml-1.5 text-2xs text-mut line-through">{inr(listPaise)}</span> : null}
                  {off ? <span className="ml-1.5 text-2xs font-semibold text-ok">{off}% off</span> : null}
                </p>
              </div>
            </div>
          </Card>

          <Card>
            <CardHead title="Status" />
            <div className="mt-3 flex items-center justify-between">
              <div>
                <p className="text-sm font-medium">Sold out</p>
                <p className="text-2xs text-mut">Hides the buy button on your store</p>
              </div>
              <Switch checked={soldOut} onCheckedChange={(v) => { setSoldOut(v); touch(); }} label="Sold out" />
            </div>
            <div className="mt-3 border-t border-line pt-3 text-xs text-ink2">
              {hasSizes ? <span>{sizeTotal} pieces across {sizes.length} sizes</span> : <span>{stock === '' ? 'Stock not tracked' : `${stock} in stock`}</span>}
            </div>
            <Badge tone={soldOut ? 'bad' : 'ok'} className="mt-2" dot>{soldOut ? 'Sold out' : 'On sale'}</Badge>
          </Card>

          {!isNew && (
            <Card>
              <CardHead title="Danger zone" />
              <p className="mt-1 text-2xs text-ink2">Deleting removes it from your store. Past orders keep their copy.</p>
              <Button variant="danger" className="mt-3 w-full" onClick={() => setDelOpen(true)}>Delete product</Button>
            </Card>
          )}
        </div>
      </div>

      <Modal open={!!removing} onOpenChange={(v) => !v && setRemoving(null)} title={removing ? `Remove size ${removing}?` : 'Remove size'}
        footer={<><Button onClick={() => setRemoving(null)}>Keep it</Button><Button variant="danger" onClick={confirmRemove}>Remove size</Button></>}>
        <p className="text-sm leading-relaxed text-ink2">
          {removingStock > 0
            ? `${removingStock} ${removingStock === 1 ? 'piece' : 'pieces'} counted in ${removing} come off the stock total. Nothing else about the product changes.`
            : `No stock is counted in ${removing}, so the total does not change.`}
        </p>
      </Modal>

      <Modal open={delOpen} onOpenChange={setDelOpen} title="Delete this product?"
        description="It disappears from your store straight away. Orders already placed keep their record."
        footer={<><Button onClick={() => setDelOpen(false)}>Keep it</Button><Button variant="danger" loading={remove.isPending} onClick={() => remove.mutate()}>Delete</Button></>} />
    </div>
  );
}
