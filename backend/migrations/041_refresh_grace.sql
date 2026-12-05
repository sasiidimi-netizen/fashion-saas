alter table refresh_tokens add column if not exists rotated_at timestamptz;
