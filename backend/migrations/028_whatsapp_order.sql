-- Optional "Order on WhatsApp" button. Off by default so existing stores do not change.
alter table stores add column if not exists whatsapp_order_enabled boolean not null default false;
alter table stores add column if not exists whatsapp_number text not null default '';
