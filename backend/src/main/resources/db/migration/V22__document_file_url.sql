-- V22: store a viewable document URL (Cloudinary or local file URL)
ALTER TABLE partner_documents
  ADD COLUMN IF NOT EXISTS file_url text;
