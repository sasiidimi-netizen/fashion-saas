create table categories(
  id text primary key, store_id text not null references stores(id), name text not null, slug text not null,
  unique(store_id,slug));
create table products(
  id text primary key, store_id text not null references stores(id), title text not null,
  description text not null default '', status text not null default 'draft' check (status in ('draft','active','archived')),
  category_id text references categories(id), price_paise bigint not null check (price_paise>=0),
  compare_at_paise bigint check (compare_at_paise is null or compare_at_paise>=price_paise),
  version int not null default 1, created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create index on products(store_id,status);
create table variants(
  id text primary key, store_id text not null references stores(id), product_id text not null references products(id),
  sku text not null, size text not null default '', colour text not null default '',
  price_paise bigint check (price_paise is null or price_paise>=0),
  on_hand int not null default 0 check (on_hand>=0), reserved int not null default 0 check (reserved>=0),
  unique(store_id,sku), unique(product_id,size,colour), check (reserved<=on_hand));
create table stock_ledger(
  id bigserial primary key, store_id text not null, variant_id text not null references variants(id),
  delta int not null, reason text not null check (reason in ('initial','restock','sale','return','damage','correction','import')),
  balance_after int not null, actor_id text, note text not null default '', at timestamptz not null default now());
create index on stock_ledger(variant_id,id);
