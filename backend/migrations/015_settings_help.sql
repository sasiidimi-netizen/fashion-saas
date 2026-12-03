-- 5.19 Settings and help: tax/invoice config, custom domains, help articles, support tickets.

alter table refresh_tokens add column if not exists created_at timestamptz not null default now();

-- Tax/invoice configuration (stores table already carries checkout + shipping columns).
alter table stores add column if not exists gstin text;
alter table stores add column if not exists invoice_prefix text not null default 'INV';
alter table stores add column if not exists tax_pct numeric(5,2) not null default 0 check (tax_pct >= 0 and tax_pct <= 100);

-- Custom domains. Verification needs a live DNS provider, so rows stay pending until the
-- platform verifies them out of band (provider-blocked in test mode).
create table if not exists store_domains(
  id text primary key,
  store_id text not null references stores(id) on delete cascade,
  domain text not null unique,
  status text not null default 'pending' check (status in ('pending','verified','failed')),
  note text not null default '',
  created_at timestamptz not null default now()
);
create index if not exists store_domains_store on store_domains(store_id);

-- Help articles: seeded, searchable by title/body/tags.
create table if not exists help_articles(
  id text primary key,
  title text not null,
  body text not null,
  tags text[] not null default '{}',
  sort int not null default 0
);

insert into help_articles(id, title, body, tags, sort) values
('add-product', 'Add your first product', 'Open the Products tab and tap New product. Give it a title, a price and at least one clear photo. Add sizes and colours as variants, each with its own stock count. Set the product to Active so shoppers can see it.', '{products,catalog,getting started}', 10),
('variants-stock', 'Sizes, colours and stock', 'Each size and colour combination is a variant with its own stock. When stock reaches zero the variant shows as sold out on your storefront. Update stock from the product page whenever new inventory arrives.', '{products,stock,inventory}', 20),
('orders-flow', 'How orders move', 'A new order starts as New. Confirm it, pack it, then mark it Shipped with the courier name and tracking number. After delivery, mark it Delivered. For cash on delivery, collect the amount on delivery and mark it Paid.', '{orders,shipping,cod}', 30),
('payments-cod', 'Payments: COD and online', 'Cash on delivery works out of the box. Online payments run in test mode until a payment gateway is connected; ask support when you are ready to take live UPI or card payments.', '{payments,cod,upi}', 40),
('returns', 'Handle returns and exchanges', 'Customers can request a return or exchange from the link in their order. You approve or reject it from Returns and exchanges in the More tab. Approved refunds go back through the original payment method.', '{returns,exchanges,refunds}', 50),
('discounts', 'Create a discount code', 'From More, open Discounts and tap New discount. Percent codes take a share off, fixed codes take a flat amount off, and free shipping removes the delivery fee. You can limit how many times a code can be used.', '{discounts,coupons,offers}', 60),
('storefront-branding', 'Make the storefront yours', 'Open More, then Storefront. Add your logo, a hero photo, your brand colour, tagline and contact details. Your public store page updates immediately.', '{branding,storefront,design}', 70),
('team-roles', 'Invite your team', 'From More, open Team. Invite people by email and choose a role: managers run the catalogue and orders, staff can view orders and upload photos. Only the owner can change billing or remove managers.', '{team,staff,roles}', 80),
('subscription', 'Plans and billing', 'Your plan controls product and staff limits. Open More, then Subscription to see your current plan, renewal date and invoices. Upgrades are prorated; downgrades apply at the next renewal.', '{billing,subscription,plan}', 90),
('notifications', 'Order and stock alerts', 'The bell on Home shows new orders, payments, low stock and return updates. Each team member can turn alert kinds on or off from Notifications, Alert preferences.', '{notifications,alerts}', 100),
('data-export', 'Export your data', 'The store owner can download a full copy of the store data (products, orders, customers) from Settings, Privacy and data export. Customer data can also be anonymised on request.', '{privacy,export,data}', 110),
('support', 'Get help from support', 'Search these articles first. If you still need help, create a ticket from Help. For a problem with a specific order payment or delivery, use Report a problem so the order is attached automatically.', '{support,help}', 120)
on conflict (id) do nothing;

-- Support tickets with message threads and attachments.
create table if not exists support_tickets(
  id text primary key,
  store_id text not null references stores(id) on delete cascade,
  user_id text not null references users(id),
  subject text not null,
  category text not null default 'general' check (category in ('general','payment','shipping','other')),
  status text not null default 'open' check (status in ('open','in_progress','resolved','closed')),
  order_id text references orders(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists support_tickets_store on support_tickets(store_id, created_at desc);

create table if not exists ticket_messages(
  id text primary key,
  ticket_id text not null references support_tickets(id) on delete cascade,
  author_id text references users(id),
  author_kind text not null default 'seller' check (author_kind in ('seller','platform')),
  body text not null,
  attachments jsonb not null default '[]',
  created_at timestamptz not null default now()
);
create index if not exists ticket_messages_ticket on ticket_messages(ticket_id, created_at);
