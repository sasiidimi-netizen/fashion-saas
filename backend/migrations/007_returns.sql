alter table stores add column returns_enabled boolean not null default true;
alter table stores add column exchanges_enabled boolean not null default true;
alter table stores add column return_days int not null default 7 check (return_days between 0 and 90);
alter table stores add column return_conditions text not null default '';
alter table stores add column non_returnable_note text not null default '';
alter table stores add column return_shipping text not null default 'customer' check (return_shipping in ('customer','seller'));
alter table products add column returnable boolean not null default true;
alter table stock_ledger drop constraint stock_ledger_reason_check;
alter table stock_ledger add constraint stock_ledger_reason_check check (reason in ('initial','restock','sale','return','damage','correction','import','exchange'));
create table returns(
  id text primary key, store_id text not null references stores(id), order_id text not null references orders(id), number int not null,
  kind text not null check (kind in ('return','exchange')),
  status text not null default 'requested' check (status in ('requested','approved','rejected','received','inspected','refund_pending','refunded','exchange_processing','completed','cancelled')),
  reason text not null, description text not null default '', restock boolean not null default true,
  refund_paise bigint not null default 0, refund_method text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique(store_id,number));
create index on returns(order_id);
create table return_items(
  id bigserial primary key, return_id text not null references returns(id), order_item_id bigint not null references order_items(id),
  qty int not null check (qty>0), exchange_variant_id text references variants(id));
create table return_events(
  id bigserial primary key, return_id text not null references returns(id), store_id text not null,
  from_status text, to_status text not null, actor_type text not null check (actor_type in ('customer','seller','system')), actor_id text, note text not null default '',
  at timestamptz not null default now());
