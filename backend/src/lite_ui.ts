// Lite storefront: one small page that loads /public/:slug/lite-store and renders home, categories, product, cart,
// checkout and confirmation in the browser. Own markup and wording. All text from the store is inserted as text, never as HTML.
export const LITE_CSS = String.raw`
:root{--c:#1b6b4f;--ink:#17181a;--mut:#6c7077;--line:#e8e9ec;--bg:#fafafa;--r:16px}
*{box-sizing:border-box}html{-webkit-text-size-adjust:100%}body{margin:0;font:15px/1.45 var(--ff,"Montserrat",system-ui,-apple-system,"Segoe UI",Roboto,sans-serif);color:var(--ink);background:var(--bg)}
a{color:inherit;text-decoration:none}button{font:inherit;cursor:pointer}
.top{position:sticky;top:0;z-index:20;background:#fff;box-shadow:0 1px 8px rgba(0,0,0,.06)}
.top .in{max-width:1040px;margin:0 auto;padding:10px 16px;display:flex;align-items:center;gap:10px;flex-wrap:wrap}.brand{flex:1 1 0;min-width:0}
.brand{display:flex;align-items:center;gap:10px;font-weight:700;font-size:17px;min-width:0}.brand span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.lg{width:36px;height:36px;border-radius:50%;object-fit:cover;background:var(--c);color:#fff;display:flex;align-items:center;justify-content:center;font-weight:700;flex:none}
.nav{display:flex;gap:18px;order:9;flex:1 0 100%;overflow-x:auto;scrollbar-width:none}@media(min-width:760px){.brand{flex:0 0 auto}.nav{order:0;flex:1 1 auto;justify-content:center}}.nav a{white-space:nowrap;padding:6px 0;border-bottom:2px solid transparent;font-weight:600;color:#333}.nav a.on{color:var(--c);border-color:var(--c)}
.ic{width:40px;height:40px;border:0;background:none;border-radius:50%;display:flex;align-items:center;justify-content:center;position:relative;flex:none}.ic svg{width:22px;height:22px}
.dot{position:absolute;right:2px;top:2px;background:var(--c);color:#fff;border-radius:10px;font-size:11px;min-width:18px;height:18px;line-height:18px;text-align:center;padding:0 4px}
.srch{max-width:1040px;margin:0 auto;padding:0 16px 10px;display:none}.srch.on{display:block}.srch input{width:100%;padding:12px 14px;border:1px solid var(--line);border-radius:12px;font:inherit}
.wrap{max-width:1040px;margin:0 auto;padding:16px 16px 110px}
.note{background:#fff3cd;color:#664d03;border-radius:12px;padding:10px 14px;margin-bottom:14px;font-size:14px}
.hero{border-radius:24px;min-height:210px;background:linear-gradient(135deg,var(--c),#0006) ,var(--c);background-size:cover;background-position:center;color:#fff;display:flex;align-items:flex-end;padding:22px;box-shadow:0 8px 22px rgba(0,0,0,.12);position:relative;overflow:hidden}
.hero.img::before{content:"";position:absolute;inset:0;background:linear-gradient(0deg,rgba(0,0,0,.55),rgba(0,0,0,0) 60%)}.hero>*{position:relative}
.hero{margin-bottom:0}.idc{background:#fff;border-radius:22px;margin:-34px 14px 0;position:relative;padding:16px 18px 18px;box-shadow:0 10px 30px rgba(20,20,30,.10)}
.prof{display:flex;gap:14px;align-items:center}.big{width:68px;height:68px;border-radius:20px;object-fit:cover;background:var(--c);color:#fff;font-size:30px;font-weight:800;display:flex;align-items:center;justify-content:center;flex:none;margin-top:-44px;border:4px solid #fff;box-shadow:0 4px 14px rgba(0,0,0,.15)}
.pt{min-width:0}.pt h1{margin:0;font-size:22px;line-height:1.15;overflow-wrap:anywhere}.pt p{margin:3px 0 0;color:var(--mut);font-size:14px}.ab{margin:12px 0 0;color:#3a3d42;font-size:14px;white-space:pre-wrap;overflow-wrap:anywhere}.acts{margin-top:14px}.acts .btn{display:flex;align-items:center;justify-content:center;border-radius:16px}
.pills{display:flex;gap:10px;overflow-x:auto;padding:18px 2px 2px;scrollbar-width:none}.pills a{white-space:nowrap;background:#fff;border:1.5px solid var(--line);border-radius:30px;padding:9px 18px;font-weight:600;font-size:14px}
.lbl{margin:16px 0 0;font-weight:600;font-size:14px;color:#444}.sw{display:inline-block;width:14px;height:14px;border-radius:50%;border:1px solid rgba(0,0,0,.2);margin-right:7px;vertical-align:-2px}
.card{border:0;box-shadow:0 2px 12px rgba(20,20,30,.07);border-radius:18px}.im{aspect-ratio:4/5}.cb .p{color:var(--c)}.add{background:var(--c);color:#fff;border:0;border-radius:12px;width:36px;height:36px}
.btn{border-radius:16px;box-shadow:0 6px 16px rgba(0,0,0,.12)}.btn.alt{box-shadow:none}.btn.wa{background:#1fa855}
.hero h1,.hero p{display:none}
.sec{display:flex;align-items:baseline;justify-content:space-between;margin:26px 0 12px}.sec h2{margin:0;font-size:20px}.sec a{color:var(--c);font-weight:600;font-size:14px}
.grid{display:grid;grid-template-columns:repeat(2,1fr);gap:14px}@media(min-width:720px){.grid{grid-template-columns:repeat(4,1fr);gap:18px}}
.card{background:#fff;border:1px solid var(--line);border-radius:var(--r);overflow:hidden;min-width:0;display:flex;flex-direction:column}
.im{aspect-ratio:1/1;background:#f1f2f4;position:relative;display:block;width:100%;border:0;padding:0}.im img{width:100%;height:100%;object-fit:cover;display:block}
.ph{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;color:#a7abb2;font-size:13px}
.heart{position:absolute;right:8px;top:8px;width:34px;height:34px;border-radius:50%;background:#fff;border:0;box-shadow:0 1px 4px rgba(0,0,0,.18);display:flex;align-items:center;justify-content:center}.heart svg{width:18px;height:18px}.heart.on svg{fill:#e0245e;stroke:#e0245e}
.badge{position:absolute;left:8px;top:8px;background:#fff;border-radius:20px;font-size:12px;padding:2px 10px;font-weight:600}
.cb{display:flex;align-items:center;gap:8px;padding:10px 10px 12px}.cb .t{flex:1;min-width:0;text-align:left;border:0;background:none;padding:0}.cb .n{font-size:14px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;display:block}.cb .p{font-weight:700;display:block;overflow-wrap:anywhere}.cb .w{color:var(--mut);text-decoration:line-through;font-weight:400;font-size:12px;margin-right:4px}
.add{width:34px;height:34px;border-radius:10px;border:1.5px solid var(--c);background:#fff;color:var(--c);font-size:22px;line-height:1;flex:none}.add[disabled]{opacity:.35}
.mask{position:fixed;inset:0;background:rgba(0,0,0,.45);z-index:40;display:none}.mask.on{display:block}
.sheet{position:fixed;top:0;right:0;bottom:0;width:min(420px,100%);background:#fff;z-index:50;transform:translateX(105%);transition:transform .22s;display:flex;flex-direction:column}.sheet.on{transform:none}
.sheet h3{margin:0;padding:16px;text-align:center;border-bottom:1px solid var(--line);font-size:17px;position:relative}.sheet h3 button{position:absolute;right:8px;top:8px}
.sb{flex:1;overflow:auto;padding:14px 16px}.sf{padding:14px 16px;border-top:1px solid var(--line)}
.li{display:flex;gap:12px;margin-bottom:16px;align-items:center}.li .th{width:60px;height:60px;border-radius:12px;background:#f1f2f4;overflow:hidden;flex:none}.li img{width:100%;height:100%;object-fit:cover}.li .x{flex:1;min-width:0}.li .x b{display:block;font-weight:600}.li .x small{color:var(--mut)}
.q{display:inline-flex;align-items:center;gap:2px}.q button{width:30px;height:30px;border-radius:8px;border:1px solid var(--line);background:#fff}.q button.pl{background:var(--c);border-color:var(--c);color:#fff}.q span{min-width:28px;text-align:center}
.btn{display:block;width:100%;border:0;border-radius:14px;background:var(--c);color:#fff;padding:15px;font-weight:700;font-size:16px;min-height:50px}.btn[disabled]{opacity:.5}.btn.alt{background:#fff;color:var(--c);border:1.5px solid var(--c);margin-top:10px}.btn.wa{background:#1fa855}
.fld{display:block;margin:0 0 12px}.fld span{display:block;font-size:13px;color:var(--mut);margin-bottom:4px}.fld input,.fld textarea,.fld select{width:100%;padding:12px;border:1px solid var(--line);border-radius:12px;font:inherit;background:#fff}
.row2{display:grid;grid-template-columns:1fr;gap:0 12px}@media(min-width:560px){.row2{grid-template-columns:1fr 1fr}}
.pick{display:flex;gap:10px;margin-bottom:12px}.pick button{flex:1;padding:12px;border:1.5px solid var(--line);border-radius:12px;background:#fff;font-weight:600}.pick button.on{border-color:var(--c);color:var(--c);background:#f4faf7}
.box{background:#fff;border:1px solid var(--line);border-radius:var(--r);padding:16px;margin-bottom:14px}.box h3{margin:0 0 12px;font-size:16px}
.tot{display:flex;justify-content:space-between;margin:6px 0}.tot.b{font-weight:800;font-size:18px;margin-top:12px}
.err{color:#b3261e;font-size:14px;min-height:20px;margin:6px 0}
.pd{display:grid;gap:18px}@media(min-width:760px){.pd{grid-template-columns:1fr 1fr}}
.gal{display:flex;gap:8px;overflow-x:auto;scroll-snap-type:x mandatory}.gal .s{flex:0 0 100%;scroll-snap-align:center;aspect-ratio:1/1;border-radius:var(--r);overflow:hidden;background:#f1f2f4}.gal img{width:100%;height:100%;object-fit:cover}
.chips{display:flex;flex-wrap:wrap;gap:8px;margin:8px 0 14px}.chips button{border:1.5px solid var(--line);background:#fff;border-radius:20px;padding:8px 16px;min-height:40px}.chips button.on{background:var(--c);color:#fff;border-color:var(--c)}
.wab{position:fixed;right:16px;bottom:18px;width:54px;height:54px;border-radius:50%;background:#1fa855;box-shadow:0 4px 14px rgba(0,0,0,.25);display:flex;align-items:center;justify-content:center;z-index:30}.wab svg{width:28px;height:28px;fill:#fff}
.cbar{position:fixed;left:16px;right:84px;bottom:16px;z-index:30;display:none;max-width:420px}.cbar.on{display:block}
footer{border-top:1px solid var(--line);background:#fff;padding:22px 16px 90px;color:var(--mut);font-size:13px}footer .in{max-width:1040px;margin:0 auto;display:grid;gap:14px}@media(min-width:720px){footer .in{grid-template-columns:1fr 1fr}}footer b{color:var(--ink);display:block;margin-bottom:4px}
.empty{text-align:center;padding:50px 10px;color:var(--mut)}.done{text-align:center;padding:26px 10px}.done .ok{width:64px;height:64px;border-radius:50%;background:var(--c);color:#fff;font-size:34px;line-height:64px;margin:0 auto 12px}
@media(prefers-reduced-motion:reduce){.sheet{transition:none}}
`;

export const LITE_JS = String.raw`
(function(){
var SLUG=window.__SLUG,KEY='lite:'+SLUG,S=null,cart=[],favs=[],route='',zone='',method='',sel={},qty=1,last=null,idem=null,sheetOpen=false;
try{cart=JSON.parse(localStorage.getItem(KEY+':cart')||'[]');favs=JSON.parse(localStorage.getItem(KEY+':fav')||'[]')}catch(e){}
var $=function(i){return document.getElementById(i)};
function el(t,a,k){var e=document.createElement(t);if(a)for(var x in a){if(x==='class')e.className=a[x];else if(x==='text')e.textContent=a[x];else if(x.slice(0,2)==='on')e.addEventListener(x.slice(2),a[x]);else e.setAttribute(x,a[x])}(k||[]).forEach(function(c){if(c!=null)e.appendChild(typeof c==='string'?document.createTextNode(c):c)});return e}
function rs(p){return 'Rs '+(p/100).toLocaleString('en-IN',{maximumFractionDigits:2})}
function save(){try{localStorage.setItem(KEY+':cart',JSON.stringify(cart));localStorage.setItem(KEY+':fav',JSON.stringify(favs))}catch(e){}}
var HEART='<svg viewBox="0 0 24 24" fill="none" stroke="#333" stroke-width="2"><path d="M12 21s-7-4.6-9.3-9A5.3 5.3 0 0 1 12 6a5.3 5.3 0 0 1 9.3 6c-2.3 4.4-9.3 9-9.3 9z"/></svg>';
function svg(h){var s=document.createElement('span');s.innerHTML=h;return s.firstChild}
function prod(id){return S.products.filter(function(p){return p.id===id})[0]}
function cartCount(){return cart.reduce(function(a,i){return a+i.qty},0)}
function sub(){return cart.reduce(function(a,i){var p=prod(i.id);return a+(p?p.price_paise*i.qty:0)},0)}
function addToCart(id,opt,q,col){var p=prod(id);if(!p||p.sold_out)return;if(p.options.length&&!opt)return false;if((p.colors||[]).length&&!col)return 0;var f=cart.filter(function(i){return i.id===id&&(i.opt||'')===(opt||'')&&(i.col||'')===(col||'')})[0];if(f)f.qty=Math.min(20,f.qty+q);else cart.push({id:id,opt:opt||'',col:col||'',qty:q});save();upd();return true}
function card(p){
 var im=el('button',{class:'im','aria-label':'Open '+p.title,onclick:function(){go('#/p/'+p.id)}},[p.images[0]?el('img',{src:p.images[0].thumb,alt:p.title,loading:'lazy'}):el('div',{class:'ph',text:'No photo'}),p.sold_out?el('span',{class:'badge',text:'Sold out'}):null]);
 var h=el('button',{class:'heart'+(favs.indexOf(p.id)>=0?' on':''),'aria-label':'Save to favourites',onclick:function(e){e.stopPropagation();var i=favs.indexOf(p.id);if(i>=0)favs.splice(i,1);else favs.push(p.id);save();upd();draw()}});h.appendChild(svg(HEART));
 var w=el('div',{style:'position:relative'},[im,h]);
 var pr=el('span',{class:'p'},[p.compare_at_paise?el('span',{class:'w',text:rs(p.compare_at_paise)}):null,rs(p.price_paise)]);
 var t=el('button',{class:'t',onclick:function(){go('#/p/'+p.id)}},[el('span',{class:'n',text:p.title}),pr]);
 var a=el('button',{class:'add','aria-label':'Add '+p.title+' to cart',text:'+',onclick:function(){if(p.sold_out)return;if(p.options.length||(p.colors||[]).length){go('#/p/'+p.id);return}addToCart(p.id,'',1);toast('Added to cart')}});if(p.sold_out)a.disabled=true;
 return el('div',{class:'card'},[w,el('div',{class:'cb'},[t,a])])}
function toast(m){var t=$('toast');t.textContent=m;t.style.opacity=1;clearTimeout(toast.t);toast.t=setTimeout(function(){t.style.opacity=0},1400)}
function go(h){if(location.hash===h)draw();else location.hash=h;window.scrollTo(0,0)}
function openNow(){return !S.store.status.set||S.store.status.open}
function nav(){var n=$('nav');n.textContent='';var r=route.split('/');n.appendChild(el('a',{href:'#/',class:route==='/'||route===''?'on':'',text:'Home'}));S.categories.forEach(function(c){n.appendChild(el('a',{href:'#/c/'+c.id,class:r[1]==='c'&&r[2]===c.id?'on':'',text:c.name}))})}
function upd(){var n=cartCount();$('cn').textContent=n;$('cn').style.display=n?'block':'none';var b=$('cbar');b.className='cbar'+(n&&route.indexOf('/checkout')<0&&route.indexOf('/done')<0?' on':'');b.firstChild.textContent='View cart ('+n+') · '+rs(sub())}
function home(m){
 var st=S.store;var hero=el('div',{class:'hero'+(st.hero?' img':''),style:st.hero?'background-image:url("'+st.hero.replace(/"/g,'%22')+'")':''});
 var prof=el('div',{class:'prof'},[st.logo?el('img',{class:'big',src:st.logo,alt:''}):el('div',{class:'big',text:st.name.slice(0,1).toUpperCase()}),el('div',{class:'pt'},[el('h1',{text:st.name}),st.tagline?el('p',{text:st.tagline}):null])]);
 var acts=el('div',{class:'acts'});if(st.whatsapp)acts.appendChild(el('a',{class:'btn wa',href:'https://wa.me/91'+st.whatsapp.slice(-10),text:'Chat on WhatsApp'}));
 m.appendChild(hero);m.appendChild(el('div',{class:'idc'},[prof,st.about?el('p',{class:'ab',text:st.about}):null,acts]));
 if(S.categories.length){var pl=el('div',{class:'pills'});S.categories.forEach(function(c){pl.appendChild(el('a',{href:'#/c/'+c.id,text:c.name}))});m.appendChild(pl)}
 if(!S.products.length){m.appendChild(el('div',{class:'empty',text:'No products yet. Please check back soon.'}));return}
 var shown=false;S.categories.forEach(function(c){var ps=S.products.filter(function(p){return p.category_id===c.id});if(!ps.length)return;shown=true;m.appendChild(el('div',{class:'sec'},[el('h2',{text:c.name}),el('a',{href:'#/c/'+c.id,text:'See all'})]));var g=el('div',{class:'grid'});ps.slice(0,4).forEach(function(p){g.appendChild(card(p))});m.appendChild(g)});
 var rest=S.products.filter(function(p){return !p.category_id||!S.categories.some(function(c){return c.id===p.category_id})});
 if(rest.length){m.appendChild(el('div',{class:'sec'},[el('h2',{text:shown?'More':'All products'})]));var g2=el('div',{class:'grid'});rest.forEach(function(p){g2.appendChild(card(p))});m.appendChild(g2)}}
function list(m,title,ps){m.appendChild(el('div',{class:'sec'},[el('h2',{text:title})]));if(!ps.length){m.appendChild(el('div',{class:'empty',text:'Nothing here yet.'}));return}var g=el('div',{class:'grid'});ps.forEach(function(p){g.appendChild(card(p))});m.appendChild(g)}
function detail(m,id){var p=prod(id);if(!p){m.appendChild(el('div',{class:'empty',text:'Product not found.'}));return}
 if(sel.id!==id){sel={id:id,opt:'',col:''};qty=1}
 var gal=el('div',{class:'gal'});if(p.images.length)p.images.forEach(function(i,k){gal.appendChild(el('div',{class:'s'},[el('img',{src:i.full,alt:p.title+' photo '+(k+1)})]))});else gal.appendChild(el('div',{class:'s'},[el('div',{class:'ph',text:'No photo'})]));
 var info=el('div',{},[el('h1',{style:'margin:0 0 6px;font-size:24px;overflow-wrap:anywhere',text:p.title}),el('div',{style:'font-size:20px;font-weight:700'},[p.compare_at_paise?el('span',{class:'w',style:'color:#888;text-decoration:line-through;font-weight:400;font-size:15px;margin-right:6px',text:rs(p.compare_at_paise)}):null,rs(p.price_paise)])]);
 var msg=el('div',{class:'err',role:'status'});
 if(p.options.length){info.appendChild(el('div',{class:'lbl',text:'Size'+(sel.opt?': '+sel.opt:'')}));var ch=el('div',{class:'chips',role:'group'});p.options.forEach(function(o){ch.appendChild(el('button',{class:sel.opt===o?'on':'','aria-pressed':sel.opt===o?'true':'false',text:o,onclick:function(){sel.opt=o;draw()}}))});info.appendChild(ch)}
 if((p.colors||[]).length){info.appendChild(el('div',{class:'lbl',text:'Colour'+(sel.col?': '+sel.col:'')}));var cc=el('div',{class:'chips',role:'group'});p.colors.forEach(function(o){var dot=el('i',{class:'sw'});dot.style.background=o.toLowerCase().replace(/[^a-z]/g,'');cc.appendChild(el('button',{class:sel.col===o?'on':'','aria-pressed':sel.col===o?'true':'false',onclick:function(){sel.col=o;draw()}},[dot,o]))});info.appendChild(cc)}
 var qv=el('span',{text:String(qty)});info.appendChild(el('div',{style:'margin:14px 0 6px'},[el('div',{class:'q'},[el('button',{'aria-label':'Less',text:'-',onclick:function(){if(qty>1){qty--;qv.textContent=qty}}}),qv,el('button',{class:'pl','aria-label':'More',text:'+',onclick:function(){if(qty<20){qty++;qv.textContent=qty}}})])]));
 info.appendChild(msg);
 var b=el('button',{class:'btn',text:p.sold_out?'Sold out':'Add to cart',onclick:function(){var ar=addToCart(id,sel.opt,qty,sel.col);if(ar===false){msg.textContent='Please choose a size first.';return}if(ar===0){msg.textContent='Please choose a colour first.';return}toast('Added to cart');openCart()}});if(p.sold_out)b.disabled=true;info.appendChild(b);
 var f=el('button',{class:'btn alt',text:favs.indexOf(id)>=0?'Saved to favourites':'Save to favourites',onclick:function(){var i=favs.indexOf(id);if(i>=0)favs.splice(i,1);else favs.push(id);save();draw()}});info.appendChild(f);
 if(p.description)info.appendChild(el('p',{style:'white-space:pre-wrap;overflow-wrap:anywhere;margin-top:18px',text:p.description}));
 m.appendChild(el('div',{style:'margin:4px 0 12px'},[el('a',{href:'#/',style:'color:var(--mut)',text:'Home'}),' / '+p.title]));m.appendChild(el('div',{class:'pd'},[gal,info]))}
function openCart(){drawCart();$('mask').className='mask on';$('cart').className='sheet on';sheetOpen=true}
function closeCart(){$('mask').className='mask';$('cart').className='sheet';sheetOpen=false}
function drawCart(){var b=$('cbody');b.textContent='';var f=$('cfoot');f.textContent='';cart=cart.filter(function(i){return prod(i.id)});
 if(!cart.length){b.appendChild(el('div',{class:'empty',text:'Your cart is empty.'}));return}
 cart.forEach(function(i){var p=prod(i.id);var th=el('div',{class:'th'},[p.images[0]?el('img',{src:p.images[0].thumb,alt:''}):null]);
  var q=el('div',{class:'q'},[el('button',{'aria-label':'Less',text:'-',onclick:function(){i.qty--;if(i.qty<1)cart.splice(cart.indexOf(i),1);save();upd();drawCart()}}),el('span',{text:String(i.qty)}),el('button',{class:'pl','aria-label':'More',text:'+',onclick:function(){if(i.qty<20)i.qty++;save();upd();drawCart()}})]);
  b.appendChild(el('div',{class:'li'},[th,el('div',{class:'x'},[el('b',{text:p.title}),el('small',{text:[i.opt,i.col].filter(Boolean).join(' · ')+(i.opt||i.col?' · ':'')+rs(p.price_paise)})]),q,el('button',{class:'ic','aria-label':'Remove',text:'x',onclick:function(){cart.splice(cart.indexOf(i),1);save();upd();drawCart()}})]))});
 b.appendChild(el('div',{class:'tot b'},[el('span',{text:'Subtotal'}),el('span',{text:rs(sub())})]));
 f.appendChild(el('button',{class:'btn',text:'Order on WhatsApp · '+rs(sub()),onclick:function(){closeCart();go('#/checkout')}}))}
function checkout(m){
 if(!cart.length){m.appendChild(el('div',{class:'empty',text:'Your cart is empty.'}));return}
 var st=S.store;if(!method)method=st.delivery?'delivery':'pickup';if(method==='delivery'&&S.zones.length&&!zone)zone=S.zones[0].id;
 m.appendChild(el('div',{class:'sec'},[el('h2',{text:'Checkout'})]));
 var nm=el('input',{id:'f_n',autocomplete:'name',maxlength:'80'}),ph=el('input',{id:'f_p',inputmode:'numeric',autocomplete:'tel',maxlength:'10',placeholder:'10 digit mobile number'}),ad=el('textarea',{id:'f_a',rows:'3',maxlength:'300',autocomplete:'street-address'}),nt=el('textarea',{id:'f_t',rows:'2',maxlength:'300',placeholder:'Anything we should know?'});
 var c1=el('div',{class:'box'},[el('h3',{text:'1. Your details'}),el('div',{class:'row2'},[el('label',{class:'fld'},[el('span',{text:'Name'}),nm]),el('label',{class:'fld'},[el('span',{text:'Mobile number'}),ph])])]);
 var pk=el('div',{class:'pick'});if(st.delivery)pk.appendChild(el('button',{class:method==='delivery'?'on':'',text:'Home delivery',onclick:function(){method='delivery';draw()}}));if(st.pickup)pk.appendChild(el('button',{class:method==='pickup'?'on':'',text:'Pick up',onclick:function(){method='pickup';draw()}}));
 var c2=el('div',{class:'box'},[el('h3',{text:'2. How do you want it?'}),pk]);
 var fee=0;if(method==='delivery'){if(S.zones.length){var zs=el('select',{id:'f_z',onchange:function(e){zone=e.target.value;draw()}});S.zones.forEach(function(z){zs.appendChild(el('option',{value:z.id,text:z.name+' ('+(z.fee_paise?rs(z.fee_paise):'free')+')'}))});zs.value=zone;c2.appendChild(el('label',{class:'fld'},[el('span',{text:'Delivery area'}),zs]));fee=S.zones.filter(function(z){return z.id===zone})[0].fee_paise}c2.appendChild(el('label',{class:'fld'},[el('span',{text:'Delivery address'}),ad]))}
 var c3=el('div',{class:'box'},[el('h3',{text:'3. Payment'}),el('div',{text:'Cash on '+(method==='delivery'?'delivery':'pickup')}),st.pay_note?el('div',{style:'color:var(--mut);margin-top:4px;font-size:14px',text:st.pay_note}):null]);
 var c4=el('div',{class:'box'},[el('h3',{text:'4. Notes'}),el('label',{class:'fld'},[el('span',{text:'Notes for the store (optional)'}),nt])]);
 var sm=el('div',{class:'box'},[el('h3',{text:'Your order'})]);cart.forEach(function(i){var p=prod(i.id);sm.appendChild(el('div',{class:'tot'},[el('span',{text:i.qty+' x '+p.title+(i.opt||i.col?' ('+[i.opt,i.col].filter(Boolean).join(', ')+')':'')}),el('span',{text:rs(p.price_paise*i.qty)})]))});
 sm.appendChild(el('div',{class:'tot'},[el('span',{text:'Subtotal'}),el('span',{text:rs(sub())})]));if(method==='delivery')sm.appendChild(el('div',{class:'tot'},[el('span',{text:'Delivery'}),el('span',{text:fee?rs(fee):'Free'})]));sm.appendChild(el('div',{class:'tot b'},[el('span',{text:'Total'}),el('span',{text:rs(sub()+fee)})]));
 var err=el('div',{class:'err',role:'alert'});var go2=el('button',{class:'btn',text:'Order on WhatsApp',onclick:place});
 function place(){err.textContent='';var n=nm.value.trim(),p=ph.value.replace(/\D/g,'');if(!n){err.textContent='Please enter your name.';nm.focus();return}if(!/^[6-9]\d{9}$/.test(p)){err.textContent='Enter a valid 10 digit mobile number.';ph.focus();return}if(method==='delivery'&&ad.value.trim().length<6){err.textContent='Please enter your delivery address.';ad.focus();return}
  if(!idem)idem='o'+Date.now()+Math.random().toString(36).slice(2,10);go2.disabled=true;go2.textContent='Placing order...';
  var body={items:cart.map(function(i){return {product_id:i.id,qty:i.qty,option:i.opt||undefined,color:i.col||undefined}}),customer:{name:n,phone:p},method:method,address:method==='delivery'?ad.value.trim():'',note:nt.value.trim()};if(method==='delivery'&&S.zones.length)body.zone_id=zone;
  fetch('/public/'+encodeURIComponent(SLUG)+'/lite-orders',{method:'POST',headers:{'content-type':'application/json','idempotency-key':idem},body:JSON.stringify(body)}).then(function(r){return r.json().then(function(j){return {ok:r.ok,j:j}})}).then(function(x){go2.disabled=false;go2.textContent='Order on WhatsApp';
   if(!x.ok){var e=x.j&&x.j.error;err.textContent=e==='sold_out'?'Sorry, '+(x.j.title||'an item')+' just sold out.':e==='option_required'?'Please pick a size for '+(x.j.title||'an item')+'.':e==='color_required'?'Please pick a colour for '+(x.j.title||'an item')+'.':e==='store_unavailable'?'This store is not taking orders right now.':e==='zone_required'?'Please choose your delivery area.':'We could not place the order. Please check the details and try again.';return}
   last=x.j;cart=[];idem=null;save();upd();go('#/done')}).catch(function(){go2.disabled=false;go2.textContent='Order on WhatsApp';err.textContent='No connection. Please try again.'})}
 m.appendChild(el('div',{class:'pd'},[el('div',{},[c1,c2,c3,c4]),el('div',{},[sm,err,go2])]))}
function done(m){if(!last){go('#/');return}
 var d=el('div',{class:'done'},[el('div',{class:'ok',text:'✓'}),el('h2',{text:'Order #'+last.number+' placed'}),el('p',{style:'color:var(--mut)',text:'Your order is saved. Send it on WhatsApp so the store can confirm it with you.'})]);
 if(last.whatsapp_url)d.appendChild(el('a',{class:'btn wa',style:'max-width:360px;margin:16px auto 0',href:last.whatsapp_url,text:'Send order on WhatsApp'}));
 d.appendChild(el('p',{style:'margin-top:16px'},[el('a',{href:'#/',style:'color:var(--c);font-weight:600',text:'Back to the store'})]));m.appendChild(d)}
function draw(){var m=$('main');m.textContent='';route=(location.hash||'#/').slice(1)||'/';var r=route.split('/');nav();
 if(!openNow()&&S.store.status.today)m.appendChild(el('div',{class:'note',text:'We are closed right now. You can still place an order and we will get back to you when we open.'}));
 var q=$('q').value.trim().toLowerCase();
 if(q){list(m,'Search results',S.products.filter(function(p){return p.title.toLowerCase().indexOf(q)>=0}))}
 else if(r[1]==='p')detail(m,r[2]);else if(r[1]==='c'){var c=S.categories.filter(function(x){return x.id===r[2]})[0];list(m,c?c.name:'Products',S.products.filter(function(p){return p.category_id===r[2]}))}
 else if(r[1]==='fav')list(m,'Your favourites',S.products.filter(function(p){return favs.indexOf(p.id)>=0}));
 else if(r[1]==='checkout')checkout(m);else if(r[1]==='done')done(m);else home(m);upd()}
function boot(j){S=j;var st=S.store;document.documentElement.style.setProperty('--c',st.color);var FF={classic:'Georgia,"Times New Roman",serif',friendly:'"Trebuchet MS","Segoe UI",Roboto,sans-serif',elegant:'"Palatino Linotype",Palatino,Georgia,serif',bold:'"Arial Black","Helvetica Neue",Arial,sans-serif'};if(FF[st.font])document.documentElement.style.setProperty('--ff',FF[st.font]);
 $('bn').textContent=st.name;if(st.logo){var i=el('img',{class:'lg',src:st.logo,alt:''});$('lgo').replaceWith(i)}else $('lgo').textContent=st.name.slice(0,1).toUpperCase();
 if(st.whatsapp){$('wab').href='https://wa.me/91'+st.whatsapp.slice(-10);$('wab').style.display='flex'}
 var f=$('foot');f.textContent='';var a=el('div',{},[el('b',{text:st.name}),st.whatsapp?el('div',{text:'WhatsApp: +91 '+st.whatsapp.slice(-10)}):null]);f.appendChild(a);
 if(st.hours){var D=[['mon','Mon'],['tue','Tue'],['wed','Wed'],['thu','Thu'],['fri','Fri'],['sat','Sat'],['sun','Sun']];var h=el('div',{},[el('b',{text:'Opening hours'})]);D.forEach(function(d){var x=st.hours[d[0]];h.appendChild(el('div',{text:d[1]+': '+(x.closed?'Closed':x.open+' to '+x.close)}))});f.appendChild(h)}
 if(!history.state&&/^\/s\/[^/]+\/p\/([^/?#]+)/.test(location.pathname)&&!location.hash){location.hash='#/p/'+RegExp.$1}
 draw()}
window.addEventListener('hashchange',draw);
$('q').addEventListener('input',function(){draw()});
$('sbtn').onclick=function(){var s=$('srch');s.classList.toggle('on');if(s.classList.contains('on'))$('q').focus();else{$('q').value='';draw()}};
$('fbtn').onclick=function(){go('#/fav')};$('cbtn').onclick=openCart;$('cbar').onclick=openCart;$('mask').onclick=closeCart;$('cx').onclick=closeCart;
document.addEventListener('keydown',function(e){if(e.key==='Escape'&&sheetOpen)closeCart()});
fetch('/public/'+encodeURIComponent(SLUG)+'/lite-store').then(function(r){if(!r.ok)throw 0;return r.json()}).then(boot).catch(function(){$('main').appendChild(el('div',{class:'empty',text:'This store is temporarily unavailable. Please check back soon.'}))});
})();
`;
