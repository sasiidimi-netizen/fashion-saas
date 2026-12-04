-- Custom pages and seller-editable navigation menus (Phase 4).
create table if not exists pages (
  id text primary key,
  store_id text not null references stores(id) on delete cascade,
  title text not null,
  handle text not null,
  body text not null default '',
  published boolean not null default true,
  sort int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (store_id, handle)
);
alter table stores add column if not exists menus jsonb; -- {header: [{label,url}], footer: [{label,url}]}, null = built-in links
