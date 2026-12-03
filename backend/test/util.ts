import { afterEach } from 'node:test';
import { openDb, type Db } from '../src/db.js';
const open: Db[] = [];
// PGlite instances are heavy WASM; close each test's database so a file with many tests does not exhaust memory.
afterEach(async () => { while (open.length) await open.pop()!.close(); });
export async function openTestDb(): Promise<Db> { const d = await openDb(); open.push(d); return d; }
