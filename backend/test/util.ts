import { afterEach } from 'node:test';
import { randomUUID } from 'node:crypto';
import pg from 'pg';
import { openDb, type Db } from '../src/db.js';
const open: Db[] = [];
// PGlite instances are heavy WASM; close each test's database so a file with many tests does not exhaust memory.
afterEach(async () => { while (open.length) await open.pop()!.close(); });
// TEST_DATABASE_URL points the suite at a real Postgres (e.g. a Neon scratch branch) to
// re-run concurrency-sensitive tests off PGlite. Never point it at the production database:
// the suite runs migrations and writes fixtures with fixed slugs.
// On a shared real database each openTestDb gets its own schema so tests keep the
// isolation PGlite gives them (fixed slugs/emails must not collide across tests).
export async function openTestDb(): Promise<Db> {
  const url = process.env.TEST_DATABASE_URL;
  if (!url) { const d = await openDb(); open.push(d); return d; }
  const schema = 't_' + randomUUID().replace(/-/g, '');
  const admin = new pg.Pool({ connectionString: url, ssl: /localhost|127\.0\.0\.1/.test(url) ? undefined : { rejectUnauthorized: false } });
  await admin.query(`create schema ${schema}`);
  await admin.end();
  const sep = url.includes('?') ? '&' : '?';
  const d = await openDb(undefined, `${url}${sep}options=${encodeURIComponent(`-c search_path=${schema},public`)}`);
  open.push(d);
  return d;
}
