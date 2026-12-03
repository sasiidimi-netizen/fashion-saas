-- Store paused state (5.9), homepage section order (5.9/6.1), seller PIN serviceability (6.3),
-- complaint SLA fields on support tickets (7.4).
alter table stores drop constraint stores_status_check;
alter table stores add constraint stores_status_check check (status in ('draft','published','paused','suspended'));

alter table stores add column if not exists home_layout jsonb not null default '["hero","categories","new_arrivals","about"]';
alter table stores add column if not exists serviceable_pincodes text[] not null default '{}';

alter table support_tickets add column if not exists priority text not null default 'normal' check (priority in ('low','normal','high','urgent'));
alter table support_tickets add column if not exists assigned_to text;
alter table support_tickets add column if not exists acknowledged_at timestamptz;
alter table support_tickets add column if not exists resolved_at timestamptz;
