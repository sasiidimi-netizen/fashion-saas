create table if not exists device_tokens(
  token text primary key,
  store_id text not null,
  user_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists device_tokens_store on device_tokens(store_id);
