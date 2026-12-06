import { buildApp } from '../src/app.js';
import { openTestDb } from './util.js';
const svg = (c: string, t: string) => 'data:image/svg+xml;utf8,' + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="800" height="1000"><rect width="800" height="1000" fill="${c}"/><text x="400" y="520" font-size="64" text-anchor="middle" fill="#fff" font-family="sans-serif">${t}</text></svg>`);
export async function seed(opts: object = {}) {
  const db = await openTestDb();
  const app = await buildApp(db, { jwtSecret: 'x'.repeat(40), ...opts });
  const tok = (await app.inject({ method: 'POST', url: '/v1/auth/register', payload: { email: 'sf@x.com', password: 'correct-horse-9' } })).json().access_token;
  const h = { authorization: 'Bearer ' + tok };
  const st = (await app.inject({ method: 'POST', url: '/v1/stores', headers: h, payload: { name: 'Mundakkal Threads', slug: 'mundakkal' } })).json();
  await app.inject({ method: 'PATCH', url: `/v1/stores/${st.id}/settings`, headers: h, payload: { status: 'published', shipping_flat_paise: 6000, cod_enabled: true, cod_fee_paise: 5000 } });
  await db.query("insert into categories(id,store_id,name,slug) values('c1',$1,'Kurtas','kurtas'),('c2',$1,'Sarees','sarees')", [st.id]);
  const mk = async (title: string, price: number, cmp: number | null, cat: string, desc: string, vars: [string, string, number][], color: string) => {
    const p = (await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/products`, headers: h, payload: { title, price_paise: price, compare_at_paise: cmp ?? undefined, description: desc } })).json();
    await db.query('update products set category_id=$1,status=\'active\' where id=$2', [cat, p.id]);
    for (const [i, [size, colour, n]] of vars.entries()) await app.inject({ method: 'POST', url: `/v1/stores/${st.id}/products/${p.id}/variants`, headers: h, payload: { sku: title.slice(0, 3).toUpperCase() + i, size, colour, initial_stock: n } });
    await db.query("insert into product_images(id,store_id,product_id,provider,public_id,url,position) values($1,$2,$3,'test',$1,$4,0),($5,$2,$3,'test',$5,$6,1)", ['i' + p.id, st.id, p.id, svg(color, title), 'j' + p.id, svg('#C28B5A', title + ' 2')]);
    return p;
  };
  const kurta = await mk('Handloom Cotton Kurta', 129900, 169900, 'c1', 'Soft handloom cotton, straight cut.\nPairs well with leggings or palazzo.', [['S', 'Black', 6], ['M', 'Black', 8], ['L', 'Black', 0], ['M', 'Red', 2], ['L', 'Red', 0]], '#245B4A');
  await mk('Kasavu Border Saree', 459900, null, 'c2', 'Traditional kasavu border.', [['Free', 'Ivory', 2]], '#7A5A3A');
  await mk('Printed Palazzo Pants', 69900, null, 'c1', '', [['M', 'Teal', 0]], '#2F6F73');
  return { app, db, st, h, kurta };
}
