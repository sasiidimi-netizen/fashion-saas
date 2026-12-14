import { useEffect, useRef, useState, type ReactNode } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowDown, ArrowUp, Camera, Check, Download, ExternalLink, ImagePlus, Link2, MessageCircle, Pause, Plus, Share, Store, Tag, Trash2, X } from 'lucide-react';
import { api, ApiError } from '../lib/api';
import { storefrontHost, useStore } from '../lib/store';
import { inr } from '../lib/format';
import QRCode from 'qrcode';
import { posterWithFallback } from '../lib/poster';
import { Badge, Button, Card, CardHead, CopyField, ErrorState, Field, Input, PageHead, Select, Skeleton, Switch, TextArea, useToast, Thumb } from '../components/ui';

// Same eight accent colours the phone app offers (store.dart `swatches`), drawn the same way:
// a 48px circle, a 3px ring and a check on the chosen one.
const SWATCHES = ['#B3214F', '#1B6B4F', '#1F4E9C', '#7A3FA0', '#C2570C', '#17181A', '#0E7C86', '#9C6B1F'];
const SECTIONS = [
  { id: 'brand', label: 'Brand' }, { id: 'look', label: 'Look' }, { id: 'details', label: 'Store details' },
  { id: 'orders', label: 'Order types' }, { id: 'categories', label: 'Categories' }, { id: 'payments', label: 'Payments' }, { id: 'share', label: 'Share' },
];

export default function Storefront() {
  const { store, lite, frontUrl } = useStore();
  const qc = useQueryClient();
  const toast = useToast();
  const logoRef = useRef<HTMLInputElement>(null);
  const heroRef = useRef<HTMLInputElement>(null);
  const slideRef = useRef<HTMLInputElement>(null);

  const sQ = useQuery({ queryKey: ['settings', store?.id], enabled: !!store, queryFn: () => api<any>('GET', `/v1/stores/${store!.id}/lite/settings`) });
  const s = sQ.data;

  const [name, setName] = useState('');
  const [tagline, setTagline] = useState('');
  const [about, setAbout] = useState('');
  const [instagram, setInstagram] = useState('');
  const [address, setAddress] = useState('');
  const [returns, setReturns] = useState('');
  const [footerNote, setFooterNote] = useState('');
  const [whatsapp, setWhatsapp] = useState('');
  const [color, setColor] = useState('#303030');
  const [payNote, setPayNote] = useState('');
  const [pickup, setPickup] = useState(true);
  const [delivery, setDelivery] = useState(true);
  const [paused, setPaused] = useState(false);
  const [qr, setQr] = useState('');
  const [posterBusy, setPosterBusy] = useState(false);
  const [notify, setNotify] = useState(true);
  const [slideshow, setSlideshow] = useState(false);
  const [ready, setReady] = useState(false);
  const [zoneName, setZoneName] = useState('');
  const [zoneFee, setZoneFee] = useState('');

  useEffect(() => {
    if (!s || ready) return;
    setName(s.name ?? ''); setTagline(s.tagline ?? ''); setAbout(s.about ?? ''); setInstagram(s.instagram ?? '');
    setAddress(s.address ?? ''); setReturns(s.returns ?? ''); setFooterNote(s.footer_note ?? '');
    setWhatsapp(s.whatsapp ?? ''); setColor(s.brand_color ?? '#303030');
    setPayNote(s.pay_note ?? ''); setPickup(s.pickup ?? true); setDelivery(s.delivery ?? true);
    setPaused(!!s.paused); setNotify(s.notify ?? true); setSlideshow(!!s.slideshow);
    setReady(true);
  }, [s, ready]);

  // The poster the phone app draws (qr.dart): the shop's mark and name, the QR on a white tile, the
  // "Scan to shop" pill and the whole address, composed into one PNG at 4x for printing.
  const poster = async (how: 'download' | 'share') => {
    if (!url) return;
    setPosterBusy(true);
    try {
      const png = posterSrc || await posterWithFallback({ name: name || store?.name || 'Your shop', url, logoUrl: lite?.store?.logo_url ?? null, color });
      const slug = (name || 'shop').replace(/\s+/g, '-').toLowerCase();
      if (how === 'download') {
        const a = document.createElement('a');
        a.href = png;
        a.download = `${slug}-poster.png`;
        a.click();
        return;
      }
      const blob = await (await fetch(png)).blob();
      const file = new File([blob], `${slug}-poster.png`, { type: 'image/png' });
      if (navigator.canShare?.({ files: [file] })) await navigator.share({ files: [file], title: name || 'Scan to shop' });
      else toast.push('This browser cannot share a file. Use Download poster.', 'bad');
    } catch {
      toast.push('Could not make the poster. Try again.', 'bad');
    } finally {
      setPosterBusy(false);
    }
  };

  const patch = useMutation({
    mutationFn: (body: any) => api('PATCH', `/v1/stores/${store!.id}/lite/settings`, body),
    onSuccess: () => { toast.push('Saved'); void qc.invalidateQueries({ queryKey: ['settings'] }); void qc.invalidateQueries({ queryKey: ['lite'] }); },
    onError: (e: any) => {
      // A switch that flipped on a failed save is a lie about the shop: put every switch back to what the
      // server last told us, then say why. Text fields keep their edits; they are not saved until Save all.
      setPaused(!!s?.paused); setNotify(s?.notify ?? true); setSlideshow(!!s?.slideshow);
      setPickup(s?.pickup ?? true); setDelivery(s?.delivery ?? true);
      toast.push((e as ApiError).message || 'Could not save', 'bad');
    },
  });

  const uploadBrand = useMutation({
    mutationFn: ({ file, kind }: { file: File; kind: 'logo' | 'hero' }) =>
      api('POST', `/v1/stores/${store!.id}/brand-image?kind=${kind}`, undefined, { raw: file, headers: { 'content-type': file.type || 'image/jpeg' } }),
    onSuccess: (_d, v) => { toast.push(v.kind === 'logo' ? 'Logo updated' : 'Cover updated'); void qc.invalidateQueries({ queryKey: ['settings'] }); void qc.invalidateQueries({ queryKey: ['lite'] }); },
    onError: (e: any) => toast.push((e as ApiError).message || 'Upload failed', 'bad'),
  });
  const removeBrand = useMutation({
    mutationFn: (kind: 'logo' | 'hero') => api('DELETE', `/v1/stores/${store!.id}/brand-image?kind=${kind}`),
    onSuccess: () => { toast.push('Removed'); void qc.invalidateQueries({ queryKey: ['settings'] }); },
    onError: (e: any) => toast.push((e as ApiError).message || 'Could not remove it', 'bad'),
  });
  const addSlide = useMutation({
    mutationFn: (file: File) => api('POST', `/v1/stores/${store!.id}/slides`, undefined, { raw: file, headers: { 'content-type': file.type || 'image/jpeg' } }),
    onSuccess: () => { toast.push('Slide added'); void qc.invalidateQueries({ queryKey: ['settings'] }); },
    onError: (e: any) => toast.push((e as ApiError).message || 'Upload failed', 'bad'),
  });
  const delSlide = useMutation({
    mutationFn: (i: number) => api('DELETE', `/v1/stores/${store!.id}/slides?i=${i}`),
    onSuccess: () => { toast.push('Slide removed'); void qc.invalidateQueries({ queryKey: ['settings'] }); },
    onError: (e: any) => toast.push((e as ApiError).message || 'Could not remove the slide', 'bad'),
  });
  const addZone = useMutation({
    mutationFn: () => api('POST', `/v1/stores/${store!.id}/lite/zones`, { name: zoneName.trim(), fee_paise: Math.round(Number(zoneFee || 0) * 100) }),
    onSuccess: () => { setZoneName(''); setZoneFee(''); toast.push('Area added'); void qc.invalidateQueries({ queryKey: ['settings'] }); },
    onError: (e: any) => toast.push((e as ApiError).message || 'Could not add', 'bad'),
  });
  const cats: { id: string; name: string; position: number }[] = s?.categories ?? [];
  const [catName, setCatName] = useState('');
  const addCat = useMutation({
    mutationFn: () => api('POST', `/v1/stores/${store!.id}/lite/categories`, { name: catName.trim() }),
    onSuccess: () => { setCatName(''); toast.push('Category added'); void qc.invalidateQueries({ queryKey: ['settings'] }); },
    onError: (e: any) => toast.push(e?.message || 'Could not add the category', 'bad'),
  });
  const renameCat = useMutation({
    mutationFn: ({ id, name }: { id: string; name: string }) => api('PATCH', `/v1/stores/${store!.id}/lite/categories/${id}`, { name }),
    onSuccess: () => { toast.push('Category renamed'); void qc.invalidateQueries({ queryKey: ['settings'] }); void qc.invalidateQueries({ queryKey: ['products'] }); },
    onError: (e: any) => toast.push(e?.message || 'Could not rename it', 'bad'),
  });
  const delCat = useMutation({
    mutationFn: (id: string) => api('DELETE', `/v1/stores/${store!.id}/lite/categories/${id}`),
    onSuccess: () => { toast.push('Category removed'); void qc.invalidateQueries({ queryKey: ['settings'] }); void qc.invalidateQueries({ queryKey: ['products'] }); },
    onError: (e: any) => toast.push(e?.message || 'Could not remove it', 'bad'),
  });
  const moveCat = useMutation({
    mutationFn: ({ id, dir }: { id: string; dir: 'up' | 'down' }) => api('POST', `/v1/stores/${store!.id}/lite/categories/${id}/move`, { dir }),
    onSuccess: () => void qc.invalidateQueries({ queryKey: ['settings'] }),
    onError: (e: any) => toast.push(e?.message || 'Could not move it', 'bad'),
  });
  const delZone = useMutation({
    mutationFn: (id: string) => api('DELETE', `/v1/stores/${store!.id}/lite/zones/${id}`),
    onSuccess: () => { toast.push('Area removed'); void qc.invalidateQueries({ queryKey: ['settings'] }); },
    onError: (e: any) => toast.push(e?.message || 'Could not remove the area', 'bad'),
  });

  const host = storefrontHost(frontUrl);
  const url = host ? `https://${host}` : '';

  const [posterSrc, setPosterSrc] = useState('');
  useEffect(() => {
    if (!url || !ready) return;
    let live = true;
    posterWithFallback({ name: name || store?.name || 'Your shop', url, logoUrl: lite?.store?.logo_url ?? null, color })
      .then((png) => { if (live) setPosterSrc(png); })
      .catch(() => {});
    return () => { live = false; };
  }, [url, ready, name, color, lite?.store?.logo_url, store?.name]);

  useEffect(() => {
    if (!url) { setQr(''); return; }
    let alive = true;
    QRCode.toDataURL(url, { margin: 1, width: 192 })
      .then((d) => { if (alive) setQr(d); })
      .catch(() => { if (alive) setQr(''); });
    return () => { alive = false; };
  }, [url]);
  const zones: { id: string; name: string; fee_paise: number }[] = s?.zones ?? [];
  const slides: string[] = s?.slides ?? [];

  // Editing a storefront that never loaded would save blanks over the seller's real settings,
  // so the form stays closed until the settings are actually here.
  if (sQ.isLoading) return (
    <div className="space-y-4">
      <Skeleton className="h-9 w-56" />
      <Skeleton className="h-28 w-full rounded-card" />
      <Skeleton className="h-64 w-full rounded-card" />
    </div>
  );
  if (sQ.isError) return (
    <div className="rounded-card bg-surface ring-1 ring-line">
      <ErrorState title="Your storefront settings did not load" body="Nothing has changed. Editing stays closed until the shop answers, so a save cannot overwrite your real settings." onRetry={() => void sQ.refetch()} busy={sQ.isFetching} />
    </div>
  );

  return (
    <div className="fade-up">
      <div className="sticky top-14 z-[5] -mx-3 -mt-6 mb-5 border-b border-line bg-bg px-3 pb-2.5 pt-3 sm:-mx-6 sm:px-6 [&>div]:mb-0">
      <PageHead
        title="Storefront"
        subtitle="What buyers see when they open your link"
        actions={<>
          <a href={url || '#'} target="_blank" rel="noreferrer"><Button variant="secondary"><ExternalLink size={13} /> Preview</Button></a>
          <Button variant="primary" loading={patch.isPending} onClick={() => patch.mutate({ name, tagline, about, instagram, address, returns, footer_note: footerNote, whatsapp, brand_color: color, pay_note: payNote, pickup, delivery, paused, notify, slideshow })}>Save all</Button>
        </>}
      />
      </div>

      <div className="-mx-3 mb-3 flex gap-2 overflow-x-auto px-3 pb-1 sm:-mx-6 sm:px-6 lg:hidden [scrollbar-width:none] [&::-webkit-scrollbar]:hidden">
        <StorefrontNav variant="chips" />
      </div>

      <div className="grid grid-cols-1 gap-4 lg:grid-cols-[200px_1fr]">
        <nav className="hidden lg:block">
          <StorefrontNav />
        </nav>

        <div className="space-y-6">
          {/* Who this shop is, stated once, with air around it. Not a card: the page already has a card. */}
          <div className="flex flex-wrap items-center gap-4 border-b border-line pb-6">
            <div className="flex h-14 w-14 shrink-0 items-center justify-center overflow-hidden rounded-[14px] bg-surface2 ring-1 ring-line">
              {s?.logo_url ? <img src={s.logo_url} alt="" className="h-full w-full object-cover" /> : <Store size={20} className="text-mut" />}
            </div>
            <div className="min-w-0 flex-1">
              <p className="truncate text-[17px] font-medium leading-6 tracking-[-.01em] text-ink">{name || store?.name}</p>
              <p className="mt-0.5 flex items-center gap-2 text-xs text-ink2">
                {/* the address arrives with the settings; until then there is no dangling separator */}
                {host && <><span className="min-w-0 flex-1 truncate">{host}</span><span className="text-line">·</span></>}
                <span className={paused ? 'text-bad' : 'text-ok'}>{paused ? 'Paused' : 'Live'}</span>
              </p>
            </div>
            <div className="flex items-center gap-3">
              <span className="text-xs font-medium text-ink2">Pause store</span>
              <Switch checked={paused} onCheckedChange={(v) => { setPaused(v); patch.mutate({ paused: v }); }} label="Pause store" />
            </div>
          </div>

          <div className="overflow-hidden rounded-card bg-surface ring-1 ring-line">
          <Section id="brand" title="Brand" subtitle="The logo and photo buyers see at the top">
            <div className="mt-4 grid grid-cols-1 gap-4 sm:grid-cols-2">
              <div>
                <p className="mb-1.5 text-xs font-semibold">Logo</p>
                <div className="flex items-start gap-3">
                  <Thumb src={s?.logo_url} size={64} rounded="rounded-[12px]" />
                  <div className="flex flex-wrap gap-2">
                    <Button size="sm" loading={uploadBrand.isPending} onClick={() => logoRef.current?.click()}><ImagePlus size={13} /> {s?.logo_url ? 'Replace' : 'Upload'}</Button>
                    {s?.logo_url && <Button size="sm" variant="tertiary" onClick={() => removeBrand.mutate('logo')}>Remove</Button>}
                  </div>
                  <input ref={logoRef} type="file" accept="image/*" hidden onChange={(e) => e.target.files?.[0] && uploadBrand.mutate({ file: e.target.files[0], kind: 'logo' })} />
                </div>
              </div>
              <div>
                <p className="mb-1.5 text-xs font-semibold">Cover photo</p>
                <div className="flex items-start gap-3">
                  <div className="h-16 w-24 shrink-0 overflow-hidden rounded-xl bg-surface2 ring-1 ring-line">
                    {s?.hero_url ? <img src={s.hero_url} alt="" className="h-full w-full object-cover" /> : <div className="flex h-full items-center justify-center text-mut"><Camera size={18} /></div>}
                  </div>
                  <div className="flex flex-wrap gap-2">
                    <Button size="sm" loading={uploadBrand.isPending} onClick={() => heroRef.current?.click()}><ImagePlus size={13} /> {s?.hero_url ? 'Replace' : 'Upload'}</Button>
                    {s?.hero_url && <Button size="sm" variant="tertiary" onClick={() => removeBrand.mutate('hero')}>Remove</Button>}
                  </div>
                  <input ref={heroRef} type="file" accept="image/*" hidden onChange={(e) => e.target.files?.[0] && uploadBrand.mutate({ file: e.target.files[0], kind: 'hero' })} />
                </div>
              </div>
            </div>

            <div className="mt-5 border-t border-line pt-4">
              <div className="flex items-center justify-between">
                <div>
                  <p className="text-sm font-medium">Slideshow</p>
                  <p className="text-2xs text-mut">Rotate up to 4 photos at the top instead of one cover</p>
                </div>
                <Switch checked={slideshow} onCheckedChange={(v) => { setSlideshow(v); patch.mutate({ slideshow: v }); }} label="Slideshow" />
              </div>
              {/* Same slot model as the phone app (store.dart): four squares, a photo or an empty slot,
                  the first two marked required once the slideshow is on. The phone has no reorder. */}
              <div className="mt-3 grid max-w-[380px] grid-cols-4 gap-2">
                {[0, 1, 2, 3].map((i) => {
                  const sl = slides[i];
                  const need = slideshow && i < 2 && !sl;
                  if (sl) {
                    return (
                      <div key={sl} className="group relative aspect-square overflow-hidden rounded-lg ring-1 ring-line">
                        <img src={sl} alt="" className="h-full w-full object-cover" />
                        <button onClick={() => delSlide.mutate(i)} className="absolute right-0.5 top-0.5 rounded-full bg-white/90 p-0.5 text-bad opacity-0 group-hover:opacity-100"><X size={11} /></button>
                      </div>
                    );
                  }
                  if (i === slides.length && slides.length < 4) {
                    return (
                      <button key="add" onClick={() => slideRef.current?.click()} className="flex aspect-square flex-col items-center justify-center rounded-lg border border-dashed border-line text-mut hover:border-ink hover:text-ink">
                        <Plus size={14} /><span className="text-2xs">Slide</span>
                      </button>
                    );
                  }
                  return (
                    <div key={`empty-${i}`} className={`aspect-square rounded-lg ${need ? 'border-[1.5px] border-bad bg-badSoft' : 'bg-surface2'}`}>
                      {need && <span className="flex h-full items-center justify-center px-1 text-center text-[10px] font-semibold text-bad">Required</span>}
                    </div>
                  );
                })}
                <input ref={slideRef} type="file" accept="image/*" hidden onChange={(e) => e.target.files?.[0] && addSlide.mutate(e.target.files[0])} />
              </div>
            </div>
          </Section>

          <Section id="look" title="Look" subtitle="The colour of your store page">
            <div className="mt-4 grid grid-cols-1 gap-4">
              <Field label="Accent colour" help="Buttons and highlights on your store">
                <div className="flex flex-wrap gap-3">
                  {SWATCHES.map((h) => {
                    const on = color.toUpperCase() === h;
                    return (
                      <button key={h} type="button" onClick={() => setColor(h)} aria-label={`Accent colour ${h}`}
                        aria-pressed={on}
                        className="flex h-12 w-12 items-center justify-center rounded-full transition-transform hover:scale-105"
                        style={{ backgroundColor: h, boxShadow: on ? 'inset 0 0 0 3px #1a1a1a' : undefined }}>
                        {on && <Check size={18} className="text-white" />}
                      </button>
                    );
                  })}
                </div>
              </Field>
            </div>
            <div className="mt-3">
              <Field label="Tagline" hint={`${tagline.length}/120`} help="One line under your shop name">
                <Input value={tagline} maxLength={120} onChange={(e) => setTagline(e.target.value)} placeholder="Handpicked ethnic wear, Kochi" />
              </Field>
            </div>
          </Section>

          <Section id="details" title="Store details" subtitle="Name, contact and the words on your page">
            <div className="mt-4 grid grid-cols-1 gap-3 sm:grid-cols-2">
              <Field label="Shop name"><Input value={name} onChange={(e) => setName(e.target.value)} /></Field>
              <Field label="WhatsApp number" help="Orders open a chat with this number"><Input value={whatsapp} onChange={(e) => setWhatsapp(e.target.value)} placeholder="9876543210" /></Field>
              <Field label="Instagram"><Input value={instagram} onChange={(e) => setInstagram(e.target.value)} placeholder="@yourshop" /></Field>
              <Field label="Address"><Input value={address} onChange={(e) => setAddress(e.target.value)} placeholder="Shop 4, MG Road, Kochi" /></Field>
            </div>
            <div className="mt-3 space-y-3">
              <Field label="About" hint={`${about.length}/400`}><TextArea value={about} maxLength={400} onChange={(e) => setAbout(e.target.value)} rows={3} placeholder="A small family shop since 2014…" /></Field>
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <Field label="Returns policy" hint="120"><Input value={returns} maxLength={120} onChange={(e) => setReturns(e.target.value)} placeholder="7 day exchange" /></Field>
                <Field label="Footer note" hint="120"><Input value={footerNote} maxLength={120} onChange={(e) => setFooterNote(e.target.value)} placeholder="Thank you for shopping small" /></Field>
              </div>
            </div>
          </Section>

          <Section id="orders" title="Order types" subtitle="How buyers can get their order">
            <div className="mt-4 space-y-3">
              <div className="flex items-center justify-between rounded-btn bg-surface2 px-3 py-2.5">
                <div><p className="text-sm font-medium">Pickup from shop</p><p className="text-2xs text-mut">Buyer collects it</p></div>
                <Switch checked={pickup} onCheckedChange={(v) => { if (!v && !delivery) return toast.push('Keep at least one order type on', 'bad'); setPickup(v); patch.mutate({ pickup: v }); }} label="Pickup" />
              </div>
              <div className="flex items-center justify-between rounded-btn bg-surface2 px-3 py-2.5">
                <div><p className="text-sm font-medium">Delivery</p><p className="text-2xs text-mut">You deliver, fee set per area</p></div>
                <Switch checked={delivery} onCheckedChange={(v) => { if (!v && !pickup) return toast.push('Keep at least one order type on', 'bad'); setDelivery(v); patch.mutate({ delivery: v }); }} label="Delivery" />
              </div>
            </div>
            {delivery && (
              <div className="mt-4 border-t border-line pt-4">
                <p className="mb-2 text-xs font-semibold">Delivery areas</p>
                <div className="space-y-3">
                  {zones.map((z) => (
                    <div key={z.id} className="flex items-center gap-2 rounded-btn bg-white px-2.5 py-1.5 ring-1 ring-inset ring-line">
                      <span className="text-sm">{z.name}</span>
                      <span className="tnum text-xs text-ink2">{z.fee_paise ? inr(z.fee_paise) : 'Free'}</span>
                      <button onClick={() => delZone.mutate(z.id)} title="Remove this area" aria-label="Remove this area" className="ml-auto relative inline-flex h-7 w-7 items-center justify-center rounded-btn text-mut transition-colors after:absolute after:-inset-2 hover:bg-badSoft hover:text-bad"><Trash2 size={13} /></button>
                    </div>
                  ))}
                  {!zones.length && <p className="text-2xs text-mut">No areas yet. Buyers outside them can still pick up.</p>}
                </div>
                <div className="mt-2 flex gap-2">
                  <Input value={zoneName} onChange={(e) => setZoneName(e.target.value)} placeholder="Area name" className="max-w-[200px]" />
                  <Input value={zoneFee} onChange={(e) => setZoneFee(e.target.value.replace(/[^\d.]/g, ''))} placeholder="Fee" className="max-w-[100px]" />
                  <Button disabled={!zoneName.trim()} loading={addZone.isPending} onClick={() => addZone.mutate()}><Plus size={13} /> Add</Button>
                </div>
              </div>
            )}
          </Section>

          <Section id="categories" title="Categories" subtitle="Group your products so buyers can filter them" action={<Tag size={15} className="text-mut" />}>
            <div className="mt-3 space-y-3">
              {cats.map((c, i) => (
                <div key={c.id} className="flex items-center gap-4 rounded-btn bg-white px-2 py-1 ring-1 ring-inset ring-line">
                  <input
                    defaultValue={c.name}
                    onBlur={(e) => { const v = e.target.value.trim(); if (v && v !== c.name) renameCat.mutate({ id: c.id, name: v }); else if (!v) e.target.value = c.name; }}
                    maxLength={40}
                    className="min-w-0 flex-1 rounded-lg bg-transparent px-1 py-1 text-sm focus:bg-surface2 focus:outline-none"
                  />
                  <button onClick={() => moveCat.mutate({ id: c.id, dir: 'up' })} disabled={i === 0} title="Move up" aria-label={`Move ${c.name} up`} className="relative inline-flex h-7 w-7 items-center justify-center rounded-btn text-mut transition-colors after:absolute after:-inset-2 hover:bg-black/[.06] hover:text-ink disabled:opacity-30"><ArrowUp size={13} /></button>
                  <button onClick={() => moveCat.mutate({ id: c.id, dir: 'down' })} disabled={i === cats.length - 1} title="Move down" aria-label={`Move ${c.name} down`} className="relative inline-flex h-7 w-7 items-center justify-center rounded-btn text-mut transition-colors after:absolute after:-inset-2 hover:bg-black/[.06] hover:text-ink disabled:opacity-30"><ArrowDown size={13} /></button>
                  <button onClick={() => delCat.mutate(c.id)} title={`Remove ${c.name}`} aria-label={`Remove ${c.name}`} className="relative inline-flex h-7 w-7 items-center justify-center rounded-btn text-mut transition-colors after:absolute after:-inset-2 hover:bg-badSoft hover:text-bad"><Trash2 size={13} /></button>
                </div>
              ))}
              {!cats.length && <p className="text-2xs text-mut">No categories yet. Add a few and every product can be filed under one.</p>}
            </div>
            <div className="mt-2 flex gap-2">
              <Input value={catName} onChange={(e) => setCatName(e.target.value)} placeholder="New category" className="max-w-[220px]" maxLength={40}
                onKeyDown={(e) => { if (e.key === 'Enter' && catName.trim()) addCat.mutate(); }} />
              <Button disabled={!catName.trim() || cats.length >= 12} loading={addCat.isPending} onClick={() => addCat.mutate()}><Plus size={13} /> Add</Button>
            </div>
            <p className="mt-2 text-2xs text-mut">Tap a name to rename it. Removing a category leaves its products in place, just unfiled. Up to 12.</p>
          </Section>


          <Section id="payments" title="Payments" subtitle="How buyers pay you">
            <div className="mt-3">
              <Field label="Payment note" hint={`${payNote.length}/200`} help="Shown at checkout. UPI id, or 'cash on delivery'.">
                <TextArea value={payNote} maxLength={200} rows={3} onChange={(e) => setPayNote(e.target.value)} placeholder="UPI: yourname@okhdfcbank. Or pay cash when you pick up." />
              </Field>
            </div>
          </Section>

          <Section id="share" title="Share" subtitle="One link, every order">
            <div className="mt-3 space-y-2">
              {url && <CopyField value={url} label="Copy store link" />}
              <div className="flex gap-2">
                <a href={`https://wa.me/?text=${encodeURIComponent(`${name || store?.name}: ${url}`)}`} target="_blank" rel="noreferrer">
                  <Button variant="secondary" size="sm"><MessageCircle size={13} /> Share on WhatsApp</Button>
                </a>
                <Button variant="secondary" size="sm" onClick={() => navigator.clipboard?.writeText(url)}><Link2 size={13} /> Copy link</Button>
              </div>
              {/* The phone app shows a QR the buyer scans to shop (qr.dart: scan, download, share). */}
              {posterSrc ? (
                <div className="mt-3 rounded-btn border border-line p-3">
                  <div className="flex items-start gap-3">
                    <img src={posterSrc} alt="Shop poster with the code to scan" className="w-[150px] shrink-0 rounded-lg ring-1 ring-line" />
                    <div className="min-w-0">
                      <p className="text-sm font-medium">Counter poster</p>
                      <p className="mt-0.5 text-xs text-ink2">Your shop, the code and the address in one image. Print it, or share it.</p>
                      <div className="mt-2 flex flex-wrap gap-2">
                        <Button variant="secondary" size="sm" loading={posterBusy} onClick={() => void poster('download')}><Download size={13} /> Download poster</Button>
                        <Button variant="secondary" size="sm" loading={posterBusy} onClick={() => void poster('share')}><Share size={13} /> Share</Button>
                      </div>
                    </div>
                  </div>
                </div>
              ) : qr ? (
                <div className="mt-3 flex items-center gap-3 rounded-btn border border-line p-3">
                  <div className="h-[266px] w-[150px] shrink-0 rounded-lg bg-surface2 skel" />
                  <div className="min-w-0"><p className="text-sm font-medium">Counter poster</p><p className="mt-0.5 text-xs text-ink2">Making your poster…</p></div>
                </div>
              ) : null}
            </div>
            <div className="mt-4 border-t border-line pt-3">
              <div className="flex items-center justify-between">
                <div><p className="text-sm font-medium">Order alerts</p><p className="text-2xs text-mut">{notify ? 'A ping for every new order' : 'Alerts are off'}</p></div>
                <Switch checked={notify} onCheckedChange={(v) => { setNotify(v); patch.mutate({ notify: v }); }} label="Notify" />
              </div>
            </div>
            <p className="mt-3 text-2xs text-mut">Changes show on your live store within a minute.</p>
          </Section>
          </div>
        </div>
      </div>
    </div>
  );
}

/**
 * The section index. Its own component on purpose: the page it sits next to is a long form, and
 * re-rendering that form every time the highlighted row changed cost a 60ms long task mid-scroll.
 * Now a change repaints seven links and nothing else.
 */
/** One section of the storefront form. Sections are separated by a hairline, not by a box each: seven
 *  identical cards read as a template, one document reads as a page. */
function Section({ id, title, subtitle, action, children }: { id: string; title: string; subtitle?: string; action?: ReactNode; children: ReactNode }) {
  return (
    <section id={id} className="scroll-mt-[132px] border-t border-line px-5 py-7 first:border-t-0 sm:px-7">
      <div className="flex items-start justify-between gap-4">
        <div className="min-w-0">
          <h2 className="text-[15px] font-medium leading-6 text-ink">{title}</h2>
          {subtitle && <p className="mt-1 text-xs leading-relaxed text-ink2">{subtitle}</p>}
        </div>
        {action}
      </div>
      <div className="mt-5">{children}</div>
    </section>
  );
}

function StorefrontNav({ variant = 'rail' }: { variant?: 'rail' | 'chips' }) {
  const [active, setActive] = useState(SECTIONS[0].id);
  useEffect(() => {
    let raf = 0;
    let last = 0;
    const pick = () => {
      raf = 0;
      let current = SECTIONS[0].id;
      for (const x of SECTIONS) {
        const el = document.getElementById(x.id);
        if (el && el.getBoundingClientRect().top - 140 <= 0) current = x.id;
      }
      setActive((prev) => (prev === current ? prev : current));
    };
    const onScroll = () => {
      const now = Date.now();
      if (now - last < 100) return;
      last = now;
      if (!raf) raf = requestAnimationFrame(pick);
    };
    pick();
    window.addEventListener('scroll', onScroll, { passive: true });
    window.addEventListener('resize', onScroll);
    return () => { window.removeEventListener('scroll', onScroll); window.removeEventListener('resize', onScroll); if (raf) cancelAnimationFrame(raf); };
  }, []);
  // A phone gets the same seven sections as one scrollable chip row: the rail is hidden below lg,
  // and without this the page was one long scroll with no way to jump to Payments or Share.
  if (variant === 'chips') {
    return (
      <>
        {SECTIONS.map((x) => (
          <a key={x.id} href={`#${x.id}`} aria-current={active === x.id ? 'true' : undefined}
            className={active === x.id
              ? 'shrink-0 whitespace-nowrap rounded-full bg-ink px-3 py-1.5 text-xs font-semibold text-white'
              : 'shrink-0 whitespace-nowrap rounded-full bg-white px-3 py-1.5 text-xs font-semibold text-ink2 ring-1 ring-inset ring-line hover:text-ink'}>{x.label}</a>
        ))}
      </>
    );
  }
  return (
    <div className="sticky top-20 space-y-0.5">
      {SECTIONS.map((x) => (
        <a key={x.id} href={`#${x.id}`} aria-current={active === x.id ? 'true' : undefined}
          className={active === x.id
            ? 'block rounded-btn bg-black/[.06] px-2.5 py-1.5 text-sm font-semibold text-ink'
            : 'block rounded-btn px-2.5 py-1.5 text-sm font-medium text-ink2 hover:bg-black/[.05] hover:text-ink'}>{x.label}</a>
      ))}
    </div>
  );
}
