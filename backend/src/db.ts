import { PGlite } from '@electric-sql/pglite';
import { readdirSync, readFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

export type Db = PGlite;
const here = dirname(fileURLToPath(import.meta.url));

export async function openDb(dataDir?: string): Promise<Db> {
  const db = new PGlite(dataDir);
  await db.waitReady;
  await db.exec('create table if not exists schema_migrations(name text primary key, at timestamptz default now())');
  const dir = join(here, '..', 'migrations');
  for (const f of readdirSync(dir).filter((x) => x.endsWith('.sql')).sort()) {
    const done = await db.query('select 1 from schema_migrations where name=$1', [f]);
    if (done.rows.length) continue;
    await db.transaction(async (tx) => {
      await tx.exec(readFileSync(join(dir, f), 'utf8'));
      await tx.query('insert into schema_migrations(name) values($1)', [f]);
    });
  }
  return db;
}
