-- Lite store setup: categories, delivery zones, opening hours, payment note, order types.
alter table stores add column if not exists lite_hours jsonb;
alter table stores add column if not exists lite_pay_note text not null default '';
alter table stores add column if not exists lite_pickup boolean not null default true;
alter table stores add column if not exists lite_delivery boolean not null default true;
alter table stores add column if not exists lite_tagline text not null default '';
alter table products add column if not exists lite_category_id text;
create table if not exists lite_categories(
  id text primary key, store_id text not null references stores(id), name text not null, position int not null default 0,
  created_at timestamptz not null default now(), unique(store_id, name));
create table if not exists lite_zones(
  id text primary key, store_id text not null references stores(id), name text not null, fee_paise int not null default 0,
  created_at timestamptz not null default now());
alter table lite_orders add column if not exists zone_name text not null default '';
alter table lite_orders add column if not exists delivery_fee_paise int not null default 0;
