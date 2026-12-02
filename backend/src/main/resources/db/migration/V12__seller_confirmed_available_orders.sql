-- V12 — Seller-confirmed available orders.
-- Adds a nullable seller_confirmed_at marker so Available Orders require EXPLICIT seller confirmation.
-- NOT every status='created' order is seller-confirmed. NULL = not seller-confirmed.
-- PREPARED ONLY. Do NOT execute against shared Supabase here; review + apply via your migration process.
-- No order_status change; no NOT NULL; no default; no seller identity added.
-- NOTE: this project also uses backend/migrations SQL set; keep 0012 + V12 in sync (same conventions).

ALTER TABLE orders
    ADD COLUMN IF NOT EXISTS seller_confirmed_at timestamptz;

COMMENT ON COLUMN orders.seller_confirmed_at IS
    'Seller confirmed the order; required for available-order retrieval. NULL = not seller-confirmed.';

-- Partial index for available-orders retrieval (seller-confirmed, unassigned, created).
CREATE INDEX IF NOT EXISTS orders_available_idx
    ON orders (hub_id, created_at DESC)
    WHERE partner_id IS NULL
      AND seller_confirmed_at IS NOT NULL
      AND status = 'created';
