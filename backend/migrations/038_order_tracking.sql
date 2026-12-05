alter table lite_orders drop constraint if exists lite_orders_status_check;
alter table lite_orders add constraint lite_orders_status_check check (status in ('new','preparing','ready','on_the_way','delivered','cancelled','returned'));
alter table lite_orders add column if not exists shipped_at timestamptz;
alter table lite_orders add column if not exists delivered_at timestamptz;
alter table lite_orders add column if not exists returned_at timestamptz;
alter table lite_orders add column if not exists courier text not null default '';
alter table lite_orders add column if not exists tracking text not null default '';
