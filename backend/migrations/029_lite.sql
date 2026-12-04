-- Lite plan: a simple "catalogue + order on WhatsApp" store. Plan flag only; existing stores stay as they are.
alter table stores add column if not exists lite boolean not null default false;
alter table products add column if not exists sold_out boolean not null default false;
alter table products add column if not exists lite_options jsonb not null default '[]';
insert into plans(id,code,name,price_paise,entitlements,sort) values
  ('plan_lite','lite','Lite',5900,'{"max_products":50,"max_staff":0,"analytics":"basic","lite":true}',-1)
on conflict (code) do nothing;
create table if not exists lite_payments(
  id text primary key,
  store_id text not null references stores(id),
  upi_ref text not null,
  amount_paise int not null,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  note text not null default '',
  created_at timestamptz not null default now(),
  decided_at timestamptz,
  decided_by text);
create index if not exists lite_payments_store on lite_payments(store_id, created_at desc);
create index if not exists lite_payments_status on lite_payments(status, created_at);
create table if not exists lite_clicks(
  store_id text not null references stores(id),
  product_id text not null,
  day date not null default current_date,
  n int not null default 0,
  primary key(store_id, product_id, day));
