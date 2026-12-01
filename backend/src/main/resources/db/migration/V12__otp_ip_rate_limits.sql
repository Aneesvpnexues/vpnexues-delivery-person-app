-- Stores only a SHA-256 digest of the client address used for OTP start throttling.
CREATE TABLE otp_ip_rate_limits (
  ip_hash            text        PRIMARY KEY,
  window_started_at  timestamptz NOT NULL,
  request_count      integer     NOT NULL CHECK (request_count > 0),
  updated_at         timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE otp_ip_rate_limits ENABLE ROW LEVEL SECURITY;
