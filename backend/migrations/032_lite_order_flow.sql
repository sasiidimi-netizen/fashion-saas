-- Lite order flow: new > preparing > ready > (on_the_way) > delivered, cancelled any time before delivered. Counter sales (pos) allowed.
alter table lite_orders drop constraint if exists lite_orders_status_check;
update lite_orders set status='preparing' where status='confirmed';
alter table lite_orders add constraint lite_orders_status_check check (status in ('new','preparing','ready','on_the_way','delivered','cancelled'));
alter table lite_orders drop constraint if exists lite_orders_method_check;
alter table lite_orders add constraint lite_orders_method_check check (method in ('pickup','delivery','pos'));
