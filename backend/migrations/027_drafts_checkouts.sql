-- Phase 5: abandoned checkouts (list only, no outreach) and seller-made draft orders.
create table if not exists checkouts (
  id text primary key,
  store_id text not null references stores(id) on delete cascade,
  phone text not null,
  name text not null default '',
  email text,
  items jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(store_id, phone)
);
create index if not exists checkouts_store on checkouts(store_id, updated_at desc);
create table if not exists draft_orders (
  id text primary key,
  store_id text not null references stores(id) on delete cascade,
  customer jsonb not null,
  address jsonb not null,
  items jsonb not null,
  payment_method text not null default 'cod' check (payment_method in ('cod','online')),
  note text not null default '',
  status text not null default 'open' check (status in ('open','completed')),
  order_id text references orders(id),
  created_at timestamptz not null default now()
);
create index if not exists drafts_store on draft_orders(store_id, status, created_at desc);
