-- Lite orders: cash on delivery orders stored per Lite store. Separate table, full-store orders are untouched.
alter table stores add column if not exists lite_order_seq int not null default 0;
create table if not exists lite_orders(
  id text primary key,
  store_id text not null references stores(id),
  number int not null,
  idempotency_key text,
  customer_name text not null,
  customer_phone text not null,
  method text not null check (method in ('pickup','delivery')),
  address text not null default '',
  note text not null default '',
  items jsonb not null,
  total_paise bigint not null,
  status text not null default 'new' check (status in ('new','confirmed','delivered','cancelled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(store_id, number));
create unique index if not exists lite_orders_idem on lite_orders(store_id, idempotency_key) where idempotency_key is not null;
create index if not exists lite_orders_store on lite_orders(store_id, created_at desc);
