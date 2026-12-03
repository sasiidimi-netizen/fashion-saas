-- 5.13: coupons can be restricted to collections too (not just products/categories).
alter table coupons add column collection_ids text[] not null default '{}';
