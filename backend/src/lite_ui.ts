// Shop Link storefront: one small page that loads /public/:slug/lite-store and renders home, listing, product, cart,
// checkout and confirmation in the browser. Own markup, wording and styles. All store text is inserted as text, never as HTML.
export const LITE_CSS = String.raw`
:root{--c:#1b6b4f;--ink:#171717;--mut:#6b7280;--line:#e5e5e5;--bg:#fff;--soft:#f4f4f5;--red:#d92d20;--ff:Urbanist,system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
*{box-sizing:border-box}html{-webkit-text-size-adjust:100%}body{margin:0;font:15px/1.5 var(--ff);color:var(--ink);background:var(--bg)}
a{color:inherit;text-decoration:none}button{font:inherit;cursor:pointer;color:inherit}input,select,textarea{font:inherit}
.top{position:sticky;top:0;z-index:20;background:#fff;border-bottom:1px solid var(--line)}
.bar{max-width:1280px;margin:0 auto;padding:8px 16px;display:grid;grid-template-columns:44px 1fr auto;align-items:center;gap:8px;min-height:60px;position:relative;z-index:2;background:#fff}
.brand{display:flex;align-items:center;justify-content:center;gap:10px;min-width:0;font-weight:700;font-size:18px}.brand span:last-child{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.lg{width:40px;height:40px;border-radius:6px;object-fit:cover;background:var(--ink);color:#fff;display:flex;align-items:center;justify-content:center;font-weight:700;flex:none}
.ics{display:flex;gap:2px;justify-content:flex-end}
.ic{width:42px;height:42px;border:0;background:none;border-radius:50%;display:flex;align-items:center;justify-content:center;position:relative;flex:none}.ic svg{width:22px;height:22px}
.dot{position:absolute;right:2px;top:2px;background:var(--red);color:#fff;border-radius:10px;font-size:11px;min-width:18px;height:18px;line-height:18px;text-align:center;padding:0 4px;font-weight:700}
.sbox{display:none;align-items:center;gap:8px;background:var(--soft);border-radius:8px;padding:0 12px;height:42px}.sbox svg{width:18px;height:18px;flex:none}.sbox input{border:0;background:none;outline:0;width:100%;height:100%}
.srch{max-width:1280px;margin:0 auto;padding:0 16px 10px;display:none}.srch.on{display:block}.srch input{width:100%;padding:11px 14px;border:1px solid var(--line);border-radius:8px;background:var(--soft)}
.tabs{border-top:1px solid var(--line);position:relative;z-index:1;transition:margin-top .3s ease,opacity .25s ease}.tabs.hid{opacity:0;pointer-events:none}.tabs .in{max-width:1280px;margin:0 auto;display:flex;justify-content:flex-start;gap:34px;padding:0 16px;overflow-x:auto;scrollbar-width:none}@media(min-width:900px){.tabs .in{justify-content:center}}
.tabs a,.tabs button{padding:14px 0 12px;border:0;border-bottom:2px solid transparent;background:none;font-size:15px;white-space:nowrap}.tabs a.on{font-weight:700;border-color:var(--c)}
.more{position:absolute;top:100%;background:#fff;border:1px solid var(--line);border-radius:8px;box-shadow:0 8px 24px rgba(0,0,0,.1);padding:6px 0;min-width:200px;max-height:60vh;overflow:auto;display:none;z-index:25}.more.on{display:block}.more a{display:block;padding:9px 18px}.more a:hover{background:var(--soft)}
@media(min-width:900px){.bar{grid-template-columns:auto 1fr auto;gap:28px;min-height:76px}.brand{justify-content:flex-start}.sbox{display:flex;max-width:640px;width:100%;justify-self:center;grid-column:2;grid-row:1}.bar .hb,#sbtn{display:none}.ics{grid-column:3;grid-row:1}.brand{grid-column:1;grid-row:1}}
.wrap{max-width:1280px;margin:0 auto;padding:0 16px 40px;min-height:60vh}
.hurry{margin:12px 0 4px;color:#b3261e;font-size:14px}.hurry b{display:block;margin-bottom:6px}.hurry .hb{height:5px;border-radius:5px;background:#ececec;overflow:hidden}.hurry .hb i{display:block;height:100%;background:#b3261e;border-radius:5px}
.low{display:inline-block;margin-top:4px;font-size:12px;font-weight:700;color:#b45309}
.pause{display:flex;align-items:flex-start;gap:12px;background:#fffaf0;border:1px solid #f0e0bd;color:#5c4400;padding:12px 16px;margin:12px 0;border-radius:16px}.pause i{flex:none;margin-top:5px;width:10px;height:10px;border-radius:50%;background:#e59a1a;box-shadow:0 0 0 5px rgba(229,154,26,.18)}.pause b{display:block;font-size:15px;color:#3d2f00}.pause span{font-size:13.5px;line-height:1.35}
.note{background:#fff3cd;color:#664d03;padding:10px 14px;margin:12px 0;font-size:14px;border-radius:8px}
.h1c{text-align:center;font-size:30px;font-weight:600;margin:34px 0 8px;letter-spacing:-.01em}.sub{text-align:center;color:var(--mut);max-width:560px;margin:0 auto 24px}
@media(min-width:900px){.h1c{font-size:40px;margin-top:60px}}
.cats{display:grid;grid-template-columns:repeat(2,1fr);background:#fff;border:1px solid var(--line);border-right:0;border-bottom:0;border-radius:14px;overflow:hidden}.cats a:last-child:nth-child(odd){grid-column:1/-1}@media(min-width:900px){.cats{display:flex;flex-wrap:wrap;justify-content:center;width:fit-content;max-width:100%;margin-left:auto;margin-right:auto}.cats a{flex:0 0 220px}}
.cats a{display:flex;flex-direction:column;align-items:center;gap:12px;padding:22px 10px;background:#fff;border-right:1px solid var(--line);border-bottom:1px solid var(--line);text-align:center;text-transform:uppercase;font-size:14px;letter-spacing:.01em}
.cats .ci{width:84px;height:84px;border-radius:50%;background:var(--soft) center/cover;display:flex;align-items:center;justify-content:center;color:var(--mut);font-weight:700;font-size:26px}@media(min-width:900px){.cats .ci{width:140px;height:140px}.cats a{padding:26px 14px}}
.ss{position:relative;margin:14px 0 28px;border-radius:18px;overflow:hidden;background:var(--soft)}.ss .tr{display:flex;overflow-x:auto;scroll-snap-type:x mandatory;scrollbar-width:none;-webkit-overflow-scrolling:touch}.ss .tr::-webkit-scrollbar{display:none}.ss .sl{flex:0 0 100%;scroll-snap-align:center;aspect-ratio:var(--sar,16/10);max-height:min(72vh,560px);background:var(--soft) center/cover no-repeat}.ss .dt{position:absolute;left:0;right:0;bottom:12px;display:flex;justify-content:center;gap:6px;pointer-events:none}.ss .dt i{width:6px;height:6px;border-radius:3px;background:rgba(255,255,255,.55);transition:all .35s}.ss .dt i.on{width:20px;background:#fff}@media(max-width:600px){.ss{border-radius:14px;margin:12px 0 22px}}
.band{text-align:center;margin:64px 0 0}.band h2{font-size:26px;font-weight:600;margin:0 0 20px}.band .bi{max-width:900px;margin:0 auto;aspect-ratio:1100/614;max-height:min(72vh,560px);background:var(--soft) center/cover no-repeat;border-radius:10px}
.sec{margin:56px 0 22px;text-align:center}.sec h2{margin:0;font-size:28px;font-weight:600}@media(min-width:900px){.sec h2{font-size:32px}}
.grid{display:grid;grid-template-columns:repeat(2,1fr);gap:12px}@media(min-width:760px){.grid{grid-template-columns:repeat(3,1fr);gap:20px}}@media(min-width:1000px){.grid{grid-template-columns:repeat(4,1fr)}}
.card{min-width:0;position:relative}.im{display:block;width:100%;aspect-ratio:4/5;background:var(--soft);position:relative;overflow:hidden;border:0;padding:0}.im img{width:100%;height:100%;object-fit:cover;display:block;transition:transform .35s ease}@media(hover:hover){.im:hover img{transform:scale(1.03)}}.card.so .im img{opacity:.55}
.ph{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;color:#a7abb2;font-size:13px}
.off{position:absolute;left:0;top:10px;background:var(--red);color:#fff;font-size:12px;font-weight:700;padding:3px 8px;border-radius:0 3px 3px 0}
.heart{position:absolute;right:8px;top:8px;width:32px;height:32px;border-radius:50%;background:#fff;border:0;box-shadow:0 1px 4px rgba(0,0,0,.18);display:flex;align-items:center;justify-content:center;z-index:2}.heart svg{width:17px;height:17px}.heart.on svg{fill:#e0245e;stroke:#e0245e}
.cb{padding:10px 2px 6px;text-align:left;border:0;background:none;display:block;width:100%}.cb .n{display:block;text-transform:uppercase;font-size:14px;font-weight:600;letter-spacing:.01em;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.cb .d{display:block;color:var(--mut);font-size:13px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;margin-top:2px}.cb .p{display:block;font-weight:700;margin-top:6px;font-size:15px}.cb .w{color:var(--mut);text-decoration:line-through;font-weight:400;font-size:13px;margin-left:6px}.cb .oos{display:block;color:var(--red);font-weight:700;font-size:12px;margin-top:6px;letter-spacing:.02em}
.btn{display:flex;align-items:center;justify-content:center;gap:8px;width:100%;border:1.5px solid var(--c);border-radius:8px;background:var(--c);color:#fff;padding:14px;font-weight:700;font-size:15px;min-height:50px;text-transform:uppercase;letter-spacing:.02em}.btn[disabled]{opacity:.45;cursor:default}.btn.alt{background:#fff;color:var(--ink);border-color:#bdbdbd}.btn.wa{background:#1fa855;border-color:#1fa855}.btn.pill{width:auto;display:inline-flex;border-radius:30px;background:#fff;color:var(--ink);border-color:var(--ink);padding:11px 26px;text-transform:none;font-weight:600}

.fp{display:none;flex-wrap:wrap;gap:8px;margin:-6px 0 16px}.fp.on{display:flex}.fp button{border:1px solid var(--line);background:#fff;border-radius:20px;padding:7px 14px}.fp button.on{background:var(--ink);color:#fff;border-color:var(--ink)}
.crumb{margin:18px 0 20px;font-size:13px;color:var(--mut);letter-spacing:.01em}.crumb a:hover{color:var(--ink)}.crumb b{color:var(--ink);font-weight:700;text-transform:uppercase}
.pd{display:grid;gap:24px}@media(min-width:900px){.pd{grid-template-columns:minmax(0,1.15fr) minmax(0,.85fr);gap:48px;align-items:start}.pd>*:last-child{max-width:560px;max-height:calc(100vh - 150px);overflow-y:auto;overscroll-behavior:contain;scrollbar-width:thin}}
.gl{display:flex;flex-direction:column;gap:12px}@media(min-width:900px){.gl{flex-direction:row-reverse;position:sticky;top:24px}.gl .mi{flex:none;width:100%;max-height:calc(100vh - 140px);max-width:calc((100vh - 140px)/10*9);margin:0 auto}}
.mi{position:relative;flex:1;aspect-ratio:9/10;background:var(--soft);overflow:hidden;border-radius:10px}.mi img{width:100%;height:100%;object-fit:cover}
.shr{position:absolute;right:12px;top:12px;width:40px;height:40px;border-radius:50%;background:#fff;border:0;box-shadow:0 1px 6px rgba(0,0,0,.2);display:flex;align-items:center;justify-content:center}.shr svg{width:18px;height:18px}
.th{display:flex;gap:10px;overflow-x:auto;scrollbar-width:none}@media(min-width:900px){.th{flex-direction:column;width:68px;flex:none;overflow:visible}}
.th button{width:64px;height:64px;flex:none;border:1.5px solid transparent;background:var(--soft);padding:0;border-radius:8px;overflow:hidden}.th button.on{border-color:var(--ink)}.th img{width:100%;height:100%;object-fit:cover}
.pt{margin:0;font-size:22px;font-weight:600;text-transform:uppercase;line-height:1.25;overflow-wrap:anywhere;letter-spacing:.01em}@media(min-width:900px){.pt{font-size:28px}}.ps{color:var(--mut);margin:3px 0 0;font-size:15px}
.pr{display:flex;align-items:center;gap:12px;flex-wrap:wrap;margin:12px 0 0}.pr b{font-size:26px;font-weight:600}.pr s{color:var(--mut);font-size:20px}.pr em{font-style:normal;background:var(--c);color:#fff;font-weight:700;font-size:13px;padding:4px 8px;border-radius:3px}
.stk{margin-left:auto;font-weight:700;color:#168a46;display:flex;align-items:center;gap:6px;font-size:14px}.stk i{width:10px;height:10px;border-radius:50%;background:#168a46;display:inline-block}.stk.no{color:var(--red)}.stk.no i{background:var(--red)}
.lbl{margin:20px 0 0;padding-top:16px;border-top:1px solid var(--line);font-weight:700;font-size:13px;letter-spacing:.04em;text-transform:uppercase}.sw{display:inline-block;width:14px;height:14px;border-radius:50%;border:1px solid rgba(0,0,0,.2);margin-right:7px;vertical-align:-2px}
.chips{display:flex;flex-wrap:wrap;gap:10px;margin:10px 0 0}.chips button{border:1px solid var(--line);background:#fff;border-radius:8px;min-width:52px;min-height:44px;padding:8px 18px;font-weight:600}.chips button.on{border:1.5px solid #111;background:#111;color:#fff}.chips button.on .sw{border-color:#fff}
.info{list-style:none;margin:20px 0 0;padding:16px 0 0;border-top:1px solid var(--line);display:grid;gap:12px}.info li{display:flex;gap:12px;align-items:center}.info svg{width:22px;height:22px;flex:none}
.buy{display:grid;grid-template-columns:auto 1fr;gap:12px;margin-top:20px}.buy .bn{grid-column:1/3}
.q{display:inline-flex;align-items:center;border:1.5px solid #bdbdbd;border-radius:8px;height:48px}.q button{width:44px;height:100%;border:0;background:none;font-size:20px}.q span{min-width:34px;text-align:center;font-weight:600}
.acc{display:flex;justify-content:space-between;align-items:center;width:100%;margin-top:26px;padding:12px 8px;border:0;border-top:1px solid var(--line);border-bottom:1px solid var(--line);background:none;font:inherit;font-size:15px;font-weight:500;cursor:pointer;color:var(--ink)}.acc .pl{font-style:normal;font-size:18px;line-height:1;color:#6b7280}.desc{white-space:pre-wrap;overflow-wrap:anywhere;color:#4b5563;margin:12px 0 0;padding:0 8px;line-height:1.65;font-size:14.5px}
.err{color:#b3261e;font-size:14px;min-height:20px;margin:8px 0 0}
.sbar{display:none}@media(max-width:899px){.sbar.on{display:grid;grid-template-columns:auto 1fr;gap:10px;position:fixed;left:0;right:0;bottom:0;background:#fff;border-top:1px solid var(--line);padding:10px 16px;z-index:28}}
.mask{position:fixed;inset:0;background:rgba(0,0,0,.45);z-index:40;display:none}.mask.on{display:block}
.sheet{position:fixed;top:0;right:0;bottom:0;width:min(420px,100%);background:#fff;z-index:50;transform:translateX(105%);transition:transform .22s;display:flex;flex-direction:column}.sheet.on{transform:none}.sheet.l{right:auto;left:0;transform:translateX(-105%);width:min(340px,82%)}.sheet.l.on{transform:none}.sheet.l .sb{flex:0 1 auto}
.sheet h3{margin:0;padding:18px 16px;text-align:center;border-bottom:1px solid var(--line);font-size:18px;position:relative}.sheet h3 button{position:absolute;right:8px;top:8px}
.sb{flex:1;overflow:auto;padding:18px 20px}.sf{padding:18px 20px;border-top:1px solid var(--line)}
.dr a{display:block;padding:14px 6px;font-size:16px;border-bottom:1px solid var(--soft)}.dr a:hover{color:var(--c)}.dr a.on{font-weight:700;color:var(--c)}
.li{display:flex;gap:14px;margin-bottom:18px;align-items:center}.li .tn{width:64px;height:78px;border-radius:4px;background:var(--soft);overflow:hidden;flex:none}.li img{width:100%;height:100%;object-fit:cover}.li .x{flex:1;min-width:0}.li .x b{display:block;font-weight:600;text-transform:uppercase;font-size:14px}.li .x small{color:var(--mut);display:block}.li .x .q{height:34px;margin-top:6px}.li .x .q button{width:34px}
.tot{display:flex;justify-content:space-between;margin:6px 0}.tot.b{font-weight:800;font-size:18px;margin-top:12px}.save{background:#ecf8f1;color:#168a46;border-radius:8px;padding:12px 14px;font-weight:600;font-size:14px;margin-top:12px}
.fld{display:block;margin:0 0 12px}.fld span{display:block;font-size:13px;color:var(--mut);margin-bottom:4px}.fld input,.fld textarea,.fld select{width:100%;padding:12px 14px;border:1px solid var(--line);border-radius:8px;background:#fff;min-height:48px}.fld textarea{min-height:0}.fld input:focus,.fld textarea:focus,.fld select:focus{outline:none;border-color:var(--ink)}
.row2{display:grid;grid-template-columns:1fr;gap:0 12px}@media(min-width:560px){.row2{grid-template-columns:1fr 1fr}}
.pick{display:flex;gap:10px;margin-bottom:14px}.pick button{flex:1;padding:14px;border:1.5px solid var(--line);border-radius:8px;background:#fff;font-weight:600;min-height:48px}.pick button.on{border-color:var(--ink)}
.box{border:1px solid var(--line);border-radius:12px;padding:20px;margin-bottom:16px}.box h3{margin:0 0 14px;font-size:17px}

.pdp .wab{display:none!important}.wab{position:fixed;right:16px;bottom:84px;width:56px;height:56px;border-radius:50%;background:#1fa855;box-shadow:0 4px 14px rgba(0,0,0,.25);display:flex;align-items:center;justify-content:center;z-index:30}.wab svg{width:30px;height:30px;fill:#fff}@media(min-width:900px){.wab{bottom:24px}}
.cbar{position:fixed;left:16px;right:84px;bottom:16px;z-index:30;display:none;max-width:420px}.cbar.on{display:block}
.trust{display:grid;grid-template-columns:1fr 1fr;gap:12px;text-align:center;border-top:1px solid var(--line);margin-top:64px;padding:32px 0}.trust div{padding:0 8px}.trust svg{width:34px;height:34px}.trust b{display:block;margin-top:6px}.trust small{color:var(--mut);display:block}
footer{border-top:1px solid var(--line);background:#fff;padding:40px 16px 110px;color:var(--mut);font-size:14px}footer .in{max-width:1280px;margin:0 auto;display:grid;gap:22px}@media(min-width:760px){footer .in{grid-template-columns:1.4fr 1fr 1fr 1fr}}footer b{color:var(--ink);display:block;margin-bottom:8px}footer a{display:block;margin:4px 0}footer a:hover{color:var(--ink)}
.soc{display:flex;gap:10px;margin-top:6px}.soc a{width:38px;height:38px;border-radius:10px;display:flex;align-items:center;justify-content:center;margin:0;background:var(--soft)}.soc svg{width:20px;height:20px}
.copy{max-width:1280px;margin:20px auto 0;padding-top:16px;border-top:1px solid var(--line);font-size:13px}
.empty{text-align:center;padding:60px 10px;color:var(--mut)}.done{text-align:center;padding:30px 10px}.done .ok{width:76px;height:76px;border-radius:50%;background:var(--c);color:#fff;font-size:38px;line-height:76px;margin:0 auto 16px}
.bandT{text-align:center;padding:40px 16px 36px;border-bottom:1px solid var(--line);margin:0 -16px 24px}
.bandT h1{margin:0;font-size:30px;font-weight:600;letter-spacing:.02em;text-transform:uppercase;overflow-wrap:anywhere}
@media(max-width:899px){.bandT{margin-top:12px}}
@media(min-width:900px){.bandT{padding:60px 16px 56px;margin-bottom:34px}.bandT h1{font-size:42px}}
.lp{display:block}
@media(min-width:900px){.lp{display:grid;grid-template-columns:220px minmax(0,1fr);gap:36px;align-items:start}}
.flt{display:none}
@media(min-width:900px){.flt{display:block;border:1px solid var(--line);border-radius:12px;padding:18px 20px;position:sticky;top:150px}}
.flt .fh{display:flex;align-items:center;justify-content:space-between;gap:8px;font-weight:700;font-size:15px;padding-bottom:12px;border-bottom:1px solid var(--line)}
.flt .fh span{display:flex;align-items:center;gap:8px}.flt .fh svg{width:18px;height:18px}
.flt .clr{border:0;background:none;color:var(--c);font-weight:600;font-size:13px;padding:0;white-space:nowrap}
.flt h4{margin:18px 0 8px;font-size:14px;font-weight:700}
.flt label{display:flex;align-items:center;gap:10px;padding:6px 0;font-size:14px;cursor:pointer}
.flt input{accent-color:var(--c);width:16px;height:16px}
.flt .cats2 a{display:block;padding:6px 0;font-size:14px}
.flt .cats2 a.on{font-weight:700;color:var(--c)}
.tb2{display:flex;align-items:center;justify-content:space-between;gap:12px;margin:0 0 18px;flex-wrap:wrap}
.tb2 .cap{font-size:15px}
.tb2r{display:flex;align-items:center;gap:10px}
.tb2 select{border:1px solid var(--line);background:#fff;border-radius:8px;padding:10px 14px;min-height:44px}
.fbtn2{display:none;border:1px solid var(--line);background:#fff;border-radius:8px;padding:10px 14px;min-height:44px;align-items:center;gap:8px;font:inherit;cursor:pointer}
.fbtn2 svg{width:18px;height:18px}
@media(max-width:899px){.fbtn2{display:inline-flex}}
.co1{display:grid;gap:20px;max-width:600px;margin:0 auto;width:100%}
.cli{margin-bottom:14px}.cli .tn{width:52px;height:64px}.cli .x b{font-size:13px}
.lpr{font-weight:700;white-space:nowrap;font-size:14px;align-self:flex-start;margin-top:2px}
.tr2{display:grid;gap:8px;margin:16px 0 0;padding-top:14px;border-top:1px solid var(--line)}
.tr2 span{display:flex;align-items:center;gap:10px;font-size:13px;color:var(--mut)}
.tr2 svg{width:18px;height:18px;flex:none}
.done{max-width:640px;margin:0 auto}
.dsub{color:var(--mut)}
.dsum{text-align:left;margin-top:24px}
.daddr{margin:14px 0 0;font-size:14px;color:var(--mut);white-space:pre-wrap}
.dnext{margin:20px auto 0;max-width:480px;color:var(--mut);font-size:14px}
@media(prefers-reduced-motion:reduce){.sheet{transition:none}}
`;

export const LITE_JS = String.raw`
(function(){
var fv={},SLUG=window.__SLUG,KEY='lite:'+SLUG,S=null,cart=[],favs=[],route='',zone='',method='',sel={},qty=1,last=null,bn=null,idem=null,sheet='',sortBy='new',fcat='',fopen=false,fstock=false,shot=0;
try{cart=JSON.parse(localStorage.getItem(KEY+':cart')||'[]');favs=JSON.parse(localStorage.getItem(KEY+':fav')||'[]')}catch(e){}
var $=function(i){return document.getElementById(i)};
function el(t,a,k){var e=document.createElement(t);if(a)for(var x in a){if(x==='class')e.className=a[x];else if(x==='text')e.textContent=a[x];else if(x.slice(0,2)==='on')e.addEventListener(x.slice(2),a[x]);else e.setAttribute(x,a[x])}(k||[]).forEach(function(c){if(c!=null)e.appendChild(typeof c==='string'?document.createTextNode(c):c)});return e}
function rs(p){return '₹'+(p/100).toLocaleString('en-IN',{maximumFractionDigits:2})}
function save(){try{localStorage.setItem(KEY+':cart',JSON.stringify(cart));localStorage.setItem(KEY+':fav',JSON.stringify(favs))}catch(e){}}
function ic(d,s){var x=document.createElementNS('http://www.w3.org/2000/svg','svg');x.setAttribute('viewBox','0 0 24 24');x.setAttribute('fill','none');x.setAttribute('stroke',s||'currentColor');x.setAttribute('stroke-width','1.8');x.setAttribute('stroke-linecap','round');x.setAttribute('stroke-linejoin','round');x.innerHTML=d;return x}
var I={heart:'<path d="M12 21s-7-4.6-9.3-9A5.3 5.3 0 0 1 12 6a5.3 5.3 0 0 1 9.3 6c-2.3 4.4-9.3 9-9.3 9z"/>',share:'<path d="M12 15V3M7 8l5-5 5 5M5 13v6a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-6"/>',cash:'<rect x="2" y="6" width="20" height="12" rx="2"/><circle cx="12" cy="12" r="3"/>',lock:'<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',ret:'<path d="M3 12a9 9 0 1 0 3-6.7L3 8"/><path d="M3 3v5h5"/>',chat:'<path d="M21 12a8 8 0 0 1-11.6 7.1L3 21l1.9-6A8 8 0 1 1 21 12z"/>',shield:'<path d="M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z"/><path d="M9 12l2 2 4-4"/>',filter:'<path d="M4 6h16M7 12h10M10 18h4"/>',x:'<path d="M6 6l12 12M18 6L6 18"/>',ig:'<rect x="3" y="3" width="18" height="18" rx="5"/><circle cx="12" cy="12" r="4"/><circle cx="17.5" cy="6.5" r="1"/>',bin:'<path d="M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3"/>'};
var WA='<path d="M12 2a10 10 0 0 0-8.6 15L2 22l5.2-1.4A10 10 0 1 0 12 2zm5.2 14c-.2.6-1.3 1.2-1.8 1.2-.5.1-1 .2-3.3-.7-2.8-1.2-4.6-4-4.7-4.2-.1-.2-1.1-1.5-1.1-2.8s.7-2 1-2.3c.2-.3.5-.3.7-.3h.5c.2 0 .4 0 .6.5l.8 1.9c.1.2.1.4 0 .5l-.4.6c-.1.2-.3.3-.1.6.2.3.8 1.3 1.7 2.1 1.1 1 2 1.3 2.3 1.4.3.1.4.1.6-.1l.8-1c.2-.3.4-.2.6-.1l1.8.9c.3.1.5.2.5.3.1.2.1.8-.1 1.4z"/>';
function prod(id){return S.products.filter(function(p){return p.id===id})[0]}
function catOf(id){return S.categories.filter(function(c){return c.id===id})[0]}
function cartCount(){return cart.reduce(function(a,i){return a+i.qty},0)}
function sub(){return cart.reduce(function(a,i){var p=prod(i.id);return a+(p?p.price_paise*i.qty:0)},0)}
function mrp(){return cart.reduce(function(a,i){var p=prod(i.id);return a+(p?Math.max(p.compare_at_paise||0,p.price_paise)*i.qty:0)},0)}
function pct(p){return p.compare_at_paise&&p.compare_at_paise>p.price_paise?Math.round((1-p.price_paise/p.compare_at_paise)*100):0}
function subtitle(p){return (p.description||'').split('\n')[0].slice(0,70)}
function cap(p){return p.stock==null?20:Math.min(20,p.stock)}
function inCart(id){return cart.reduce(function(a,i){return a+(i.id===id?i.qty:0)},0)}
function left(p){return p.stock!=null&&p.stock>0&&p.stock<=5?'Only '+p.stock+' left':''}
function optsOf(p){return (p.options||[]).filter(function(o){return o!=='Free'})} // 'Free' alone means the product has no sizes to pick
var SZORD=['XS','S','M','L','XL','XXL','2XL','3XL','4XL','5XL'];function defOpt(oo){var best='',bi=1e9;oo.forEach(function(o,i){var k=SZORD.indexOf(String(o).toUpperCase());if(k<0)k=100+i;if(k<bi){bi=k;best=o}});return best||oo[0]} // default pick: first size in S,M,L,XL order
function addToCart(id,opt,q,col){var p=prod(id);if(!p||p.sold_out)return;if(p.stock!=null&&inCart(id)+q>p.stock){toast(p.stock-inCart(id)>0?'Only '+p.stock+' available':'You already have all of them in your cart');return true}if(optsOf(p).length&&!opt)return false;if((p.colors||[]).length&&!col)return 0;var f=cart.filter(function(i){return i.id===id&&(i.opt||'')===(opt||'')&&(i.col||'')===(col||'')})[0];if(f)f.qty=Math.min(20,f.qty+q);else cart.push({id:id,opt:opt||'',col:col||'',qty:q});save();upd();return true}
function toast(m){var t=$('toast');t.textContent=m;t.style.opacity=1;clearTimeout(toast.t);toast.t=setTimeout(function(){t.style.opacity=0},2200)}
function go(h){if(location.hash===h)draw();else location.hash=h;window.scrollTo(0,0)}
function openNow(){return !S.store.status.set||S.store.status.open}
function toggleFav(id){var i=favs.indexOf(id);if(i>=0)favs.splice(i,1);else favs.push(id);save()}
function card(p){
 var im=el('a',{class:'im',href:'#/p/'+p.id,'aria-label':p.title},[p.images[0]?el('img',{src:p.images[0].thumb,alt:p.title,loading:'lazy'}):el('div',{class:'ph',text:'No photo'}),pct(p)&&!p.sold_out?el('span',{class:'off',text:pct(p)+'% OFF'}):null]);
 var h=el('button',{class:'heart'+(favs.indexOf(p.id)>=0?' on':''),'aria-label':'Save to favourites','aria-pressed':favs.indexOf(p.id)>=0?'true':'false',onclick:function(){toggleFav(p.id);draw()}},[ic(I.heart,'#333')]);
 var pr=el('span',{class:'p'},[rs(p.price_paise),p.compare_at_paise&&p.compare_at_paise>p.price_paise?el('span',{class:'w',text:rs(p.compare_at_paise)}):null]);
 var cb=el('a',{class:'cb',href:'#/p/'+p.id},[el('span',{class:'n',text:p.title}),subtitle(p)?el('span',{class:'d',text:subtitle(p)}):null,p.sold_out?el('span',{class:'oos',text:'OUT OF STOCK'}):pr,left(p)?el('span',{class:'low',text:left(p)}):null]);
 return el('div',{class:'card'+(p.sold_out?' so':'')},[im,h,cb])}
function grid(ps){var g=el('div',{class:'grid'});ps.forEach(function(p){g.appendChild(card(p))});return g}
function nav(){var r=route.split('/');var t=$('tabs');t.textContent='';var inn=el('div',{class:'in'});inn.appendChild(el('a',{href:'#/',class:route==='/'||route===''?'on':'',text:'Home'}));
 var cs=S.categories,max=5;if(!cs.length)inn.appendChild(el('a',{href:'#/all',class:route==='/all'?'on':'',text:'All products'}));
 // no categories yet: products sit under a single All products label
 cs.slice(0,max).forEach(function(c){inn.appendChild(el('a',{href:'#/c/'+c.id,class:r[1]==='c'&&r[2]===c.id?'on':'',text:c.name}))});
 if(cs.length>max){var mb=el('button',{text:'More ▾'}),mm=el('div',{class:'more'});cs.slice(max).forEach(function(c){mm.appendChild(el('a',{href:'#/c/'+c.id,text:c.name}))});mb.onclick=function(e){e.stopPropagation();mm.classList.toggle('on')};document.onclick=function(){mm.classList.remove('on')};inn.appendChild(mb);t.appendChild(inn);t.appendChild(mm);var rect=function(){mm.style.left=Math.max(8,mb.getBoundingClientRect().left)+'px'};mb.addEventListener('click',rect);return}
 t.appendChild(inn);t.style.display=inn.children.length<2?'none':''} // a strip with a lone tab is noise: hide it
function drawer(){var b=$('dbody');b.textContent='';var r=route.split('/');var d=el('div',{class:'dr'});d.appendChild(el('a',{href:'#/',class:route==='/'||route===''?'on':'',text:'Home'}));d.appendChild(el('a',{href:'#/all',text:'All products'}));S.categories.forEach(function(c){d.appendChild(el('a',{href:'#/c/'+c.id,class:r[1]==='c'&&r[2]===c.id?'on':'',text:c.name}))});d.appendChild(el('a',{href:'#/fav',text:'Your favourites'}));b.appendChild(d);var f=$('dfoot');f.textContent='';if(S.store.whatsapp)f.appendChild(el('a',{class:'btn wa',href:'https://wa.me/'+S.store.whatsapp,text:'Chat on WhatsApp'}))}
function upd(){var n=cartCount();$('cn').textContent=n;$('cn').style.display=n?'block':'none';var b=$('cbar');b.className='cbar'+(n&&route==='/'?' on':'');b.firstChild.textContent='View cart ('+n+') · '+rs(sub());clearTimeout(upd.t);if(b.className.indexOf('on')>=0)upd.t=setTimeout(function(){b.className='cbar'},4500)}
function catPhoto(c){var p=S.products.filter(function(x){return x.category_id===c.id&&x.images[0]})[0];return p?p.images[0].thumb:''}
function fitAR(elm,u){var im=new Image();im.onload=function(){var ar=im.width/im.height;if(ar<0.8)ar=0.8;if(ar>2.4)ar=2.4;elm.style.setProperty('--sar',String(Math.round(ar*100)/100))};im.src=u}
function slideshow(m,list){var ss=el('div',{class:'ss'});fitAR(ss,list[0]);var tr=el('div',{class:'tr'});var dt=el('div',{class:'dt'});var dots=[];list.forEach(function(u,i){var sl=el('div',{class:'sl'});sl.dataset.u=u.replace(/"/g,'%22');if(!i)sl.style.backgroundImage='url("'+sl.dataset.u+'")';tr.appendChild(sl);var d=el('i');dots.push(d);dt.appendChild(d)});
 if(window.IntersectionObserver){var io=new IntersectionObserver(function(es){es.forEach(function(x){if(x.isIntersecting){var sl=x.target;if(!sl.style.backgroundImage)sl.style.backgroundImage='url("'+sl.dataset.u+'")';io.unobserve(sl)}})},{root:tr,rootMargin:'60%'});tr.querySelectorAll('.sl').forEach(function(sl){if(!sl.style.backgroundImage)io.observe(sl)})}else{list.forEach(function(u,i){if(i)tr.children[i].style.backgroundImage='url("'+u.replace(/"/g,'%22')+'")'})}ss.appendChild(tr);ss.appendChild(dt);m.appendChild(ss);
 var cur=0,hold=0;function mark(){dots.forEach(function(d,i){d.className=i===cur?'on':''})}mark();
 tr.addEventListener('scroll',function(){var i=Math.round(tr.scrollLeft/tr.clientWidth);if(i!==cur){cur=i;mark()}},{passive:true});
 function pause(){hold=Date.now()+8000}['touchstart','mousedown','wheel'].forEach(function(ev){tr.addEventListener(ev,pause,{passive:true})});
 if(window.matchMedia&&window.matchMedia('(prefers-reduced-motion: reduce)').matches)return;
 var t=setInterval(function(){if(!document.body.contains(ss)){clearInterval(t);return}if(document.hidden||Date.now()<hold)return;var n=(cur+1)%list.length;tr.scrollTo({left:n*tr.clientWidth,behavior:'smooth'})},4500)}
function home(m){var st=S.store;
 if(st.slides&&st.slides.length>1)slideshow(m,st.slides);
 if(st.paused)m.appendChild(el('div',{class:'pause'},[el('i'),el('div',{},[el('b',{text:'Taking a short break'}),el('span',{text:'We are not taking orders right now. Please check back soon.'})])]));
 if(!S.products.length){m.appendChild(el('div',{class:'empty',text:'No products yet. Please check back soon.'}));return}
 if(S.categories.length){m.appendChild(el('h1',{class:'h1c',text:'Shop By Category'}));m.appendChild(el('p',{class:'sub',text:'Browse our collections by category and find your next favourite piece in seconds.'}));
  var g=el('div',{class:'cats'});S.categories.forEach(function(c){var u=catPhoto(c);var i=el('span',{class:'ci',text:u?'':c.name.slice(0,1).toUpperCase()});if(u)i.style.backgroundImage='url("'+u.replace(/"/g,'%22')+'")';g.appendChild(el('a',{href:'#/c/'+c.id},[i,el('span',{text:c.name})]))});m.appendChild(g)}
 if(st.tagline||(st.hero&&!(st.slides&&st.slides.length>1))){var bd=el('div',{class:'band'});if(st.tagline)bd.appendChild(el('h2',{text:st.tagline}));if(st.hero&&!(st.slides&&st.slides.length>1)){var bi=el('div',{class:'bi'});bi.style.backgroundImage='url("'+st.hero.replace(/"/g,'%22')+'")';bd.appendChild(bi)}m.appendChild(bd)}
 m.appendChild(el('div',{class:'sec'},[el('h2',{text:S.categories.length?'Featured Products':'All products'})]));m.appendChild(grid(S.products.slice(0,8)));
 if(S.products.length>8)m.appendChild(el('div',{style:'text-align:center;margin-top:26px'},[el('a',{class:'btn pill',href:'#/all',text:'View All →'})]));
 if(st.about)m.appendChild(el('div',{class:'band'},[el('h2',{text:'About us'}),el('p',{class:'sub',style:'white-space:pre-wrap',text:st.about})]));
 trust(m)}
function trust(m){var st=S.store;var t=el('div',{class:'trust'},[el('div',{},[ic(I.cash),el('b',{text:'Cash on delivery'}),el('small',{text:'Pay when your order arrives.'})]),el('div',{},[ic(I.chat),el('b',{text:'Order now'}),el('small',{text:'Your order is confirmed with you personally.'})])]);m.appendChild(t)}
function list(m,title,ps,allowFilter){
 var q=$('q').value.trim();m.appendChild(el('div',{class:'bandT'},[el('h1',{text:title})]));
 if(!allowFilter){if(!ps.length){m.appendChild(el('div',{class:'empty',text:'Nothing here yet.'}));return}m.appendChild(grid(ps));return}
 var so=el('select',{'aria-label':'Sort',onchange:function(e){sortBy=e.target.value;draw()}});[['new','Newest First'],['lo','Price: Low to High'],['hi','Price: High to Low']].forEach(function(o){so.appendChild(el('option',{value:o[0],text:o[1]}))});so.value=sortBy;
 var fb=el('button',{class:'fbtn2',onclick:function(){fopen=!fopen;draw()}},[ic(I.filter),'Filter']);
 var fp=el('div',{class:'fp'+(fopen?' on':'')});fp.appendChild(el('button',{class:fcat===''?'on':'',text:'All',onclick:function(){fcat='';draw()}}));S.categories.forEach(function(c){fp.appendChild(el('button',{class:fcat===c.id?'on':'',text:c.name,onclick:function(){fcat=c.id;draw()}}))});
 if(fcat)ps=ps.filter(function(p){return p.category_id===fcat});
 if(fstock)ps=ps.filter(function(p){return !p.sold_out});
 ps=ps.slice();if(sortBy==='lo')ps.sort(function(a,b){return a.price_paise-b.price_paise});if(sortBy==='hi')ps.sort(function(a,b){return b.price_paise-a.price_paise});
 var cap=el('span',{class:'cap',text:'Showing '+ps.length+' product'+(ps.length===1?'':'')+(ps.length===1?'':'s')+(title==='All Products'||title==='Search results'?'':' in '+title)});
 var sb=el('div',{class:'flt'});
 sb.appendChild(el('div',{class:'fh'},[el('span',{},[ic(I.filter),'Filter']),el('button',{class:'clr',text:'Clear filters',onclick:function(){fcat='';fstock=false;fopen=false;draw()}})]));
 sb.appendChild(el('h4',{text:'Availability'}));
 var cb=el('input',{type:'checkbox',id:'fstock'});cb.checked=fstock;cb.addEventListener('change',function(){fstock=cb.checked;draw()});
 sb.appendChild(el('label',{},[cb,'In stock']));
 if(S.categories.length){sb.appendChild(el('h4',{text:'Categories'}));var cl=el('div',{class:'cats2'});cl.appendChild(el('a',{href:'#/all',class:route==='/all'?'on':'',text:'All products'}));S.categories.forEach(function(c){cl.appendChild(el('a',{href:'#/c/'+c.id,class:route==='/c/'+c.id?'on':'',text:c.name}))});sb.appendChild(cl)}
 var col=el('div',{},[el('div',{class:'tb2'},[cap,el('div',{class:'tb2r'},[fb,so])]),fp]);
 if(!ps.length)col.appendChild(el('div',{class:'empty',text:q?'No products match your search.':'Nothing here yet.'}));else col.appendChild(grid(ps));
 m.appendChild(el('div',{class:'lp'},[sb,col]))}
function detail(m,id){var p=prod(id);if(!p){m.appendChild(el('div',{class:'empty',text:'Product not found.'}));return}
 if(sel.id!==id){var od=optsOf(p);sel={id:id,opt:od.length?defOpt(od):'',col:'',img:0};qty=1}
 var c=catOf(p.category_id);m.appendChild(el('div',{class:'crumb'},[el('a',{href:'#/',text:'Home'}),' / ',c?el('a',{href:'#/c/'+c.id,text:c.name}):el('a',{href:'#/all',text:'All products'}),' / ',el('b',{text:p.title})]));
 var imgs=p.images,cur=imgs[sel.img]||imgs[0];
 var mi=el('div',{class:'mi'},[cur?el('img',{src:cur.full,alt:p.title}):el('div',{class:'ph',text:'No photo'}),el('button',{class:'shr','aria-label':'Share',onclick:function(){var u=location.href;if(navigator.share)navigator.share({title:p.title,url:u}).catch(function(){});else if(navigator.clipboard){navigator.clipboard.writeText(u);toast('Link copied')}}},[ic(I.share)])]);
 var th=el('div',{class:'th'});imgs.forEach(function(i,k){th.appendChild(el('button',{class:k===(sel.img||0)?'on':'','aria-label':'Photo '+(k+1),onclick:function(){sel.img=k;draw()}},[el('img',{src:i.thumb,alt:''})]))});
 var gl=el('div',{class:'gl'},[mi,imgs.length?th:null]);
 var info=el('div',{},[el('h1',{class:'pt',text:p.title}),subtitle(p)?el('p',{class:'ps',text:subtitle(p)}):null]);
 var pr=el('div',{class:'pr'},[el('b',{text:rs(p.price_paise)}),p.compare_at_paise&&p.compare_at_paise>p.price_paise?el('s',{text:rs(p.compare_at_paise)}):null,pct(p)?el('em',{text:pct(p)+'% OFF'}):null,el('span',{class:'stk'+(p.sold_out?' no':'')},[el('i'),p.sold_out?'Sold out':left(p)||'In Stock'])]);info.appendChild(pr);if(left(p)){info.appendChild(el('div',{class:'hurry'},[el('b',{text:'Hurry, only '+p.stock+' left'}),el('div',{class:'hb'},[el('i',{style:'width:'+Math.max(12,p.stock*20)+'%'})])]))}
 var msg=el('div',{class:'err',role:'status'});
 var oo=optsOf(p);if(oo.length){info.appendChild(el('div',{class:'lbl',text:'Size'+(sel.opt?': '+sel.opt:'')}));var ch=el('div',{class:'chips',role:'group'});oo.forEach(function(o){ch.appendChild(el('button',{class:sel.opt===o?'on':'','aria-pressed':sel.opt===o?'true':'false',text:o,onclick:function(){sel.opt=o;draw()}}))});info.appendChild(ch)}
 if((p.colors||[]).length){info.appendChild(el('div',{class:'lbl',text:'Colour'+(sel.col?': '+sel.col:'')}));var cc=el('div',{class:'chips',role:'group'});p.colors.forEach(function(o){var dot=el('i',{class:'sw'});dot.style.background=o.toLowerCase().replace(/[^a-z]/g,'');cc.appendChild(el('button',{class:sel.col===o?'on':'','aria-pressed':sel.col===o?'true':'false',onclick:function(){sel.col=o;draw()}},[dot,o]))});info.appendChild(cc)}
 var qv=[];function stepper(){var v=el('span',{text:String(qty)});qv.push(v);return el('div',{class:'q'},[el('button',{'aria-label':'Less',text:'−',onclick:function(){if(qty>1){qty--;qv.forEach(function(x){x.textContent=qty})}}}),v,el('button',{'aria-label':'More',text:'+',onclick:function(){if(qty<cap(p)){qty++;qv.forEach(function(x){x.textContent=qty})}}})])}
 function add(then){if(then==='buy'){var p2=prod(id);if(!p2||p2.sold_out)return;if(optsOf(p2).length&&!sel.opt){msg.textContent='Please choose a size first.';window.scrollTo({top:0,behavior:'smooth'});return}if((p2.colors||[]).length&&!sel.col){msg.textContent='Please choose a colour first.';return}if(p2.stock!=null&&qty>p2.stock){toast('Only '+p2.stock+' available');return}msg.textContent='';bn={id:id,opt:sel.opt||'',col:sel.col||'',qty:qty};go('#/checkout');return}var ar=addToCart(id,sel.opt,qty,sel.col);if(ar===false){msg.textContent='Please choose a size first.';window.scrollTo({top:0,behavior:'smooth'});return}if(ar===0){msg.textContent='Please choose a colour first.';return}msg.textContent='';toast('Added to cart')}
 var a1=el('button',{class:'btn alt',text:p.sold_out?'Sold out':'Add to cart',onclick:function(){add()}}),a2=el('button',{class:'btn bn',text:p.sold_out?'Sold out':'Buy now',onclick:function(){add('buy')}});if(p.sold_out){a1.disabled=true;a2.disabled=true}
 info.appendChild(msg);info.appendChild(el('div',{class:'buy'},[stepper(),a1,a2]));
 var st=S.store,li=[];if(st.returns)li.push([I.ret,st.returns]);li.push([I.cash,'Cash on delivery or pickup']);li.push([I.chat,'We confirm your order by phone']);
 var ul=el('ul',{class:'info'});li.forEach(function(x){ul.appendChild(el('li',{},[ic(x[0]),el('span',{text:x[1]})]))});info.appendChild(ul);
 if(p.description){var db=el('p',{class:'desc',text:p.description});db.style.display='none';var pl=el('i',{class:'pl',text:'+'});var ah=el('button',{class:'acc','aria-expanded':'false',onclick:function(){var open=db.style.display!=='none';db.style.display=open?'none':'block';pl.textContent=open?'+':'−';ah.setAttribute('aria-expanded',String(!open));ah.classList.toggle('on',!open)}},[el('span',{text:'Description'}),pl]);info.appendChild(ah);info.appendChild(db)}
 m.appendChild(el('div',{class:'pd'},[gl,info]));
 var rel=S.products.filter(function(x){return x.id!==id&&x.category_id===p.category_id}).slice(0,4);
 if(rel.length){m.appendChild(el('div',{class:'sec'},[el('h2',{text:'You May Also Like'})]));m.appendChild(grid(rel))}
 var sb=$('sbar');sb.textContent='';sb.className='sbar'}
function openSheet(w){drawCart();if(w==='menu')drawer();$('mask').className='mask on';$(w==='menu'?'menu':'cart').className='sheet'+(w==='menu'?' l':'')+' on';sheet=w}
function closeSheet(){$('mask').className='mask';$('cart').className='sheet';$('menu').className='sheet l';sheet=''}
function drawCart(){var b=$('cbody');b.textContent='';var f=$('cfoot');f.textContent='';cart=cart.filter(function(i){return prod(i.id)});
 if(!cart.length){b.appendChild(el('div',{class:'empty',text:'Your cart is empty.'}));return}
 cart.forEach(function(i){var p=prod(i.id);var th=el('div',{class:'tn'},[p.images[0]?el('img',{src:p.images[0].thumb,alt:''}):null]);
  var q=el('div',{class:'q'},[el('button',{'aria-label':'Less',text:'−',onclick:function(){i.qty--;if(i.qty<1)cart.splice(cart.indexOf(i),1);save();upd();drawCart()}}),el('span',{text:String(i.qty)}),el('button',{'aria-label':'More',text:'+',onclick:function(){var pp=prod(i.id);if(i.qty<20&&(pp.stock==null||inCart(i.id)<pp.stock))i.qty++;else if(pp.stock!=null)toast('Only '+pp.stock+' available');save();upd();drawCart()}})]);
  var openP=function(){closeSheet();sel={id:i.id,opt:i.opt&&i.opt!=='Free'?i.opt:'',col:i.col||'',img:0};qty=1;go('#/p/'+i.id)};th.style.cursor='pointer';th.setAttribute('role','link');th.setAttribute('aria-label','Open '+p.title);th.onclick=openP;var ttl=el('b',{text:p.title});ttl.style.cursor='pointer';ttl.onclick=openP;
  b.appendChild(el('div',{class:'li'},[th,el('div',{class:'x'},[ttl,el('small',{text:[i.opt&&i.opt!=='Free'&&'Size: '+i.opt,i.col&&'Colour: '+i.col].filter(Boolean).join(' · ')}),el('small',{text:rs(p.price_paise)}),q]),el('button',{class:'ic','aria-label':'Remove',onclick:function(){cart.splice(cart.indexOf(i),1);save();upd();drawCart()}},[ic(I.bin)])]))});
 b.appendChild(el('div',{class:'tot'},[el('span',{text:'Subtotal'}),el('span',{text:rs(sub())})]));
 var sv=mrp()-sub();if(sv>0)b.appendChild(el('div',{class:'save',text:'You are saving '+rs(sv)+' on this order'}));
 f.appendChild(el('button',{class:'btn',text:'Checkout · '+rs(sub()),onclick:function(){closeSheet();go('#/checkout')}}))}
function checkout(m){
 if(!cart.length&&!bn){m.appendChild(el('div',{class:'empty',text:'Your cart is empty.'}));return}
 var L=bn?[bn]:cart;var subT=function(){return L.reduce(function(a,i){var p=prod(i.id);return a+(p?p.price_paise*i.qty:0)},0)};
 var st=S.store;if(!method)method=st.delivery?'delivery':'pickup';if(method==='delivery'&&S.zones.length&&!zone)zone=S.zones[0].id;
 m.appendChild(el('h1',{class:'h1c',style:'font-size:28px',text:'Checkout'}));
 var nm=el('input',{id:'f_n',autocomplete:'name',maxlength:'80'}),ph=el('input',{id:'f_p',inputmode:'numeric',autocomplete:'tel',maxlength:'10',placeholder:'10 digit mobile number'}),ad=el('textarea',{id:'f_a',rows:'3',maxlength:'300',autocomplete:'street-address'}),pc=el('input',{id:'f_pc',inputmode:'numeric',autocomplete:'postal-code',maxlength:'6',placeholder:'6 digit pincode'}),nt=el('textarea',{id:'f_t',rows:'2',maxlength:'300',placeholder:'Anything we should know?'});
 [['n',nm],['p',ph],['a',ad],['pc',pc],['t',nt]].forEach(function(x){x[1].value=fv[x[0]]||'';x[1].addEventListener('input',function(){fv[x[0]]=x[1].value})});
 var c1=el('div',{class:'box'},[el('h3',{text:'1. Your details'}),el('div',{class:'row2'},[el('label',{class:'fld'},[el('span',{text:'Name'}),nm]),el('label',{class:'fld'},[el('span',{text:'Mobile number'}),ph])])]);
 var pk=el('div',{class:'pick'});if(st.delivery)pk.appendChild(el('button',{class:method==='delivery'?'on':'',text:'Home delivery',onclick:function(){method='delivery';draw()}}));if(st.pickup)pk.appendChild(el('button',{class:method==='pickup'?'on':'',text:'Pick up',onclick:function(){method='pickup';draw()}}));
 var c2=el('div',{class:'box'},[el('h3',{text:'2. How do you want it?'}),pk]);
 var fee=0;if(method==='delivery'){if(S.zones.length){var zs=el('select',{id:'f_z',onchange:function(e){zone=e.target.value;draw()}});S.zones.forEach(function(z){zs.appendChild(el('option',{value:z.id,text:z.name+' ('+(z.fee_paise?rs(z.fee_paise):'free')+')'}))});zs.value=zone;c2.appendChild(el('label',{class:'fld'},[el('span',{text:'Delivery area'}),zs]));fee=S.zones.filter(function(z){return z.id===zone})[0].fee_paise}c2.appendChild(el('label',{class:'fld'},[el('span',{text:'Delivery address'}),ad]));c2.appendChild(el('label',{class:'fld'},[el('span',{text:'Pincode'}),pc]))}
 var c3=el('div',{class:'box'},[el('h3',{text:'3. Payment'}),el('div',{text:'Cash on '+(method==='delivery'?'delivery':'pickup')}),st.pay_note?el('div',{style:'color:var(--mut);margin-top:4px;font-size:14px',text:st.pay_note}):null]);
 var c4=el('div',{class:'box'},[el('h3',{text:'4. Notes (optional)'}),el('label',{class:'fld'},[el('span',{text:'Notes for the store (optional)'}),nt])]);
 var sm=el('div',{class:'box cksum'});sm.appendChild(el('h3',{text:'5. Your order'}));
 L.forEach(function(i){var p=prod(i.id);
  var th=el('div',{class:'tn'},[p.images[0]?el('img',{src:p.images[0].thumb,alt:''}):null]);
  sm.appendChild(el('div',{class:'li cli'},[th,el('div',{class:'x'},[el('b',{text:p.title}),el('small',{text:[i.opt&&i.opt!=='Free'&&'Size: '+i.opt,i.col&&'Colour: '+i.col,'Qty: '+i.qty].filter(Boolean).join(' \u00b7 ')})]),el('span',{class:'lpr',text:rs(p.price_paise*i.qty)})]))});
 sm.appendChild(el('div',{class:'tot'},[el('span',{text:'Subtotal'}),el('span',{text:rs(subT())})]));if(method==='delivery')sm.appendChild(el('div',{class:'tot'},[el('span',{text:'Delivery'}),el('span',{text:fee?rs(fee):'Free'})]));sm.appendChild(el('div',{class:'tot b'},[el('span',{text:'Total'}),el('span',{text:rs(subT()+fee)})]));
 var err=el('div',{class:'err',role:'alert'});var lbl=function(){return 'Place order \u00b7 '+rs(subT()+fee)};var go2=el('button',{class:'btn',text:lbl(),onclick:place});if(S.store.paused){go2.disabled=true;go2.textContent='Not taking orders now'}
 sm.appendChild(err);sm.appendChild(go2);
 sm.appendChild(el('div',{class:'tr2'},[el('span',{},[ic(I.cash),'Cash on '+(method==='delivery'?'delivery':'pickup')]),st.returns?el('span',{},[ic(I.ret),st.returns]):null,el('span',{},[ic(I.chat),'We confirm every order by phone'])]));
 function place(){err.textContent='';var n=nm.value.trim(),p=ph.value.replace(/\D/g,'');if(!n){err.textContent='Please enter your name.';nm.focus();return}if(!/^[6-9]\d{9}$/.test(p)){err.textContent='Enter a valid 10 digit mobile number.';ph.focus();return}if(method==='delivery'&&ad.value.trim().length<6){err.textContent='Please enter your delivery address.';ad.focus();return}if(method==='delivery'&&!/^[1-9]\d{5}$/.test(pc.value.trim())){err.textContent='Enter a valid 6 digit pincode.';pc.focus();return}
  if(!idem)idem='o'+Date.now()+Math.random().toString(36).slice(2,10);go2.disabled=true;go2.textContent='Placing order...';
  var body={items:L.map(function(i){return {product_id:i.id,qty:i.qty,option:i.opt&&i.opt!=='Free'?i.opt:undefined,color:i.col||undefined}}),customer:{name:n,phone:p},method:method,address:method==='delivery'?ad.value.trim()+', PIN '+pc.value.trim():'',note:nt.value.trim()};if(method==='delivery'&&S.zones.length)body.zone_id=zone;
  fetch('/public/'+encodeURIComponent(SLUG)+'/lite-orders',{method:'POST',headers:{'content-type':'application/json','idempotency-key':idem},body:JSON.stringify(body)}).then(function(r){return r.json().then(function(j){return {ok:r.ok,j:j}})}).then(function(x){go2.disabled=false;go2.textContent=lbl();
   if(!x.ok){var e=x.j&&x.j.error;err.textContent=e==='sold_out'?'Sorry, '+(x.j.title||'an item')+' just sold out.':e==='not_enough_stock'?'Only '+x.j.left+' of '+(x.j.title||'this item')+' left. Please lower the quantity.':e==='shop_paused'?'This shop is not taking orders right now.':e==='option_required'?'Please pick a size for '+(x.j.title||'an item')+'.':e==='color_required'?'Please pick a colour for '+(x.j.title||'an item')+'.':e==='store_unavailable'?'This store is not taking orders right now.':e==='zone_required'?'Please choose your delivery area.':'We could not place the order. Please check the details and try again.';return}
   last={number:x.j.number,total_paise:x.j.total_paise,fee:fee,method:method,address:body.address,name:n,lines:L.map(function(i){var pp=prod(i.id);return {title:pp.title,thumb:pp.images[0]&&pp.images[0].thumb,opt:i.opt,col:i.col,qty:i.qty,price_paise:pp.price_paise}})};if(bn){bn=null}else{cart=[];save()}idem=null;fv={};upd();go('#/done')}).catch(function(){go2.disabled=false;go2.textContent=lbl();err.textContent='No connection. Please try again.'})}
 m.appendChild(el('div',{class:'co1'},[c1,c2,c3,c4,sm]))}
function done(m){if(!last){go('#/');return}
 var d=el('div',{class:'done'},[el('div',{class:'ok',text:'\u2713'}),el('h2',{text:'Order #'+last.number+' placed'}),el('p',{class:'dsub',text:'Thank you'+(last.name?', '+last.name:'')+'. '+S.store.name+' has received your order and will call you to confirm it.'})]);
 var box=el('div',{class:'box dsum'});box.appendChild(el('h3',{text:'Your order'}));
 (last.lines||[]).forEach(function(l){var th=el('div',{class:'tn'},[l.thumb?el('img',{src:l.thumb,alt:''}):null]);
  box.appendChild(el('div',{class:'li cli'},[th,el('div',{class:'x'},[el('b',{text:l.title}),el('small',{text:[l.opt&&l.opt!=='Free'&&'Size: '+l.opt,l.col&&'Colour: '+l.col,'Qty: '+l.qty].filter(Boolean).join(' \u00b7 ')})]),el('span',{class:'lpr',text:rs(l.price_paise*l.qty)})]))});
 box.appendChild(el('div',{class:'tot'},[el('span',{text:'Subtotal'}),el('span',{text:rs(last.total_paise-(last.fee||0))})]));
 if(last.method==='delivery')box.appendChild(el('div',{class:'tot'},[el('span',{text:'Delivery'}),el('span',{text:last.fee?rs(last.fee):'Free'})]));
 box.appendChild(el('div',{class:'tot b'},[el('span',{text:'To pay '+(last.method==='delivery'?'on delivery':'at pickup')}),el('span',{text:rs(last.total_paise)})]));
 if(last.address)box.appendChild(el('p',{class:'daddr',text:(last.method==='delivery'?'Deliver to: ':'')+last.address}));
 d.appendChild(box);
 d.appendChild(el('p',{class:'dnext',text:'What happens next: we call you to confirm your order, then it is prepared. Payment is in cash when you receive it.'}));
 d.appendChild(el('p',{style:'margin-top:20px'},[el('a',{href:'#/',class:'btn pill',text:'Back to the store'})]));m.appendChild(d)}
function draw(){var m=$('main');m.textContent='';var pv=route;route=(location.hash||'#/').slice(1)||'/';if(route!==pv){window.scrollTo(0,0);fcat='';fstock=false;fopen=false;if(route!=='/checkout')bn=null}var r=route.split('/');document.body.classList.toggle('pdp',r[1]==='p');var sb=$('sbar');sb.className='sbar';sb.textContent='';nav();
 if(!openNow()&&S.store.status.today)m.appendChild(el('div',{class:'note',text:'We are closed right now. You can still place an order and we will get back to you when we open.'}));
 var q=$('q').value.trim().toLowerCase();
 if(q){list(m,'Search results',S.products.filter(function(p){var c=catOf(p.category_id);return p.title.toLowerCase().indexOf(q)>=0||(p.description||'').toLowerCase().indexOf(q)>=0||(c?c.name.toLowerCase().indexOf(q)>=0:false)}),true)}
 else if(r[1]==='p')detail(m,r[2]);else if(r[1]==='c'){var c=catOf(r[2]);list(m,c?c.name:'Products',S.products.filter(function(p){return p.category_id===r[2]}),true)}
 else if(r[1]==='all')list(m,'All Products',S.products,true);
 else if(r[1]==='fav')list(m,'Your favourites',S.products.filter(function(p){return favs.indexOf(p.id)>=0}),false);
 else if(r[1]==='checkout')checkout(m);else if(r[1]==='done')done(m);else home(m);
 foot();upd()}
function foot(){var st=S.store,f=$('foot');f.textContent='';
 var a=el('div',{},[el('b',{text:st.name}),st.address?el('div',{style:'white-space:pre-wrap',text:st.address}):null,st.whatsapp?el('div',{text:'WhatsApp: +91 '+st.whatsapp.slice(-10)}):null]);
 var soc=el('div',{class:'soc'});if(st.instagram)soc.appendChild(el('a',{href:st.instagram,target:'_blank',rel:'noopener','aria-label':'Instagram'},[ic(I.ig)]));if(st.whatsapp)soc.appendChild(el('a',{href:'https://wa.me/'+st.whatsapp,'aria-label':'WhatsApp'},[(function(){var s=ic(WA,'none');s.setAttribute('fill','#1fa855');return s})()]));if(soc.childNodes.length){a.appendChild(el('b',{style:'margin-top:14px',text:'Follow us'}));a.appendChild(soc)}
 f.appendChild(a);
 var cs=el('div',{},[el('b',{text:'Categories'})]);S.categories.slice(0,6).forEach(function(c){cs.appendChild(el('a',{href:'#/c/'+c.id,text:c.name}))});if(!S.categories.length)cs.appendChild(el('a',{href:'#/all',text:'All products'}));f.appendChild(cs);
 var sp=el('div',{},[el('b',{text:'Shop'}),el('a',{href:'#/all',text:'All products'}),el('a',{href:'#/fav',text:'Your favourites'})]);if(st.returns)sp.appendChild(el('div',{style:'margin-top:8px',text:st.returns}));f.appendChild(sp);
 if(st.hours){var D=[['mon','Mon'],['tue','Tue'],['wed','Wed'],['thu','Thu'],['fri','Fri'],['sat','Sat'],['sun','Sun']];var h=el('div',{},[el('b',{text:'Opening hours'})]);D.forEach(function(d){var x=st.hours[d[0]];h.appendChild(el('div',{text:d[1]+': '+(x.closed?'Closed':x.open+' to '+x.close)}))});f.appendChild(h)}
 var cp=$('copy');cp.textContent='© '+new Date().getFullYear()+' '+st.name+'. All rights reserved.'}
function boot(j){S=j;var st=S.store;S.products.forEach(function(p){p.colors=[]});document.documentElement.style.setProperty('--c',st.color);
 $('bn').textContent=st.name;if(st.logo){var i=el('img',{class:'lg',src:st.logo,alt:''});$('lgo').replaceWith(i)}else $('lgo').textContent=st.name.slice(0,1).toUpperCase();
 if(st.whatsapp){$('wab').href='https://wa.me/'+st.whatsapp;$('wab').style.display='flex'}
 if(!history.state&&/^\/s\/[^/]+\/p\/([^/?#]+)/.test(location.pathname)&&!location.hash){location.hash='#/p/'+RegExp.$1}
 draw()}
window.addEventListener('hashchange',function(){closeSheet();draw()});
var lastSY=-1,tabLock=0;window.addEventListener('scroll',function(){var tb=document.getElementById('tabs');if(!tb||tb.style.display==='none')return;var y=scrollY,now=Date.now();
 if(now<tabLock){lastSY=y;return} // header height changes with the toggle; ignore the anchoring events that shift fires back
 if(y>160&&y>lastSY+4){if(!tb.classList.contains('hid')){tb.style.marginTop=(-tb.offsetHeight)+'px';tb.classList.add('hid');tabLock=now+340}}
 else if(y<lastSY-4||y<=160){if(tb.classList.contains('hid')){tb.style.marginTop='';tb.classList.remove('hid');tabLock=now+340}}
 lastSY=y},{passive:true}); // tab strip tucks away on scroll down, returns on scroll up, always visible at the top
function onq(){if(route.split('/')[1]!=='all'&&$('q').value.trim()&&location.hash!=='#/all'){}draw()}
$('q').addEventListener('input',onq);$('q2').addEventListener('input',function(){$('q').value=$('q2').value;draw()});
$('q').addEventListener('input',function(){$('q2').value=$('q').value});
$('sbtn').onclick=function(){var s=$('srch');s.classList.toggle('on');if(s.classList.contains('on'))$('q2').focus();else{$('q').value='';$('q2').value='';draw()}};
$('fbtn').onclick=function(){go('#/fav')};$('cbtn').onclick=function(){openSheet('cart')};$('cbar').onclick=function(){openSheet('cart')};$('hbtn').onclick=function(){openSheet('menu')};$('mask').onclick=closeSheet;$('cx').onclick=closeSheet;$('mx').onclick=closeSheet;
document.addEventListener('keydown',function(e){if(e.key==='Escape'&&sheet)closeSheet()});
(function loadStore(n){fetch('/public/'+encodeURIComponent(SLUG)+'/lite-store').then(function(r){if(r.status===404||r.status===403){throw r.status}if(!r.ok)throw 0;return r.json()}).then(boot).catch(function(e){if(typeof e!=='number'&&n<3){setTimeout(function(){loadStore(n+1)},3000);return}$('main').textContent='';$('main').appendChild(el('div',{class:'empty',text:e===404?'This store was not found.':'This store is temporarily unavailable. Please check back soon.'}))})})(0);
})();
`;
