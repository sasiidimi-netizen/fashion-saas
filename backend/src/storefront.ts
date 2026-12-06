import type { FastifyInstance } from 'fastify';
import type { Db } from './db.js';
import { themeById, themeCss } from './themes.js';
import { CSS_V2 } from './storefront_v2.js';
import { sectionsFor, type Section } from './sections.js';

// Star rating row (values only; unicode stars, no third-party assets).
const stars = (n: number, label?: string) => `<span class="stars"${label ? ` aria-label="${esc(label)}"` : ' aria-hidden="true"'}>${[1, 2, 3, 4, 5].map((i) => `<span class="${i <= Math.round(n) ? 'on' : 'sf'}">★</span>`).join('')}</span>`;

// Server-rendered customer storefront (spec section 6). Plain HTML + a small amount of progressive JS.
// Every value that reaches HTML goes through esc(). Prices and stock come from the database.

export const esc = (s: unknown) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]!));
export const rs = (p: number | string) => { const n = Number(p) / 100; return '₹' + n.toLocaleString('en-IN', { minimumFractionDigits: Number.isInteger(n) ? 0 : 2, maximumFractionDigits: 2 }); };
// Cloudinary delivery URLs get automatic format/quality and a width cap. Other URLs pass through.
export const img = (url: string, w: number) => (url.includes('res.cloudinary.com') && url.includes('/upload/') ? url.replace('/upload/', `/upload/f_auto,q_auto,w_${w}/`) : url);

const ORDER=['XXS','XS','S','M','L','XL','XXL','XXXL','2XL','3XL','4XL','FREE','FREE SIZE'];
export const sizeSort=(a:string,b:string)=>{const f=(x:string)=>{const i=ORDER.indexOf(x.toUpperCase());return i>=0?[0,i,'']:/^\d+$/.test(x)?[1,Number(x),'']:[2,0,x]};const A=f(a),B=f(b);return A[0]!==B[0]?(A[0] as number)-(B[0] as number):A[1]!==B[1]?(A[1] as number)-(B[1] as number):String(A[2]).localeCompare(String(B[2]))};
export const CSS = `
:root{--canvas:#F7F8F6;--surface:#fff;--ink:#17211D;--mut:#5E6B65;--line:#E3E8E4;--pri:#245B4A;--tint:#EAF2EE;--sand:#C28B5A;--err:#B3261E;--ok:#1E7B4F;--r:12px}
*{box-sizing:border-box}html{-webkit-text-size-adjust:100%}
body{margin:0;font:16px/1.5 Inter,system-ui,-apple-system,"Segoe UI",Roboto,"Noto Sans Malayalam",sans-serif;background:var(--canvas);color:var(--ink)}
a{color:inherit;text-decoration:none}img{max-width:100%;display:block}
.wrap{max-width:1120px;margin:0 auto;padding:0 16px}
.top{position:sticky;top:0;z-index:20;background:rgba(247,248,246,.96);border-bottom:1px solid var(--line)}
.top .wrap{display:flex;align-items:center;justify-content:space-between;height:56px}
.brand{display:flex;align-items:center;font-weight:700;font-size:18px;letter-spacing:-.01em;color:var(--pri)}
.nav{display:flex;gap:18px;align-items:center;font-size:15px}.nav a{color:var(--mut)}.nav a:hover{color:var(--ink)}
.brand .bn{min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.cartbtn{position:relative;display:inline-flex;align-items:center;gap:6px;color:var(--ink)!important;font-weight:600;min-height:44px}
@media(max-width:380px){.top .wrap{gap:8px}.top .nav{gap:10px;min-width:0}.top .brand{min-width:0;font-size:16px}.top .sf-hd{display:none}}
@media(max-width:520px){.top .wrap{gap:8px}.top .nav{gap:12px;min-width:0}.top .brand{min-width:0}.top .sf-hd{display:none}}
body:not(.v2) h1,body:not(.v2) h2,body:not(.v2) .desc,body:not(.v2) p,body:not(.v2) a.chip{overflow-wrap:anywhere}
.badge{background:var(--pri);color:#fff;border-radius:99px;font-size:12px;min-width:20px;height:20px;line-height:20px;text-align:center;padding:0 6px}
.hero{background:var(--tint);border-bottom:1px solid var(--line)}
.hero .wrap{padding:44px 16px 40px}
.hero h1{margin:0 0 8px;font-size:clamp(28px,6vw,44px);line-height:1.1;letter-spacing:-.02em;color:var(--pri)}
.hero.img{position:relative;background:#17211D;aspect-ratio:1100/614;max-height:min(72vh,560px);display:flex;align-items:flex-end;border:0}.hero.img>img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}.hero.img:after{content:'';position:absolute;inset:0;background:linear-gradient(0deg,rgba(23,33,29,.72),rgba(23,33,29,0) 65%)}.hero.img .wrap{position:relative;z-index:2;padding:0 16px 32px}.hero.img h1,.hero.img p{color:#fff}.btn.sand{background:var(--sand)}
.hero p{margin:0 0 20px;color:var(--mut);max-width:560px}
.btn{display:inline-flex;align-items:center;justify-content:center;min-height:48px;padding:0 22px;border-radius:var(--r);background:var(--pri);color:#fff;font:600 16px Inter,system-ui,sans-serif;border:0;cursor:pointer}
.btn.sec{background:var(--surface);color:var(--pri);border:1px solid var(--pri)}.btn[disabled]{opacity:.45;cursor:not-allowed}
.btn.block{width:100%}
h1,h2,h3,.hero h1,.brand{font-family:var(--fhead,inherit)}
h2.sec{font-size:22px;letter-spacing:-.01em;margin:32px 0 14px}
.chips{display:flex;gap:8px;flex-wrap:wrap;margin:14px 0}
.chip{display:inline-flex;align-items:center;min-height:40px;padding:0 16px;border-radius:99px;border:1px solid var(--line);background:var(--surface);font-size:14px}
.chip.on{background:var(--pri);color:#fff;border-color:var(--pri)}
.stars{font-size:14px;letter-spacing:2px;color:var(--ink)}.stars .sf{color:#C9CFCB}
.rev{border-top:1px solid var(--line);padding:14px 0}.rev .who{font-weight:600;font-size:14px;margin-top:4px}.rev .when{font-size:12px;color:var(--mut);margin-top:4px}
.rt{max-width:640px;margin:0 auto;text-align:center;padding:8px 0}.rt p{color:var(--mut)}
.iwt{display:grid;gap:20px;align-items:center;margin:28px 0}
@media(min-width:720px){.iwt{grid-template-columns:1fr 1fr;gap:40px}}
.iwt .im{aspect-ratio:4/3;background:var(--tint);border-radius:var(--r);overflow:hidden}.iwt .im img{width:100%;height:100%;object-fit:cover}
.iwt h2{margin:0 0 10px;font-size:22px;letter-spacing:-.01em}.iwt p{color:var(--mut);margin:0 0 16px}
.grid{display:grid;grid-template-columns:repeat(2,1fr);gap:14px}
@media(min-width:720px){.grid{grid-template-columns:repeat(3,1fr);gap:20px}}@media(min-width:1000px){.grid{grid-template-columns:repeat(4,1fr)}}
.card{background:var(--surface);border:1px solid var(--line);border-radius:var(--r);overflow:hidden;display:block}
.ph{aspect-ratio:4/5;background:var(--tint);position:relative;overflow:hidden}.ph img{width:100%;height:100%;object-fit:cover}
.ph.none{display:flex;align-items:center;justify-content:center;color:var(--pri);font-size:34px;font-weight:700}
.tag{position:absolute;left:8px;top:8px;background:var(--sand);color:#fff;font-size:12px;font-weight:600;padding:2px 8px;border-radius:99px}
.tag.out{background:var(--ink)}
.cb{padding:10px 12px 14px}.cb .t{font-size:15px;font-weight:500;line-height:1.3;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;min-height:39px}
.price{font-weight:700}.was{color:var(--mut);text-decoration:line-through;font-weight:400;margin-left:6px;font-size:14px}.off{color:var(--ok);font-size:13px;margin-left:6px;font-weight:600}
.mut{color:var(--mut)}
.bar{display:flex;gap:10px;align-items:center;justify-content:space-between;margin:16px 0;flex-wrap:wrap}
select,input,textarea{font:inherit;width:100%;min-height:48px;padding:10px 12px;border:1px solid var(--line);border-radius:var(--r);background:var(--surface);color:var(--ink)}
label{display:block;font-size:14px;font-weight:500;margin:12px 0 4px}
.flt{background:var(--surface);border:1px solid var(--line);border-radius:var(--r);padding:0 14px;margin:10px 0}
.flt summary{min-height:48px;display:flex;align-items:center;font-weight:600;cursor:pointer}
.flt form{padding-bottom:14px}.two{display:grid;grid-template-columns:1fr 1fr;gap:10px}
.gal{display:flex;overflow-x:auto;scroll-snap-type:x mandatory;gap:0;border-radius:var(--r);background:var(--tint)}
.gal .s{flex:0 0 100%;scroll-snap-align:center;aspect-ratio:9/10}.gal img{width:100%;height:100%;object-fit:cover}
.thumbs{display:flex;gap:8px;margin-top:8px;overflow-x:auto}.thumbs a{flex:0 0 64px;aspect-ratio:1;border-radius:8px;overflow:hidden;border:1px solid var(--line)}.thumbs img{width:100%;height:100%;object-fit:cover}
.pdp{display:grid;gap:20px;padding-top:12px}@media(min-width:860px){.pdp{grid-template-columns:1.1fr 1fr;gap:40px}}@media(min-width:860px){.pdp>div:first-child{display:flex;flex-direction:row-reverse;gap:12px;align-items:flex-start}.pdp>div:first-child>.gal,.pdp>div:first-child>.galw{flex:1;min-width:0}.pdp .thumbs{flex-direction:column;margin-top:0;flex:none}}
.opts{display:flex;gap:8px;flex-wrap:wrap}
.opt{min-width:48px;min-height:48px;padding:0 14px;border:1px solid var(--line);border-radius:var(--r);background:var(--surface);font:500 15px Inter,system-ui,sans-serif;cursor:pointer;color:var(--ink)}
.opt[aria-pressed=true]{border-color:var(--pri);background:var(--tint);color:var(--pri);box-shadow:inset 0 0 0 1px var(--pri)}
.opt[disabled]{color:#9aa5a0;background:repeating-linear-gradient(135deg,#fff,#fff 6px,#f0f2f1 6px,#f0f2f1 12px);text-decoration:line-through;cursor:not-allowed}
.qty{display:inline-flex;align-items:center;border:1px solid var(--line);border-radius:var(--r);background:var(--surface)}
.qty button{width:48px;height:48px;border:0;background:none;font-size:20px;cursor:pointer;color:var(--ink)}.qty span{min-width:36px;text-align:center;font-weight:600}
.buy{position:fixed;left:0;right:0;bottom:0;z-index:30;background:var(--surface);border-top:1px solid var(--line);padding:10px 16px calc(10px + env(safe-area-inset-bottom));display:flex;gap:10px}
.buy .btn{flex:1}
@media(min-width:860px){.buy{position:static;border:0;padding:0;background:none}}
.pol{border-top:1px solid var(--line);margin-top:18px}.pol details{border-bottom:1px solid var(--line)}.pol summary{min-height:52px;display:flex;align-items:center;font-weight:600;cursor:pointer}.pol p{margin:0 0 14px;color:var(--mut)}
.row{display:flex;justify-content:space-between;gap:12px;padding:8px 0}.row.tot{border-top:1px solid var(--line);font-weight:700;font-size:18px;margin-top:6px;padding-top:14px}
.line>div{min-width:0}.line{display:flex;gap:12px;padding:14px 0;border-bottom:1px solid var(--line)}.line .th{flex:0 0 72px;aspect-ratio:4/5;border-radius:8px;overflow:hidden;background:var(--tint)}.line .th img{width:100%;height:100%;object-fit:cover}
.box{background:var(--surface);border:1px solid var(--line);border-radius:var(--r);padding:16px}
.err{color:var(--err);font-size:14px;margin:6px 0}.note{background:var(--tint);border-radius:var(--r);padding:12px 14px;color:var(--pri);font-size:14px}
.empty{text-align:center;padding:56px 16px}.empty h2{margin:0 0 6px}
footer{margin-top:56px;background:var(--surface);border-top:1px solid var(--line);padding:28px 0 90px;color:var(--mut);font-size:14px}
footer .cols{display:flex;gap:28px;flex-wrap:wrap;justify-content:space-between}footer a{display:block;padding:6px 0}footer b{color:var(--ink)}
.crumb{font-size:14px;color:var(--mut);padding:14px 0 0}.skip{position:absolute;left:-999px}.skip:focus{left:8px;top:8px;background:#fff;padding:8px;z-index:99}
:focus-visible{outline:3px solid var(--sand);outline-offset:2px}
.sf-hd{display:flex;align-items:center}
`;

type Store = { id: string; slug: string; about: string; status: string; theme_id: string; home_layout: string[]; sections: unknown; menus: unknown; serviceable_pincodes: string[]; name: string; shipping_flat_paise: string; cod_enabled: boolean; cod_fee_paise: string; tagline: string; brand_color: string | null; hero_url: string | null; logo_url: string | null; contact_phone: string; whatsapp_order_enabled: boolean; whatsapp_number: string; contact_email: string; instagram: string; address: string; policy_shipping: string; policy_returns: string; policy_privacy: string; policy_terms: string; announcement: string; size_guide: { size: string; chest_cm?: number; waist_cm?: number; hip_cm?: number; length_cm?: number; shoulder_cm?: number }[] };
const mix = (hex: string, t: number) => '#' + [1, 3, 5].map((i) => Math.round(parseInt(hex.slice(i, i + 2), 16) * (1 - t) + 255 * t).toString(16).padStart(2, '0')).join('');
const lum = (hex: string) => { const c = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255).map((v) => (v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4)); return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]; };

export function registerStorefront(app: FastifyInstance, db: Db, opts: { simulator: boolean }) {
  const html = (reply: any, code: number, body: string) => reply.code(code).header('content-type', 'text/html; charset=utf-8').header('cache-control', 'no-cache').send(body);

  async function getStore(slug: string): Promise<Store | undefined> {
    await loadMaintenance();
    return (await db.query<Store>("select about,id,slug,name,status,theme_id,home_layout,sections,menus,serviceable_pincodes,shipping_flat_paise,cod_enabled,cod_fee_paise,tagline,brand_color,hero_url,logo_url,contact_phone,whatsapp_order_enabled,whatsapp_number,contact_email,instagram,address,policy_shipping,policy_returns,policy_privacy,policy_terms,announcement,size_guide from stores where slug=$1 and status<>'draft'", [slug])).rows[0];
  }

  // 7.6: platform-wide incident/maintenance banner, set by the platform admin without a redeploy.
  let maintenanceMsg = '';
  const loadMaintenance = async () => {
    maintenanceMsg = String(((await db.query<any>("select value from platform_settings where key='maintenance_message'")).rows[0]?.value ?? '')).slice(0, 300);
  };

    // 5.9: a paused (seller break) or suspended (platform) store shows a friendly page, not a 404.
  const pausedStore = (reply: any, s: Store) => {
    const suspended = s.status === 'suspended';
    return html(reply, 200, layout(s, { title: `${s.name} | ${suspended ? 'Unavailable' : 'Taking a break'}`, noindex: true, body: `<div class="wrap empty">
<h2>${suspended ? 'This store is unavailable' : 'We are taking a short break'}</h2>
<p class="mut">${suspended ? 'This store is not taking orders at the moment.' : `${esc(s.name)} is paused and not taking orders right now. Please check back soon.`}</p>
${s.instagram ? `<a class="btn sec" href="https://instagram.com/${esc(s.instagram)}" rel="noopener">Follow @${esc(s.instagram)} for updates</a>` : ''}</div>` }));
  };

  // Optional "Order now" over WhatsApp: a plain wa.me link, no provider. Number = WhatsApp number, else the store phone.
  const waNumber = (s: Store) => { if (!s.whatsapp_order_enabled) return ''; const d = String(s.whatsapp_number || s.contact_phone || '').replace(/\D/g, '').slice(-10); return /^[6-9]\d{9}$/.test(d) ? '91' + d : ''; };

  // 5.16: count storefront events with no personal data whatsoever.
  const track = (storeId: string, kind: string, productId?: string) =>
    db.query('insert into store_events(store_id,kind,product_id) values($1,$2,$3)', [storeId, kind, productId ?? null]).catch(() => {});

  // Absolute page URL for Open Graph tags (link previews need absolute image URLs).
  const originOf = (req: any) => `${req.protocol || 'https'}://${req.headers.host ?? ''}`;
  const ogImg = (req: any, url: string | null | undefined, w = 1200) => {
    if (!url || url.startsWith('data:')) return undefined;
    const u = img(url, w);
    return u.startsWith('http') ? u : originOf(req) + u;
  };

  const theme = (s: Store | null) => (s?.brand_color && (1.05 / (lum(s.brand_color) + 0.05)) >= 4.5 ? s.brand_color : '#245B4A');
  const ICONS = {
    bag: '<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" aria-hidden="true"><path d="M6 8h12l1 12H5L6 8z"/><path d="M9 8V6a3 3 0 0 1 6 0v2"/></svg>',
    search: '<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" aria-hidden="true"><circle cx="11" cy="11" r="7"/><path d="m20 20-3.8-3.8"/></svg>',
    menu: '<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" aria-hidden="true"><path d="M3 6h18M3 12h18M3 18h18"/></svg>',
    trash: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" aria-hidden="true"><path d="M4 7h16M9 7V5h6v2m-8 0 1 13h8l1-13"/></svg>',
    filter: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" aria-hidden="true" style="vertical-align:-4px"><path d="M4 6h16M7 12h10M10 18h4"/></svg>',
  };
  // Seller-editable menus (Phase 4): when a menu has no custom items the built-in
  // links render, so existing stores never change. '/x' links resolve under /s/:slug.
  type MenuLink = { label: string; href: string };
  const menuLinks = (s: Store, which: 'header' | 'footer', base: string): MenuLink[] | null => {
    const m = (s.menus as any)?.[which];
    if (!Array.isArray(m) || !m.length) return null;
    const out: MenuLink[] = [];
    for (const it of m) {
      if (typeof it?.label !== 'string' || !it.label.trim() || typeof it?.url !== 'string' || !/^(\/|https:\/\/)/.test(it.url)) continue;
      out.push({ label: it.label.slice(0, 40), href: it.url.startsWith('/') ? `${base}${it.url === '/' ? '' : it.url}` : it.url });
    }
    return out.length ? out : null;
  };
  function layout(s: Store | null, o: { title: string; desc?: string; body: string; canonical?: string; ld?: object; noindex?: boolean; script?: string; buybar?: string; image?: string }) {
    const name = s ? s.name : 'Store';
    const base = s ? `/s/${encodeURIComponent(s.slug)}` : '';
    const th = themeById(s?.theme_id);
    const v2 = th.id !== 'classic';
    const hdr = s ? (menuLinks(s, 'header', base) ?? [{ label: 'Shop', href: `${base}/shop` }, { label: 'Collections', href: `${base}/collections` }, { label: 'About', href: `${base}/policy/about` }, { label: 'Contact', href: `${base}/policy/contact` }]) : [];
    const ftr = s ? (menuLinks(s, 'footer', base) ?? [{ label: 'All products', href: `${base}/shop` }, { label: 'Collections', href: `${base}/collections` }, { label: 'Shipping', href: `${base}/policy/shipping` }, { label: 'Returns and exchanges', href: `${base}/policy/returns` }]) : [];
    const searchForm = (cls: string) => `<form method="get" action="${base}/shop" role="search" class="sf-${cls}"><input type="search" name="q" placeholder="Search" aria-label="Search products" style="width:110px;min-height:36px;padding:6px 10px;border:1px solid var(--border);border-radius:999px;font-size:14px"></form>`;
    const headerV2 = s ? `${maintenanceMsg ? `<div style="background:#b3261e;color:#fff;text-align:center;font-size:13px;padding:8px 16px">${esc(maintenanceMsg)}</div>` : ''}
${s.announcement ? `<div class="annc">${esc(s.announcement)}</div>` : ''}
<header class="top"><div class="wrap"><button class="hmenu" id="hmenu" aria-label="Open menu" aria-controls="drawer">${ICONS.menu}</button><a class="brand" href="${base}">${s.logo_url ? `<img src="${esc(img(s.logo_url, 96))}" alt="" width="32" height="32" style="width:32px;height:32px;border-radius:50%;object-fit:cover;margin-right:8px">` : ''}<span class="bn">${esc(name)}</span></a>
<nav class="nav" aria-label="Main">${hdr.map((l) => `<a class="nl" href="${esc(l.href)}">${esc(l.label)}</a>`).join('')}${searchForm('ds')}<button class="iconbtn" id="hsearch" aria-label="Search" aria-controls="sbar">${ICONS.search}</button><a class="iconbtn" href="${base}/cart" aria-label="Cart">${ICONS.bag}<span class="badge" id="cc">0</span></a></nav></div></header>
<div class="sbar" id="sbar"><div class="wrap">${searchForm('ms')}</div></div>
<div class="scrim" id="scrim"></div><div class="drawer" id="drawer" aria-label="Menu">${searchForm('dm')}<a href="${base}">Home</a>${hdr.map((l) => `<a href="${esc(l.href)}">${esc(l.label)}</a>`).join('')}</div>` : '';
    const footerV2 = s ? `<footer><div class="wrap"><div class="fgrid"><div><div class="ft">${esc(s.name)}</div><div class="mut">Shipping ${Number(s.shipping_flat_paise) ? rs(s.shipping_flat_paise) : 'free'}${s.cod_enabled ? ' · Cash on delivery available' : ''}</div>${s.address ? `<div class="mut">${esc(s.address)}</div>` : ''}${s.contact_phone ? `<a href="tel:+91${esc(s.contact_phone)}">+91 ${esc(s.contact_phone)}</a>` : ''}${s.contact_email ? `<a href="mailto:${esc(s.contact_email)}">${esc(s.contact_email)}</a>` : ''}${s.instagram ? `<a href="https://instagram.com/${esc(s.instagram)}" rel="noopener">Instagram @${esc(s.instagram)}</a>` : ''}</div>
<div><div class="ft">Quick links</div>${ftr.map((l) => `<a href="${esc(l.href)}">${esc(l.label)}</a>`).join('')}</div>
<div><div class="ft">Info</div><a href="${base}/policy/about">About us</a><a href="${base}/policy/contact">Contact</a><a href="${base}/policy/privacy">Privacy</a><a href="${base}/policy/terms">Terms</a></div></div><div class="copy">© ${new Date().getFullYear()} ${esc(s.name)}</div></div></footer>` : '';
    const drawerScript = v2 && s ? `(function(){var m=document.getElementById('hmenu'),d=document.getElementById('drawer'),c=document.getElementById('scrim');function t(o){d.classList.toggle('open',o);c.classList.toggle('open',o)}if(m){m.onclick=function(){t(!d.classList.contains('open'))};c.onclick=function(){t(false)}}var hs=document.getElementById('hsearch'),sb=document.getElementById('sbar');if(hs&&sb){hs.onclick=function(){sb.classList.toggle('open');var i=sb.querySelector('input');if(i&&sb.classList.contains('open'))i.focus()}}})();` : '';
    return `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<title>${esc(o.title)}</title>${o.desc ? `<meta name="description" content="${esc(o.desc)}">` : ''}${o.noindex ? '<meta name="robots" content="noindex">' : ''}
${o.canonical ? `<link rel="canonical" href="${esc(o.canonical)}">` : ''}<meta property="og:title" content="${esc(o.title)}"><meta property="og:type" content="website">${o.desc ? `<meta property="og:description" content="${esc(o.desc)}">` : ''}${o.image ? `<meta property="og:image" content="${esc(o.image)}">` : ''}
<link rel="icon" href="${s?.logo_url ? esc(img(s.logo_url, 64)) : '/static/favicon.svg'}" type="${s?.logo_url ? 'image/png' : 'image/svg+xml'}">
<meta name="theme-color" content="${esc(theme(s))}"><link rel="stylesheet" href="/static/store.css">${s ? `<style>${themeCss(themeById(s.theme_id))}</style>` : ''}
${s && theme(s) !== '#245B4A' ? `<style>:root{--pri:${theme(s)};--tint:${mix(theme(s), 0.9)}}</style>` : ''}${v2 ? `<style>${CSS_V2}</style>` : ''}${o.ld ? `<script type="application/ld+json">${JSON.stringify(o.ld).replace(/</g, '\\u003c')}</script>` : ''}</head><body${v2 ? ` class="v2 t-${th.id}"` : ''}>
<a class="skip" href="#main">Skip to content</a>
${v2 ? headerV2 : `<header class="top"><div class="wrap"><a class="brand" href="${base}">${s?.logo_url ? `<img src="${esc(img(s.logo_url, 96))}" alt="" width="32" height="32" style="width:32px;height:32px;border-radius:50%;object-fit:cover;margin-right:8px">` : ''}<span class="bn">${esc(name)}</span></a>
<nav class="nav" aria-label="Main">${s ? searchForm('hd') : ''}<a href="${base}/shop">Shop</a><a class="cartbtn" href="${base}/cart" aria-label="Cart">Cart <span class="badge" id="cc">0</span></a></nav></div></header>
${maintenanceMsg ? `<div style="background:#b3261e;color:#fff;text-align:center;font-size:13px;padding:8px 16px">${esc(maintenanceMsg)}</div>` : ''}
${s?.announcement ? `<div style="background:var(--pri);color:#fff;text-align:center;font-size:13px;padding:8px 16px">${esc(s.announcement)}</div>` : ''}`}
<main id="main">${o.body}</main>
${v2 ? footerV2 : (s ? `<footer><div class="wrap"><div class="cols"><div><b>${esc(s.name)}</b><div>Shipping ${Number(s.shipping_flat_paise) ? rs(s.shipping_flat_paise) : 'free'}${s.cod_enabled ? ' · Cash on delivery available' : ''}</div>${s.address ? `<div>${esc(s.address)}</div>` : ''}${s.contact_phone ? `<a href="tel:+91${esc(s.contact_phone)}">+91 ${esc(s.contact_phone)}</a>` : ''}${s.contact_email ? `<a href="mailto:${esc(s.contact_email)}">${esc(s.contact_email)}</a>` : ''}${s.instagram ? `<a href="https://instagram.com/${esc(s.instagram)}" rel="noopener">Instagram @${esc(s.instagram)}</a>` : ''}</div>
<div>${ftr.filter((l) => l.href !== `${base}/collections`).map((l) => `<a href="${esc(l.href)}">${esc(l.label)}</a>`).join('')}</div>
<div><a href="${base}/policy/about">About us</a><a href="${base}/policy/contact">Contact</a><a href="${base}/policy/privacy">Privacy</a><a href="${base}/policy/terms">Terms</a></div></div></div></footer>` : '')}
${o.buybar ?? ''}
<script>window.SLUG=${JSON.stringify(s?.slug ?? '')};${drawerScript}window.RS=function(p){var n=p/100;return '₹'+n.toLocaleString('en-IN',{minimumFractionDigits:n%1?2:0,maximumFractionDigits:2})};(function(){try{var c=JSON.parse(localStorage.getItem('cart:'+window.SLUG)||'{}');var n=0;for(var k in c)n+=c[k];document.getElementById('cc').textContent=n}catch(e){}})()</script>
${o.script ? `<script>${o.script}</script>` : ''}</body></html>`;
  }

  const notFound = (reply: any, s: Store | null = null) =>
    html(reply, 404, layout(s, { title: 'Not found', noindex: true, body: `<div class="wrap empty"><h2>This page is not available</h2><p class="mut">The store or product you opened may have moved or is not open yet.</p>${s ? `<a class="btn" href="/s/${encodeURIComponent(s.slug)}/shop">Browse products</a>` : ''}</div>` }));

  type P = { id: string; title: string; description: string; short_description: string; brand: string; price_paise: string; compare_at_paise: string | null;
    compare_at_start: string | null; compare_at_end: string | null; seo_title: string; seo_description: string; category_id: string | null; created_at: string;
    images: string[]; variants: { id: string; size: string; colour: string; price_paise: string; avail: number }[] };
  // 5.5F: a product is visible only inside its publication window; featured products list first.
  const PUB = `p.status='active' and (p.publish_at is null or p.publish_at<=now()) and (p.unpublish_at is null or p.unpublish_at>now())`;
  async function products(s: Store): Promise<P[]> {
    return (await db.query<P>(
      `select p.id,p.title,p.description,p.short_description,p.brand,p.price_paise,p.compare_at_paise,p.compare_at_start,p.compare_at_end,p.seo_title,p.seo_description,p.category_id,p.created_at,
        (select coalesce(json_agg(i.url order by i.position,i.created_at),'[]'::json) from product_images i where i.product_id=p.id) as images,
        (select coalesce(json_agg(json_build_object('id',v.id,'size',v.size,'colour',v.colour,'price_paise',coalesce(v.price_paise,p.price_paise),'avail',greatest(v.on_hand-v.reserved,0)) order by v.size,v.colour),'[]'::json) from variants v where v.product_id=p.id) as variants
       from products p where p.store_id=$1 and ${PUB} order by p.featured desc, p.created_at desc limit 300`, [s.id])).rows;
  }
  const inStock = (p: P) => p.variants.some((v) => Number(v.avail) > 0);
  const minPrice = (p: P) => Math.min(Number(p.price_paise), ...p.variants.map((v) => Number(v.price_paise)));
  // 5.5C: the compare-at strike shows only inside the seller's sale window.
  const onSale = (p: P) => {
    if (!p.compare_at_paise || Number(p.compare_at_paise) <= Number(p.price_paise)) return false;
    const now = Date.now();
    if (p.compare_at_start && Date.parse(p.compare_at_start) > now) return false;
    if (p.compare_at_end && Date.parse(p.compare_at_end) <= now) return false;
    return true;
  };
  const pct = (p: P) => (onSale(p) ? Math.round((1 - Number(p.price_paise) / Number(p.compare_at_paise!)) * 100) : 0);

  function sizeGuide(s: Store) {
    const cols = (['chest_cm', 'waist_cm', 'hip_cm', 'shoulder_cm', 'length_cm'] as const).filter((c) => s.size_guide.some((r) => r[c] != null));
    const nm: Record<string, string> = { chest_cm: 'Chest', waist_cm: 'Waist', hip_cm: 'Hip', shoulder_cm: 'Shoulder', length_cm: 'Length' };
    return `<details class="flt" style="margin-top:14px"><summary>Size guide (centimetres)</summary><div style="overflow-x:auto;padding-bottom:14px"><table style="border-collapse:collapse;width:100%;font-size:14px"><tr><th style="text-align:left;padding:6px 8px">Size</th>${cols.map((c) => `<th style="text-align:right;padding:6px 8px">${nm[c]} (cm)</th>`).join('')}</tr>${s.size_guide.map((r) => `<tr style="border-top:1px solid var(--line)"><td style="padding:6px 8px;font-weight:600">${esc(r.size)}</td>${cols.map((c) => `<td style="text-align:right;padding:6px 8px">${r[c] ?? '-'}</td>`).join('')}</tr>`).join('')}</table><div class="mut" style="font-size:13px;margin-top:6px">Body measurements. If between sizes, choose the larger one.</div></div></details>`;
  }

  function card(s: Store, p: P) {
    const out = !inStock(p), d = pct(p);
    const v2 = themeById(s.theme_id).id !== 'classic';
    const ranged = new Set(p.variants.map((v) => Number(v.price_paise))).size > 1;
    const priceRow = v2
      ? `<div class="prices">${d ? `<span class="was">${rs(p.compare_at_paise!)}</span>` : ''}<span class="price">${ranged ? 'From ' : ''}${rs(minPrice(p))}</span></div>`
      : `<div><span class="price">${rs(p.price_paise)}</span>${d ? `<span class="was">${rs(p.compare_at_paise!)}</span>` : ''}</div>`;
    const tag = out ? '<span class="tag out">Sold out</span>' : d ? (v2 ? '<span class="tag">Sale</span>' : `<span class="tag">${d}% off</span>`) : '';
    return `<a class="card" href="/s/${encodeURIComponent(s.slug)}/p/${encodeURIComponent(p.id)}"><div class="ph${p.images[0] ? '' : ' none'}">${p.images[0] ? `<img src="${esc(img(p.images[0], 480))}" alt="${esc(p.title)}" loading="lazy" width="480" height="600">` : esc(p.title.slice(0, 1).toUpperCase())}${tag}</div>
<div class="cb"><div class="t">${esc(p.title)}</div>${priceRow}</div></a>`;
  }

  // ---- Home
  app.get('/s/:slug', async (req, reply) => {
    const s = await getStore((req.params as any).slug);
    if (!s) return notFound(reply);
    if (s.status !== 'published') return pausedStore(reply, s);
    await track(s.id, 'store_view');
    const base = `/s/${encodeURIComponent(s.slug)}`;
    const ps = await products(s);
    const cats = (await db.query<any>('select c.id,c.name,c.slug,(select count(*) from products p where p.category_id=c.id and p.status=\'active\') n from categories c where c.store_id=$1 order by c.name', [s.id])).rows.filter((c) => Number(c.n) > 0);
    // 5.9/6.1 + sections engine: the homepage renders the store's ordered section
    // list; stores without a saved list derive it losslessly from legacy fields.
    const v2 = themeById(s.theme_id).id !== 'classic';
    const heroBanner = (st: { heading?: string; subtext?: string; image_url?: string | null; button_label?: string; button_link?: string }) => {
      const heading = st.heading || s.name;
      const subtext = st.subtext || s.tagline; // empty-string setting means "use the store tagline"
      const image = st.image_url ?? s.hero_url;
      const label = st.button_label || 'Shop now';
      const href = st.button_link && st.button_link !== '/shop' ? st.button_link : `${base}/shop`;
      return image ? `<section class="hero img"><img src="${esc(img(image, 1400))}" alt="" fetchpriority="high"><div class="wrap"><h1>${esc(heading)}</h1>${subtext ? `<p>${esc(subtext)}</p>` : ''}<a class="btn ${v2 ? 'ov' : 'sand'}" href="${esc(href)}">${esc(label)}</a></div></section>`
        : `<section class="hero"><div class="wrap"><h1>${esc(heading)}</h1><p>${esc(subtext || 'Handpicked clothing, delivered to your door.')}</p><a class="btn" href="${esc(href)}">${esc(label)}</a></div></section>`;
    };
    const renderSection = (sec: Section): string => {
      const st: any = sec.settings ?? {};
      switch (sec.type) {
        case 'hero_banner': return heroBanner(st);
        case 'categories': return cats.length ? `<div class="wrap">${st.heading ? `<h2 class="sec">${esc(st.heading)}</h2>` : ''}<div class="chips" aria-label="Categories">${cats.map((c) => `<a class="chip" href="${base}/shop?cat=${encodeURIComponent(c.slug)}">${esc(c.name)}</a>`).join('')}</div></div>` : '';
        case 'featured_products': {
          const n = Math.min(Math.max(st.count ?? 8, 2), 24);
          const heading = st.heading || 'New arrivals';
          return ps.length ? `<div class="wrap"><h2 class="sec">${esc(heading)}</h2><div class="grid">${ps.slice(0, n).map((p) => card(s, p)).join('')}</div>${ps.length > n ? `<p style="text-align:center;margin-top:22px"><a class="btn sec" href="${base}/shop">View all ${ps.length} products</a></p>` : ''}</div>`
            : `<div class="wrap"><h2 class="sec">${esc(heading)}</h2><div class="empty"><h2>New styles are on the way</h2><p class="mut">This store has not listed products yet. Please check back soon.</p></div></div>`;
        }
        case 'about': return s.about ? `<div class="wrap"><h2 class="sec">${esc(st.heading || `About ${s.name}`)}</h2><p class="mut" style="max-width:640px">${esc(s.about.split(/\n{2,}/)[0] ?? '')}</p>${st.show_read_more !== false ? `<p><a class="btn sec" href="${base}/policy/about">Read more</a></p>` : ''}</div>` : '';
        case 'rich_text': return st.text || st.heading ? `<div class="wrap"><div class="rt">${st.heading ? `<h2 class="sec">${esc(st.heading)}</h2>` : ''}${st.text ? `<p class="mut">${esc(st.text).replace(/\n/g, '<br>')}</p>` : ''}</div></div>` : '';
        case 'image_with_text': {
          if (!st.text && !st.heading && !st.image_url) return '';
          const im = `<div class="im">${st.image_url ? `<img src="${esc(img(st.image_url, 900))}" alt="" loading="lazy">` : ''}</div>`;
          const tx = `<div>${st.heading ? `<h2>${esc(st.heading)}</h2>` : ''}${st.text ? `<p>${esc(st.text).replace(/\n/g, '<br>')}</p>` : ''}${st.button_label ? `<a class="btn sec" href="${esc(st.button_link && st.button_link !== '/shop' ? st.button_link : `${base}/shop`)}">${esc(st.button_label)}</a>` : ''}</div>`;
          return `<div class="wrap"><div class="iwt">${st.layout === 'right' ? tx + im : im + tx}</div></div>`;
        }
        default: return '';
      }
    };
    const body = sectionsFor(s).filter((sec) => sec.enabled !== false).map(renderSection).join('\n');
    return html(reply, 200, layout(s, { title: s.name, desc: `Shop ${s.name} online.`, canonical: base, body, image: ogImg(req, s.hero_url) }));
  });

  // ---- Collection with filters and sort
  app.get('/s/:slug/shop', async (req, reply) => {
    const s = await getStore((req.params as any).slug);
    if (!s) return notFound(reply);
    if (s.status !== 'published') return pausedStore(reply, s);
    await track(s.id, 'store_view');
    const q = req.query as Record<string, string>;
    const base = `/s/${encodeURIComponent(s.slug)}`;
    const all = await products(s);
    const cats = (await db.query<any>('select id,name,slug from categories where store_id=$1 order by name', [s.id])).rows;
    const cat = cats.find((c) => c.slug === q.cat);
    const sizes = [...new Set(all.flatMap((p) => p.variants.map((v) => v.size).filter(Boolean)))].sort(sizeSort);
    const colours = [...new Set(all.flatMap((p) => p.variants.map((v) => v.colour).filter(Boolean)))].sort();
    const min = q.min ? Math.round(Number(q.min) * 100) : null, max = q.max ? Math.round(Number(q.max) * 100) : null;
    const term = (q.q ?? '').trim().toLowerCase().slice(0, 80);
    let list = all.filter((p) => (!term || `${p.title} ${p.description ?? ''}`.toLowerCase().includes(term))
      && (!cat || p.category_id === cat.id)
      && (!q.size || p.variants.some((v) => v.size === q.size && Number(v.avail) > 0))
      && (!q.colour || p.variants.some((v) => v.colour === q.colour && Number(v.avail) > 0))
      && (min == null || Number.isNaN(min) || minPrice(p) >= min) && (max == null || Number.isNaN(max) || minPrice(p) <= max)
      && (q.avail !== '1' || inStock(p)));
    const sort = ['new', 'plh', 'phl', 'best'].includes(q.sort) ? q.sort : 'new';
    if (sort === 'plh') list = [...list].sort((a, b) => minPrice(a) - minPrice(b));
    if (sort === 'phl') list = [...list].sort((a, b) => minPrice(b) - minPrice(a));
    if (sort === 'best') {
      const sold = new Map<string, number>((await db.query<any>(
        `select v.product_id, sum(oi.qty)::int as n from order_items oi
         join variants v on v.id=oi.variant_id join orders o on o.id=oi.order_id
         where oi.store_id=$1 and o.status<>'cancelled' group by v.product_id`, [s.id])).rows.map((r) => [r.product_id, Number(r.n)]));
      list = [...list].sort((a, b) => (sold.get(b.id) ?? 0) - (sold.get(a.id) ?? 0));
    }
    const active: { k: string; label: string }[] = [];
    if (cat) active.push({ k: 'cat', label: cat.name });
    if (q.size) active.push({ k: 'size', label: `Size ${q.size}` });
    if (q.colour) active.push({ k: 'colour', label: q.colour });
    if (min != null && !Number.isNaN(min)) active.push({ k: 'min', label: `From ${rs(min)}` });
    if (max != null && !Number.isNaN(max)) active.push({ k: 'max', label: `Up to ${rs(max)}` });
    if (q.avail === '1') active.push({ k: 'avail', label: 'In stock' });
    if (term) active.push({ k: 'q', label: `Search: ${(q.q ?? '').trim().slice(0, 40)}` });
    const without = (k: string) => { const u = new URLSearchParams(); for (const [kk, vv] of Object.entries(q)) if (kk !== k && vv) u.set(kk, String(vv)); const t = u.toString(); return `${base}/shop${t ? '?' + t : ''}`; };
    const opt = (v: string, cur: string | undefined, label = v) => `<option value="${esc(v)}"${cur === v ? ' selected' : ''}>${esc(label)}</option>`;
    const v2 = themeById(s.theme_id).id !== 'classic';
    // v2: Dawn-style numbered pagination (24 per page); classic keeps one long grid.
    const PAGE = 24;
    const pages = Math.ceil(list.length / PAGE);
    const page = Math.max(1, Math.min(pages || 1, parseInt(q.page ?? '1', 10) || 1));
    const shown = v2 ? list.slice((page - 1) * PAGE, page * PAGE) : list;
    const pageHref = (n: number) => { const u = new URLSearchParams(); for (const [kk, vv] of Object.entries(q)) if (kk !== 'page' && vv) u.set(kk, String(vv)); u.set('page', String(n)); return `${base}/shop?${u}`; };
    const pgn = v2 && pages > 1 ? `<nav class="pgn" aria-label="Pagination">${Array.from({ length: pages }, (_, i) => i + 1).map((n) => n === page ? `<span class="cur" aria-current="page">${n}</span>` : `<a href="${pageHref(n)}">${n}</a>`).join('')}</nav>` : '';
    const countHtml = `<div class="mut">${list.length} ${list.length === 1 ? 'product' : 'products'}</div>`;
    const headHtml = v2
      ? `<div class="chead"><h1>${term ? `Results for "${esc((q.q ?? '').trim().slice(0, 40))}"` : esc(cat ? cat.name : 'All products')}</h1></div>`
      : `<h1 style="margin:10px 0 0;font-size:28px;letter-spacing:-.01em">${term ? `Results for "${esc((q.q ?? '').trim().slice(0, 40))}"` : esc(cat ? cat.name : 'All products')}</h1>${countHtml}`;
    const body = `<div class="wrap"><div class="crumb"><a href="${base}">Home</a> / Shop${cat ? ` / ${esc(cat.name)}` : ''}</div>
${headHtml}
${cats.length ? `<div class="chips"><a class="chip${cat ? '' : ' on'}" href="${without('cat')}">All</a>${cats.map((c) => `<a class="chip${cat?.id === c.id ? ' on' : ''}" href="${base}/shop?cat=${encodeURIComponent(c.slug)}">${esc(c.name)}</a>`).join('')}</div>` : ''}
${v2 ? '<div class="frow">' : ''}<details class="flt"${active.some((a) => a.k !== 'cat') ? ' open' : ''}><summary>${v2 ? ICONS.filter : ''} Filter and sort</summary><form method="get" action="${base}/shop">
${cat ? `<input type="hidden" name="cat" value="${esc(cat.slug)}">` : ''}${term ? `<input type="hidden" name="q" value="${esc((q.q ?? '').trim().slice(0, 80))}">` : ''}
<label for="sort">Sort by</label><select id="sort" name="sort">${opt('new', sort, 'Newest')}${opt('best', sort, 'Best selling')}${opt('plh', sort, 'Price: low to high')}${opt('phl', sort, 'Price: high to low')}</select>
${sizes.length ? `<label for="size">Size</label><select id="size" name="size"><option value="">Any size</option>${sizes.map((x) => opt(x, q.size)).join('')}</select>` : ''}
${colours.length ? `<label for="colour">Colour</label><select id="colour" name="colour"><option value="">Any colour</option>${colours.map((x) => opt(x, q.colour)).join('')}</select>` : ''}
<div class="two"><div><label for="min">Min price (₹)</label><input id="min" name="min" inputmode="numeric" value="${esc(q.min ?? '')}"></div><div><label for="max">Max price (₹)</label><input id="max" name="max" inputmode="numeric" value="${esc(q.max ?? '')}"></div></div>
<label style="display:flex;gap:10px;align-items:center"><input style="width:22px;min-height:22px" type="checkbox" name="avail" value="1"${q.avail === '1' ? ' checked' : ''}> In stock only</label>
<button class="btn block" style="margin-top:12px">Apply</button></form></details>${v2 ? countHtml + '</div>' : ''}
${active.length ? `<div class="chips">${active.map((a) => `<a class="chip on" href="${without(a.k)}" aria-label="Remove filter ${esc(a.label)}">${esc(a.label)} ✕</a>`).join('')}<a class="chip" href="${base}/shop">Clear all</a></div>` : ''}
${list.length ? `<div class="grid">${shown.map((p) => card(s, p)).join('')}</div>${pgn}` : `<div class="empty"><h2>No products match</h2><p class="mut">Try removing a filter.</p>${active.length ? `<a class="btn sec" href="${base}/shop">Clear all filters</a>` : ''}</div>`}</div>`;
    return html(reply, 200, layout(s, { title: `${cat ? cat.name : 'Shop'} | ${s.name}`, desc: `Browse ${cat ? cat.name : 'all products'} at ${s.name}.`, canonical: `${base}/shop${cat ? '?cat=' + encodeURIComponent(cat.slug) : ''}`, body, noindex: active.some((a) => a.k !== 'cat') || !!term }));
  });

  // Public collections: only published, inside their schedule window, and holding at least
  // one active product (spec 5.8). Sellers manage them from the app; preview is the share URL.
  const liveCollections = async (storeId: string) => (await db.query<any>(
    `select c.id, c.title, c.slug from collections c
     where c.store_id=$1 and c.published
       and (c.starts_at is null or c.starts_at<=now()) and (c.ends_at is null or c.ends_at>now())
       and exists (select 1 from collection_products cp join products p on p.id=cp.product_id where cp.collection_id=c.id and p.status='active' and (p.publish_at is null or p.publish_at<=now()) and (p.unpublish_at is null or p.unpublish_at>now()))
     order by c.position, c.created_at`, [storeId])).rows;

  app.get('/s/:slug/collections', async (req, reply) => {
    const s = await getStore((req.params as any).slug);
    if (!s) return notFound(reply);
    if (s.status !== 'published') return pausedStore(reply, s);
    const base = `/s/${encodeURIComponent(s.slug)}`;
    const cols = await liveCollections(s.id);
    const body = `<div class="wrap"><div class="crumb"><a href="${base}">Home</a> / Collections</div>
<h1 style="margin:10px 0 0;font-size:28px;letter-spacing:-.01em">Collections</h1>
${cols.length ? `<div class="chips" style="margin-top:16px">${cols.map((c) => `<a class="chip" href="${base}/collections/${encodeURIComponent(c.slug)}">${esc(c.title)}</a>`).join('')}</div>`
      : '<div class="empty"><h2>No collections yet</h2><p class="mut">Please check back soon.</p></div>'}</div>`;
    return html(reply, 200, layout(s, { title: `Collections | ${s.name}`, desc: `Curated collections at ${s.name}.`, canonical: `${base}/collections`, body }));
  });

  app.get('/s/:slug/collections/:cslug', async (req, reply) => {
    const s = await getStore((req.params as any).slug);
    if (!s) return notFound(reply);
    if (s.status !== 'published') return pausedStore(reply, s);
    await track(s.id, 'store_view');
    const base = `/s/${encodeURIComponent(s.slug)}`;
    const cols = await liveCollections(s.id);
    const c = cols.find((x) => x.slug === (req.params as any).cslug);
    if (!c) return notFound(reply);
    const ps = (await db.query<any>(
      `select p.id,p.title,p.description,p.price_paise,p.compare_at_paise,p.category_id,p.created_at,
        (select coalesce(json_agg(i.url order by i.position,i.created_at),'[]'::json) from product_images i where i.product_id=p.id) as images,
        (select coalesce(json_agg(json_build_object('id',v.id,'size',v.size,'colour',v.colour,'price_paise',coalesce(v.price_paise,p.price_paise),'avail',greatest(v.on_hand-v.reserved,0)) order by v.size,v.colour),'[]'::json) from variants v where v.product_id=p.id) as variants
       from collection_products cp join products p on p.id=cp.product_id
       where cp.collection_id=$1 and p.status='active' order by cp.position, p.title`, [c.id])).rows;
    const body = `<div class="wrap"><div class="crumb"><a href="${base}">Home</a> / <a href="${base}/collections">Collections</a> / ${esc(c.title)}</div>
<h1 style="margin:10px 0 0;font-size:28px;letter-spacing:-.01em">${esc(c.title)}</h1><div class="mut">${ps.length} ${ps.length === 1 ? 'product' : 'products'}</div>
${ps.length ? `<div class="grid" style="margin-top:16px">${ps.map((p: any) => card(s, p)).join('')}</div>` : '<div class="empty"><h2>Nothing here yet</h2><p class="mut">Please check back soon.</p></div>'}</div>`;
    return html(reply, 200, layout(s, { title: `${c.title} | ${s.name}`, desc: `${c.title} at ${s.name}.`, canonical: `${base}/collections/${encodeURIComponent(c.slug)}`, body }));
  });

  // ---- Product page
  app.get('/s/:slug/p/:id', async (req, reply) => {
    const s = await getStore((req.params as any).slug);
    if (!s) return notFound(reply);
    if (s.status !== 'published') return pausedStore(reply, s);
    const base = `/s/${encodeURIComponent(s.slug)}`;
    const p = (await products(s)).find((x) => x.id === (req.params as any).id);
    if (!p) return notFound(reply, s);
    await track(s.id, 'product_view', p.id);
    const colours = [...new Set(p.variants.map((v) => v.colour).filter(Boolean))];
    const sizes = [...new Set(p.variants.map((v) => v.size).filter(Boolean))].sort(sizeSort);
    const d = pct(p), out = !inStock(p);
    const cat = p.category_id ? (await db.query<any>('select name,slug from categories where id=$1', [p.category_id])).rows[0] : null;
    const related = (await db.query<any>(`select rp.related_id as id, p.title, p.price_paise,
      (select url from product_images i where i.product_id=p.id order by position,created_at limit 1) as image_url
      from related_products rp join products p on p.id=rp.related_id
      where rp.product_id=$1 and p.status='active' and (p.publish_at is null or p.publish_at<=now()) and (p.unpublish_at is null or p.unpublish_at>now())
      order by rp.position limit 8`, [p.id])).rows;
    const data = p.variants.map((v) => ({ id: v.id, size: v.size, colour: v.colour, price: Number(v.price_paise), avail: Number(v.avail) }));
    const v2 = themeById(s.theme_id).id !== 'classic';
    // Approved reviews + average (Phase 5); submissions are moderated in the app.
    const revAgg = (await db.query<any>("select count(*)::int n, coalesce(avg(rating),0)::float avg from reviews where product_id=$1 and status='approved'", [p.id])).rows[0] ?? { n: 0, avg: 0 };
    const revs = revAgg.n ? (await db.query<any>("select author,rating,body,created_at from reviews where product_id=$1 and status='approved' order by created_at desc limit 50", [p.id])).rows : [];
    const gallery = p.images.length
      ? `${v2 ? '<div class="galw">' : ''}<div class="gal" id="gal" tabindex="0" aria-label="Product photos">${p.images.map((u, i) => `<div class="s" id="g${i}"><img src="${esc(img(u, 900))}" alt="${esc(p.title)} photo ${i + 1}"${i ? ' loading="lazy"' : ''} width="900" height="1000"></div>`).join('')}</div>${v2 && p.images.length > 1 ? `<div class="galnav"><button type="button" id="gprev" aria-label="Previous photo">&#8249;</button><span id="galn">1 / ${p.images.length}</span><button type="button" id="gnext" aria-label="Next photo">&#8250;</button></div>` : ''}${v2 ? '</div>' : ''}
${p.images.length ? `<div class="thumbs">${p.images.map((u, i) => `<a href="#g${i}" aria-label="Photo ${i + 1}"><img src="${esc(img(u, 120))}" alt="" loading="lazy"></a>`).join('')}</div>` : ''}`
      : `<div class="ph none" style="border-radius:12px;font-size:64px">${esc(p.title.slice(0, 1).toUpperCase())}</div>`;
    const optBtns = (label: string, key: string, vals: string[]) => vals.length ? `<div style="margin-top:18px"><div style="font-weight:${v2 ? '400' : '600'};margin-bottom:8px">${label}: <span class="mut" id="sel-${key}"></span></div><div class="opts" role="group" aria-label="${label}">${vals.map((x) => `<button type="button" class="opt" data-${key}="${esc(x)}" aria-pressed="false">${esc(x)}</button>`).join('')}</div></div>` : '';
    const body = `<div class="wrap"><div class="crumb"><a href="${base}">Home</a> / <a href="${base}/shop">Shop</a>${cat ? ` / <a href="${base}/shop?cat=${encodeURIComponent(cat.slug)}">${esc(cat.name)}</a>` : ''}</div>
<div class="pdp"><div>${gallery}</div><div>
${p.brand ? `<div class="mut" style="font-size:13px;text-transform:uppercase;letter-spacing:.08em;margin-bottom:4px">${esc(p.brand)}</div>` : ''}<h1 style="margin:0 0 6px;font-size:${v2 ? '20px' : '26px'};letter-spacing:-.01em;line-height:1.2;font-weight:${v2 ? '400' : '600'}">${esc(p.title)}</h1>${p.short_description ? `<div class="mut" style="font-size:14px;margin-bottom:6px">${esc(p.short_description)}</div>` : ''}
<div style="font-size:${v2 ? '16px' : '22px'}">${v2 && d ? `<span class="was" style="margin-right:8px">${rs(p.compare_at_paise!)}</span>` : ''}<span class="price" id="pr">${rs(minPrice(p))}</span>${d ? (v2 ? '<span class="tag" style="position:static;margin-left:8px">Sale</span>' : `<span class="was">${rs(p.compare_at_paise!)}</span><span class="off">${d}% off</span>`) : ''}</div><div class="mut" style="font-size:13px">Inclusive of all taxes</div>
${optBtns('Colour', 'colour', colours)}${optBtns('Size', 'size', sizes)}
<div id="msg" class="err" role="status" aria-live="polite"></div><div id="stk" class="mut" style="font-size:14px;margin-top:6px"></div>
${s.size_guide.length ? sizeGuide(s) : ''}<div style="margin-top:16px"><div style="font-weight:${v2 ? '400' : '600'};margin-bottom:8px">Quantity</div><div class="qty"><button type="button" id="qm" aria-label="Decrease">−</button><span id="qv">1</span><button type="button" id="qp" aria-label="Increase">+</button></div></div>
${v2 ? `<div class="buy"><button class="btn sec" id="add"${out ? ' disabled' : ''}>Add to cart</button><button class="btn" id="now"${out ? ' disabled' : ''}>${out ? 'Sold out' : 'Buy it now'}</button></div><div class="share"><button type="button" id="shr">Share</button></div>` : ''}
${waNumber(s) ? `<button type="button" class="btn sec" id="wa" style="width:100%;margin-top:10px"${out ? ' disabled' : ''}>Order now</button>` : ''}
<div class="pol">${p.description ? `<details><summary>Description</summary><p>${esc(p.description).replace(/\n/g, '<br>')}</p></details>` : ''}
${s.serviceable_pincodes?.length ? `<div style="margin:14px 0"><label for="pincheck" style="font-weight:600;font-size:14px">Check delivery to your PIN code</label><div style="display:flex;gap:8px;margin-top:6px"><input id="pincheck" inputmode="numeric" maxlength="6" placeholder="PIN code" style="max-width:140px"><button type="button" class="btn sec" id="pinbtn">Check</button></div><div id="pinmsg" role="status" style="margin-top:6px;font-size:14px"></div></div>` : ''}
<details><summary>Shipping and payment</summary><p>Shipping ${Number(s.shipping_flat_paise) ? rs(s.shipping_flat_paise) : 'is free'}.${s.cod_enabled ? ` Cash on delivery available${Number(s.cod_fee_paise) ? ` (${rs(s.cod_fee_paise)} fee)` : ''}.` : ''} <a href="${base}/policy/shipping" style="text-decoration:underline">Full policy</a></p></details>
<details><summary>Returns and exchanges</summary><p><a href="${base}/policy/returns" style="text-decoration:underline">Read the returns and exchange policy</a></p></details></div>
</div></div>
${v2 ? `<div class="revs" id="reviews"><h2 class="sec" style="margin-top:40px">Reviews${revAgg.n ? ` ${stars(revAgg.avg, `Average ${revAgg.avg} out of 5 stars`)} <span class="mut" style="font-size:14px;font-weight:400">${revAgg.avg.toFixed(1)} · ${revAgg.n} review${revAgg.n === 1 ? '' : 's'}</span>` : ''}</h2>
${revs.length ? revs.map((r: any) => `<div class="rev">${stars(r.rating, `${r.rating} out of 5 stars`)}<div class="who">${esc(r.author)}</div>${r.body ? `<p style="margin:6px 0 0">${esc(r.body).replace(/\n/g, '<br>')}</p>` : ''}<div class="when">${new Date(r.created_at).toLocaleDateString('en-IN', { day: 'numeric', month: 'short', year: 'numeric' })}</div></div>`).join('') : '<p class="mut">No reviews yet. Bought this? Share your experience.</p>'}
<div class="box" id="rvf" style="margin-top:18px"><div style="font-weight:600;margin-bottom:10px">Write a review</div>
<label for="rv-name">Your name</label><input id="rv-name" maxlength="60" autocomplete="name" style="margin:6px 0 12px">
<label for="rv-rating">Rating</label><select id="rv-rating" style="margin:6px 0 12px">${[5, 4, 3, 2, 1].map((i) => `<option value="${i}">${'★'.repeat(i)}${'☆'.repeat(5 - i)}</option>`).join('')}</select>
<label for="rv-body">Review (optional)</label><textarea id="rv-body" rows="3" maxlength="2000" style="margin:6px 0 12px"></textarea>
<input type="text" id="rv-web" tabindex="-1" autocomplete="off" aria-hidden="true" style="position:absolute;left:-9999px;width:1px;height:1px;opacity:0">
<button class="btn" id="rv-go">Submit review</button> <span id="rv-msg" role="status" style="font-size:14px;margin-left:8px"></span></div></div>` : ''}
${related.length ? `<h2 style="font-size:20px;margin:34px 0 12px">You may also like</h2><div class="grid">${related.map((r: any) => `<a class="card" href="${base}/p/${encodeURIComponent(r.id)}"><div class="ph${r.image_url ? '' : ' none'}">${r.image_url ? `<img src="${esc(img(r.image_url, 480))}" alt="${esc(r.title)}" loading="lazy" width="480" height="600">` : esc(r.title.slice(0, 1).toUpperCase())}</div><div class="cb"><div class="t">${esc(r.title)}</div><div><span class="price">${rs(r.price_paise)}</span></div></div></a>`).join('')}</div>` : ''}
</div>`;
    const buybar = v2 ? '' : `<div class="buy"><button class="btn sec" id="add"${out ? ' disabled' : ''}>Add to cart</button><button class="btn" id="now"${out ? ' disabled' : ''}>${out ? 'Sold out' : 'Buy now'}</button></div>`;
    const script = `(function(){var V=${JSON.stringify(data).replace(/</g, '\\u003c')},PID=${JSON.stringify(p.id)},PINS=${JSON.stringify(s.serviceable_pincodes ?? [])},sel={colour:'',size:''},q=1,KEY='cart:'+SLUG;
var $=function(i){return document.getElementById(i)},bt=[].slice.call(document.querySelectorAll('.opt'));
var esc=function(t){return String(t).replace(/[&<>"']/g,function(c){return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]})};
function ok(c,sz){return V.some(function(v){return (!c||v.colour===c)&&(!sz||v.size===sz)&&v.avail>0})}
function cur(){var hasC=${colours.length ? 'true' : 'false'},hasS=${sizes.length ? 'true' : 'false'};if((hasC&&!sel.colour)||(hasS&&!sel.size))return null;return V.filter(function(v){return v.colour===sel.colour&&v.size===sel.size})[0]||V.filter(function(v){return (!hasC||v.colour===sel.colour)&&(!hasS||v.size===sel.size)})[0]||null}
function paint(){bt.forEach(function(b){var k=b.dataset.colour!==undefined?'colour':'size',val=b.dataset[k];b.setAttribute('aria-pressed',sel[k]===val?'true':'false');var c=k==='colour'?val:sel.colour,z=k==='size'?val:sel.size;b.disabled=!ok(c,z)});
['colour','size'].forEach(function(k){var e=$('sel-'+k);if(e)e.textContent=sel[k]});var v=cur();if(v){$('pr').textContent=RS(v.price);$('stk').textContent=v.avail>0&&v.avail<=3?'Only '+v.avail+' left':''}
$('qv').textContent=q}
bt.forEach(function(b){b.onclick=function(){if(b.disabled)return;var k=b.dataset.colour!==undefined?'colour':'size';sel[k]=sel[k]===b.dataset[k]?'':b.dataset[k];$('msg').textContent='';var v=cur();if(v&&q>v.avail)q=Math.max(1,v.avail);paint()}});
var pb=$('pinbtn');if(pb){pb.onclick=function(){var v=$('pincheck').value.trim(),ok=PINS.some(function(x){return v.indexOf(x)===0});$('pinmsg').innerHTML=/^[1-9][0-9]{5}$/.test(v)?(ok?'<span style="color:#1E7B4F">Delivery available to '+esc(v)+'.</span>':'<span class="err">Sorry, we do not deliver to '+esc(v)+' yet.</span>'):'<span class="err">Enter a valid 6-digit PIN code.</span>'}}
$('qm').onclick=function(){q=Math.max(1,q-1);paint()};$('qp').onclick=function(){var v=cur();var m=v?Math.min(10,v.avail):10;q=Math.min(m,q+1);paint()};
function add(go){var v=cur();if(!v){$('msg').textContent='Please choose '+(${colours.length ? `!sel.colour?'a colour':''` : "''"}${colours.length && sizes.length ? "+(!sel.colour&&!sel.size?' and ':'')" : ''}${sizes.length ? `+(!sel.size?'a size':'')` : ''})+'.';return}
if(v.avail<1){$('msg').textContent='This option is sold out.';return}var c={};try{c=JSON.parse(localStorage.getItem(KEY)||'{}')}catch(e){}c[v.id]=Math.min(Math.min(20,v.avail),(c[v.id]||0)+q);localStorage.setItem(KEY,JSON.stringify(c));
var n=0;for(var k in c)n+=c[k];$('cc').textContent=n;if(go)location.href='/s/'+SLUG+'/cart';else{$('msg').style.color='#1E7B4F';$('msg').textContent='Added to cart';setTimeout(function(){$('msg').textContent='';$('msg').style.color=''},2000)}}
$('add').onclick=function(){add(false)};$('now').onclick=function(){add(true)};
${sizes.length + colours.length === 0 ? "var only=V[0];if(only){sel.colour=only.colour;sel.size=only.size}" : ''}
${waNumber(s) ? `var wb=$('wa');if(wb){wb.onclick=function(){var v=cur();if(!v){$('msg').textContent='Please choose '+(${JSON.stringify([colours.length ? 'a colour' : '', sizes.length ? 'a size' : ''].filter(Boolean).join(' and '))})+' first.';return}if(v.avail<1){$('msg').textContent='This option is sold out.';return}var o=[v.colour,v.size].filter(Boolean).join(', ');var t='Hi, I would like to order from '+${JSON.stringify(s.name)}+':\\n'+q+' x '+${JSON.stringify(p.title)}+(o?' ('+o+')':'')+' - '+RS(v.price*q)+'\\n'+location.href.split('#')[0]+'\\nPlease confirm availability and delivery.';window.location.href='https://wa.me/${waNumber(s)}?text='+encodeURIComponent(t)}}` : ''}
var rvg=document.getElementById('rv-go');if(rvg){rvg.onclick=function(){var nm=document.getElementById('rv-name').value.trim(),rt=Number(document.getElementById('rv-rating').value),bd=document.getElementById('rv-body').value.trim(),wb=document.getElementById('rv-web').value;var m=document.getElementById('rv-msg');if(!nm){m.textContent='Add your name.';m.style.color='#B3261E';return}rvg.disabled=true;fetch('/public/'+SLUG+'/reviews',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({product_id:PID,author:nm,rating:rt,body:bd,website:wb})}).then(function(r){document.getElementById('rvf').innerHTML=r.ok?'<p style="margin:4px 0">Thank you! Your review will appear here after the store approves it.</p>':'<p class="err">Something went wrong. Please try again.</p>'}).catch(function(){rvg.disabled=false;m.textContent='Network error. Try again.';m.style.color='#B3261E'})}}
if(V.length===1){sel.colour=V[0].colour;sel.size=V[0].size}paint();${v2 ? `var gal=document.getElementById('gal'),gn=document.getElementById('galn');if(gal&&gn){gal.addEventListener('scroll',function(){gn.textContent=(Math.round(gal.scrollLeft/gal.clientWidth)+1)+' / '+gal.children.length});var gp=document.getElementById('gprev'),gx=document.getElementById('gnext');if(gp){gp.onclick=function(){gal.scrollBy({left:-gal.clientWidth,behavior:'smooth'})}}if(gx){gx.onclick=function(){gal.scrollBy({left:gal.clientWidth,behavior:'smooth'})}}}var sh=document.getElementById('shr');if(sh){sh.onclick=function(){if(navigator.clipboard){navigator.clipboard.writeText(location.href);sh.textContent='Link copied';setTimeout(function(){sh.textContent='Share'},1500)}}}` : ''}})()`;
    const ld: Record<string, unknown> = { '@context': 'https://schema.org', '@type': 'Product', name: p.title, description: p.description || undefined, image: p.images.map((u) => img(u, 900)), offers: { '@type': 'Offer', priceCurrency: 'INR', price: (minPrice(p) / 100).toFixed(2), availability: out ? 'https://schema.org/OutOfStock' : 'https://schema.org/InStock' } };
    if (revAgg.n) ld.aggregateRating = { '@type': 'AggregateRating', ratingValue: revAgg.avg.toFixed(1), reviewCount: revAgg.n };
    return html(reply, 200, layout(s, { title: p.seo_title || `${p.title} | ${s.name}`, desc: (p.seo_description || p.short_description || p.description || `${p.title} at ${s.name}`).slice(0, 160), canonical: `${base}/p/${encodeURIComponent(p.id)}`, ld, body, buybar, script, image: ogImg(req, p.images[0]) }));
  });

  // ---- Cart (items live in the browser; prices and stock are re-checked by the server quote)
  app.get('/s/:slug/cart', async (req, reply) => {
    const s = await getStore((req.params as any).slug);
    if (!s) return notFound(reply);
    if (s.status !== 'published') return pausedStore(reply, s);
    await track(s.id, 'cart_start');
    const base = `/s/${encodeURIComponent(s.slug)}`;
    const v2 = themeById(s.theme_id).id !== 'classic';
    const feat = v2 ? `<div id="cf" class="feat" style="display:none"><h2 class="sec">Featured products</h2><div class="grid">${(await products(s)).slice(0, 4).map((p) => card(s, p)).join('')}</div></div>` : '';
    const body = v2
      ? `<div class="wrap" style="max-width:820px"><div class="carthead"><h1>Your cart</h1><a href="${base}/shop">Continue shopping</a></div><div id="cart" aria-live="polite"><div class="mut" style="padding:30px 0">Loading cart…</div></div>${feat}</div>`
      : `<div class="wrap" style="max-width:720px"><h1 style="font-size:26px;margin:20px 0 4px">Your cart</h1><div id="cart" aria-live="polite"><div class="mut" style="padding:30px 0">Loading cart…</div></div></div>`;
    const script = `(function(){var KEY='cart:'+SLUG,root=document.getElementById('cart');
var rs=RS;
var esc=function(s){return String(s).replace(/[&<>"']/g,function(c){return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]})};
function get(){try{return JSON.parse(localStorage.getItem(KEY)||'{}')}catch(e){return {}}}function set(c){localStorage.setItem(KEY,JSON.stringify(c));var n=0;for(var k in c)n+=c[k];document.getElementById('cc').textContent=n}
function empty(){root.innerHTML='<div class="empty"><h2>Your cart is empty</h2><p class="mut">Add something you like.</p><a class="btn" href="${base}/shop">${v2 ? 'Continue shopping' : 'Browse products'}</a></div>';var cf=document.getElementById('cf');if(cf)cf.style.display='block'}
async function draw(){var c=get(),ids=Object.keys(c);if(!ids.length)return empty();
var items=ids.map(function(id){return {variant_id:id,qty:c[id]}});
var r=await fetch('/public/'+SLUG+'/quote',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({items:items,payment_method:'online'})});var j=await r.json().catch(function(){return {}});
if(r.status===422&&j.error==='cod_disabled'){r=await fetch('/public/'+SLUG+'/quote',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({items:items})});j=await r.json().catch(function(){return {}})}
if(!r.ok){root.innerHTML='<div class="box"><p class="err">Some items in your cart are no longer available.</p><button class="btn" id="clr">Clear cart</button></div>';document.getElementById('clr').onclick=function(){set({});empty()};return}
var cf0=document.getElementById('cf');if(cf0)cf0.style.display='none';
var oos={};(j.out_of_stock||[]).forEach(function(o){oos[o.variant_id]=o.available});var blocked=Object.keys(oos).length>0;
root.innerHTML=${v2 ? `'<div class="cth"><span>PRODUCT</span><span>TOTAL</span></div>'+` : ''}j.lines.map(function(l){var a=oos[l.variant_id];return '<div class="line">${v2 ? `'+(l.image_url?'<div class="th"><img src="'+esc(l.image_url)+'" alt="" loading="lazy"></div>':'<div class="th"></div>')+` : "'+"}'<div style="flex:1"><div style="font-weight:600">'+esc(l.title)+'</div>${v2 ? `'+(l.variant?'<div class="mut" style="font-size:13px">'+esc(l.variant)+'</div>':'')+` : "'+"}'<div class="mut">'+rs(l.unit_price_paise)+' each</div>'+(a!==undefined?'<div class="err">'+(a>0?'Only '+a+' available':'Sold out')+'</div>':'')+
'<div style="margin-top:8px;display:flex;flex-wrap:wrap;gap:8px 12px;align-items:center"><div class="qty"><button aria-label="Decrease" data-m="'+l.variant_id+'">−</button><span>'+l.qty+'</span><button aria-label="Increase" data-p="'+l.variant_id+'">+</button></div><button class="${v2 ? 'rm' : 'chip'}" data-r="'+l.variant_id+'" aria-label="Remove">${v2 ? ICONS.trash : 'Remove'}</button></div></div><div style="font-weight:700">'+rs(l.unit_price_paise*l.qty)+'</div></div>'}).join('')+
${v2 ? `'<div class="csub"><div style="font-size:18px;font-weight:700">Subtotal &middot; '+rs(j.subtotal_paise)+'</div><div class="mut">Taxes, discounts and shipping calculated at checkout.</div></div>'+
'<div class="cgo"><a class="btn"'+(blocked?' style="opacity:.45;pointer-events:none"':'')+' href="${base}/checkout">Check out</a></div>'` : `'<div class="box" style="margin-top:16px"><div class="row"><span>Subtotal</span><span>'+rs(j.subtotal_paise)+'</span></div><div class="row"><span>Shipping</span><span>'+(j.shipping_paise?rs(j.shipping_paise):'Free')+'</span></div><div class="mut" style="font-size:13px">Cash on delivery fee, if any, is shown at checkout.</div></div>'+
'<a class="btn block" style="margin-top:16px'+(blocked?';opacity:.45;pointer-events:none':'')+'" href="${base}/checkout">Checkout</a>'`};
${waNumber(s) ? `(function(){if(blocked)return;var tx='Hi, I would like to order from '+${JSON.stringify(s.name)}+':\\n'+j.lines.map(function(l){return l.qty+' x '+l.title+(l.variant?' ('+l.variant+')':'')+' - '+rs(l.unit_price_paise*l.qty)}).join('\\n')+'\\nSubtotal: '+rs(j.subtotal_paise)+'\\nPlease confirm availability and delivery.';root.insertAdjacentHTML('beforeend','<a class="btn sec block" style="margin-top:10px;width:100%" target="_blank" rel="noopener" href="https://wa.me/${waNumber(s)}?text='+encodeURIComponent(tx)+'">Order now</a>')})();` : ''}
root.onclick=function(e){var t=e.target,c=get();if(t.dataset.m){c[t.dataset.m]=Math.max(0,c[t.dataset.m]-1);if(!c[t.dataset.m])delete c[t.dataset.m]}else if(t.dataset.p){c[t.dataset.p]=Math.min(20,c[t.dataset.p]+1)}else if(t.dataset.r){delete c[t.dataset.r]}else return;set(c);draw()}}
draw()})()`;
    return html(reply, 200, layout(s, { title: `Cart | ${s.name}`, body, script, noindex: true }));
  });

  // ---- Checkout
  app.get('/s/:slug/checkout', async (req, reply) => {
    const s = await getStore((req.params as any).slug);
    if (!s) return notFound(reply);
    if (s.status !== 'published') return pausedStore(reply, s);
    await track(s.id, 'checkout_start');
    const base = `/s/${encodeURIComponent(s.slug)}`;
    const body = `<div class="wrap" style="max-width:720px"><h1 style="font-size:26px;margin:20px 0 4px">Checkout</h1>
<form id="f" novalidate><div class="box"><b>Contact</b>
<label for="name">Full name</label><input id="name" autocomplete="name" required><div class="err" id="e-name"></div>
<label for="phone">Mobile number</label><input id="phone" inputmode="numeric" autocomplete="tel-national" maxlength="10" required><div class="mut" style="font-size:13px;margin-top:2px">Needed only for delivery updates about this order.</div><div class="err" id="e-phone"></div>
<label for="email">Email (optional)</label><input id="email" type="email" autocomplete="email"><div class="err" id="e-email"></div></div>
<div class="box" style="margin-top:14px"><b>Delivery address</b>
<label for="l1">Address line 1</label><input id="l1" autocomplete="address-line1" required><div class="err" id="e-l1"></div>
<label for="l2">Address line 2 (optional)</label><input id="l2" autocomplete="address-line2">
<div class="two"><div><label for="city">City</label><input id="city" autocomplete="address-level2" required><div class="err" id="e-city"></div></div><div><label for="pin">PIN code</label><input id="pin" inputmode="numeric" maxlength="6" autocomplete="postal-code" required><div class="err" id="e-pin"></div></div></div>
<label for="state">State</label><input id="state" autocomplete="address-level1" required><div class="err" id="e-state"></div></div>
<div class="box" style="margin-top:14px"><b>Payment</b><div id="pm" style="margin-top:8px"></div></div>
<div class="box" style="margin-top:14px"><b>Discount code</b><div style="display:flex;gap:8px;margin-top:8px"><input id="cc" placeholder="Enter code" autocomplete="off" maxlength="24" style="flex:1;text-transform:uppercase"><button type="button" class="btn sec" id="ca">Apply</button></div><div id="cm" role="status" style="margin-top:6px;font-size:14px"></div></div>
<div class="box" style="margin-top:14px" id="sum">Loading summary…</div>
<label style="display:flex;gap:10px;align-items:flex-start;margin-top:14px;font-size:14px"><input style="width:22px;min-height:22px" type="checkbox" id="mkt"> Send me offers and new-collection updates on this number. Optional.</label>
<div class="err" id="top" role="alert"></div>
<button class="btn block" id="go" style="margin-top:14px">Place order</button></form></div>`;
    const script = `(function(){var KEY='cart:'+SLUG,cod=${s.cod_enabled ? 'true' : 'false'},method=cod?'cod':'online',Q=null;
var $=function(i){return document.getElementById(i)};var rs=RS;
var esc=function(s){return String(s).replace(/[&<>"']/g,function(c){return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]})};
function cart(){try{return JSON.parse(localStorage.getItem(KEY)||'{}')}catch(e){return {}}}
function items(){var c=cart();return Object.keys(c).map(function(id){return {variant_id:id,qty:c[id]}})}
if(!items().length){location.replace('${base}/cart');return}
function pm(){$('pm').innerHTML=(cod?'<label style="display:flex;gap:10px;align-items:center"><input style="width:22px;min-height:22px" type="radio" name="m" value="cod"'+(method==='cod'?' checked':'')+'> Cash on delivery</label>':'')+'<label style="display:flex;gap:10px;align-items:center"><input style="width:22px;min-height:22px" type="radio" name="m" value="online"'+(method==='online'?' checked':'')+'> Pay online (test mode, no real money)</label>';
[].forEach.call(document.getElementsByName('m'),function(r){r.onchange=function(){method=r.value;quote()}})}
var CODE='';try{CODE=sessionStorage.getItem('coupon:'+SLUG)||''}catch(e){}
async function quote(){var qb={items:items(),payment_method:method};if(CODE)qb.coupon_code=CODE;var r=await fetch('/public/'+SLUG+'/quote',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify(qb)});var j=await r.json().catch(function(){return {}});
if(r.status===422&&j.error==='coupon_invalid'){CODE='';sessionStorage.removeItem('coupon:'+SLUG);$('cm').innerHTML='<span class="err">'+esc(j.message)+'</span>';return quote()}
if(!r.ok){$('sum').innerHTML='<span class="err">Some items are unavailable. <a href="${base}/cart" style="text-decoration:underline">Review your cart</a></span>';$('go').disabled=true;return}
Q=j;$('go').disabled=(j.out_of_stock||[]).length>0;if(j.coupon){$('cm').innerHTML='<span style="color:#1E7B4F">'+esc(j.coupon.code)+(j.coupon.auto?' applied automatically':' applied')+'</span>'}
$('sum').innerHTML=j.lines.map(function(l){return '<div class="row"><span>'+esc(l.title)+' × '+l.qty+'</span><span>'+rs(l.unit_price_paise*l.qty)+'</span></div>'}).join('')+(j.discount_paise?'<div class="row"><span>Discount'+(j.coupon?' ('+esc(j.coupon.code)+')':'')+'</span><span>-'+rs(j.discount_paise)+'</span></div>':'')+'<div class="row"><span>Shipping</span><span>'+(j.shipping_paise?rs(j.shipping_paise):'Free')+'</span></div>'+(j.fee_paise?'<div class="row"><span>Cash on delivery fee</span><span>'+rs(j.fee_paise)+'</span></div>':'')+'<div class="row tot"><span>Total</span><span>'+rs(j.total_paise)+'</span></div>'}
$('ca').onclick=function(){var v=$('cc').value.trim().toUpperCase();if(!v){return}CODE=v;sessionStorage.setItem('coupon:'+SLUG,v);$('cm').textContent='';quote()};
pm();quote();
var capT=0;function capture(){var ph=$('phone').value.replace(/\\s/g,'');if(!/^[6-9]\\d{9}$/.test(ph))return;clearTimeout(capT);capT=setTimeout(function(){fetch('/public/'+SLUG+'/checkout-capture',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({phone:ph,name:$('name').value.trim(),items:items()})}).catch(function(){})},400)}
['phone','name'].forEach(function(k){$(k).addEventListener('blur',capture)});
var idem=sessionStorage.getItem('idem')||('o-'+Date.now()+'-'+Math.random().toString(36).slice(2,10));sessionStorage.setItem('idem',idem);
function bad(k,m){$('e-'+k).textContent=m;return 1}
$('f').onsubmit=async function(e){e.preventDefault();['name','phone','email','l1','city','pin','state'].forEach(function(k){$('e-'+k).textContent=''});$('top').textContent='';var n=0;
var v={name:$('name').value.trim(),phone:$('phone').value.replace(/\\s/g,''),email:$('email').value.trim(),l1:$('l1').value.trim(),l2:$('l2').value.trim(),city:$('city').value.trim(),pin:$('pin').value.trim(),state:$('state').value.trim()};
if(!v.name)n+=bad('name','Enter your name');if(!/^[6-9]\\d{9}$/.test(v.phone))n+=bad('phone','Enter a valid 10-digit mobile number');if(v.email&&!/^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$/.test(v.email))n+=bad('email','Enter a valid email');
if(v.l1.length<3)n+=bad('l1','Enter your address');if(v.city.length<2)n+=bad('city','Enter your city');if(!/^[1-9]\\d{5}$/.test(v.pin))n+=bad('pin','Enter a valid 6-digit PIN code');if(v.state.length<2)n+=bad('state','Enter your state');if(n)return;
$('go').disabled=true;$('go').textContent='Placing order…';
var body={items:items(),payment_method:method,marketing_opt_in:$('mkt').checked,customer:{name:v.name,phone:v.phone},address:{line1:v.l1,city:v.city,state:v.state,pincode:v.pin}};if(CODE)body.coupon_code=CODE;if(v.email)body.customer.email=v.email;if(v.l2)body.address.line2=v.l2;
try{var r=await fetch('/public/'+SLUG+'/orders',{method:'POST',headers:{'content-type':'application/json','idempotency-key':idem},body:JSON.stringify(body)});var j=await r.json().catch(function(){return {}});
if(r.status===409){$('top').innerHTML='An item just sold out. <a href="${base}/cart" style="text-decoration:underline">Review your cart</a>';sessionStorage.removeItem('idem')}
else if(r.status===422&&j.error==='coupon_invalid'){$('top').textContent=j.message;CODE='';sessionStorage.removeItem('coupon:'+SLUG);quote();sessionStorage.removeItem('idem')}
else if(!r.ok){$('top').textContent='We could not place your order. Please check your details and try again.'}
else{sessionStorage.removeItem('idem');sessionStorage.removeItem('coupon:'+SLUG);localStorage.removeItem(KEY);location.href=j.payment&&j.payment.checkout_url?j.payment.checkout_url:'${base}/order/'+j.id}}catch(x){$('top').textContent='Network problem. Please try again.'}
$('go').disabled=false;$('go').textContent='Place order'}})()`;
    return html(reply, 200, layout(s, { title: `Checkout | ${s.name}`, body, script, noindex: true }));
  });

  // ---- Order confirmation (the order id is an unguessable UUID; it is only shown after purchase)
  app.get('/s/:slug/order/:id', async (req, reply) => {
    const s = await getStore((req.params as any).slug);
    if (!s) return notFound(reply);
        const o = (await db.query<any>(`select o.id,o.number,o.status,o.payment_method,o.total_paise,o.discount_paise,o.coupon_code,o.customer_name,o.address,
      (select status from payments p where p.order_id=o.id order by p.created_at desc limit 1) as pay_status
      from orders o where o.id=$1 and o.store_id=$2`, [(req.params as any).id, s.id])).rows[0];
    if (!o) return notFound(reply, s);
    // 6.6 timeline from real order events (carrier scans are provider-blocked until a courier is connected).
    const events = (await db.query<any>('select to_status, at from order_events where order_id=$1 order by id', [o.id])).rows;
    const labels: Record<string, string> = { new: 'Order placed', confirmed: 'Confirmed', packed: 'Packed', shipped: 'Shipped', delivered: 'Delivered', cancelled: 'Cancelled' };
    const seen = new Set(events.map((e: any) => e.to_status));
    const upcoming = ['confirmed', 'packed', 'shipped', 'delivered'].filter((x) => !seen.has(x) && o.status !== 'cancelled');
    const fmt = (d: any) => new Date(d).toLocaleString('en-IN', { day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit', hour12: true, timeZone: 'Asia/Kolkata' });
    const timeline = `<div class="box" style="margin-top:14px"><b>Order progress</b><div style="margin-top:8px;display:grid;gap:6px">
${events.map((e: any) => `<div class="row"><span>✓ ${labels[e.to_status] ?? esc(e.to_status)}</span><span class="mut">${fmt(e.at)}</span></div>`).join('')}
${upcoming.map((x) => `<div class="row"><span class="mut">○ ${labels[x]}</span><span></span></div>`).join('')}</div></div>`;
    const addr = o.address as any;
    const addrBlock = addr ? `<div class="box" style="margin-top:14px"><b>Deliver to</b><p style="margin:6px 0 0">${esc(addr.line1 ?? '')}${addr.line2 ? `, ${esc(addr.line2)}` : ''}<br>${esc(addr.city ?? '')}, ${esc(addr.state ?? '')} ${esc(addr.pincode ?? '')}</p></div>` : '';
    const items = (await db.query<any>('select title,qty,unit_price_paise from order_items where order_id=$1', [o.id])).rows;
    const failed = o.status === 'cancelled' || o.pay_status === 'failed';
    const body = `<div class="wrap" style="max-width:640px"><div class="empty" style="padding-bottom:12px"><div style="font-size:40px">${failed ? '⚠️' : '✓'}</div><h1 style="margin:6px 0">${failed ? 'Order not completed' : 'Thank you, ' + esc(String(o.customer_name).split(' ')[0])}</h1>
<p class="mut">${failed ? 'Payment did not go through, so this order was cancelled and nothing was charged.' : `Order #${esc(o.number)} is placed. ${o.payment_method === 'cod' ? 'Pay in cash when it arrives.' : o.pay_status === 'paid' ? 'Payment received.' : 'We are waiting for your payment confirmation.'}`}</p></div>
<div class="box">${items.map((i: any) => `<div class="row"><span>${esc(i.title)} × ${esc(i.qty)}</span><span>${rs(Number(i.unit_price_paise) * Number(i.qty))}</span></div>`).join('')}${Number(o.discount_paise) > 0 ? `<div class="row"><span>Discount (${esc(o.coupon_code)})</span><span>-${rs(o.discount_paise)}</span></div>` : ''}<div class="row tot"><span>Total</span><span>${rs(o.total_paise)}</span></div></div>${timeline}${addrBlock}
<p style="text-align:center;margin-top:20px"><a class="btn sec" href="/s/${encodeURIComponent(s.slug)}/shop">Continue shopping</a> <a class="btn sec" href="/s/${encodeURIComponent(s.slug)}/order/${encodeURIComponent(o.id)}/return">Return or exchange</a></p></div>`;
    return html(reply, 200, layout(s, { title: `Order #${o.number} | ${s.name}`, body, noindex: true }));
  });

  // ---- Returns and exchanges: customer verifies with the phone number on the order, picks items, sees progress
  app.get('/s/:slug/order/:id/return', async (req, reply) => {
    const s = await getStore((req.params as any).slug);
    if (!s) return notFound(reply);
        const base = `/s/${encodeURIComponent(s.slug)}`;
    const body = `<div class="wrap" style="max-width:680px"><h1 style="font-size:26px;margin:20px 0 4px">Return or exchange</h1>
<p class="mut" id="intro">Enter the mobile number used for this order to continue.</p>
<form id="v" class="box"><label for="ph">Mobile number</label><input id="ph" inputmode="numeric" maxlength="10" autocomplete="tel-national"><div class="err" id="e-ph" role="alert"></div><button class="btn block" style="margin-top:12px">Continue</button></form>
<form id="f" class="box" style="display:none" novalidate><div id="pol" class="mut" style="margin-bottom:10px"></div><div id="its"></div>
<label for="kind">What would you like?</label><select id="kind"></select>
<label for="why">Reason</label><select id="why"><option value="size_too_small">Size is too small</option><option value="size_too_big">Size is too big</option><option value="defective">Item is damaged or defective</option><option value="wrong_item">Received the wrong item</option><option value="not_as_described">Not as described</option><option value="changed_mind">Changed my mind</option><option value="other">Other</option></select>
<label for="desc">Details (optional)</label><textarea id="desc" rows="3" maxlength="1000"></textarea>
<div class="err" id="top" role="alert"></div><button class="btn block" id="go" style="margin-top:12px">Send request</button></form>
<div id="prior"></div></div>`;
    const script = String.raw`(function(){var OID=ORDER_ID,$=function(i){return document.getElementById(i)},L=null,PH='';
var esc=function(s){return String(s).replace(/[&<>"']/g,function(c){return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]})};
var NAMES={requested:'Requested',approved:'Approved, send the item back',rejected:'Not accepted',received:'Item received',inspected:'Item checked',refund_pending:'Refund being processed',refunded:'Refunded',exchange_processing:'Replacement being sent',completed:'Completed',cancelled:'Cancelled'};
$('v').onsubmit=async function(e){e.preventDefault();$('e-ph').textContent='';PH=$('ph').value.replace(/\D/g,'');
if(PH.length!==10){$('e-ph').textContent='Enter the 10-digit mobile number on the order';return}
var r=await fetch('/public/'+SLUG+'/returns/lookup',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({order_id:OID,phone:PH})});
if(r.status===429){$('e-ph').textContent='Too many attempts. Try again in an hour.';return}
if(!r.ok){$('e-ph').textContent='That number does not match this order.';return}
L=await r.json();$('v').style.display='none';$('intro').textContent='Order #'+L.order_number;
$('prior').innerHTML=L.returns.length?'<div class="box" style="margin-top:14px"><b>Your requests</b>'+L.returns.map(function(x){return '<div class="row"><a style="text-decoration:underline" href="/s/'+SLUG+'/return/'+x.id+'">Request #'+x.number+' ('+esc(x.kind)+')</a><span>'+esc(NAMES[x.status]||x.status)+'</span></div>'}).join('')+'</div>':'';
if(!L.eligible){$('intro').innerHTML='Order #'+L.order_number+'<br><b>'+esc(L.reason)+'</b>';return}
var pol=[];if(L.deadline)pol.push('Request by '+new Date(L.deadline).toLocaleDateString('en-IN',{day:'numeric',month:'long',year:'numeric'})+'.');
pol.push(L.return_shipping==='seller'?'Return shipping is paid by the store.':'Return shipping is paid by you.');if(L.conditions)pol.push(L.conditions);if(L.non_returnable_note)pol.push(L.non_returnable_note);
$('pol').textContent=pol.join(' ');
$('its').innerHTML=L.items.map(function(i,n){var can=i.available>0;return '<div class="row" style="align-items:center"><label style="display:flex;gap:10px;align-items:center;flex:1;margin:0"><input style="width:22px;min-height:22px" type="checkbox" data-i="'+n+'"'+(can?'':' disabled')+'><span>'+esc(i.title)+' ('+esc(i.size)+(i.colour?', '+esc(i.colour):'')+')'+(can?'':' <span class="mut">not returnable</span>')+'</span></label>'+(can?'<select data-q="'+n+'" style="width:70px">'+Array.apply(null,Array(i.available)).map(function(_,k){return '<option>'+(k+1)+'</option>'}).join('')+'</select>':'')+'</div>'+(can&&L.exchanges_enabled?'<div data-x="'+n+'" class="mut" style="margin:0 0 8px 32px"></div>':'')}).join('');
var ks=[];if(L.returns_enabled)ks.push('<option value="return">Return for refund</option>');if(L.exchanges_enabled)ks.push('<option value="exchange">Exchange for another size</option>');$('kind').innerHTML=ks.join('');
function xs(){var ex=$('kind').value==='exchange';L.items.forEach(function(i,n){var d=document.querySelector('[data-x="'+n+'"]');if(!d)return;if(!ex){d.innerHTML='';return}
d.innerHTML='New size: <select data-s="'+n+'">'+L.sizes.filter(function(z){return z.product_id===i.product_id}).map(function(z){return '<option value="'+esc(z.id)+'"'+(z.in_stock?'':' disabled')+'>'+esc(z.size)+(z.colour?' / '+esc(z.colour):'')+(z.in_stock?'':' (out of stock)')+'</option>'}).join('')+'</select>'})}
$('kind').onchange=xs;xs();$('f').style.display='block'};
$('f').onsubmit=async function(e){e.preventDefault();$('top').textContent='';var items=[];
L.items.forEach(function(i,n){var c=document.querySelector('[data-i="'+n+'"]');if(c&&c.checked){var it={order_item_id:Number(i.id),qty:Number(document.querySelector('[data-q="'+n+'"]').value)};var s=document.querySelector('[data-s="'+n+'"]');if($('kind').value==='exchange'&&s)it.exchange_variant_id=s.value;items.push(it)}});
if(!items.length){$('top').textContent='Select at least one item.';return}
$('go').disabled=true;$('go').textContent='Sending…';
var r=await fetch('/public/'+SLUG+'/returns',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({order_id:OID,phone:PH,kind:$('kind').value,reason:$('why').value,description:$('desc').value,items:items})});
var j=await r.json().catch(function(){return {}});
if(r.status===201){location.href='/s/'+SLUG+'/return/'+j.id;return}
$('top').textContent=j.error==='exchange_out_of_stock'?'That size just went out of stock. Choose another.':j.error==='qty_too_high'?'Those items already have a request.':j.message||'We could not send the request. Please check and try again.';
$('go').disabled=false;$('go').textContent='Send request'}})()`.replace('ORDER_ID', JSON.stringify(String((req.params as any).id)).replace(/</g, '\\u003c'));
    return html(reply, 200, layout(s, { title: `Return or exchange | ${s.name}`, body, script, noindex: true }));
  });
  app.get('/s/:slug/return/:rid', async (req, reply) => {
    const s = await getStore((req.params as any).slug);
    if (!s) return notFound(reply);
    if (s.status !== 'published') return pausedStore(reply, s);
    const r = (await db.query<any>('select id,number,kind,status,refund_paise,created_at,order_id from returns where id=$1 and store_id=$2', [(req.params as any).rid, s.id])).rows[0];
    if (!r) return notFound(reply, s);
    const ev = (await db.query<any>('select to_status,actor_type,note,at from return_events where return_id=$1 order by id', [r.id])).rows;
    const nm: Record<string, string> = { requested: 'Request received', approved: 'Approved. Please send the item back', rejected: 'Not accepted', received: 'Item received by the store', inspected: 'Item checked', refund_pending: 'Refund being processed', refunded: 'Refund sent', exchange_processing: 'Replacement being sent', completed: 'Completed', cancelled: 'Cancelled' };
    const body = `<div class="wrap" style="max-width:640px"><h1 style="font-size:26px;margin:20px 0 4px">${r.kind === 'exchange' ? 'Exchange' : 'Return'} request #${esc(r.number)}</h1>
<p class="mut">Status: <b>${esc(nm[r.status] ?? r.status)}</b>${Number(r.refund_paise) > 0 && ['refund_pending', 'refunded', 'completed'].includes(r.status) ? ` · Refund ${rs(r.refund_paise)}` : ''}</p>
<div class="box">${ev.map((e) => `<div class="row"><span>${esc(nm[e.to_status] ?? e.to_status)}${e.actor_type === 'seller' && e.note ? `<br><span class="mut">${esc(e.note)}</span>` : ''}</span><span class="mut">${esc(new Date(e.at).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' }))}</span></div>`).join('')}</div>
<p style="text-align:center;margin-top:20px"><a class="btn sec" href="/s/${encodeURIComponent(s.slug)}/shop">Continue shopping</a></p></div>`;
    return html(reply, 200, layout(s, { title: `Return #${r.number} | ${s.name}`, body, noindex: true }));
  });

  // ---- Policies (factual; built from the store's own shipping and COD settings)
  app.get('/s/:slug/policy/:name', async (req, reply) => {
    const s = await getStore((req.params as any).slug);
    if (!s) return notFound(reply);
    if (s.status !== 'published') return pausedStore(reply, s);
    const n = (req.params as any).name;
    const pages: Record<string, [string, string]> = {
      shipping: ['Shipping', `<p>Shipping charge: ${Number(s.shipping_flat_paise) ? rs(s.shipping_flat_paise) : 'free'} per order.</p>${s.cod_enabled ? `<p>Cash on delivery is available${Number(s.cod_fee_paise) ? ` with a ${rs(s.cod_fee_paise)} fee` : ''}.</p>` : '<p>Cash on delivery is not available. Please pay online.</p>'}<p>Orders are packed after confirmation by the seller. Contact the seller with your order number for delivery updates.</p>`],
      returns: ['Returns and exchanges', '<p>If an item arrives damaged or is not what you ordered, contact the seller with your order number as soon as you receive it. Return and exchange terms are agreed with the seller for each order.</p>'],
      privacy: ['Privacy', '<p>We collect your name, mobile number, optional email and delivery address only to process and deliver your order. We do not sell your data. Payment details are handled by the payment provider and are not stored here.</p>'],
      terms: ['Terms', '<p>By placing an order you confirm the details you gave are correct. Prices are in Indian rupees and include applicable taxes. Orders can be cancelled by the seller if an item is unavailable.</p>'],
      about: ['About us', `<p>${esc(s.tagline || `${s.name} is an independent clothing store.`)}</p>${s.address ? `<p>${esc(s.address)}</p>` : ''}`],
      contact: ['Contact us', `<p>Questions about an order? Reach us any time and mention your order number.</p>${s.contact_phone ? `<p>Phone: <a href="tel:+91${esc(s.contact_phone)}">+91 ${esc(s.contact_phone)}</a></p>` : ''}${s.contact_email ? `<p>Email: <a href="mailto:${esc(s.contact_email)}">${esc(s.contact_email)}</a></p>` : ''}${s.address ? `<p>${esc(s.address)}</p>` : ''}${s.instagram ? `<p><a href="https://instagram.com/${esc(s.instagram)}" rel="noopener">Instagram @${esc(s.instagram)}</a></p>` : ''}`],
    };
    const custom = ({ shipping: s.policy_shipping, returns: s.policy_returns, privacy: s.policy_privacy, terms: s.policy_terms, about: s.about } as Record<string, string>)[n];
    if (pages[n] && custom) pages[n] = [pages[n][0], custom.split(/\n{2,}/).map((x) => `<p>${esc(x).replace(/\n/g, '<br>')}</p>`).join('')];
    const pg = pages[n];
    if (!pg) return notFound(reply, s);
    return html(reply, 200, layout(s, { title: `${pg[0]} | ${s.name}`, canonical: `/s/${encodeURIComponent(s.slug)}/policy/${n}`, body: `<div class="wrap" style="max-width:720px"><h1 style="font-size:26px;margin:24px 0 8px">${pg[0]}</h1><div class="box">${pg[1]}</div></div>` }));
  });

  // Custom pages (seller-authored; Phase 4). Mirrors the policy page rendering.
  app.get('/s/:slug/pages/:handle', async (req, reply) => {
    const s = await getStore((req.params as any).slug);
    if (!s) return notFound(reply);
    if (s.status !== 'published') return pausedStore(reply, s);
    const pg = (await db.query<any>('select title,body from pages where store_id=$1 and handle=$2 and published', [s.id, (req.params as any).handle])).rows[0];
    if (!pg) return notFound(reply, s);
    const bodyHtml = pg.body.trim() ? pg.body.split(/\n{2,}/).map((x: string) => `<p>${esc(x).replace(/\n/g, '<br>')}</p>`).join('') : '';
    return html(reply, 200, layout(s, { title: `${pg.title} | ${s.name}`, canonical: `/s/${encodeURIComponent(s.slug)}/pages/${(req.params as any).handle}`, body: `<div class="wrap" style="max-width:720px"><h1 style="font-size:26px;margin:24px 0 8px">${esc(pg.title)}</h1><div class="box">${bodyHtml}</div></div>` }));
  });

  app.get('/s/:slug/sitemap.xml', async (req, reply) => {
    const s = await getStore((req.params as any).slug);
    if (!s) return notFound(reply);
    if (s.status !== 'published') return pausedStore(reply, s);
    const host = `https://${(req.headers.host as string) ?? 'localhost'}`, b = `${host}/s/${encodeURIComponent(s.slug)}`;
    const ps = await products(s);
    const pgs = (await db.query<any>('select handle from pages where store_id=$1 and published', [s.id])).rows;
    const urls = [b, `${b}/shop`, ...ps.map((p) => `${b}/p/${encodeURIComponent(p.id)}`), ...pgs.map((p) => `${b}/pages/${encodeURIComponent(p.handle)}`)];
    return reply.header('content-type', 'application/xml').send(`<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">${urls.map((u) => `<url><loc>${esc(u)}</loc></url>`).join('')}</urlset>`);
  });
  const FAVICON = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><rect width="64" height="64" rx="14" fill="#245B4A"/><path d="M20 24h24l-2 22a4 4 0 0 1-4 4H26a4 4 0 0 1-4-4l-2-22z" fill="#F4EFE6"/><path d="M24 24a8 8 0 0 1 16 0" fill="none" stroke="#F4EFE6" stroke-width="4"/></svg>';
  const fav = (reply: any) => reply.header('content-type', 'image/svg+xml').header('cache-control', 'public, max-age=86400').send(FAVICON);
  app.get('/favicon.ico', async (_r, reply) => fav(reply));
  app.get('/static/favicon.svg', async (_r, reply) => fav(reply));
  app.get('/robots.txt', async (_r, reply) => reply.header('content-type', 'text/plain').send('User-agent: *\nDisallow: /v1/\nDisallow: /public/\nDisallow: /webhooks/\n'));
  app.get('/static/store.css', async (_r, reply) => reply.header('content-type', 'text/css').header('cache-control', 'public, max-age=300').send(CSS));

  // Test-mode stand-in for a provider's hosted payment page.
  if (opts.simulator) {
    app.get('/public/testpay/pay/:ref', async (req, reply) => {
      const ref = (req.params as any).ref;
      const r = (await db.query<any>(`select p.amount_paise,o.id order_id,s.slug from payments p join orders o on o.id=p.order_id join stores s on s.id=o.store_id where p.provider_ref=$1`, [ref])).rows[0];
      if (!r) return notFound(reply);
      const dest = `/s/${encodeURIComponent(r.slug)}/order/${encodeURIComponent(r.order_id)}`;
      const body = `<div class="wrap" style="max-width:480px"><div class="box" style="margin-top:32px;text-align:center"><div class="note">Test payment page. No real money moves.</div><h1 style="font-size:24px;margin:16px 0 4px">Pay ${rs(r.amount_paise)}</h1>
<button class="btn block" id="ok" style="margin-top:14px">Pay now (test)</button><button class="btn sec block" id="no" style="margin-top:10px">Simulate failed payment</button><div class="err" id="e"></div></div></div>`;
      const script = `(function(){function go(o){fetch('/public/testpay/simulate/${esc(ref)}',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({outcome:o})}).then(function(r){if(r.ok)location.href=${JSON.stringify(dest)};else document.getElementById('e').textContent='Payment could not be processed.'})}
document.getElementById('ok').onclick=function(){go('succeeded')};document.getElementById('no').onclick=function(){go('failed')}})()`;
      return html(reply, 200, layout(null, { title: 'Test payment', body, script, noindex: true }));
    });
  }
}
