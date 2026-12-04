import test from 'node:test';
import assert from 'node:assert/strict';
import { seed } from './seed.js';

test('Order on WhatsApp: off by default, validated, scripts parse in all themes, link carries number', async () => {
  const { app, st, kurta, db, h } = await seed();
  const get = async (p: string) => (await app.inject({ method: 'GET', url: '/s/mundakkal' + p })).body;
  // Off by default: existing stores are unchanged.
  for (const p of [`/p/${kurta.id}`, '/cart']) assert.ok(!/Order on WhatsApp|wa\.me/.test(await get(p)), 'default off ' + p);
  // Seller turns it on: validation.
  const u = `/v1/stores/${st.id}/branding`;
  for (const bad of [{ whatsapp_number: '12345' }, { whatsapp_number: '+919876543210' }, { whatsapp_order_enabled: 'yes' }]) assert.equal((await app.inject({ method: 'PATCH', url: u, headers: h, payload: bad })).statusCode, 400, JSON.stringify(bad));
  assert.equal((await app.inject({ method: 'PATCH', url: u, headers: h, payload: { whatsapp_number: '9876543210', whatsapp_order_enabled: true } })).statusCode, 200);
  const br = (await app.inject({ method: 'GET', url: u, headers: h })).json();
  assert.equal(br.whatsapp_number, '9876543210'); assert.equal(br.whatsapp_order_enabled, true);
  await db.query("update stores set whatsapp_order_enabled=true, whatsapp_number='9876543210' where id=$1", [st.id]);
  for (const th of ['dawn', 'sense', 'craft', 'classic']) {
    await db.query('update stores set theme_id=$1 where id=$2', [th, st.id]);
    for (const p of [`/p/${kurta.id}`, '/cart']) {
      const h = await get(p);
      assert.ok(h.includes('https://wa.me/919876543210') || h.includes('id="wa"'), `${th} ${p} has button`);
      if (p === '/cart') assert.ok(h.includes('wa.me/919876543210'), 'cart link');
      for (const m of h.matchAll(/<script(?![^>]*src)[^>]*>([\s\S]*?)<\/script>/g)) { if (/"@context"/.test(m[1].slice(0, 40))) continue; new Function(m[1]); }
    }
  }
  // Falls back to the store phone; a junk number hides the button instead of making a broken link.
  await db.query("update stores set whatsapp_number='', contact_phone='9123456789' where id=$1", [st.id]);
  assert.ok((await get(`/p/${kurta.id}`)).includes('wa.me/919123456789'));
  await db.query("update stores set whatsapp_number='123', contact_phone='' where id=$1", [st.id]);
  assert.ok(!/Order on WhatsApp/.test(await get(`/p/${kurta.id}`)));
});
