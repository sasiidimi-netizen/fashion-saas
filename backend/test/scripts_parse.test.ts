import test from 'node:test';
import assert from 'node:assert/strict';
import { seed } from './seed.js';

// Every inline script on every storefront page must parse in every theme.
// A missing "+" in the classic cart template once broke the whole cart page.
test('storefront inline scripts parse in all themes', async () => {
  const { app, st, kurta, db } = await seed();
  const bad: string[] = [];
  for (const th of ['dawn', 'sense', 'craft', 'classic']) {
    await db.query('update stores set theme_id=$1 where id=$2', [th, st.id]);
    for (const p of ['', '/shop', '/collections', `/p/${kurta.id}`, '/cart', '/checkout', '/policy/returns', '/order/zzz', '/search']) {
      const h = (await app.inject({ method: 'GET', url: '/s/mundakkal' + p })).body;
      for (const m of h.matchAll(/<script(?![^>]*src)[^>]*>([\s\S]*?)<\/script>/g)) {
        if (/"@context"/.test(m[1].slice(0, 40))) continue;
        try { new Function(m[1]); } catch (e: any) { bad.push(`${th} ${p || '/'}: ${e.message}`); }
      }
    }
  }
  assert.deepEqual(bad, []);
});
