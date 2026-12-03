-- Store setup wizard fields (spec: 8-step wizard with save-and-continue-later).
alter table stores add column if not exists business_category text not null default '';
alter table stores add column if not exists operating_model text not null default '';
alter table stores add column if not exists pickup_address jsonb;
alter table stores add column if not exists pickup_confirmed boolean not null default false;
alter table stores add column if not exists wizard_progress int not null default 0;
