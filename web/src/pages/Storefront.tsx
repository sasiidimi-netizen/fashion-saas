import { useEffect, useRef, useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { ArrowDown, ArrowUp, Camera, ExternalLink, ImagePlus, Link2, MessageCircle, Pause, Plus, Store, Tag, Trash2, X } from 'lucide-react';
import { api, ApiError } from '../lib/api';
import { storefrontHost, useStore } from '../lib/store';
import { inr } from '../lib/format';
import { Badge, Button, Card, CardHead, CopyField, Field, Input, PageHead, Select, Switch, TextArea, useToast, Thumb } from '../components/ui';

const FONTS = [
  { value: 'modern', label: 'Modern' },
  { value: 'classic', label: 'Classic' },
  { value: 'friendly', label: 'Friendly' },
  { value: 'elegant', label: 'Elegant' },
  { value: 'bold', label: 'Bold' },
];
const DAYS: { k: string; label: string }[] = [
  { k: 'mon', label: 'Monday' }, { k: 'tue', label: 'Tuesday' }, { k: 'wed', label: 'Wednesday' },
  { k: 'thu', label: 'Thursday' }, { k: 'fri', label: 'Friday' }, { k: 'sat', label: 'Saturday' }, { k: 'sun', label: 'Sunday' },
];
const SECTIONS = [
  { id: 'brand', label: 'Brand' }, { id: 'look', label: 'Look' }, { id: 'details', label: 'Store details' },
  { id: 'orders', label: 'Order types' }, { id: 'categories', label: 'Categories' }, { id: 'hours', label: 'Hours' }, { id: 'payments', label: 'Payments' }, { id: 'share', label: 'Share' },
];

type Hours = Record<string, { closed: boolean; open: string; close: string }>;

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
  const [font, setFont] = useState('modern');
  const [color, setColor] = useState('#303030');
  const [payNote, setPayNote] = useState('');
  const [pickup, setPickup] = useState(true);
  const [delivery, setDelivery] = useState(true);
  const [paused, setPaused] = useState(false);
  const [notify, setNotify] = useState(true);
  const [slideshow, setSlideshow] = useState(false);
  const [hours, setHours] = useState<Hours | null>(null);
  const [ready, setReady] = useState(false);
  const [zoneName, setZoneName] = useState('');
  const [zoneFee, setZoneFee] = useState('');

  useEffect(() => {
    if (!s || ready) return;
    setName(s.name ?? ''); setTagline(s.tagline ?? ''); setAbout(s.about ?? ''); setInstagram(s.instagram ?? '');
    setAddress(s.address ?? ''); setReturns(s.returns ?? ''); setFooterNote(s.footer_note ?? '');
    setWhatsapp(s.whatsapp ?? ''); setFont(s.font ?? 'modern'); setColor(s.brand_color ?? '#303030');
    setPayNote(s.pay_note ?? ''); setPickup(s.pickup ?? true); setDelivery(s.delivery ?? true);
    setPaused(!!s.paused); setNotify(s.notify ?? true); setSlideshow(!!s.slideshow);
    setHours(s.hours ?? null);
    setReady(true);
  }, [s, ready]);

  const patch = useMutation({
    mutationFn: (body: any) => api('PATCH', `/v1/stores/${store!.id}/lite/settings`, body),
    onSuccess: () => { toast.push('Saved'); void qc.invalidateQueries({ queryKey: ['settings'] }); void qc.invalidateQueries({ queryKey: ['lite'] }); },
    onError: (e: any) => toast.push((e as ApiError).message || 'Could not save', 'bad'),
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
  });
  const addSlide = useMutation({
    mutationFn: (file: File) => api('POST', `/v1/stores/${store!.id}/slides`, undefined, { raw: file, headers: { 'content-type': file.type || 'image/jpeg' } }),
    onSuccess: () => { toast.push('Slide added'); void qc.invalidateQueries({ queryKey: ['settings'] }); },
    onError: (e: any) => toast.push((e as ApiError).message || 'Upload failed', 'bad'),
  });
  const delSlide = useMutation({
    mutationFn: (i: number) => api('DELETE', `/v1/stores/${store!.id}/slides?i=${i}`),
    onSuccess: () => { toast.push('Slide removed'); void qc.invalidateQueries({ queryKey: ['settings'] }); },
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
  });

  const host = storefrontHost(frontUrl) || (store ? `${store.slug}.surge.sh` : '');
  const url = host ? `https://${host}` : '';
  const zones: { id: string; name: string; fee_paise: number }[] = s?.zones ?? [];
  const slides: string[] = s?.slides ?? [];
  const setDay = (k: string, patchDay: Partial<{ closed: boolean; open: string; close: string }>) => {
    const base: Hours = hours ?? Object.fromEntries(DAYS.map((d) => [d.k, { closed: false, open: '10:00', close: '20:00' }]));
    setHours({ ...base, [k]: { ...base[k], ...patchDay } });
  };

  return (
    <div className="fade-up">
      <PageHead
        title="Storefront"
        subtitle="What buyers see when they open your link"
        actions={<>
          <a href={url || '#'} target="_blank" rel="noreferrer"><Button variant="secondary"><ExternalLink size={13} /> Preview</Button></a>
          <Button variant="primary" loading={patch.isPending} onClick={() => patch.mutate({ name, tagline, about, instagram, address, returns, footer_note: footerNote, whatsapp, font, brand_color: color, pay_note: payNote, pickup, delivery, paused, notify, slideshow, hours })}>Save all</Button>
        </>}
      />

      <div className="grid grid-cols-1 gap-4 lg:grid-cols-[200px_1fr]">
        <nav className="hidden lg:block">
          <div className="sticky top-20 space-y-0.5">
            {SECTIONS.map((x) => (
              <a key={x.id} href={`#${x.id}`} className="block rounded-btn px-2.5 py-1.5 text-sm font-medium text-ink2 hover:bg-black/[.05] hover:text-ink">{x.label}</a>
            ))}
          </div>
        </nav>

        <div className="space-y-4">
          <Card className="bg-surface2">
            <div className="flex items-center gap-4">
              <div className="flex h-14 w-14 items-center justify-center overflow-hidden rounded-[12px] bg-white ring-1 ring-line">
                {s?.logo_url ? <img src={s.logo_url} alt="" className="h-full w-full object-cover" /> : <Store size={20} className="text-mut" />}
              </div>
              <div className="min-w-0 flex-1">
                <p className="truncate text-sm font-semibold">{name || store?.name}</p>
                <p className="truncate text-xs text-ink2">{host}</p>
              </div>
              <div className="flex items-center gap-3">
                <Badge tone={paused ? 'bad' : 'ok'} dot>{paused ? 'Paused' : 'Live'}</Badge>
                <div className="flex items-center gap-2 rounded-btn bg-white px-2.5 py-1.5 ring-1 ring-inset ring-line">
                  <Pause size={12} className="text-ink2" />
                  <span className="text-xs font-medium text-ink2">Pause store</span>
                  <Switch checked={paused} onCheckedChange={(v) => { setPaused(v); patch.mutate({ paused: v }); }} label="Pause store" />
                </div>
              </div>
            </div>
          </Card>

          <Card id="brand">
            <CardHead title="Brand" subtitle="Logo and the photo buyers see at the top" />
            <div className="mt-4 grid grid-cols-1 gap-4 sm:grid-cols-2">
              <div>
                <p className="mb-1.5 text-xs font-semibold">Logo</p>
                <div className="flex items-start gap-3">
                  <Thumb src={s?.logo_url} size={64} rounded="rounded-[12px]" />
                  <div className="flex flex-wrap gap-1.5">
                    <Button size="sm" loading={uploadBrand.isPending} onClick={() => logoRef.current?.click()}><ImagePlus size={13} /> {s?.logo_url ? 'Replace' : 'Upload'}</Button>
                    {s?.logo_url && <Button size="sm" variant="tertiary" onClick={() => removeBrand.mutate('logo')}>Remove</Button>}
                  </div>
                  <input ref={logoRef} type="file" accept="image/*" hidden onChange={(e) => e.target.files?.[0] && uploadBrand.mutate({ file: e.target.files[0], kind: 'logo' })} />
                </div>
              </div>
              <div>
                <p className="mb-1.5 text-xs font-semibold">Cover photo</p>
                <div className="flex items-start gap-3">
                  <div className="h-16 w-24 shrink-0 overflow-hidden rounded-[10px] bg-surface2 ring-1 ring-line">
                    {s?.hero_url ? <img src={s.hero_url} alt="" className="h-full w-full object-cover" /> : <div className="flex h-full items-center justify-center text-mut"><Camera size={18} /></div>}
                  </div>
                  <div className="flex flex-wrap gap-1.5">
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
              <div className="mt-3 flex flex-wrap gap-2">
                {slides.map((sl, i) => (
                  <div key={sl} className="group relative h-[64px] w-[84px] overflow-hidden rounded-lg ring-1 ring-line">
                    <img src={sl} alt="" className="h-full w-full object-cover" />
                    <button onClick={() => delSlide.mutate(i)} className="absolute right-0.5 top-0.5 rounded bg-white/90 p-0.5 text-bad opacity-0 group-hover:opacity-100"><X size={11} /></button>
                  </div>
                ))}
                {slides.length < 4 && (
                  <button onClick={() => slideRef.current?.click()} className="flex h-[64px] w-[84px] flex-col items-center justify-center rounded-lg border border-dashed border-line text-mut hover:border-ink hover:text-ink">
                    <Plus size={14} /><span className="text-2xs">Slide</span>
                  </button>
                )}
                <input ref={slideRef} type="file" accept="image/*" hidden onChange={(e) => e.target.files?.[0] && addSlide.mutate(e.target.files[0])} />
              </div>
              {slideshow && slides.length < 2 && <p className="mt-2 text-2xs text-warn">Add at least 2 slides for the slideshow to run.</p>}
            </div>
          </Card>

          <Card id="look">
            <CardHead title="Look" subtitle="The type and accent colour of your store page" />
            <div className="mt-4 grid grid-cols-1 gap-4 sm:grid-cols-2">
              <Field label="Typeface">
                <Select value={font} onChange={(e) => setFont(e.target.value)}>
                  {FONTS.map((f) => <option key={f.value} value={f.value}>{f.label}</option>)}
                </Select>
              </Field>
              <Field label="Accent colour" help="Buttons and highlights on your store">
                <div className="flex items-center gap-2">
                  <input type="color" value={color} onChange={(e) => setColor(e.target.value)} className="h-9 w-12 cursor-pointer rounded-btn border border-line bg-white p-1" />
                  <Input value={color} onChange={(e) => setColor(e.target.value)} className="w-28 uppercase" />
                </div>
              </Field>
            </div>
            <div className="mt-3">
              <Field label="Tagline" hint={`${tagline.length}/120`} help="One line under your shop name">
                <Input value={tagline} maxLength={120} onChange={(e) => setTagline(e.target.value)} placeholder="Handpicked ethnic wear, Kochi" />
              </Field>
            </div>
          </Card>

          <Card id="details">
            <CardHead title="Store details" />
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
          </Card>

          <Card id="orders">
            <CardHead title="Order types" subtitle="How buyers can get their order" />
            <div className="mt-4 space-y-3">
              <div className="flex items-center justify-between rounded-btn bg-surface2 px-3 py-2.5">
                <div><p className="text-sm font-medium">Pickup from shop</p><p className="text-2xs text-mut">Buyer collects it</p></div>
                <Switch checked={pickup} onCheckedChange={(v) => { setPickup(v); if (!v && !delivery) toast.push('Keep at least one order type on', 'bad'); }} label="Pickup" />
              </div>
              <div className="flex items-center justify-between rounded-btn bg-surface2 px-3 py-2.5">
                <div><p className="text-sm font-medium">Delivery</p><p className="text-2xs text-mut">You deliver, fee set per area</p></div>
                <Switch checked={delivery} onCheckedChange={(v) => { setDelivery(v); if (!v && !pickup) toast.push('Keep at least one order type on', 'bad'); }} label="Delivery" />
              </div>
            </div>
            {delivery && (
              <div className="mt-4 border-t border-line pt-4">
                <p className="mb-2 text-xs font-semibold">Delivery areas</p>
                <div className="space-y-1.5">
                  {zones.map((z) => (
                    <div key={z.id} className="flex items-center gap-2 rounded-btn bg-white px-2.5 py-1.5 ring-1 ring-inset ring-line">
                      <span className="text-sm">{z.name}</span>
                      <span className="tnum text-xs text-ink2">{z.fee_paise ? inr(z.fee_paise) : 'Free'}</span>
                      <button onClick={() => delZone.mutate(z.id)} className="ml-auto text-mut hover:text-bad"><Trash2 size={13} /></button>
                    </div>
                  ))}
                  {!zones.length && <p className="text-2xs text-mut">No areas yet. Buyers outside them can still pick up.</p>}
                </div>
                <div className="mt-2 flex gap-2">
                  <Input value={zoneName} onChange={(e) => setZoneName(e.target.value)} placeholder="Area name" className="max-w-[200px]" />
                  <Input value={zoneFee} onChange={(e) => setZoneFee(e.target.value.replace(/[^\d.]/g, ''))} placeholder="Fee ₹" className="max-w-[100px]" />
                  <Button disabled={!zoneName.trim()} loading={addZone.isPending} onClick={() => addZone.mutate()}><Plus size={13} /> Add</Button>
                </div>
              </div>
            )}
          </Card>

          <Card id="categories">
            <CardHead title="Categories" subtitle="Group your products so buyers can filter them" action={<Tag size={15} className="text-mut" />} />
            <div className="mt-3 space-y-1.5">
              {cats.map((c, i) => (
                <div key={c.id} className="flex items-center gap-2 rounded-btn bg-white px-2 py-1 ring-1 ring-inset ring-line">
                  <input
                    defaultValue={c.name}
                    onBlur={(e) => { const v = e.target.value.trim(); if (v && v !== c.name) renameCat.mutate({ id: c.id, name: v }); else if (!v) e.target.value = c.name; }}
                    maxLength={40}
                    className="min-w-0 flex-1 rounded-[6px] bg-transparent px-1 py-1 text-sm focus:bg-surface2 focus:outline-none"
                  />
                  <button onClick={() => moveCat.mutate({ id: c.id, dir: 'up' })} disabled={i === 0} title="Move up" className="text-mut hover:text-ink disabled:opacity-30"><ArrowUp size={13} /></button>
                  <button onClick={() => moveCat.mutate({ id: c.id, dir: 'down' })} disabled={i === cats.length - 1} title="Move down" className="text-mut hover:text-ink disabled:opacity-30"><ArrowDown size={13} /></button>
                  <button onClick={() => delCat.mutate(c.id)} title={`Remove ${c.name}`} className="text-mut hover:text-bad"><Trash2 size={13} /></button>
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
          </Card>

          <Card id="hours">
            <CardHead title="Opening hours" subtitle="Shown on your store, and used to say open or closed" />
            <div className="mt-4 space-y-1.5 max-[839px]:space-y-3">
              {DAYS.map((d) => {
                const h = hours?.[d.k];
                return (
                  <div key={d.k} className="flex flex-wrap items-center gap-2">
                    <span className="w-24 text-xs font-medium text-ink2">{d.label}</span>
                    <Switch checked={!h?.closed} onCheckedChange={(v) => setDay(d.k, { closed: !v })} label={`${d.label} open`} />
                    <div className="flex items-center gap-1.5 max-[839px]:w-full">
                      <Input type="time" value={h?.open ?? '10:00'} disabled={h?.closed} onChange={(e) => setDay(d.k, { open: e.target.value })} className="h-8 w-[132px] tabular-nums max-[839px]:w-full max-[839px]:min-w-0" />
                      <span className="text-2xs text-mut">to</span>
                      <Input type="time" value={h?.close ?? '20:00'} disabled={h?.closed} onChange={(e) => setDay(d.k, { close: e.target.value })} className="h-8 w-[132px] tabular-nums max-[839px]:w-full max-[839px]:min-w-0" />
                    </div>
                  </div>
                );
              })}
            </div>
            <p className="mt-2 text-2xs text-mut">Times are IST. A late closing time (like 01:00) runs past midnight.</p>
          </Card>

          <Card id="payments">
            <CardHead title="Payments" subtitle="How buyers pay you" />
            <div className="mt-3">
              <Field label="Payment note" hint={`${payNote.length}/200`} help="Shown at checkout. UPI id, or 'cash on delivery'.">
                <TextArea value={payNote} maxLength={200} rows={3} onChange={(e) => setPayNote(e.target.value)} placeholder="UPI: yourname@okhdfcbank. Or pay cash when you pick up." />
              </Field>
            </div>
          </Card>

          <Card id="share">
            <CardHead title="Share" subtitle="One link, every order" action={<Badge tone="ok" dot>Live</Badge>} />
            <div className="mt-3 space-y-2">
              {url && <CopyField value={url} label="Copy store link" />}
              <div className="flex gap-2">
                <a href={`https://wa.me/?text=${encodeURIComponent(`${name || store?.name}: ${url}`)}`} target="_blank" rel="noreferrer">
                  <Button variant="secondary" size="sm"><MessageCircle size={13} /> Share on WhatsApp</Button>
                </a>
                <Button variant="secondary" size="sm" onClick={() => navigator.clipboard?.writeText(url)}><Link2 size={13} /> Copy link</Button>
              </div>
            </div>
            <div className="mt-4 border-t border-line pt-3">
              <div className="flex items-center justify-between">
                <div><p className="text-sm font-medium">Order notifications</p><p className="text-2xs text-mut">Tell me on WhatsApp when an order comes in</p></div>
                <Switch checked={notify} onCheckedChange={(v) => { setNotify(v); patch.mutate({ notify: v }); }} label="Notify" />
              </div>
            </div>
            <p className="mt-3 text-2xs text-mut">Changes show on your live store within a minute.</p>
          </Card>
        </div>
      </div>
    </div>
  );
}
