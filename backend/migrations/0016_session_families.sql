-- Give each pre-existing session an independent family. New refresh rotations
-- retain their family's ID so logout/reuse revokes only that device session.
ALTER TABLE sessions ADD COLUMN family_id uuid;

UPDATE sessions SET family_id = id WHERE family_id IS NULL;

ALTER TABLE sessions ALTER COLUMN family_id SET NOT NULL;

CREATE INDEX sessions_family_idx ON sessions (family_id) WHERE revoked_at IS NULL;
