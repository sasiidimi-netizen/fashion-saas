-- Seller tapped "Share" in the app: the share checklist item clears on that action alone,
-- without waiting for the first storefront click or order.
alter table stores add column if not exists lite_shared_at timestamptz;
