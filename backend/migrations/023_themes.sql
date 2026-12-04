-- Store themes: the seller picks a visual theme for the storefront; per-theme
-- token overrides live in src/themes.ts. Existing stores keep their current
-- look ('classic'); new stores default to the Dawn-style 'dawn'.
alter table stores add column theme_id text not null default 'dawn';
alter table stores add constraint stores_theme_id_check check (theme_id in ('dawn','sense','craft','classic'));
update stores set theme_id='classic';
