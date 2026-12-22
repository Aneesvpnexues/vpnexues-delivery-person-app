# Backend bug report for Anjith

Scope: the Spring backend under `backend/src/main/java` and the TypeScript
backend under `backend/src`, plus the SQL migrations. This report is read-only
work: no backend file was changed.

Status legend:

- **Confirmed (source)** – reproducible from the repository source alone.
- **Suspected (runtime)** – the source is a risk, but the deployed behaviour
  must be checked at runtime before calling it a production bug.

The deployed central backend can differ from this repository. Nothing below is
claimed as a confirmed production vulnerability unless it is marked
Confirmed (source).

---

## 1. JWT signing secret is reused as the bank-account encryption key

- **Severity:** High
- **Implementation:** Spring
- **Endpoint:** n/a (key derivation used by `POST /v1/payout-methods`)
- **File / line:** `backend/src/main/java/com/vpnexues/partner/common/Crypto.java:21-27`
  (key derived from `props.jwtSecret()`); `backend/src/main/java/com/vpnexues/partner/config/AppProperties.java:7`
- **Expected behaviour:** the AES-256-GCM key protecting stored bank account
  numbers is independent of the JWT signing key, so rotating or leaking one
  does not compromise the other.
- **Actual behaviour:** the data key is `SHA-256(jwtSecret)`. Anyone who can
  read or forge with the JWT secret can decrypt bank account numbers, and
  rotating the JWT secret makes every stored account number undecryptable.
- **Evidence:** `Crypto` constructor hashes `props.jwtSecret()` into the
  `SecretKeySpec`; `JwtService` signs access tokens with the same property.
- **Recommended fix:** introduce a dedicated `APP_DATA_ENCRYPTION_KEY`
  (32+ random bytes), keep the old key available for decryption, re-encrypt
  existing rows in a background migration, then retire the old key. This
  requires a migration and rotation plan, not just a code change.
- **Status:** Confirmed (source).

## 2. Development JWT secret is accepted when configuration is missing

- **Severity:** High
- **Implementation:** Spring
- **Endpoint:** all authenticated endpoints
- **File / line:** `backend/src/main/resources/application.yml:34`;
  `backend/src/main/java/com/vpnexues/partner/security/JwtService.java:18-26`
- **Expected behaviour:** a production start fails fast when no strong
  `APP_JWT_SECRET` is supplied.
- **Actual behaviour:** the configuration falls back to a hard-coded
  development default. `JwtService` silently SHA-256s any secret shorter than
  32 bytes, so a weak or default value still boots and signs tokens.
- **Evidence:** `${APP_JWT_SECRET:...}` default in `application.yml`; the
  length check in `JwtService` hashes instead of rejecting. The TypeScript
  config refuses the development default in production
  (`backend/src/config.ts:69-78`).
- **Recommended fix:** remove the default (or restrict it to the `local`
  profile) and reject secrets below 32 bytes in non-local profiles at startup.
- **Status:** Confirmed (source).

## 3. Misleading error when a partner has no hub

- **Severity:** Medium
- **Implementation:** Spring
- **Endpoint:** `PUT /v1/me/zone/radius`
- **File / line:** `backend/src/main/java/com/vpnexues/partner/service/PartnerService.java:139-148`
- **Expected behaviour:** a partner without an assigned hub is told that a hub
  assignment is required.
- **Actual behaviour:** the `UPDATE ... FROM hubs h WHERE h.id = p.hub_id`
  matches zero rows when `hub_id` is NULL, and the response is
  `RADIUS_NOT_ALLOWED: "This radius is not available for your hub"`, which
  implies a hub exists.
- **Evidence:** `n == 0` is mapped to the radius message with no separate
  missing-hub check.
- **Recommended fix:** read the partner's hub first; return a distinct
  `HUB_REQUIRED` error when it is null, and only use `RADIUS_NOT_ALLOWED` when
  the hub exists but the radius is not in `allowed_radii_km`.
- **Status:** Confirmed (source).

## 4. Change-hub request does not validate that hubId is a UUID

- **Severity:** Medium
- **Implementation:** Spring
- **Endpoint:** `POST /v1/me/zone/change-request`
- **File / line:** `backend/src/main/java/com/vpnexues/partner/web/dto/Dtos.java:73`
  (`String hubId`); `backend/src/main/java/com/vpnexues/partner/service/PartnerService.java:151-162`
- **Expected behaviour:** a malformed hub id is rejected with `400` and a
  clear message.
- **Actual behaviour:** `hubId` is an unvalidated `String` passed straight to
  SQL against a `uuid` column. A non-UUID value produces a database error,
  which `ApiErrorHandler` maps to `503 DATABASE_UNAVAILABLE`, instead of a
  validation error.
- **Evidence:** other endpoints convert ids with a `uuid(...)` helper; this
  path does not. The TypeScript route already validates it
  (`z.uuid().optional()`, `backend/src/modules/partner.ts:101`).
- **Recommended fix:** parse/validate with the shared UUID helper (or bind a
  `UUID` type) before the query.
- **Status:** Confirmed (source).

## 5. Rate limiter trusts X-Forwarded-For and counts in memory

- **Severity:** Medium
- **Implementation:** Spring
- **Endpoint:** `POST /v1/auth/**`
- **File / line:** `backend/src/main/java/com/vpnexues/partner/security/AuthRateLimitFilter.java:22`
  (in-memory `ConcurrentHashMap`), `:51-55` (`X-Forwarded-For` parsing)
- **Expected behaviour:** the client identity cannot be spoofed, and the limit
  holds across every backend instance.
- **Actual behaviour:** the first `X-Forwarded-For` value is trusted with no
  check that the request came from a trusted proxy, so a client can rotate the
  header to bypass the limit. Counters live in one JVM, so N replicas allow N
  times the configured attempts.
- **Evidence:** `clientIp()` returns the header value unconditionally; the
  window map is per-process.
- **Recommended fix:** only trust forwarded headers from configured proxy
  addresses (Spring `ForwardedHeaderFilter` / `server.forward-headers-strategy`
  with a trusted-proxy list), and move counters to a shared store (Redis or the
  database) for multi-instance deployments.
- **Status:** Confirmed (source) for the code; deployment topology (single vs
  multiple instances, direct reachability) needs runtime confirmation.

## 6. Payout idempotency check races with the insert

- **Severity:** High
- **Implementation:** Spring
- **Endpoint:** `POST /v1/payouts/instant`
- **File / line:** `backend/src/main/java/com/vpnexues/partner/service/MoneyService.java:187-190`
  (pre-check outside the transaction), `:206-208` (insert)
- **Expected behaviour:** two concurrent requests with the same
  `Idempotency-Key` return the same payout.
- **Actual behaviour:** the existing-payout lookup happens before
  `db.inTx`. Two concurrent requests can both find nothing and both enter the
  transaction. The unique constraint on `payouts.idempotency_key`
  (`backend/migrations/0007_wallet_and_payouts.sql:14`,
  `backend/src/main/resources/db/migration/V7__wallet_and_payouts.sql:14`) then
  makes the second insert fail; Spring's `ApiErrorHandler` maps that
  `DataIntegrityViolationException` to `409 ALREADY_EXISTS` (the app then shows
  "A record with these details already exists") instead of returning the first
  payout. The client sees a failure even though a payout exists.
- **Evidence:** the lookup and the insert are not in the same transaction, and
  no `ON CONFLICT (idempotency_key) DO NOTHING/NOTHING RETURNING` handling is
  present.
- **Recommended fix:** move the lookup inside the transaction (or use
  `INSERT ... ON CONFLICT (idempotency_key) DO NOTHING RETURNING *`, then select
  the existing row when no row is returned), and serialise on the partner row
  before checking.
- **Status:** Confirmed (source) for the race; production impact depends on
  client retry behaviour.

## 7. Password-reset contract differs between backends and the app

- **Severity:** Medium
- **Implementation:** Spring and TypeScript
- **Endpoint:** `POST /v1/auth/password/reset/*`
- **File / line:** `backend/src/main/java/com/vpnexues/partner/web/AuthController.java:40-43`
  (Firebase reset only); `backend/src/modules/auth.ts:167-182`
  (`/start` and `/verify`); `mobile/lib/state/app_state.dart:483-504`
- **Expected behaviour:** one contract that all deployed backends and the app
  agree on.
- **Actual behaviour:** the Spring backend exposes only
  `/password/reset/firebase` with `{idToken, phone, password}`. The TypeScript
  backend exposes `/password/reset/start` and `/password/reset/verify`. The app
  calls `/start` and `/verify` from the reset screen, so against the Spring
  backend those calls 404 (or are rejected). `SecurityConfig.java:51` permits
  the whole `/password/reset/**` tree, which hides the mismatch until runtime.
- **Evidence:** the route lists above.
- **Recommended fix:** decide on one flow. Either add the OTP start/verify
  endpoints to Spring, or move the app to the Firebase reset flow. Keep the
  request/response shapes identical in both backends.
- **Status:** Confirmed (source) for the route mismatch.

## 8. Phone normalization assumes +91 for bare 10-digit numbers

- **Severity:** Medium
- **Implementation:** Spring and TypeScript
- **Endpoint:** login, signup, OTP and reset endpoints
- **File / line:** `backend/src/main/java/com/vpnexues/partner/service/AuthService.java:50-63`;
  `backend/src/modules/auth.ts:12-17`
- **Expected behaviour:** the country is taken from an explicit country code;
  an ambiguous local number is rejected.
- **Actual behaviour:** both backends turn a bare `[6-9]\d{9}` number into
  `+91...`. A user of another country who types 10 digits is silently mapped to
  India. The TypeScript schema also rewrites any `+91`/`91`/`0` prefix.
- **Evidence:** the `phone.matches("^[6-9]\\d{9}$")` branch in Java and the
  `phoneSchema` transform in TypeScript.
- **Recommended fix:** require E.164 (or a country code supplied separately),
  and only apply the India shortcut when an explicit India selection was made.
- **Status:** Confirmed (source).

## 9. Emergency-contact phone validation is inconsistent

- **Severity:** Low
- **Implementation:** Spring and TypeScript
- **Endpoint:** `POST /v1/emergency-contacts`
- **File / line:** `backend/src/main/java/com/vpnexues/partner/service/EngagementService.java:135-140`;
  `backend/src/modules/engagement.ts:113`
- **Expected behaviour:** the same rule in both backends, rejecting numbers
  that cannot be dialled.
- **Actual behaviour:** Java only strips non-digits and checks length >= 10,
  so `+0000000000` or an 11-digit local number is accepted. TypeScript uses the
  India-only `phoneSchema`, so a valid non-Indian emergency contact is
  rejected.
- **Evidence:** the two implementations above.
- **Recommended fix:** share one E.164 validator and apply the same rule in
  both backends.
- **Status:** Confirmed (source).

## 10. Document submission does not verify the uploaded object exists

- **Severity:** Medium
- **Implementation:** Spring
- **Endpoint:** `POST /v1/documents/{type}/submit`
- **File / line:** `backend/src/main/java/com/vpnexues/partner/service/DocumentService.java:82-118`
  (only a key-prefix check); `backend/src/main/java/com/vpnexues/partner/service/StorageService.java:43-53`
- **Expected behaviour:** submit fails if the referenced object was never
  stored.
- **Actual behaviour:** any key that starts with
  `partners/{partnerId}/documents/{type}/` is accepted, even if no bytes were
  uploaded (or the upload failed). The row is marked `in_review` with a
  dangling key, so reviewers get a broken document.
- **Evidence:** the prefix check at line 89; no storage existence check before
  the insert.
- **Recommended fix:** verify the object exists in storage (and optionally its
  size/content type) before inserting the document row.
- **Status:** Confirmed (source).

## 11. Duplicate payout methods can be created

- **Severity:** Low
- **Implementation:** Spring
- **Endpoint:** `POST /v1/payout-methods`
- **File / line:** `backend/src/main/java/com/vpnexues/partner/service/MoneyService.java:44-90`;
  `backend/migrations/0005_payout_methods.sql:31`
- **Expected behaviour:** the same bank account or UPI id cannot be added
  twice for one partner.
- **Actual behaviour:** the only uniqueness rule is one primary method. Adding
  the same account number or UPI VPA again inserts another row; the app then
  shows duplicates and the payout chooser can pick either.
- **Evidence:** no unique index on `(partner_id, upi_vpa)` or an account
  fingerprint; the insert is unconditional.
- **Recommended fix:** add a unique index on the account fingerprint / UPI VPA
  per partner (where `deleted_at IS NULL`) and return a clear conflict error.
- **Status:** Confirmed (source).

## 12. Supabase `delivery_order_requests` access and RLS

- **Severity:** High
- **Implementation:** mobile client + Supabase (not the Spring/TS API)
- **Endpoint:** Supabase Realtime / REST on `delivery_order_requests`
- **File / line:** `mobile/lib/core/delivery_order_listener.dart:113-174`
- **Expected behaviour:** a partner can only read pending requests and can only
  claim one for themselves, enforced by RLS.
- **Actual behaviour:** the app uses the Supabase anon key to select pending
  rows and to `update` `assigned_partner_id` directly. Migration
  `backend/migrations/0010_lock_down_public_api.sql` enables RLS on every
  public table and revokes anon/authenticated access. If
  `delivery_order_requests` lives in `public` with RLS and no narrow policy,
  the listener silently fails (its errors are swallowed into debug logs). If it
  has a permissive policy instead, any holder of the anon key can claim or
  mutate orders.
- **Evidence:** the direct client queries/updates; migration 0010; the
  `catch` blocks that only `debugPrint`.
- **Recommended fix:** move claiming to an authenticated backend endpoint, or
  add an RLS policy that pins `assigned_partner_id` to `auth.uid()` and allows
  only pending reads. Verify the actual policies in the Supabase project.
- **Status:** Suspected (runtime) – the table's real policies are not in this
  repository.

## 13. Deployed My Zone returns HTTP 403

- **Severity:** High (blocks a core screen)
- **Implementation:** deployment / gateway (Spring endpoints are
  `GET /v1/me/zone`, `PUT /v1/me/zone/radius` and `GET /v1/me`)
- **Endpoint:** `PUT /v1/me/zone/radius` (observed on Save Radius), possibly
  followed by `GET /v1/me`
- **File / line:** `mobile/lib/screens/zone_screen.dart` (error handling);
  `backend/src/main/java/com/vpnexues/partner/security/SecurityConfig.java:47-60`
- **Expected behaviour:** an authenticated partner receives their zone.
- **Actual behaviour:** the deployed environment returns 403. The client treats
  403 as an auth challenge, refreshes once, retries, and surfaces the 403. The
  repository's Spring security config requires authentication for `/v1/**`, so
  a 403 could come from a stale token, the gateway, or a role rule that is not
  in this repository.
- **Evidence:** reported runtime symptom; the app's 403 handling in
  `core/api_client.dart:342-368`.
- **Recommended fix:** capture the deployed response body and gateway logs. If
  it is an auth challenge, return 401 consistently; if it is a gateway rule,
  allow `/api/v1/me/zone`.
- **Status:** Suspected (runtime) – needs the deployed response body.

---

## Suggested priority

1. Findings 6 and 1 (money and encryption).
2. Findings 2, 12, 13 (configuration and account access).
3. Findings 3, 4, 7, 8, 10.
4. Findings 5, 9, 11.

## Verification notes

- Backend source, migrations, configuration and dependencies were not modified.
- No secret value is reproduced in this report.
- Findings marked Suspected need the deployed configuration or runtime logs;
  they cannot be confirmed from this repository alone.

## Dec 18 Flutter Bug Audit: Backend Follow-ups

This section is limited to BUG-001 through BUG-017. The earlier findings above
are preserved and are not part of this audit. Backend files were read only;
none were changed. No production mutations were attempted.

### Confirmed source gaps or contract differences

#### BUG-004, BUG-005 and BUG-017: uploaded documents have no partner preview or delete API

- **Endpoint:** `GET /v1/documents`, `POST /v1/documents/{type}/upload-url`,
  `PUT /v1/documents/upload`, and `POST /v1/documents/{type}/submit`.
- **Source:** `backend/src/main/java/com/vpnexues/partner/web/DocumentController.java:20-45`;
  `backend/src/main/java/com/vpnexues/partner/service/DocumentService.java:45-57`;
  `backend/src/modules/documents.ts:23-82`.
- **Expected:** an authenticated partner can retrieve an uploaded document for
  preview and delete a selected document, receiving a confirmed result before
  the app clears its state.
- **Actual:** the partner controller has no document download/preview or
  document delete mapping. The document-list query returns status and metadata
  but omits `s3_keys`. The TypeScript partner routes have the same limitation.
- **Evidence and reproduction:** the route list above contains list, upload
  and submission operations only. `GET /v1/documents` does not return a key
  that the client could use to retrieve bytes. A partner `DELETE` request for
  a document has no matching route. This is confirmed from source; no server
  call is needed to reproduce it.
- **Required backend action:** add authenticated, partner-scoped document
  retrieval (for example, a short-lived signed download URL) and delete
  endpoints for the supported document types. Deletion should remove or
  invalidate both the database record and stored object, and return a confirmed
  success response. Until then, the frontend only previews bytes still cached
  in the current app session and does not claim that remote deletion succeeded.

#### BUG-003: app-rating route differs between the two backend implementations

- **Endpoint:** Spring `POST /v1/app-ratings`; TypeScript
  `POST /app-rating` (under its `/v1` API prefix).
- **Source:** `backend/src/main/java/com/vpnexues/partner/web/EngagementController.java:76`;
  `backend/src/main/java/com/vpnexues/partner/web/dto/Dtos.java:113`;
  `backend/src/modules/engagement.ts:134-139`.
- **Expected:** the deployed backend accepts the authenticated rating payload
  (`stars`, optional `comment`, and `appVersion`) at the path used by the app.
- **Actual:** the Spring route is plural while the TypeScript route is singular.
  The reported deployed 403 is not reproduced by checked-in source; this path
  mismatch would produce a missing-route response if the TypeScript
  implementation is serving the app.
- **Evidence and reproduction:** compare the route declarations above with the
  app request path. No rating was submitted during this audit.
- **Required backend action:** choose one path and align both implementations
  and the deployed route. Separately verify authentication/authorization for
  that route in a non-production environment.

#### BUG-016: `keepBankAsBackup: false` does not clear an existing backup

- **Endpoint:** `POST /v1/payout-methods` with a UPI method made primary.
- **Source:** `backend/src/main/java/com/vpnexues/partner/service/MoneyService.java:78-85`;
  `backend/src/main/java/com/vpnexues/partner/web/MoneyController.java:26-30`;
  `backend/src/modules/money.ts:28,44-46,50-55`.
- **Expected:** when the user turns off “Keep my bank account as backup,” the
  persisted backup preference reflects that choice.
- **Actual:** both implementations only set `is_backup = true` when the flag
  is true; neither clears an existing bank backup flag when it is false.
  The existing primary-method endpoint changes `is_primary` only and does not
  update backup state.
- **Evidence and reproduction:** inspect the conditional updates in both
  services. In a disposable test database, mark a bank method as backup, then
  add a primary UPI method with `keepBankAsBackup: false`; the existing flag
  remains true.
- **Required backend action:** define whether this flag is a one-time choice
  for adding UPI or an ongoing preference. If it is ongoing, clear/update
  existing backup state on false and provide an endpoint for changing it
  without adding another payout method.

### Reported runtime failures not confirmed by checked-in source

#### BUG-001: reported 403 while loading My Zone

- **Endpoint:** authenticated `GET /api/v1/me/zone`.
- **Source:** `backend/src/main/java/com/vpnexues/partner/web/PartnerController.java:45-48`;
  `backend/src/main/java/com/vpnexues/partner/security/SecurityConfig.java:55-64`;
  `backend/src/main/java/com/vpnexues/partner/service/PartnerService.java:128-137`.
- **Expected:** an authenticated partner receives zone data; a partner without
  a hub receives a response with no hub, not an authorization error.
- **Actual:** the bug report records a 403 in the deployed app. The route
  exists in Spring and is protected by authentication. The checked-in source
  does not establish why the deployment returned 403.
- **Evidence and reproduction:** reproduce with a test partner and a current
  session in staging; record the endpoint, status and sanitized response
  code. Check gateway and authorization logs for that request. Do not copy
  bearer or refresh tokens into logs or this report.
- **Required backend action:** determine whether the 403 is generated by the
  gateway, role/authorization policy, or deployed backend version. Return 401
  for authentication failures and reserve 403 for authenticated access
  denials.

#### BUG-003: reported rating 403

- **Endpoint:** Spring `POST /v1/app-ratings`.
- **Source:** `backend/src/main/java/com/vpnexues/partner/web/EngagementController.java:76`;
  `backend/src/main/java/com/vpnexues/partner/service/EngagementService.java:157-164`.
- **Expected:** an authenticated valid rating returns 201 only after the
  record is inserted.
- **Actual:** the reported deployment returns 403. The Spring route and
  service exist in source; the TypeScript path difference is listed above.
  The deployment's authorization result cannot be inferred from these files.
- **Evidence and reproduction:** validate the path and authorization in a
  staging environment using a test account; no rating was submitted during
  this audit.
- **Required backend action:** align route paths and inspect sanitized
  authorization/gateway logs for the staging request.

#### BUG-007: UPI response reportedly contains a driver wrapper

- **Endpoint:** `GET /v1/payout-methods`.
- **Source:** `backend/src/main/java/com/vpnexues/partner/service/MoneyService.java:19-22,38-41`;
  `backend/src/main/resources/db/migration/V5__payout_methods.sql:14,24`.
- **Expected:** `upiVpa` is returned as a readable string.
- **Actual:** the report describes a serialized object instead of a string.
  The checked-in column is `text`, and the Spring service returns the JDBC
  result map; no citext wrapper is produced explicitly in this repository.
- **Evidence and reproduction:** inspect the response from the deployed
  endpoint in staging and compare it with the column type and query above.
- **Required backend action:** if staging reproduces the wrapper, normalize
  `upiVpa` to a string in the API serializer or identify the deployed driver
  layer causing the shape change. The frontend now accepts both the string and
  supported `{value: ...}` wrapper.

#### BUG-009: reported payout-method database constraint failure

- **Endpoint:** `POST /v1/payout-methods`.
- **Source:** `backend/src/main/java/com/vpnexues/partner/web/MoneyController.java:26-30`;
  `backend/src/main/java/com/vpnexues/partner/service/MoneyService.java:44-75`;
  `backend/src/main/resources/db/migration/V5__payout_methods.sql:3-29`;
  `backend/src/main/java/com/vpnexues/partner/common/ApiErrorHandler.java:60-72`.
- **Expected:** valid holder name, account number and confirmation, and IFSC
  save successfully; invalid data receives a sanitized 4xx response.
- **Actual:** the deployment reportedly returned a database constraint error.
  The checked-in service validates those fields and the checked-in table
  constraints match the request contract. The source does not reproduce the
  reported database failure. Its integrity handler returns a generic 400 or
  409 response rather than SQL details.
- **Evidence and reproduction:** compare the deployed database schema and
  constraint definitions with migration V5, then retry with synthetic values
  in staging. Correlate server logs without recording account numbers or IFSCs.
- **Required backend action:** identify any unapplied or divergent migration
  and return a stable, sanitized error code. This remains a suspected
  deployment/schema issue, not a confirmed source defect.

#### BUG-010: reported emergency-contact SQL grammar failure

- **Endpoint:** `POST /v1/emergency-contacts`.
- **Source:** `backend/src/main/java/com/vpnexues/partner/web/EngagementController.java:61-68`;
  `backend/src/main/java/com/vpnexues/partner/service/EngagementService.java:135-150`;
  `backend/src/main/resources/db/migration/V8__notifications_support_safety.sql:38-47`.
- **Expected:** a valid contact is inserted and returned with 201.
- **Actual:** the report records `BadSqlGrammarException`. The service inserts
  the columns present in the checked-in migration; no matching SQL defect is
  confirmed from these files.
- **Evidence and reproduction:** verify V8 is applied in the deployed
  environment and reproduce in staging with synthetic contact data. The
  checked-in SQL and schema agree.
- **Required backend action:** inspect the deployed schema and sanitized SQL
  error/correlation ID, then correct the deployment or migration mismatch if
  present. Do not include contact names or phone numbers in logs.

#### BUG-012: reported personal-info transaction error

- **Endpoint:** `PATCH /v1/me`.
- **Source:** `backend/src/main/java/com/vpnexues/partner/web/PartnerController.java:25-28`;
  `backend/src/main/java/com/vpnexues/partner/web/dto/Dtos.java:63`;
  `backend/src/main/java/com/vpnexues/partner/service/PartnerService.java:43-86`.
- **Expected:** supported email, date-of-birth, blood-group, address and
  language fields update and return `{ok: true}`.
- **Actual:** the bug report records a transaction-aborted SQL error. The
  checked-in service builds one parameterized `UPDATE partners` statement for
  the supplied fields; the source does not reproduce the reported failure.
- **Evidence and reproduction:** compare the deployed `partners` schema and
  migrations with the update fields, then reproduce in staging with synthetic
  profile values. No personal data should be copied into server logs.
- **Required backend action:** investigate the deployed schema/transaction
  state using a sanitized error and request correlation ID. No backend source
  defect is confirmed by this repository review.

### No backend blocker found in source

- **BUG-006:** `GET /v1/documents` includes each document's `status`; the
  vehicle route also supports `GET` and `PUT`. The client uses the document
  response for RC/Insurance status.
- **BUG-014:** `PATCH /v1/me` accepts `language`, and the settings endpoint
  accepts `voiceNavigation`. No preference is persisted merely by opening the
  screen.
- **BUG-002, BUG-008, BUG-011, BUG-013 and BUG-015:** the reviewed issue is
  client state, validation, messaging, keyboard behavior or display. No
  backend blocker was confirmed from the checked-in contracts.

### Anjith triage order

1. Implement or confirm partner-scoped preview and delete routes for
   BUG-004, BUG-005 and BUG-017.
2. Resolve and document `keepBankAsBackup: false` semantics for BUG-016.
3. Align the app-rating route in Spring and TypeScript for BUG-003.
4. Reproduce the reported 403 and SQL/database failures in staging; compare
   deployed routes, schema migrations and authorization policy for BUG-001,
   BUG-003, BUG-009, BUG-010 and BUG-012.
