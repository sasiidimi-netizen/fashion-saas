import { seed } from './seed.js';
import { readFileSync } from 'node:fs';
const { app, st, h } = await seed();
const calls: [string, string][] = JSON.parse(readFileSync('/tmp/calls.json', 'utf8'));
const miss: string[] = [];
for (const [m, p] of calls) {
  const url = p.replace('@BASE', `/v1/stores/${st.id}`);
  console.error(m, p); const r = await app.inject({ method: m as any, url, headers: h, payload: ['GET', 'DELETE'].includes(m) ? undefined : {} });
  if (r.statusCode === 404 && /Route .* not found/i.test(r.body)) miss.push(`${m} ${p}`);
  if (r.statusCode >= 500) miss.push(`500 ${m} ${p}: ${r.body.slice(0, 120)}`);
}
console.log('calls', calls.length, 'problems', miss.length); console.log(miss.join('\n'));
process.exit(0);
