import { afterEach } from 'node:test';
import { openDb, type Db } from '../src/db.js';
const open: Db[] = [];
// PGlite instances are heavy WASM; close each test's database so a file with many tests does not exhaust memory.
afterEach(async () => { while (open.length) await open.pop()!.close(); });
// TEST_DATABASE_URL points the suite at a real Postgres (e.g. a Neon scratch branch) to
// re-run concurrency-sensitive tests off PGlite. Never point it at the production database:
// the suite runs migrations and writes fixtures with fixed slugs.
export async function openTestDb(): Promise<Db> { const d = await openDb(undefined, process.env.TEST_DATABASE_URL); open.push(d); return d; }
