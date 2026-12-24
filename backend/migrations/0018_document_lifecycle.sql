-- Immutable submission contents, with review metadata updated by authorized staff.
CREATE TABLE document_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  document_id uuid NOT NULL REFERENCES partner_documents(id),
  s3_keys text[] NOT NULL,
  number_masked text,
  valid_until date,
  status document_status NOT NULL,
  rejection_reason text,
  submitted_at timestamptz NOT NULL DEFAULT now(),
  reviewed_at timestamptz,
  reviewed_by text
);
CREATE UNIQUE INDEX document_versions_pending_idx ON document_versions(document_id) WHERE status = 'in_review';
ALTER TABLE document_versions ENABLE ROW LEVEL SECURITY;
ALTER TABLE support_tickets ADD COLUMN document_id uuid REFERENCES partner_documents(id);
CREATE UNIQUE INDEX support_document_open_idx ON support_tickets(document_id) WHERE document_id IS NOT NULL AND status IN ('open','waiting_on_partner');
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN
    REVOKE ALL ON document_versions FROM anon, authenticated;
  END IF;
END $$;
