# Two open cross-user holes

Both of these let one signed-in user act on another user's data. Neither was fixed on this branch, and both are real: they are in the rules that are deployed today, so they are live. Each one is written up with what it allows, the evidence, why a rules-only fix breaks the product, and the change that closes it once the functions are deployed.

Branch `fix/backend-hardening`, 2026-12-13. Nothing here is deployed.

---

## 1. Any signed-in user can write into any other user's notification inbox

**Where.** `firestore.rules`, `notifications/{notificationId}` (line ~3561), create branch, through `isValidClientNotificationCreate()` (line ~2449). A signed-in caller may create a notification with `senderId == auth.uid` and any `userId` that is not their own, with a title of 1-200 characters and a body of 1-1000 characters of their choosing. The referenced ids (`rideId`, `bookingId`, `parcelId`, `conversationId`, `requestId`, `adId`, `offerId`) are optional and are not checked against any document.

**What it allows.** A script with one account writes arbitrary text into any other user's notification list, unlimited in volume. In a product whose notifications are how a user learns that a payment, a handover or a booking happened, that is a phishing surface: "your parcel is held, pay this number", "your booking was cancelled, rebook here". It also burns Firestore writes at the target's expense.

**Why it cannot be closed in the rules alone.** The obvious fix is to require that the sender and the recipient are both parties to the document the notification references. Reading every call site shows that some legitimate alerts have no such document at the moment they are sent:

- `parcel_requested` (`firebase_parcels_repository.dart`, two call sites) notifies a driver who has not accepted yet, so the parcel names no driver.
- `parcel_declined` is sent by a driver who declined, so the parcel may name neither.
- `board_offer_received` names the offer, which does relate the two, but `board_deal_completed` sends on `adId` alone.
- `ride_booking_request` and `ride_booking_confirmed` carry `rideId` and `bookingId`, and both relate the two - these would pass.

A rule written from the call sites as they stand would silently drop some of those alerts: `FirebaseNotificationWriter.send` catches its own failure and returns null, so the screen looks fine and the alert never arrives. Dropping a booking confirmation to close a spam vector is a worse trade than leaving the vector open until it can be closed properly.

**The fix, in order.**
1. Deploy the functions (see [`DEPLOYMENT_ORDER.md`](DEPLOYMENT_ORDER.md), steps 1-3).
2. Add Firestore document triggers on the events that produce a notification: `work_offers` create/update, `work_requests` status change, `bookings` create/update, `parcels` status change, `board_ads/offers` create/update. Each trigger takes the recipient from the document it fired on, so the recipient is never chosen by the caller.
3. Add push delivery (FCM) for the same events.
4. Only then: restrict `notifications` create to the Admin SDK - `allow create: if false` for clients - and delete `FirebaseNotificationWriter` and its 49 call sites.
5. Keep the self-targeted `ride_reminder` path only if the app still needs it; it writes to the caller's own document and is not part of this hole.

**Order matters:** steps 2 and 3 before step 4. Reversed, every cross-account alert stops arriving.

---

## 2. Any signed-in user can ring any other user's phone

**Where.** `firestore.rules`, `voice_calls/{callId}` (line ~3640), create branch. It requires an active caller, a valid document shape, `callerId == auth.uid`, a different `calleeId`, `status == 'ringing'` and no answer. Nothing relates the caller to the callee.

**What it allows.** Any signed-in user who knows or guesses a uid can make another user's app ring, repeatedly, at any hour. The callee's client watches `voice_calls where calleeId == me and status == 'ringing'`, so the call arrives. Combined with the missing rate limit on this path at the time of the review, that is a harassment vector against a named person, and a way to learn whether a uid exists.

**Why it cannot be closed in the rules alone.** The natural check is "these two users share a conversation, a booking, a ride or a parcel". The app resolves a canonical conversation id for every call (`resolveConversationIdForCall`), but the conversation document is created on the first message - so the first call between two people who have never messaged has no conversation document to point at. A rule requiring one would break the first call in every new pair, which is the common case for a ride.

**The fix, in order.**
1. Deploy the functions.
2. Add a `startVoiceCall(calleeId, contextType, contextId)` callable that checks the two users share a `conversations` document, a `bookings` document, a `parcels` document or a `work_requests` document, then writes the `voice_calls` document itself and returns its id.
3. Switch the call launcher (`lib/providers/call_provider.dart`, `_repo.createCall`) to that callable.
4. Then set `voice_calls` create to `if false` for clients; the Admin SDK writes it.

**Interim mitigation if this cannot wait for the callable:** keep the client create, and add a rate limit and a block list. Rules cannot count documents, so this needs either the callable or a Cloud Function that observes `voice_calls` creates and closes abusive callers. Neither is a repository-only change.

---

## What this branch did do in the same area

- A deleted account can no longer keep writing: `deleted_accounts/{uid}` is written with the deletion and consulted by `isActiveUser()` in both rulesets (`84e292c`).
- Every callable is rate limited per caller, which bounds the write volume of the first hole and the ring volume of the second once the writes move to callables (`5159cd4`).
- The rules no longer exceed Firestore's expression cap on realistic documents, so an owner can save a profile, a parcel and a work request again (`33ae16c`, `3f90ff0`).
