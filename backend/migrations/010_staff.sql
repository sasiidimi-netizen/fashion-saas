alter table users add column if not exists phone text;
alter table users add column if not exists last_login_at timestamptz;
alter table refresh_tokens add column if not exists created_at timestamptz not null default now();

create table staff_invites(
  id text primary key,
  store_id text not null references stores(id),
  contact text not null,                 -- email (lowercased) or phone (digits only)
  contact_type text not null check (contact_type in ('email','phone')),
  role text not null check (role in ('manager','staff')),
  token_hash text not null unique,
  status text not null default 'pending' check (status in ('pending','accepted','revoked','expired')),
  invited_by text not null references users(id),
  accepted_by text references users(id),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  accepted_at timestamptz);
-- one open invite per contact per store
create unique index staff_invites_open on staff_invites(store_id, contact) where status='pending';
create index on staff_invites(store_id, status);
