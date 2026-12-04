-- Product reviews (Phase 5): public submissions are moderated before they show.
create table if not exists reviews (
  id text primary key,
  store_id text not null references stores(id) on delete cascade,
  product_id text not null references products(id) on delete cascade,
  author text not null,
  rating int not null check (rating between 1 and 5),
  body text not null default '',
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  created_at timestamptz not null default now()
);
create index if not exists reviews_product on reviews(product_id, status);
create index if not exists reviews_store on reviews(store_id, status);
