import { seed } from './seed.js';
const { app, st, kurta, db } = await seed();
for (const th of ['dawn', 'sense', 'craft', 'classic']) {
  await db.query('update stores set theme_id=$1 where id=$2', [th, st.id]);
  for (const p of ['', '/shop', '/collections', `/p/${kurta.id}`, '/cart', '/checkout', '/policy/returns', `/order/zzz`]) {
    const h = (await app.inject({ method: 'GET', url: '/s/mundakkal' + p })).body;
    const scripts = [...h.matchAll(/<script(?![^>]*src)[^>]*>([\s\S]*?)<\/script>/g)].map((m) => m[1]);
    scripts.forEach((s, i) => { if (/"@context"/.test(s.slice(0, 40))) return; try { new Function(s); } catch (e: any) { console.log(th, p || '/', 'script', i, e.message); } });
  }
}
process.exit(0);
