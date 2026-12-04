alter table products add column if not exists lite_colors jsonb not null default '[]';
alter table stores add column if not exists lite_about text not null default '';
