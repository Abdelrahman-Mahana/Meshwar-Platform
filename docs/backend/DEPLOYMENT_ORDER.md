# Staging deploy order for the worksite flow

The server half of the product exists in `functions/` and is not deployed. This is the order to deploy it, what must be true at each step, and what breaks if a step is taken out of order. It covers items 3 to 6 of the back-end review: deploy the functions and remove the client fallbacks, keep codes and amounts on the server, move seat counting and ratings off the client, and send notifications from triggers.

Written 2026-12-13 on branch `fix/backend-hardening`. Nothing here has been executed; no deploy was run from this branch.

---

## Before step 1

| Prerequisite | Why |
| --- | --- |
| Blaze (pay-as-you-go) on the Firebase project | Cloud Functions v2 and phone Auth SMS do not run on Spark |
| A staging project, separate from `mashwar-qatar-2026-ec99d` | A rules change tried straight on production has no undo |
| A Cloud Storage bucket in `europe-west1` | No bucket exists today; every upload path fails without one |
| A service account for CI, or a deploy from a machine with `firebase login` | `firebase deploy` needs credentials; keep them in GitHub secrets, never in the repo |
| A budget alert on the project | Billing is per invocation and per GB-second; the alert is what tells you a caller is looping |

---

## Step 1 - Storage bucket and `storage.rules`

```bash
firebase deploy --only storage --project <staging>
```

Then upload one file on each path and confirm the other paths still refuse: `users/{uid}/avatar`, `provider_verifications/{uid}`, `driver_verifications/{uid}`, `conversations/{convId}`, `chat_attachments/{convId}/{uid}`, `work_requests/{id}/invoices`, `work_requests/{id}/payment_proofs`, `disputes/{uid}/{ref}`.

**Why first:** the worksite flow writes invoice and reference images. Deploying the functions before storage exists gives you functions that fail on their first upload, which looks like a code fault.

**If skipped:** offers and handovers complete with no evidence attached; the flow works until someone needs to prove a delivery.

---

## Step 2 - Firestore rules and indexes

```bash
firebase deploy --only firestore:rules,firestore:indexes --project <staging>
```

Index builds take minutes to hours on a populated database. The six `rides` indexes added on this branch are new; check the console until they read "Enabled" before testing the ride board.

**Why second:** the rules are what the functions rely on for reads the client cannot do, and the indexes are what make the server-side ride query possible.

**If skipped:** queries that need an index fail with `FAILED_PRECONDITION`, and the app hides it behind a re-query without the order - so you get unsorted or truncated results rather than an error.

---

## Step 3 - Deploy the functions

```bash
cd functions
npm ci
npm run build
npm test                     # 48 unit tests
npm run test:rules           # 32 emulator tests, needs the emulators running
firebase deploy --only functions --project <staging>
```

What is deployed: 13 callables in `europe-west1`, Node 22, 60s timeout, 256MiB, `maxInstances` 20, concurrency 40, each rate limited per caller.

**Verify before touching the client.** From a signed-in client against staging, in this order:

1. `createWorkRequest` returns an id (not 404, not permission-denied).
2. A second account submits an offer, the requester accepts it, and `work_requests/{id}` shows `agreedAmountMinor` equal to the offer's `totalAmountMinor`.
3. `work_request_secrets/{id}` exists and is unreadable by both the requester and the provider; `work_request_handover_view/{id}` is readable by the requester only.
4. A wrong handover code decrements `attemptsRemaining`; the fifth wrong code is refused; the correct code completes the request and stamps `usedAtUtc`.
5. `verifyParcelOtp` refuses a code the carrier does not hold and accepts the right one.
6. `deleteUserAccount` on a throwaway account leaves no `users/{uid}`, no `users/{uid}/private/*`, no notifications for that uid and no objects under its prefixes.

**If skipped:** the functions are live but unproven, and step 6 removes the client fallbacks on the assumption that the server path works.

---

## Step 4 - Provision the admin accounts

An admin needs both an Auth custom claim (`admin: true`, `role`) and an `admin_staff/{uid}` document with `isActive: true`. `firestore.rules` accepts either, `functions/` accepts only the document, `storage.rules` accepts both - so an account with one and not the other fails half its operations.

There is no provisioning callable in the repository yet. Until there is, run it by hand for each operator and record which uid got which role.

**If skipped:** operators see the console but their privileged writes fail with `permission-denied`, or worse, they appear to succeed in the UI and are refused in Firestore.

---

## Step 5 - Remove the client fallbacks (item 3)

Only after step 3 verifies. The fallback is `SparkWorksiteWriteGateway` in `lib/data/repositories/implementations/firebase/firebase_worksite_repository.dart`: a client-permitted direct write path used when a callable returns `not-found` or `unavailable`. Its interface has six methods - `createRequestAndEvent`, `createWorkOffer`, `withdrawWorkOffer`, `updateWorkRequestAndAppendEvent`, `createRating`, `markNotificationReadDoc` - and the repository reaches for it at six places, each one a worksite action that would otherwise be refused.

Remove it, then delete the `failed-precondition` re-query fallbacks in `getOffersForRequest` and `notifications` (they hide a missing index as "working, unsorted"), and turn each callable failure into a visible error in the UI instead of a silent local write.

**Why last:** while the functions are not deployed, removing the fallback breaks the worksite flow completely - the client has no other way to write those documents.

**If the order is reversed:** every worksite action fails with `permission-denied` or `not-found` and the screens show an error with no recovery path.

---

## Step 6 - Seat counting and ratings (item 5)

Today `bookRide` writes the booking and decrements `rides.remainingSeats` from the client, and a ride's `driverRating` can be written by any signed-in user. Two callables close it:

- `bookSeats(rideId, seats)`: in one transaction, read the ride, refuse if `remainingSeats < seats` or the ride is not active, write the booking and the new seat count together, and return the booking id. Also `cancelBooking(bookingId)` restoring the seats.
- `submitRideRating(bookingId, stars)`: refuse unless the caller is the booking's passenger and the booking is `completed`, write into `ratings`, and recompute the ride's average from the ratings collection rather than incrementing a counter.

After both are deployed and verified, tighten `firestore.rules` so `rides.remainingSeats`, `rides.driverRating` and `rides.ratingsCount` are no longer writable by a client. That rules change is the last step, not the first: until the callables exist, the client is the only thing that can move a seat.

**If done in the wrong order:** either seats stop moving (rules first, no callable) or the hole stays open (callable deployed, rules unchanged).

---

## Step 7 - Notifications from triggers (item 6)

Today the client writes notifications into the other party's inbox (`FirebaseNotificationWriter`, ~20 call sites). Two things change:

1. Document triggers on the events that matter (`work_offers` create/update, `work_requests` status, `bookings` create/update, `parcels` status) write the notification, taking the recipient from the document rather than from the caller.
2. A push delivery step (FCM) so a closed app learns about it.

Then `notifications` create is restricted to the Admin SDK and the client writer is deleted. This is also the fix for the first open hole in [`OPEN_SECURITY_GAPS.md`](OPEN_SECURITY_GAPS.md): once the client cannot create a notification, "write anything into anyone's inbox" stops being possible.

**If done in the wrong order:** either notifications stop arriving (rules first) or the spam vector stays open (triggers deployed, client writer still there).

---

## What breaks if the order is wrong

| Step taken early | Effect |
| --- | --- |
| Rules that forbid client writes, before the functions are deployed | The worksite flow, ride booking and parcel updates all fail for every user |
| Removing the client fallbacks before step 3 verifies | Every worksite action fails with no recovery path |
| Restricting `notifications` before the triggers exist | Cross-account alerts stop arriving silently; the writer returns null and the screen looks fine |
| Deploying functions before the bucket exists | First upload fails; looks like a code fault |
| Admin accounts without both the claim and the document | Half of each operator's actions fail |

---

## Cost

Blaze bills per invocation, per GB-second of compute and per GB of egress, with a monthly free tier that a pilot at this volume sits inside (2M invocations, 400k GB-seconds, 5 GB egress at the time of writing - check the current price sheet before committing to a number). The realistic pilot cost is the fixed parts, not the functions:

- Firestore reads and writes, which the ride board and the admin lists generate far more of than the callables do.
- Cloud Storage, mostly the ID documents and chat attachments.
- The map tiles and routing service, which are the reason to replace the public demo servers before any real traffic.

The two controls that keep a surprise off the bill are already in the code - `maxInstances` 20 and a per-caller rate limit - and the one that is not is the budget alert in the prerequisites.

---

## Rollback

Every step here is reversible except a rules deploy that has already served traffic. Keep the previous `firestore.rules` and `storage.rules` from `main` on hand; `firebase deploy --only firestore:rules --project <staging>` with the old file restores the previous ruleset. Functions roll back with `firebase functions:delete` or by redeploying the previous commit. Nothing in this order deletes user data.
