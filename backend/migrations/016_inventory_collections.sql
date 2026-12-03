-- 5.7 inventory: widen stock movement reasons so every movement type is identifiable.
alter table stock_ledger drop constraint if exists stock_ledger_reason_check;
alter table stock_ledger add constraint stock_ledger_reason_check
  check (reason in ('initial','restock','sale','return','damage','correction','import','exchange','sample','other','reservation','reservation_release'));

-- 5.8 categories: nesting (one level), ordering, optional image.
alter table categories add column if not exists parent_id text references categories(id);
alter table categories add column if not exists position int not null default 0;
alter table categories add column if not exists image_url text;

-- 5.8 collections: curated sets with manual product order and scheduled visibility.
create table if not exists collections(
  id text primary key,
  store_id text not null references stores(id) on delete cascade,
  title text not null,
  slug text not null,
  published boolean not null default false,
  starts_at timestamptz,
  ends_at timestamptz,
  position int not null default 0,
  created_at timestamptz not null default now(),
  unique(store_id,slug)
);
create table if not exists collection_products(
  collection_id text not null references collections(id) on delete cascade,
  product_id text not null references products(id) on delete cascade,
  position int not null default 0,
  primary key(collection_id, product_id)
);
