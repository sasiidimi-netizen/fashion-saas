create table product_images(
  id text primary key, store_id text not null references stores(id), product_id text not null references products(id),
  provider text not null, public_id text not null, url text not null,
  width int, height int, bytes int, alt text not null default '', position int not null default 0,
  created_at timestamptz not null default now());
create index product_images_product on product_images(product_id, position);
