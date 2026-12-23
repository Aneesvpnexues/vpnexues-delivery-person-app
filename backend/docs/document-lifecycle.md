# Delivery partner document lifecycle

## Deployment and scope

The Dockerfile defaults to the Node runtime and the Render blueprint also starts Node. Java remains an alternate Docker target. Confirm the actual deployed target in the hosting console before rollout.

The current document row remains the partner's current record. Renewals are stored in `document_versions` until an ops reviewer approves them. Approval archives the previous current record, promotes the renewal, and records the review in the same transaction. Rejection retains the current record and the rejected version. Rejected initial submissions are archived before resubmission. Partner and document locks serialize conflicting operations.

Only expired licences may renew in this implementation. Early renewal, withdrawal of in-review documents, correction approval authority, order eligibility on expiry, retention, and notification schedules require team decisions. Existing order eligibility is unchanged. Correction requests create linked support tickets and do not change documents. Staff correction approval is not implemented pending the team's decision.

## API

All partner routes require the existing partner authentication.

- `GET /v1/documents` includes the current record and an optional `renewal` with status, expiry and rejection reason.
- Existing upload URL and submit routes remain in use. Submit accepts owned upload keys and a future `validUntil` for renewal. A pending submission returns 409. Verified records require support correction except for expired licence renewal.
- `GET /v1/documents/:id/files` returns owned file content as base64 with its content type.
- `POST /v1/documents/:id/correction` accepts `reason` and `description`, returns ticket `id` and `status`, and returns the existing open ticket on repeat.
- `DELETE /v1/documents/:id` returns 409.
- Ops staff can list `GET /v1/admin/document-versions`, inspect `GET /v1/admin/document-versions/:id/files` and review via `POST /v1/admin/document-versions/:id/review`. Node accepts verified or rejected and requires a reason for rejection. Java accepts approve or reject. Java file responses contain base64 content and content type.

## Rollout and rollback

Apply the additive migration for the deployed runtime in an approved change window after verifying the target and taking a backup. Node uses 0012 and Java uses V15. Do not apply both migration systems to the same database. Verify constraints, indexes, RLS and private storage access in QA first. Existing verified records remain in place.

The updated mobile uploader sends `If-None-Match: *` for direct storage uploads. Confirm the storage provider supports conditional PUT and permits that header in browser CORS where relevant. Older clients may need an update before the new signed upload contract works. Verify actual signed uploads against QA storage before deployment. Allow outstanding old upload URLs to expire before relying on immutable uploads.

Deploy the migration before the new API. Roll back application code only after checking compatibility with the new upload contract and pending renewals. Keep the additive tables and audit history. Do not drop versions or ticket links as a rollback step. Review pending renewals before reverting the review service.

## Verification limits

Local tests use disposable PostgreSQL and a loopback storage stub for TypeScript. Production and authenticated QA schema, storage policies and device workflows require separate verification. The optional TypeScript integration test runs with `npm run test:lifecycle` and requires `TEST_DOCUMENT_DATABASE_URL` pointing to a fresh, migrated, disposable loopback database named `vpn_test_*`.
