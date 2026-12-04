-- Homepage sections engine (theme editor). NULL = derive from legacy fields
-- (hero_url/tagline/about/home_layout) so live stores render unchanged.
alter table stores add column if not exists sections jsonb;
