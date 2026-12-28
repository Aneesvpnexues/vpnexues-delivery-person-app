# Delivery partner journey audit

Scope is local code and isolated tests. PASS means the indicated local contract or test passed. It does not certify the deployed environment. No authenticated production or QA service was used.

## Journey results

| Journey | Result | Evidence |
| --- | --- | --- |
| Login and session restoration | PASS | `mobile/lib/state/app_state.dart:515,583`, `mobile/lib/core/api_client.dart:110,290`, `mobile/test/auth/app_state_test.dart`, Java `PartnerApiTest` and `DeliveryWorkflowE2ETest`. Cached profiles refresh in the background. |
| Online/offline | PASS | `mobile/lib/state/app_state.dart:832`, `backend/src/modules/partner.ts:50`, Java `PartnerService.java:97`. New orders require active status in production online checks. |
| View and accept assigned orders | PASS | `mobile/lib/screens/orders_tab.dart`, `order_detail_screen.dart:149`, TS `orders.ts:16,78`, Java `OrderService.java:98,116`. Ownership and order-state checks remain. |
| New-order alert and dispatch integration | BLOCKED | `mobile/lib/core/delivery_order_listener.dart:125,145,168` directly uses a separate Supabase `delivery_order_requests` table. Its schema, RLS and mapping to API orders are absent from this repository. Alert View now opens authenticated detail when an API UUID is available. Live dispatch and claim safety remain unverified. |
| Pickup QR | FAIL | `mobile/lib/screens/pickup_qr_screen.dart:111,144,157` supports manual code entry and trial QR data. No camera decoder is wired for production. The UI now describes manual entry. |
| Crate validation and pickup | PASS | TS `orders.ts:92,108`, Java `OrderService.java:128,151`, Flutter `pickup_qr_screen.dart:222`. Local tests exercise invalid QR, missing scans and successful pickup. |
| Trip and arrival | PASS | `mobile/lib/screens/trip_screen.dart:103`, TS `orders.ts:123`, Java `OrderService.java:168`. |
| Delivery OTP and completion | PASS | `mobile/lib/screens/handover_screen.dart:158`, TS `orders.ts:132`, Java `OrderService.java:174`. Wrong codes persist attempts and valid codes credit the local ledger atomically. |
| Earnings and payout screens | PASS | `mobile/lib/state/app_state.dart:305`, `mobile/lib/screens/bank_payout_screen.dart:70,176`, `mobile/test/bank_actions_test.dart`, `payout_idempotency_test.dart`. Read/UI contracts tested locally. Real bank settlement NOT RUN. |
| Support and SOS navigation | PASS | `mobile/lib/screens/support_screen.dart:126,910`, `sos_screen.dart:301`, `mobile/test/sos_api_contract_test.dart`, `sos_hold_test.dart`. Mocked client contracts and local tests only. Real alerts NOT RUN. |
| Renewal and corrections | PASS | TS `documents.ts:68,107`, `admin.ts:287`, Java `DocumentService.java:109`, `AdminService.java:225`, Flutter `docs_screen.dart:251,893`. Linked tickets, ownership, review and history tested locally. |
| Authenticated Android and deployed Supabase | NOT RUN | No authorized QA account or database/storage configuration was available. No production inspection or writes were performed. |

## Critical scenarios

| Scenario | Result | Evidence |
| --- | --- | --- |
| Verified licence without renewal | PASS | TS `test/documentLifecycle.test.ts` rejects overwrite of a valid licence. |
| Valid licence with renewal pending | PASS | Flutter `test/document_lifecycle_test.dart` renders a pending version without offering another renewal. Synthetic state; current API permits renewal only after expiry. |
| Expired licence with renewal pending | PASS | TS lifecycle integration and Java `PartnerApiTest.documentLifecycleProtectsVerifiedRecords` retain the current record and reject duplicates. |
| Renewal rejected | PASS | Both backend lifecycle tests reject and retain the prior record. |
| Renewal approved | PASS | Both backend lifecycle tests promote the version and preserve the previous record. |
| Correction ticket open | PASS | Both backend lifecycle tests check linked ticket deduplication. No document mutation occurs. |
| Expiry during delivery | PASS | Java `DeliveryWorkflowE2ETest.java:316` and TS lifecycle integration continue through arrival and delivery after expiry. |
| KYC change during delivery | PASS | Same tests change KYC to in-review and set offline during the trip. Order ownership and state remain enforced. |
| Restart during renewal | PASS | Flutter `test/document_lifecycle_test.dart:61` restores the pending server response in a fresh state. Actual device restart NOT RUN. |
| Network failure during submission | PASS | Flutter `test/document_lifecycle_test.dart:76` confirms no success or preview is cached on failure. A lost response after server commit remains ambiguous until refresh. |

## Eligibility and changes

`OrderService.myOrder` and `accept` lock and check ownership and order state. TS `myOrder` does the same. Neither gates existing orders on KYC, online state or expiry. No `eligibleAvailable` function exists in the checked workspace. TS admin `assignablePartner` checks active status. Java assignment is handled in `AdminService.java`. Online toggles check active status, with a TS development/trial exception.

Document submission only moves not-started KYC to in-review. Renewal review does not change global KYC. Staff partner edits can explicitly change KYC. Initial document review previously could downgrade verified KYC on an unrelated rejection in TS, and Java could mark KYC verified with required documents missing. Both paths were corrected. Java also used a snake-case map key in review and could fail with 500. Flutter now shows active orders while offline, clears order caches on session changes, and opens an authenticated order detail from an alert when possible.

Decisions for Anjith and Anees include early renewal, order eligibility for new assignments when a licence expires or KYC changes, handling account suspension during an active delivery, correction approval and the dispatch integration contract. Current behavior is preserved for active orders. Confirm whether the direct Supabase claim path is intended and verify its policies before release. Camera QR scanning needs a production implementation or an explicitly approved manual workflow.

## Checks

Flutter analysis passed and 176 tests passed. Java Maven tests passed, 37 of 37, using embedded PostgreSQL. TypeScript production and test typechecks passed, 18 existing tests and 1 isolated lifecycle integration passed. The integration uses a loopback storage stub and synthetic records. No real payout, OTP or SOS notification was sent. Git checks are reported in the handoff.
