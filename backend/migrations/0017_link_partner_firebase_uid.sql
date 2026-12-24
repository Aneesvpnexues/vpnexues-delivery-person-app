-- Bind a verified Firebase phone identity to exactly one partner account.
-- Existing accounts remain linkable on their first successful Firebase OTP login.
ALTER TABLE partners ADD COLUMN firebase_uid text;

CREATE UNIQUE INDEX partners_firebase_uid_unique
    ON partners (firebase_uid)
    WHERE firebase_uid IS NOT NULL;
