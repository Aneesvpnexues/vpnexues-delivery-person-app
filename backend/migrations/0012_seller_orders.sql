-- 0012 — Seller → Delivery Partner order ingestion
--
-- The partner `orders` table is the source of truth for delivery work. A
-- seller order arrives with a business key (`seller_order_id`) that is unique
-- per seller. The composite unique index makes the seller app's retries
-- idempotent: the second POST returns the original partner order.

ALTER TABLE orders ADD COLUMN IF NOT EXISTS seller_order_id text;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS seller_id text;

CREATE UNIQUE INDEX IF NOT EXISTS orders_seller_order_id_key
  ON orders (seller_id, seller_order_id)
  WHERE seller_id IS NOT NULL AND seller_order_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS orders_seller_idx
  ON orders (seller_id, created_at DESC)
  WHERE seller_id IS NOT NULL;
