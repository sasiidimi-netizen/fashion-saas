import { seed } from './seed.js';
import { writeFileSync } from 'node:fs';
const { app, st, db } = await seed();
await db.query("update stores set theme_id='classic' where id=$1", [st.id]);
const h = (await app.inject({ method: 'GET', url: '/s/mundakkal/cart' })).body;
const scripts = [...h.matchAll(/<script(?![^>]*src)[^>]*>([\s\S]*?)<\/script>/g)].map((m) => m[1]);
writeFileSync('/tmp/cart_script.js', scripts[1]);
process.exit(0);
