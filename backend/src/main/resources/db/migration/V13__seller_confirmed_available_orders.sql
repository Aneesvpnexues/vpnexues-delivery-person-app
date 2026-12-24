-- V13 — Seller-confirmed available orders.
-- V12 is already applied in local Flyway databases for OTP IP rate limiting.
-- Keep this additive: unconfirmed and existing assigned orders are unchanged.

ALTER TABLE orders
    ADD COLUMN IF NOT EXISTS seller_confirmed_at timestamptz;

COMMENT ON COLUMN orders.seller_confirmed_at IS
    'Seller confirmed the order; required for available-order retrieval. NULL = not seller-confirmed.';

CREATE INDEX IF NOT EXISTS orders_available_idx
    ON orders (hub_id, created_at DESC)
    WHERE partner_id IS NULL
      AND seller_confirmed_at IS NOT NULL
      AND status = 'created';
