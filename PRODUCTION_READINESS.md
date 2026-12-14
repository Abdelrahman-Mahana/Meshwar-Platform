# MASHWAR Platform — Production Readiness Assessment

**Assessed commit:** `851d22d` (`main`), assessment date 2026-11-28.
**Corrected on:** branch `fix/backend-hardening`, 2026-12-13, after a back-end review of the same repository and a hardening pass over `functions/`, `firestore.rules`, `storage.rules` and `firestore.indexes.json`. The commits on that branch are the record of what changed.

---

## 1. Production Readiness Verdict

> **VERDICT: NOT READY FOR A CONTROLLED BETA YET.** The repository is in better shape than at the assessment, but the running product is missing its server half. Nothing in `functions/` is deployed, no Cloud Storage bucket exists, and the client still performs the writes the server is meant to own.

The earlier verdict on this page ("conditionally ready for controlled beta / staging") was wrong, and the review on 11 Dec 2026 is the evidence: a call to `createWorkRequest` on the live project returns 404, and the storage bucket `mashwar-qatar-2026-ec99d.firebasestorage.app` does not exist. A build that cannot accept a worksite request and cannot accept an upload is not ready for beta users, whatever the test counts say.

### What is genuinely in place
- The Firestore and Storage rulesets are thorough and deny by default. They hold against a stranger: an unauthenticated read of `users` returns 403, a normal user cannot list `users`, and `wallet_transactions` and `admin_audit_logs` are closed. The rules tests in `functions/test/` prove this against the emulators.
- `functions/src` is careful work: salted SHA-256 handover codes with a constant-time compare and an attempt cap, transactional state machines, integer minor units for money.
- The public tracking page and the web security headers are done properly.

### What blocks a beta
1. **The Cloud Functions are not deployed.** Every privileged transition - offer acceptance, handover verification, ratings, payment settlement, admin review - is written by the client instead, through fallback code paths in the Dart repositories. No rule can tell a normal client from a modified one, so prices, seat counts, ratings and OTP outcomes are decided on the device. This is the largest gap and it cannot be closed from the repository alone.
2. **No Storage bucket exists.** National ID images, avatars, chat attachments and invoice photos have nowhere to go.
3. **No App Check and no server-side abuse protection on the public surface.** `investor_inquiries` accepts unauthenticated writes.
4. **No monitoring, alerting or backups.** Nothing would report that production broke, and point-in-time recovery is unconfirmed.
5. **Admin identity has three definitions** (Auth custom claims in `firestore.rules`, `admin_staff/{uid}` in `functions/`, both in `storage.rules`) and nothing mints both atomically.
6. **The ride board cannot be searched properly.** The app reads 50 rides and filters in Dart, so a busy corridor hides results. The indexes for a server-side query are now declared (see below) but the client query has not moved.

### What this hardening branch changed
Repository changes only; nothing is deployed.
- Callable failures no longer return internal error text to the caller, and every failure is logged with its operation and uid.
- Account deletion now removes the identity documents, the private subcollection, the user's notifications, offers, route alerts and ratings, and empties the KYC and avatar Storage prefixes, in a transaction that writes the audit entry alongside the deletion. A completion entry records the counts.
- A deleted account can no longer keep writing through a live session: a tombstone written with the deletion is consulted by both rulesets.
- Every callable is rate limited per caller, with a bounded default for any callable added later.
- Three flows that were refused for real users now work: saving a fully populated profile, cancelling a real parcel, and cancelling a work request. The rules had been re-validating every field on every update and exceeded Firestore's 1,000-expression cap.
- Six composite indexes on `rides` for the search the product needs.
- Callables are bounded (60s, 256MiB, maxInstances 20, concurrency 40) and run on Node 22; CI uses the same runtime.
- A 15-case cross-user test suite where each case pairs a stranger's attempt with the legitimate actor succeeding.

Two cross-user holes remain open and are written up in [`OPEN_SECURITY_GAPS.md`](docs/backend/OPEN_SECURITY_GAPS.md). The order in which the server half has to be deployed, and what breaks if the order is wrong, is in [`DEPLOYMENT_ORDER.md`](docs/backend/DEPLOYMENT_ORDER.md).

---

## 2. Security Posture

| Security Control | Current State | Remaining Gap |
| --- | --- | --- |
| **Handover verification crypto** | Strong - 6-char unambiguous alphabet, 128-bit salt, SHA-256, `timingSafeEqual`, 24h TTL, 5-attempt cap | None |
| **Firestore security rules** | Hardened - deny by default, secret isolation, parcel OTP enforced, `admin_audit_logs` validated, deleted-account tombstone; 32 emulator tests across three suites | The client still writes states the functions should own; notification and voice-call creation are not tied to a relationship (see `OPEN_SECURITY_GAPS.md`) |
| **Cloud Storage rules** | Explicit raster allowlist (`jpeg`, `png`, `webp`, `gif`, `heic`, `heif`; PDF/text/DOCX only for chat attachments), 10 MB cap, owner-or-admin KYC paths | Rules are not deployed and no bucket exists |
| **Abuse and bot protection** | Callables rate limited per caller in code | App Check is off (it would reject the shipped client), `investor_inquiries` is still unauthenticated, nothing limits the landing form |
| **Secrets and key management** | Fallback client keys remain in `lib/firebase_options.dart` | Inject via CI secrets and restrict the web key by referrer in the console |
| **Privacy / account deletion (Qatar Law No. 13 of 2016)** | Transactional purge of profiles, private documents, user-owned records and KYC/avatar Storage prefixes | Needs a deploy and a real bucket before it can be verified end to end |
| **Server observability** | Callable errors and refusals are logged with operation and uid | No crash reporting, uptime check or budget alert configured |

---

## 3. Performance Posture

Unchanged from the assessment: both web bundles build cleanly, the controller leaks are gone, and the map animation pauses when hidden. The remaining items are the same - compress `assets/images/`, replace the raw `fontFamily: 'Cairo'` references with `AppTypography`, and close the `http.Client()` lifecycles in `FirebaseFirestoreService` and `GoogleMapsService`.

One backend item moved: the six composite indexes on `rides` now exist, so the ride search can be answered by the server once the client query stops filtering in Dart.

---

## 4. Deployment & Environment Requirements

The order matters and is specified in [`docs/backend/DEPLOYMENT_ORDER.md`](docs/backend/DEPLOYMENT_ORDER.md). In short: Blaze plan, then the Storage bucket and rules, then the functions, then - and only then - the client fallbacks come out. Deploying the rules that forbid client writes before the functions are live locks every user out of the worksite flow.

Prerequisites that are not repository work:
- Blaze (pay-as-you-go) on the Firebase project.
- A Cloud Storage bucket in the same region as the functions (`europe-west1`).
- A staging project, so a rules change can be tried before it reaches production.
- Admin accounts provisioned with both the custom claim and `admin_staff/{uid}`.

---

## 5. Operational Limitations & Remaining Risks

| Risk | Severity | Mitigation required |
| --- | --- | --- |
| **Cloud Functions not deployed; client writes the privileged states** | Critical | Follow `DEPLOYMENT_ORDER.md`; remove the client fallbacks after the functions are live |
| **No Storage bucket** | High | Create it, deploy `storage.rules`, test one upload per path |
| **No App Check, unauthenticated `investor_inquiries`** | High | Enable App Check with the client change; move inquiries behind a rate-limited callable |
| **Any signed-in user can write into another user's notification inbox** | High | Send notifications from document triggers (see `OPEN_SECURITY_GAPS.md`) |
| **Any signed-in user can ring any other user** | High | A callable that checks the two users share a booking or conversation (see `OPEN_SECURITY_GAPS.md`) |
| **Admin RBAC split across three definitions** | High | One provisioning callable that mints the claim and the `admin_staff` document together |
| **Unofficial map tiles and the public OSRM demo server** | High | Licensed tiles and a self-hosted or commercial routing service |
| **No monitoring, alerting or confirmed backups** | High | Crash reporting, an uptime check on `/health.json`, a billing budget alert, point-in-time recovery and a daily backup |
| **Ride and board multi-document mutations still on the client** | Medium | Move `bookRide` and the board lifecycle into callables |
| **Secondary Admin tabs are still partly seed data** | Medium | Wire live persistence or label the tabs as non-live during a pilot |
| **Qatar regulatory and store gates** | Critical (legal) | MoCI registration, MoT clearance, QCB confirmation, signed store builds |

---

## 6. Go-Live Sequence

1. **Staging:** create the bucket, deploy rules and indexes, deploy the functions, provision admins, then run the worksite flow end to end against staging. See `DEPLOYMENT_ORDER.md`.
2. **Pilot:** remove the client fallbacks, enable monitoring and backups, then invite users.
3. **Public launch gates:** App Check, the two open security holes closed, licensed tiles and routing, unified admin provisioning, and the Qatar regulatory clearances.

Test counts as of this branch: `npm test` in `functions/` runs 48 unit tests; `npm run test:rules` runs 32 emulator tests. The Flutter suite was not run on this branch.
