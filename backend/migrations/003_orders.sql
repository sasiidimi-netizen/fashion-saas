alter table stores add column order_seq int not null default 0;
alter table stores add column shipping_flat_paise bigint not null default 0 check (shipping_flat_paise>=0);
alter table stores add column cod_enabled boolean not null default true;
alter table stores add column cod_fee_paise bigint not null default 0 check (cod_fee_paise>=0);
create table orders(
  id text primary key, store_id text not null references stores(id), number int not null,
  idempotency_key text not null,
  status text not null default 'new' check (status in ('new','confirmed','packed','shipped','delivered','cancelled')),
  payment_method text not null check (payment_method in ('cod','online')),
  payment_status text not null default 'pending' check (payment_status in ('pending','paid','failed','refunded')),
  customer_name text not null, customer_phone text not null, customer_email text,
  address jsonb not null,
  subtotal_paise bigint not null, shipping_paise bigint not null, fee_paise bigint not null, total_paise bigint not null,
  created_at timestamptz not null default now(),
  unique(store_id,number), unique(store_id,idempotency_key));
create table order_items(
  id bigserial primary key, order_id text not null references orders(id), store_id text not null,
  variant_id text not null references variants(id), title text not null, sku text not null,
  size text not null, colour text not null, unit_price_paise bigint not null, qty int not null check (qty>0));
create table order_events(
  id bigserial primary key, order_id text not null references orders(id), store_id text not null,
  from_status text, to_status text not null, actor_id text, at timestamptz not null default now());
