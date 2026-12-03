-- 5.5/5.6 catalogue depth: merchandising, pricing history, fashion attributes, richer variants.

-- C. Pricing: sale window, private cost price, and preserved price history for promotion disclosures.
alter table products add column short_description text not null default '';
alter table products add column compare_at_start timestamptz;
alter table products add column compare_at_end timestamptz;
alter table products add column cost_price_paise bigint check (cost_price_paise is null or cost_price_paise>=0);

create table product_price_history(
  id bigserial primary key,
  store_id text not null references stores(id),
  product_id text not null references products(id),
  price_paise bigint not null,
  compare_at_paise bigint,
  changed_by text,
  changed_at timestamptz not null default now());
create index on product_price_history(product_id, changed_at desc);

-- A/F. Identity and merchandising.
alter table products add column brand text not null default '';
alter table products add column tags text[] not null default '{}';
alter table products add column featured boolean not null default false;
alter table products add column seo_title text not null default '';
alter table products add column seo_description text not null default '';
alter table products add column publish_at timestamptz;
alter table products add column unpublish_at timestamptz;

-- E. Fashion details, optional per product; custom labels live in attributes.
alter table products add column fit text not null default '';
alter table products add column fabric text not null default '';
alter table products add column care text not null default '';
alter table products add column attributes jsonb not null default '{}';

-- F. Manual related products (no AI recommendations).
create table related_products(
  store_id text not null references stores(id),
  product_id text not null references products(id),
  related_id text not null references products(id),
  position int not null default 0,
  primary key (product_id, related_id));

-- 5.6 variant manager depth.
alter table variants add column barcode text not null default '';
alter table variants add column low_stock_threshold int not null default 5 check (low_stock_threshold>=0);
alter table variants add column weight_g int check (weight_g is null or weight_g>=0);
alter table variants add column image_id text;
