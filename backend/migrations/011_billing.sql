-- Platform subscription billing. Separate from the seller's customer-payment gateway.
-- Plans and entitlements are data, not code: the platform admin edits them without a redeploy.
create table plans(
  id text primary key,
  code text not null unique,
  name text not null,
  price_paise int not null default 0,          -- monthly
  entitlements jsonb not null default '{}',     -- {max_products, max_staff, analytics: "basic"|"full", ...}
  active boolean not null default true,
  sort int not null default 0,
  created_at timestamptz not null default now());

create table subscriptions(
  id text primary key,
  store_id text not null unique references stores(id),
  plan_id text not null references plans(id),
  scheduled_plan_id text references plans(id),  -- downgrade takes effect at renewal
  status text not null default 'active' check (status in ('active','grace','expired','cancelled')),
  started_at timestamptz not null default now(),
  renews_at timestamptz,                        -- null for the free plan (nothing to renew)
  grace_until timestamptz,
  cancelled_at timestamptz,
  cancel_reason text,
  created_at timestamptz not null default now());

create table billing_invoices(
  id text primary key,
  store_id text not null references stores(id),
  subscription_id text not null references subscriptions(id),
  kind text not null check (kind in ('charge','credit','proration')),
  amount_paise int not null,
  status text not null default 'pending' check (status in ('pending','paid','failed','void')),
  period_start timestamptz,
  period_end timestamptz,
  note text not null default '',
  created_at timestamptz not null default now(),
  paid_at timestamptz);
create index on billing_invoices(store_id, created_at desc);

alter table users add column if not exists is_platform_admin boolean not null default false;

insert into plans(id,code,name,price_paise,entitlements,sort) values
  ('plan_free','free','Free',0,'{"max_products":50,"max_staff":2,"analytics":"basic"}',0),
  ('plan_growth','growth','Growth',49900,'{"max_products":500,"max_staff":10,"analytics":"full"}',1),
  ('plan_scale','scale','Scale',99900,'{"max_products":10000,"max_staff":50,"analytics":"full"}',2)
on conflict (code) do nothing;

-- every existing store starts on the free plan
insert into subscriptions(id,store_id,plan_id,status)
select 'sub_'||s.id, s.id, 'plan_free', 'active' from stores s
on conflict (store_id) do nothing;
