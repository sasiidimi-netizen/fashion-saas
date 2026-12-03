alter table stores add column tagline text not null default '' check (length(tagline)<=140);
alter table stores add column brand_color text check (brand_color is null or brand_color ~ '^#[0-9A-Fa-f]{6}$');
alter table stores add column hero_url text, add column hero_public_id text, add column logo_url text, add column logo_public_id text;
alter table stores add column contact_phone text not null default '', add column contact_email text not null default '', add column instagram text not null default '', add column address text not null default '';
alter table stores add column policy_shipping text not null default '', add column policy_returns text not null default '', add column policy_privacy text not null default '', add column policy_terms text not null default '';
alter table stores add column size_guide jsonb not null default '[]'::jsonb;
