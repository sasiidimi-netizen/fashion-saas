-- In-app notifications, per-member preferences, and the customer-message log.
create table notifications(
  id bigserial primary key,
  store_id text not null references stores(id),
  user_id text not null references users(id),
  kind text not null,
  title text not null,
  body text not null default '',
  entity text, entity_id text,
  read_at timestamptz,
  created_at timestamptz not null default now());
create index on notifications(user_id, read_at) where read_at is null;
create index on notifications(store_id, id desc);

create table notification_prefs(
  user_id text not null references users(id),
  store_id text not null references stores(id),
  prefs jsonb not null default '{}',          -- {kind: false} disables; default is on
  primary key(user_id, store_id));

-- What would be sent to customers (email/SMS/WhatsApp are provider-blocked on the free tier);
-- every row records the template, the consent basis and the outcome.
create table customer_messages(
  id text primary key,
  store_id text not null references stores(id),
  customer_phone text not null,
  kind text not null,
  body text not null,
  channel text not null default 'sms',
  status text not null check (status in ('queued','test','blocked_no_consent')),
  created_at timestamptz not null default now());
create index on customer_messages(store_id, created_at desc);
