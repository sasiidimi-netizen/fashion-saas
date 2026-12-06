// v2 storefront layout CSS, applied only when the store's theme is not Classic
// (body.v2). Values measured from the Dawn study: docs/design-reference-shopify.md.
// Structure only - no third-party assets, names or logos.

export const CSS_V2 = `
body.v2{overflow-wrap:anywhere;font-size:15px;line-height:1.6;letter-spacing:.04em;background:var(--canvas)}
body.v2 .wrap{max-width:1200px;padding:0 15px}
@media(min-width:750px){body.v2 .wrap{padding:0 50px}}
body.v2 h1{font-size:30px;line-height:1.1;letter-spacing:.06em;font-weight:400}
@media(min-width:750px){body.v2 h1{font-size:40px}}
body.v2 h2.sec{font-size:20px;letter-spacing:.05em;line-height:1.15;margin:48px 0 20px;font-weight:400}
@media(min-width:750px){body.v2 h2.sec{font-size:24px}}

/* header: mobile = menu left, centered brand, cart right; desktop = brand left, links, search+cart right */
body.v2 .top{background:var(--canvas);border-bottom:1px solid var(--line)}
body.v2 .top .wrap{height:64px;gap:10px}
body.v2 .brand{display:flex;align-items:center;justify-content:safe center;gap:8px;line-height:44px;color:var(--ink);font-size:16px;font-weight:600;letter-spacing:.02em;flex:2 1 0;min-width:0;text-align:center;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
body.v2 .brand img{flex:none;margin:0!important;display:block}
body.v2 .brand .bn,.brand .bn{min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
body.v2 .sf-dm,body.v2 .sf-ms{display:block;width:100%}body.v2 .sf-dm input,body.v2 .sf-ms input{width:100%!important;min-height:44px!important;box-sizing:border-box}
body.v2 .sf-ds,body.v2 .sf-dm,body.v2 .sf-hd{display:flex;align-items:center}
body.v2 .sf-ds{display:none}
body.v2 .hmenu{display:inline-flex;align-items:center;justify-content:center;width:44px;height:44px;margin-left:-12px;border:0;background:none;cursor:pointer;color:var(--ink)}
body.v2 .nav{display:flex;gap:6px;align-items:center;justify-content:flex-end;flex:0 0 auto}
body.v2 .nav a.nl{display:none}
body.v2 .nav form{display:none}
body.v2 .iconbtn{display:inline-flex;align-items:center;justify-content:center;width:44px;height:44px;color:var(--ink);position:relative}
body.v2 button.iconbtn{border:0;background:none;cursor:pointer;padding:0}
body.v2 .iconbtn .badge{position:absolute;top:4px;right:2px;background:var(--pri);font-size:11px;min-width:18px;height:18px;line-height:18px}
@media(min-width:750px){
body.v2 .hmenu{display:none}
body.v2 .sf-ds{display:flex}
body.v2 .brand{flex:0 0 auto;text-align:left;justify-content:flex-start;font-size:18px}
body.v2 .nav{flex:1 1 auto;gap:22px}
body.v2 .nav a.nl{display:inline;color:var(--ink);font-size:14px;padding:6px 0}
body.v2 .nav a.nl:hover{text-decoration:underline;text-underline-offset:4px}
body.v2 .nav form{display:flex;margin-left:auto}
body.v2 .nav form input{width:150px;min-height:40px;border-radius:40px;font-size:14px;padding:6px 14px}
}
/* collapsible search bar under the header */
body.v2 .sbar{display:none;border-bottom:1px solid var(--line);padding:10px 0}
body.v2 .sbar.open{display:block}
body.v2 .sf-ms{display:flex;width:100%}
body.v2 .sf-ms input{flex:1;border-radius:40px}
@media(min-width:750px){body.v2 .sbar{display:none!important}body.v2 #hsearch{display:none}}
/* mobile drawer */
body.v2 .drawer{position:fixed;inset:0 auto 0 0;width:min(320px,85vw);background:var(--canvas);z-index:60;transform:translateX(-105%);transition:transform .25s ease;padding:16px 20px;box-shadow:0 0 40px rgba(0,0,0,.18);display:flex;flex-direction:column;gap:6px}
body.v2 .drawer.open{transform:none}
body.v2 .drawer form{margin:4px 0 14px}
body.v2 .drawer a{display:block;padding:12px 0;font-size:16px;border-bottom:1px solid var(--line)}
body.v2 .scrim{position:fixed;inset:0;background:rgba(0,0,0,.35);z-index:55;opacity:0;pointer-events:none;transition:opacity .25s}
body.v2 .scrim.open{opacity:1;pointer-events:auto}
/* announcement */
body.v2 .annc{background:var(--pri);color:#fff;text-align:center;font-size:12px;letter-spacing:.06em;padding:10px 15px}

/* hero */
body.v2 .hero{background:var(--tint);border-bottom:0;text-align:center}
body.v2 .hero .wrap{padding:72px 15px}
body.v2 .hero h1{color:var(--ink);margin:0 0 12px}
body.v2 .hero p{margin:0 auto 26px;max-width:520px}
body.v2 .hero.img{aspect-ratio:1100/614;max-height:min(72vh,560px);align-items:center;justify-content:center;text-align:center;display:flex}
body.v2 .hero.img:after{background:linear-gradient(0deg,rgba(0,0,0,.38),rgba(0,0,0,.38))}
body.v2 .hero.img .wrap{padding:40px 15px}
body.v2 .hero.img h1,body.v2 .hero.img p{color:#fff}
body.v2 .hero.img .btn.ov{background:transparent;border:1.5px solid #fff;color:#fff}

/* buttons + inputs */
body.v2 .btn{min-height:47px;border-radius:var(--r);font-size:14px;letter-spacing:.1em;font-weight:500;padding:0 30px}
body.v2 .btn.sec{border:1.5px solid var(--pri);background:transparent;color:var(--pri)}
body.v2 select,body.v2 input,body.v2 textarea{border-radius:var(--r);min-height:47px}
body.v2 .chip{border-radius:40px}

/* product grid + card */
body.v2 .grid{gap:16px 14px}
@media(min-width:750px){body.v2 .grid{grid-template-columns:repeat(3,1fr);gap:26px 20px}}
@media(min-width:990px){body.v2 .grid{grid-template-columns:repeat(4,1fr)}}
body.v2 .card{border:0;background:transparent;border-radius:0}
body.v2 .ph{border-radius:var(--r);background:var(--tint)}
body.v2 .tag{top:auto;bottom:10px;left:10px;border-radius:40px;background:var(--sand);padding:4px 12px;font-size:12px}
body.v2 .tag.out{background:#757575}
body.v2 .cb{padding:12px 2px 0}
body.v2 .cb .t{font-size:14px;font-weight:400;letter-spacing:.03em;min-height:0;-webkit-line-clamp:2}
body.v2 .prices .was{display:block;font-size:14px}
body.v2 .was{font-size:14px}
body.v2 .price{font-weight:400}
body.v2 .pdp .price{font-weight:400}
body.v2 .off{color:var(--sand)}
body.v2 .pdesc{line-height:1.7}

/* collection header + facets + pagination */
body.v2 .chead{display:flex;align-items:baseline;justify-content:space-between;gap:12px;margin:18px 0 4px}
body.v2 .chead h1{margin:0}
body.v2 .flt{border:0;border-top:1px solid var(--line);border-bottom:1px solid var(--line);border-radius:0;padding:0;margin:14px 0 22px;background:transparent}
body.v2 .flt{border:0;margin:0}
body.v2 .frow{display:flex;justify-content:space-between;align-items:center;gap:12px;border-top:1px solid var(--line);border-bottom:1px solid var(--line);margin:14px 0 22px;padding-right:2px}
body.v2 .frow>.mut{flex:0 0 auto;font-size:14px}
body.v2 .flt summary{min-height:52px;list-style:none;letter-spacing:.05em;font-size:14px;display:flex;align-items:center;gap:6px}
body.v2 .flt summary::-webkit-details-marker{display:none}
body.v2 .pgn{display:flex;gap:8px;justify-content:center;margin:34px 0 8px}
body.v2 .pgn a,body.v2 .pgn span{display:inline-flex;align-items:center;justify-content:center;min-width:42px;height:42px;border-radius:var(--r);font-size:14px;color:var(--ink)}
body.v2 .pgn span.cur{text-decoration:underline;text-underline-offset:4px}

/* product page */
@media(min-width:750px){body.v2 .pdp{grid-template-columns:1.05fr 1fr;gap:48px}body.v2 .pdp>div:first-child{display:flex;flex-direction:row-reverse;gap:12px;align-items:flex-start}body.v2 .pdp>div:first-child>.galw{flex:1;min-width:0}body.v2 .thumbs{flex-direction:column;margin-top:0;flex:none}}
body.v2 .gal{border-radius:var(--r)}
body.v2 .gal .s{aspect-ratio:9/10}
body.v2 .galw{position:relative}
body.v2 .galnav{display:flex;justify-content:center;align-items:center;gap:16px;margin-top:10px;color:var(--mut);font-size:13px;letter-spacing:.05em}
body.v2 .galnav button{border:0;background:none;color:var(--ink);font-size:20px;cursor:pointer;min-width:44px;min-height:44px}
body.v2 .thumbs a{border-radius:var(--r)}
body.v2 .opt{border-radius:40px;min-height:44px;font-size:14px}
body.v2 .opt[aria-pressed=true]{background:var(--pri);color:#fff;border-color:var(--pri);box-shadow:none}
body.v2 .qty{border-radius:40px}
body.v2 .qty button{width:44px;height:44px}
body.v2 .buy{position:static;border:0;padding:0;background:none;flex-direction:column;margin-top:20px}
body.v2 .pol details summary{list-style:none;justify-content:space-between;display:flex;align-items:center;font-weight:400}
body.v2 .pol details summary::-webkit-details-marker{display:none}
body.v2 .pol details summary:after{content:'';border:solid var(--mut);border-width:0 1.5px 1.5px 0;padding:3px;transform:rotate(45deg);margin-right:4px;transition:transform .15s}
body.v2 .pol details[open] summary:after{transform:rotate(-135deg)}
body.v2 .share{margin-top:14px;display:flex;align-items:center;gap:8px;font-size:14px;color:var(--mut)}
body.v2 .share button{border:0;background:none;color:var(--ink);text-decoration:underline;text-underline-offset:3px;cursor:pointer;font:inherit;padding:0}

/* cart */
body.v2 .carthead{display:flex;align-items:baseline;justify-content:space-between;gap:12px;margin:20px 0 10px}
body.v2 .carthead h1{margin:0}
body.v2 .carthead a{text-decoration:underline;text-underline-offset:3px;font-size:14px;color:var(--mut)}
body.v2 .cth{display:none;justify-content:space-between;font-size:12px;letter-spacing:.1em;color:var(--mut);border-bottom:1px solid var(--line);padding:0 0 10px}
@media(min-width:750px){body.v2 .cth{display:flex}}
body.v2 .line .th{border-radius:var(--r)}
body.v2 .rm{border:0;background:none;cursor:pointer;color:var(--mut);padding:8px;display:inline-flex}
body.v2 .rm:hover{color:var(--err)}
body.v2 .csub{text-align:right;margin-top:18px}
body.v2 .csub .mut{font-size:13px}
body.v2 .cgo{display:flex;justify-content:flex-end;margin-top:12px}
body.v2 .cgo .btn{min-width:280px}
@media(max-width:749px){body.v2 .cgo .btn{width:100%}}
body.v2 .feat{margin-top:48px}

/* checkout */
body.v2 .box{border-radius:var(--r)}

/* homepage sections */
body.v2 .iwt h2{font-weight:400;letter-spacing:.05em}

/* footer */
body.v2 footer{margin-top:72px;background:var(--canvas);padding:44px 0 40px;font-size:14px}
body.v2 .fgrid{display:grid;gap:28px}
@media(min-width:750px){body.v2 .fgrid{grid-template-columns:2fr 1fr 1fr}}
body.v2 footer .ft{font-size:13px;letter-spacing:.08em;text-transform:uppercase;color:var(--ink);margin-bottom:10px;font-weight:600}
body.v2 footer a{padding:5px 0}
body.v2 .copy{border-top:1px solid var(--line);margin-top:28px;padding-top:18px;font-size:13px;color:var(--mut)}
`;
