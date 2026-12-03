-- 5.16 traffic/conversion: privacy-aware counting. No cookies, no IPs, no user
-- identifiers: just per-store event counts with accurate definitions.
create table store_events(
  id bigserial primary key,
  store_id text not null references stores(id),
  kind text not null check (kind in ('store_view','product_view','cart_start','checkout_start')),
  product_id text,
  at timestamptz not null default now());
create index on store_events(store_id, kind, at);
