-- Platform roles: owner (full platform admin) and support (support/complaint tools only, no payment secrets).
alter table users add column if not exists platform_role text check (platform_role in ('owner','support'));
update users set platform_role='owner' where is_platform_admin and platform_role is null;

create table if not exists platform_settings(
  key text primary key,
  value jsonb not null,
  updated_at timestamptz not null default now());
