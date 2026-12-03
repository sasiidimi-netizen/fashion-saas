create table users(
  id text primary key, email text not null unique, password_hash text not null,
  name text not null default '', created_at timestamptz not null default now());
create table stores(
  id text primary key, slug text not null unique, name text not null,
  status text not null default 'draft' check (status in ('draft','published','suspended')),
  currency text not null default 'INR', created_by text not null references users(id),
  created_at timestamptz not null default now());
create table memberships(
  store_id text not null references stores(id), user_id text not null references users(id),
  role text not null check (role in ('owner','manager','staff')),
  primary key(store_id,user_id));
create table refresh_tokens(
  id text primary key, user_id text not null references users(id),
  token_hash text not null unique, expires_at timestamptz not null, revoked_at timestamptz);
create table audit_log(
  id bigserial primary key, store_id text, actor_id text, action text not null,
  entity text not null, entity_id text, detail jsonb not null default '{}', at timestamptz not null default now());
create index on audit_log(store_id, at);
