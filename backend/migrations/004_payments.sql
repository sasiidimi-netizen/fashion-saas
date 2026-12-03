create table payments(
  id text primary key, store_id text not null references stores(id), order_id text not null references orders(id),
  provider text not null, provider_ref text not null unique,
  amount_paise bigint not null check (amount_paise>0), refunded_paise bigint not null default 0 check (refunded_paise>=0),
  status text not null default 'created' check (status in ('created','paid','failed')),
  created_at timestamptz not null default now(), paid_at timestamptz);
create index payments_order on payments(order_id);
create table webhook_events(
  provider text not null, event_id text not null, type text not null, received_at timestamptz not null default now(),
  primary key(provider,event_id));
create table refunds(
  id text primary key, store_id text not null, payment_id text not null references payments(id),
  amount_paise bigint not null check (amount_paise>0), provider_ref text not null, reason text not null default '',
  actor_id text, created_at timestamptz not null default now());
