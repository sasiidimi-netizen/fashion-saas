import { PGlite } from '@electric-sql/pglite';
import pg from 'pg';
import { readdirSync, readFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

export interface Queryable { query<T = any>(sql: string, params?: any[]): Promise<{ rows: T[]; rowCount?: number | null }>; }
export interface Db extends Queryable {
  exec(sql: string): Promise<unknown>;
  close(): Promise<void>;
  transaction<R>(fn: (tx: Queryable & { exec(sql: string): Promise<unknown> }) => Promise<R>): Promise<R>;
}
const here = dirname(fileURLToPath(import.meta.url));

async function migrate(db: Db) {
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
}

/** DATABASE_URL set => real Postgres (production/staging). Otherwise PGlite (local/CI), optionally persisted in dataDir. */
export async function openDb(dataDir?: string, databaseUrl?: string): Promise<Db> {
  let db: Db;
  if (databaseUrl) {
    const pool = new pg.Pool({ connectionString: databaseUrl, max: 10, ssl: /localhost|127\.0\.0\.1/.test(databaseUrl) ? undefined : { rejectUnauthorized: false } });
    db = {
      query: (sql, params) => pool.query(sql, params) as any,
      exec: (sql) => pool.query(sql),
      close: () => pool.end(),
      async transaction(fn) {
        const c = await pool.connect();
        try {
          await c.query('begin');
          const r = await fn({ query: (s, p) => c.query(s, p) as any, exec: (s) => c.query(s) });
          await c.query('commit');
          return r;
        } catch (e) { await c.query('rollback').catch(() => {}); throw e; } finally { c.release(); }
      },
    };
  } else {
    const lite = new PGlite(dataDir);
    await lite.waitReady;
    db = { query: (s, p) => lite.query(s, p) as any, exec: (s) => lite.exec(s), close: () => lite.close(), transaction: (fn) => lite.transaction((tx) => fn(tx as any)) };
  }
  await migrate(db);
  return db;
}
