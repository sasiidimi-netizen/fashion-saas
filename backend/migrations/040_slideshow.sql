alter table stores add column if not exists lite_slides jsonb not null default '[]'::jsonb;
alter table stores add column if not exists lite_slideshow boolean not null default false;
