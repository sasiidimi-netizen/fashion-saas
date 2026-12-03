create table coupons(
  id text primary key, store_id text not null references stores(id), code text not null,
  kind text not null check (kind in ('percent','fixed','free_shipping')),
  value bigint not null default 0 check (value>=0),
  max_discount_paise bigint check (max_discount_paise is null or max_discount_paise>0),
  min_order_paise bigint not null default 0 check (min_order_paise>=0),
  starts_at timestamptz, ends_at timestamptz,
  per_customer_limit int check (per_customer_limit is null or per_customer_limit>0),
  total_cap int check (total_cap is null or total_cap>0),
  redeemed int not null default 0 check (redeemed>=0),
  product_ids text[] not null default '{}', category_ids text[] not null default '{}',
  auto_apply boolean not null default false, active boolean not null default true,
  created_at timestamptz not null default now(),
  check (kind<>'percent' or value between 1 and 100), check (kind<>'fixed' or value>0),
  unique(store_id,code));
create table coupon_redemptions(
  id bigserial primary key, coupon_id text not null references coupons(id), store_id text not null,
  order_id text not null unique references orders(id), customer_phone text not null,
  amount_paise bigint not null, at timestamptz not null default now());
create index on coupon_redemptions(coupon_id, customer_phone);
alter table orders add column discount_paise bigint not null default 0 check (discount_paise>=0);
alter table orders add column coupon_code text;
