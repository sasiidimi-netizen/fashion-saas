alter table products add column if not exists lite_stock integer check (lite_stock is null or lite_stock >= 0);
alter table stores add column if not exists lite_paused boolean not null default false;
alter table stores add column if not exists lite_notify boolean not null default true;
