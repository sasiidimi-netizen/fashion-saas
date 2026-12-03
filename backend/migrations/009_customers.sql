create table customer_notes(
  id bigserial primary key, store_id text not null references stores(id), phone text not null, note text not null check (length(note) between 1 and 1000),
  actor_id text, at timestamptz not null default now());
create index on customer_notes(store_id, phone);
-- Marketing opt-in is separate from order messages and is off until the customer says yes.
create table customer_marketing(
  store_id text not null references stores(id), phone text not null, opted_in boolean not null default false, source text not null default 'seller', updated_at timestamptz not null default now(),
  primary key(store_id, phone));
alter table orders add column anonymised_at timestamptz;
