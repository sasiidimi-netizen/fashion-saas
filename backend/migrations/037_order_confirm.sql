alter table lite_orders add column if not exists confirm_token text;
alter table lite_orders add column if not exists confirmed_by text;
alter table lite_orders add column if not exists confirmed_at timestamptz;
alter table lite_orders add column if not exists cancel_reason text not null default '';
alter table lite_orders add column if not exists cancelled_by text;
create unique index if not exists lite_orders_confirm_token on lite_orders(confirm_token) where confirm_token is not null;
