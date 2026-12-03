-- 5.9: optional store announcement banner shown on every storefront page.
alter table stores add column announcement text not null default '';
