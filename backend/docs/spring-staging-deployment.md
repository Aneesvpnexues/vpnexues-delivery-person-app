# Spring Boot staging deployment

This runbook prepares a separate Spring Boot staging service. It does not authorize a Render deploy, a Supabase migration, or a production Firebase change. The legacy Node.js `backend/Dockerfile` and `backend/render.yaml` remain separate and unchanged.

## Current implementation and deployment blockers

- Spring Boot is Java 21 / Spring Boot 3.4.1 (`backend/pom.xml`). Use `backend/Dockerfile.spring` and the explicitly selected Blueprint `backend/render.spring.yaml`.
- Flyway is disabled by default. The production guards reject Flyway unless the target is explicitly local and the datasource is loopback. Do not activate the `local` profile on Render.
- Documents are stored on the Spring service's local filesystem by `StorageService`; the current default is `./uploads`. Render's container filesystem is ephemeral. The Blueprint mounts a paid persistent disk at `/var/data` and sets `APP_UPLOAD_DIR=/var/data/uploads`. This is a single-instance staging storage arrangement, not a multi-instance object-storage design.
- No cloud-storage adapter is used by Spring Boot. The S3 settings in the legacy Node Render file do not apply to this application. Do not expose document files publicly. Keep upload/read access behind backend authorization. Before production or horizontal scaling, move to a private object store with short-lived authenticated access and a migration plan.
- Admin document review currently receives stored object keys in the queue, but `StorageService.read` has no controller endpoint caller; a reviewer cannot retrieve file bytes through the Spring API as currently written. Add a narrowly authorized admin document retrieval path (or private object-store signed access) before real KYC review is expected from staging. The existing upload URL is a backend URL, not an S3 presigned URL.
- Firebase Admin uses Application Default Credentials. Missing ADC leaves Firebase authentication unavailable and fails closed. The Firebase service-account JSON is a Render Secret File, never an image file or repository file.
- `/health` is a public liveness endpoint. `/health/ready` is public and verifies PostgreSQL; it now returns only `{ "status": "ready" }` with HTTP 200 or `{ "status": "unavailable" }` with HTTP 503. It does not reveal trial mode, database details, credentials or stack traces.

## Render setup

### Blueprint

1. In Render, create a Blueprint from the repository and select `backend/render.spring.yaml` in the Blueprint Path field (Render normally defaults to a root-level `render.yaml`).
2. Review the service before applying it: service `vpnexues-partner-staging`, branch `rashi`, Singapore, Docker runtime, root `backend`, Dockerfile `Dockerfile.spring`, starter plan, 1 GB disk at `/var/data`, readiness path `/health/ready`, and auto deploy off.
3. Supply all variables marked `sync: false` in the dashboard. Do not put database credentials in YAML.
4. Add the Firebase Secret File named `firebase-service-account.json` with the company-authorized service account contents. Render exposes it at `/etc/secrets/firebase-service-account.json`; the Blueprint sets `GOOGLE_APPLICATION_CREDENTIALS` to that path. Upload the Supabase CA certificate as another Secret File named `supabase-staging-ca.crt`.
5. Confirm Firebase project ID is `vpnexues-otp-and-img-s`, then manually deploy only after database schema, connectivity and all required configuration have been reviewed.

Render Blueprint path and Docker path semantics: the Blueprint file can be selected from a non-root path; `rootDir` is relative to the repository, and `dockerfilePath`/`dockerContext` are relative to `rootDir`. See [Render Blueprint specification](https://render.com/docs/blueprint-spec) and [Blueprint path setup](https://render.com/docs/infrastructure-as-code).

### Manual Web Service

Create **New → Web Service**, connect the repository, set branch `rashi`, root directory `backend`, runtime Docker, Dockerfile path `Dockerfile.spring`, and Docker context `.`. Select Singapore and a paid plan that supports a persistent disk. Disable auto deploy initially. Set health check path `/health/ready`; attach a 1 GB disk at `/var/data`. Add the variables below and the Firebase and CA Secret Files before the first deployment.

## Environment variables

Set these in the Render dashboard (values here are requirements, not actual secrets):

| Variable | Staging value / requirement |
|---|---|
| `SPRING_AUTOCONFIGURE_EXCLUDE` | `org.springframework.boot.autoconfigure.security.servlet.UserDetailsServiceAutoConfiguration`; prevents Spring's unused in-memory development account/password from being generated and logged. The app uses its stateless backend JWT filter and custom security chain. |
| `PORT` | `10000`; Spring reads `${PORT:8080}`. |
| `SPRING_DATASOURCE_URL` | JDBC URL copied from the **staging project's session pooler**: `jdbc:postgresql://<session-pooler-host>:5432/postgres?sslmode=verify-full&sslrootcert=/etc/secrets/supabase-staging-ca.crt`. Use the exact pooler host from Supabase; do not compose it manually. |
| `SPRING_DATASOURCE_USERNAME` | The session-pooler username shown by Supabase, commonly `postgres.<project-ref>`. |
| `SPRING_DATASOURCE_PASSWORD` | Staging database password, stored as a secret. |
| `SPRING_FLYWAY_ENABLED` | `false`; never enable against Supabase. |
| `APP_MIGRATION_TARGET` | `none`. |
| `APP_JWT_SECRET` | Render-generated secret, at least 32 characters; do not rotate casually because it invalidates outstanding sessions. |
| `APP_FIREBASE_ENABLED` | `true`. |
| `APP_FIREBASE_PROJECT_ID` | `vpnexues-otp-and-img-s` (the backend pins this expected project). |
| `GOOGLE_APPLICATION_CREDENTIALS` | `/etc/secrets/firebase-service-account.json`. |
| `APP_PUBLIC_BASE_URL` | The deployed HTTPS service origin, e.g. `https://<service>.onrender.com`; document upload URLs use it. |
| `APP_UPLOAD_DIR` | `/var/data/uploads`, under the attached disk. |
| `APP_CORS_ORIGINS` | Exact comma-separated HTTPS origins needed by the admin web client; no wildcard. Native Android requests do not need browser CORS. |
| `DB_POOL_MAX` | Start at `5`, then tune against staging pool limits and Render instance count. |
| `APP_DEMO_SEED` | `false`. |
| `APP_TRIAL_MODE` | `false`. |
| `APP_OTP_DEV_ECHO` | `false`. |
| `APP_SMS_PROVIDER` | `disabled`; Firebase client phone OTP remains the auth mechanism. |
| `APP_FIREBASE_ALLOW_TEST_PHONE_NORMALIZATION` | `false`; keep `APP_FIREBASE_TEST_PHONE_NUMBERS` empty. |

The database URL, username and password, JWT secret, CORS origins and Firebase service-account file must not be checked into Git or baked into Docker layers. Do not add the `local` Spring profile on Render.

For Supabase TLS, use the staging project's server CA certificate with PostgreSQL JDBC `sslmode=verify-full` and `sslrootcert`. `require` encrypts but does not verify host identity. Supabase documents session mode on the shared pooler at port 5432 and recommends CA verification with `verify-full`; use the host/user copied from that project's Connect panel: [Supabase database connection guide](https://supabase.com/docs/guides/database/connecting-to-postgres), [SSL enforcement](https://supabase.com/docs/guides/platform/ssl-enforcement).

## Staging Supabase schema plan — not applied

Create a **new, isolated staging Supabase project** in the intended region. Do not point Spring Flyway at it and do not reuse the production project. The repository contains two different migration lineages:

- `backend/migrations/0001` through `0017` is the historical owner-applied SQL sequence. Use that lineage for a brand-new staging project only after its owner reviews the complete ordered scripts and backups/rollback plan. Capture its own migration ledger/checksums; do not mark Flyway versions as applied.
- `backend/src/main/resources/db/migration/V1` through `V21` is for disposable local PostgreSQL only. It is not interchangeable with the Supabase SQL lineage. Existing `spring-supabase-schema-compatibility.md` records semantic differences in extension/type choices, case-insensitive text fields/indexes, RLS loop behavior and version numbering.
- Supabase SQL `0012` adds seller confirmation; Java Flyway `V12` instead creates `otp_ip_rate_limits`, and Java Flyway `V13` adds seller confirmation. SQL `0012` and Java `V13` are separate histories.
- `otp_ip_rate_limits` is **not currently required by the running application**: `IpRateLimiter` stores hashed client-IP buckets in process memory and no Java query references that table. Consequently, SQL `0017` is Firebase UID linking; there is no SQL counterpart for the local Java-only V12 table. The tradeoff is that rate limits are per process and reset on restart; with multiple instances, use an approved distributed limiter rather than assuming this table is active.
- SQL `0015`–`0017` add nullable partner city, session family IDs, and a unique Firebase UID link, corresponding to Java `V16`–`V18`. Java `V19`–`V21` additionally expand the local city/service-city reference data and have no historical SQL counterpart. Confirm script state/checksums against this repository before using them on a clean staging project.

Expected schema includes PostgreSQL enums and functions; cities/hubs; partners, auth OTP/session/device tables; documents/vehicles; payout methods; orders/crates/events; wallet ledger; notification/support/safety tables; admin users/audit; and the columns/indexes introduced by later scripts (seller confirmation, country code, nullable city, session `family_id`, unique `firebase_uid`). `0001` requires `pgcrypto` and `citext`. `0010` enables RLS on public tables and revokes Supabase API roles. The backend needs a database login that can read/write required tables while bypassing RLS as intended by the documented schema; do not use Supabase anon/authenticated credentials. Use a dedicated staging database role with narrowly scoped DML/sequence permissions and the necessary RLS bypass, if supported and owner-approved. Migration execution needs a separate DDL-capable role. Verify every table, enum, extension, constraint, index, role grant and applied migration on the isolated project before booting the service.

No migration has been run as part of this preparation. The actual remote project history, schema, roles and grants remain unverified. Review `backend/docs/spring-supabase-schema-compatibility.md` together with every SQL migration; do not treat that document as proof of current remote state.

## Firebase setup

Use a company-authorized Firebase Admin service-account credential for the approved project only. Upload it as a Render Secret File named `firebase-service-account.json`; set `GOOGLE_APPLICATION_CREDENTIALS` to the exact file path. Do not use `google-services.json` as server credentials, commit service-account keys, or log the file or token contents. Keep Android app verification on. Missing or invalid server credentials must produce Firebase exchange failures; Firebase client sign-in alone must not create a backend session.

## Local validation

From PowerShell at repository root:

```powershell
docker build -f backend/Dockerfile.spring -t vpnexues-partner-api:staging backend
```

The image builds production sources only and contains no Maven tests, local uploads, Node files, `.env`, Firebase keys or certificates. Inspect the image metadata/layers and run the container with a disposable local PostgreSQL service, never a Supabase URL. Use a dummy 32+ character JWT secret, `APP_FIREBASE_ENABLED=false` for the local smoke test, explicit non-wildcard CORS, `SPRING_FLYWAY_ENABLED=false`, `APP_MIGRATION_TARGET=none`, all demo flags false, and `PORT=10000`. Do not activate the local profile. Verify:

```powershell
docker run --rm --name vpnexues-partner-staging-smoke -p 10000:10000 `
  -e PORT=10000 -e SPRING_DATASOURCE_URL=jdbc:postgresql://host.docker.internal:55432/vpnexues_staging_smoke `
  -e SPRING_DATASOURCE_USERNAME=staging_smoke -e SPRING_DATASOURCE_PASSWORD='disposable-local-smoke-password' `
  -e SPRING_FLYWAY_ENABLED=false -e APP_MIGRATION_TARGET=none `
  -e APP_JWT_SECRET='disposable-local-smoke-secret-at-least-32-characters' `
  -e APP_CORS_ORIGINS=https://staging.invalid -e APP_FIREBASE_ENABLED=false `
  -e APP_DEMO_SEED=false -e APP_TRIAL_MODE=false -e APP_OTP_DEV_ECHO=false `
  -e APP_SMS_PROVIDER=disabled -e APP_FIREBASE_ALLOW_TEST_PHONE_NORMALIZATION=false `
  -e APP_UPLOAD_DIR=/tmp/vpnexues-staging-smoke/uploads `
  vpnexues-partner-api:staging
```

Use only a disposable local database on port 55432 for that command. The sample values above are throwaway local-only values; never reuse them for staging or production. From another PowerShell window, verify `Invoke-WebRequest http://localhost:10000/health` returns 200 and `/health/ready` returns 200 only while the disposable DB is available. Check the container user is UID 10001. Stop and remove only the specifically named smoke-test container/database after validation.

Run backend tests from `backend` with the repository's Maven wrapper if present, otherwise the installed Maven 3.9.x:

```powershell
.\mvnw.cmd test
# or
mvn test
```

The delivery E2E tests use embedded PostgreSQL and local Flyway; they do not authorize remote Supabase changes. No automated test should send real SMS or call Firebase Phone Auth.

## API and staging checks

After an explicitly approved deployment, verify `GET /health` and `GET /health/ready`, inspect Render logs for startup/readiness only, and check that auth endpoints fail closed if Firebase Admin is unavailable. Use a non-production Firebase test phone number configured by the Firebase project owner and only after the team approves physical-device testing. Do not create real partner accounts or upload real identity documents for this preparation. Use the staging admin workflow for any test partner/order and confirm the account is active and KYC-verified before protected operations.

For an Android APK, from `mobile` run `flutter build apk --debug --dart-define=API_BASE_URL=https://<service>.onrender.com`. Use the exact HTTPS Render URL, with no trailing slash. Install only through the approved internal testing channel; never include backend secrets in Dart defines.

## Rollback and failure handling

- With auto deploy disabled, stop further deploys and redeploy the previously healthy image/commit. Do not roll back by applying reverse SQL or editing historical migrations.
- If schema incompatibility is detected, stop the service and have the database owner compare the isolated staging migration ledger/schema with the reviewed SQL lineage. Do not enable Flyway or apply corrective SQL to production.
- If Firebase ADC is unavailable, fix the Secret File name/path/service-account project/IAM authorization; do not disable token verification.
- If DB TLS fails, confirm the staging pooler hostname, port 5432 session mode, username, password and CA certificate path. Do not downgrade to `sslmode=require` or disable verification as a workaround.
- If documents disappear after deploy, confirm `APP_UPLOAD_DIR` is under `/var/data` and the persistent disk is mounted. Do not switch to public URLs or legacy Node S3 variables.
- Staging limitations until resolved: schema is not remotely verified; migration scripts are unapplied; staging Firebase Admin credentials are not yet supplied; staging service has not been deployed; physical APK-to-staging authentication has not been tested; document storage is single-instance filesystem storage.

## Recommended commit messages

- `Add Spring Boot staging container and Render blueprint`
- `Harden public readiness health check`
- `Document isolated Supabase and Firebase staging setup`
