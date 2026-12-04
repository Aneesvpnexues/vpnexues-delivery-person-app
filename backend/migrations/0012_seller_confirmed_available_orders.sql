-- Historical owner-applied SQL lineage (separate from Java/Flyway versions).
-- Adds an explicit seller-confirmation marker for the Available Orders API.
-- PREPARED ONLY: do not apply to shared Supabase without owner review of its history.

ALTER TABLE orders
    ADD COLUMN IF NOT EXISTS seller_confirmed_at timestamptz;

COMMENT ON COLUMN orders.seller_confirmed_at IS
    'Seller confirmed the order; required for available-order retrieval. NULL = not seller-confirmed.';

CREATE INDEX IF NOT EXISTS orders_available_idx
    ON orders (hub_id, created_at DESC)
    WHERE partner_id IS NULL
      AND seller_confirmed_at IS NOT NULL
      AND status = 'created';
