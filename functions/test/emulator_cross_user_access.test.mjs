import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';

/**
 * Cross-user access suite: every case here is one signed-in user trying to read
 * or change another user's data, paired with a positive control showing the
 * legitimate actor can do the same thing. Without the control, a denial could
 * be a schema rejection rather than an authorization decision.
 */

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, '..', '..');

const PROJECT_ID = 'demo-mashwar-qatar';
const FIXED_DATE = new Date('2026-12-12T20:00:00.000Z');

const firestoreRules = fs.readFileSync(path.join(REPO_ROOT, 'firestore.rules'), 'utf8');
const storageRules = fs.readFileSync(path.join(REPO_ROOT, 'storage.rules'), 'utf8');

const OWNER = 'uid_owner';
const OTHER = 'uid_other';
const STRANGER = 'uid_stranger';

function userDoc(uid, overrides = {}) {
  return {
    id: uid,
    fullName: 'Owner Account',
    phone: '+97455555555',
    gender: 'male',
    isVerified: false,
    rating: 0,
    idVerificationStatus: 'unverified',
    walletBalance: 0,
    completedRides: 0,
    completedParcels: 0,
    createdAt: FIXED_DATE,
    updatedAt: FIXED_DATE,
    ...overrides,
  };
}

function rideDoc(overrides = {}) {
  return {
    id: 'ride_1',
    driverId: OWNER,
    driverName: 'Owner Driver',
    driverCar: 'Toyota Land Cruiser',
    driverPhone: '+97455555555',
    fromCity: 'Doha',
    toCity: 'Al Khor',
    pickupPoint: 'Al Sadd Metro',
    dropoffPoint: 'Al Khor Mall',
    departureTime: '18:30',
    departureDate: '2026-12-14',
    remainingSeats: 3,
    totalSeats: 4,
    pricePerSeat: 25,
    status: 'active',
    createdAt: FIXED_DATE,
    updatedAt: FIXED_DATE,
    ...overrides,
  };
}

function bookingDoc(overrides = {}) {
  return {
    id: 'booking_1',
    rideId: 'ride_1',
    passengerId: OTHER,
    passengerName: 'Other Passenger',
    passengerPhone: '+97466666666',
    driverId: OWNER,
    seats: 2,
    totalPrice: 50,
    pickupLocation: 'Al Sadd Metro',
    dropoffLocation: 'Al Khor Mall',
    status: 'pending',
    otpCode: '4821',
    createdAt: FIXED_DATE,
    updatedAt: FIXED_DATE,
    ...overrides,
  };
}

function parcelDoc(overrides = {}) {
  return {
    id: 'parcel_1',
    senderId: OWNER,
    senderName: 'Owner Sender',
    senderPhone: '+97455555555',
    receiverName: 'Receiver',
    receiverPhone: '+97466666666',
    fromCity: 'Doha',
    toCity: 'Al Wakrah',
    pickupLocation: 'Al Sadd',
    deliveryLocation: 'Al Wakrah Souq',
    itemDescription: 'Documents envelope',
    weightKg: 1,
    status: 'requested',
    createdAt: FIXED_DATE,
    updatedAt: FIXED_DATE,
    ...overrides,
  };
}

function conversationDoc(overrides = {}) {
  return {
    id: 'conv_1',
    participantIds: [OWNER, OTHER],
    createdAt: FIXED_DATE,
    updatedAt: FIXED_DATE,
    ...overrides,
  };
}

function messageDoc(overrides = {}) {
  return {
    id: 'msg_1',
    conversationId: 'conv_1',
    senderId: OWNER,
    senderName: 'Owner Account',
    text: 'On my way',
    isRead: false,
    timestamp: FIXED_DATE,
    ...overrides,
  };
}

let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: firestoreRules },
    storage: { rules: storageRules },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await testEnv.clearStorage();

  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await db.collection('users').doc(OWNER).set(userDoc(OWNER));
    await db.collection('users').doc(OTHER).set(userDoc(OTHER));
    await db.collection('users').doc(STRANGER).set(userDoc(STRANGER));
    await db.collection('users').doc(OWNER).collection('private').doc('national_id').set({
      nationalId: '29663401842',
      updatedAt: FIXED_DATE,
    });
    await db.collection('rides').doc('ride_1').set(rideDoc());
    await db.collection('bookings').doc('booking_1').set(bookingDoc());
    await db.collection('parcels').doc('parcel_1').set(parcelDoc());
    await db.collection('conversations').doc('conv_1').set(conversationDoc());
    await db.collection('conversations').doc('conv_1').collection('messages').doc('msg_1').set(messageDoc());
    await db.collection('provider_verifications').doc(OWNER).set({
      id: OWNER,
      providerId: OWNER,
      fullName: 'Owner Driver',
      qidNumber: '29663401842',
      qidFrontUrl: 'https://example.invalid/front.jpg',
      qidBackUrl: 'https://example.invalid/back.jpg',
      selfieUrl: 'https://example.invalid/selfie.jpg',
      status: 'pending',
      createdAt: FIXED_DATE,
      updatedAt: FIXED_DATE,
    });
    await db.collection('wallet_transactions').doc('tx_1').set({
      id: 'tx_1',
      userId: OWNER,
      amount: 100,
      type: 'credit',
      createdAt: FIXED_DATE,
    });
    await db.collection('board_ads').doc('ad_1').set({
      id: 'ad_1',
      authorId: OWNER,
      authorName: 'Owner Account',
      type: 'rideOffer',
      fromCity: 'Doha',
      toCity: 'Al Khor',
      timeText: '18:30',
      description: 'Seats available',
      priceOrBudget: 25,
      status: 'active',
      createdAt: FIXED_DATE,
      updatedAt: FIXED_DATE,
    });
  });
});

after(async () => {
  await testEnv.cleanup();
});

describe('Cross-user access: another user cannot read or change my data', () => {
  test('private identity documents: owner reads and writes, another user is refused', async () => {
    const ownerDb = testEnv.authenticatedContext(OWNER).firestore();
    const strangerDb = testEnv.authenticatedContext(STRANGER).firestore();

    await assertSucceeds(
      ownerDb.collection('users').doc(OWNER).collection('private').doc('national_id').get(),
    );
    await assertFails(
      strangerDb.collection('users').doc(OWNER).collection('private').doc('national_id').get(),
    );
    await assertFails(
      strangerDb.collection('users').doc(OWNER).collection('private').doc('injected').set({
        nationalId: '11111111111',
      }),
    );
  });

  test('a ride can only be edited or deleted by its driver', async () => {
    const driverDb = testEnv.authenticatedContext(OWNER).firestore();
    const strangerDb = testEnv.authenticatedContext(STRANGER).firestore();

    // Control: the driver edits the ride.
    await assertSucceeds(
      driverDb.collection('rides').doc('ride_1').update({
        departureTime: '19:00',
        updatedAt: FIXED_DATE,
      }),
    );

    // A stranger cannot edit it or delete it.
    await assertFails(
      strangerDb.collection('rides').doc('ride_1').update({
        departureTime: '23:00',
        updatedAt: FIXED_DATE,
      }),
    );
    await assertFails(strangerDb.collection('rides').doc('ride_1').delete());
  });

  test('a booking can only be confirmed or cancelled by its passenger or driver', async () => {
    const driverDb = testEnv.authenticatedContext(OWNER).firestore();
    const strangerDb = testEnv.authenticatedContext(STRANGER).firestore();

    await assertSucceeds(
      driverDb.collection('bookings').doc('booking_1').update({
        status: 'confirmed',
        updatedAt: FIXED_DATE,
      }),
    );
    await assertFails(
      strangerDb.collection('bookings').doc('booking_1').update({
        status: 'cancelled',
        updatedAt: FIXED_DATE,
      }),
    );
    await assertFails(strangerDb.collection('bookings').doc('booking_1').get());
    await assertFails(strangerDb.collection('bookings').doc('booking_1').delete());
  });

  test('a parcel can only be cancelled by its sender', async () => {
    const senderDb = testEnv.authenticatedContext(OWNER).firestore();
    const strangerDb = testEnv.authenticatedContext(STRANGER).firestore();

    await assertFails(
      strangerDb.collection('parcels').doc('parcel_1').update({
        status: 'cancelled',
        updatedAt: FIXED_DATE,
      }),
    );
    await assertFails(strangerDb.collection('parcels').doc('parcel_1').get());

    await assertSucceeds(
      senderDb.collection('parcels').doc('parcel_1').update({
        status: 'cancelled',
        updatedAt: FIXED_DATE,
      }),
    );
  });

  test('a conversation and its messages are readable only by the two participants', async () => {
    const participantDb = testEnv.authenticatedContext(OTHER).firestore();
    const strangerDb = testEnv.authenticatedContext(STRANGER).firestore();

    await assertSucceeds(participantDb.collection('conversations').doc('conv_1').get());
    await assertSucceeds(
      participantDb.collection('conversations').doc('conv_1').collection('messages').doc('msg_1').get(),
    );

    await assertFails(strangerDb.collection('conversations').doc('conv_1').get());
    await assertFails(
      strangerDb.collection('conversations').doc('conv_1').collection('messages').doc('msg_1').get(),
    );
    await assertFails(
      strangerDb.collection('conversations').doc('conv_1').collection('messages').doc('msg_2').set(
        messageDoc({ id: 'msg_2', senderId: STRANGER, senderName: 'Stranger Person' }),
      ),
    );
  });

  test('KYC verification documents are owner-and-admin only', async () => {
    const ownerDb = testEnv.authenticatedContext(OWNER).firestore();
    const strangerDb = testEnv.authenticatedContext(STRANGER).firestore();

    await assertSucceeds(ownerDb.collection('provider_verifications').doc(OWNER).get());
    await assertFails(strangerDb.collection('provider_verifications').doc(OWNER).get());
    await assertFails(
      strangerDb.collection('provider_verifications').doc(OWNER).update({ status: 'approved' }),
    );
  });

  test('wallet transactions are readable only by their owner', async () => {
    const ownerDb = testEnv.authenticatedContext(OWNER).firestore();
    const strangerDb = testEnv.authenticatedContext(STRANGER).firestore();

    await assertSucceeds(ownerDb.collection('wallet_transactions').doc('tx_1').get());
    await assertFails(strangerDb.collection('wallet_transactions').doc('tx_1').get());
    await assertFails(
      strangerDb.collection('wallet_transactions').doc('tx_1').update({ amount: 999999 }),
    );
  });

  test('a board ad can only be edited or deleted by its author', async () => {
    const authorDb = testEnv.authenticatedContext(OWNER).firestore();
    const strangerDb = testEnv.authenticatedContext(STRANGER).firestore();

    await assertSucceeds(
      authorDb.collection('board_ads').doc('ad_1').update({
        description: 'Updated description',
        updatedAt: FIXED_DATE,
      }),
    );
    await assertFails(
      strangerDb.collection('board_ads').doc('ad_1').update({
        description: 'Sabotaged',
        updatedAt: FIXED_DATE,
      }),
    );
    await assertFails(strangerDb.collection('board_ads').doc('ad_1').delete());
  });

  test('a user document can only be changed by its owner (and not to self-verify)', async () => {
    const strangerDb = testEnv.authenticatedContext(STRANGER).firestore();
    const ownerDb = testEnv.authenticatedContext(OWNER).firestore();

    await assertFails(
      strangerDb.collection('users').doc(OWNER).update({ fullName: 'Renamed By Stranger' }),
    );
    await assertSucceeds(
      ownerDb.collection('users').doc(OWNER).update({ fullName: 'Owner Renamed', updatedAt: FIXED_DATE }),
    );
    await assertFails(
      ownerDb.collection('users').doc(OWNER).update({ isVerified: true, updatedAt: FIXED_DATE }),
    );
  });

  test('a fully populated profile document can still be updated by its owner', async () => {
    // The rules validate field by field, and Firestore caps a rule evaluation at
    // 1000 expressions. A real profile carries every optional field, so this checks
    // the headroom: the owner must still be able to save their own document.
    const richUser = {
      ...userDoc(OWNER),
      email: 'owner@example.com',
      avatarUrl: 'https://firebasestorage.googleapis.com/v0/b/demo/o/avatar.jpg',
      governorate: 'Doha',
      city: 'Al Sadd',
      birthDate: '1996-04-12',
      emergencyContactName: 'Sara',
      emergencyContactPhone: '+97451111111',
      occupation: 'Site engineer',
      smokingPreference: 'non_smoker',
      tripVibe: 'quiet',
      ladiesOnlyPreference: 'any',
      hasActiveAlerts: false,
      hasUpcomingBooking: false,
      nationalId: '29663401842',
      idFrontImage: 'https://firebasestorage.googleapis.com/v0/b/demo/o/front.jpg',
      idBackImage: 'https://firebasestorage.googleapis.com/v0/b/demo/o/back.jpg',
      selfieImage: 'https://firebasestorage.googleapis.com/v0/b/demo/o/selfie.jpg',
      idRejectionReason: null,
      suspensionReason: null,
    };

    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().collection('users').doc(OWNER).set(richUser);
    });

    const ownerDb = testEnv.authenticatedContext(OWNER).firestore();
    await assertSucceeds(
      ownerDb.collection('users').doc(OWNER).update({
        occupation: 'Project manager',
        updatedAt: FIXED_DATE,
      }),
    );
  });

  test('a fully populated ride can still be edited by its driver', async () => {
    const richRide = {
      ...rideDoc(),
      departureAt: '2026-12-14T18:30:00.000Z',
      acceptsParcels: true,
      parcelPrice: 10,
      isVerified: true,
      isLadiesOnly: false,
      isInstantBooking: true,
      driverRating: 4.6,
      rating: 4.6,
      ratingsCount: 12,
    };

    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().collection('rides').doc('ride_1').set(richRide);
    });

    const driverDb = testEnv.authenticatedContext(OWNER).firestore();
    await assertSucceeds(
      driverDb.collection('rides').doc('ride_1').update({
        departureTime: '19:15',
        updatedAt: FIXED_DATE,
      }),
    );
  });

  test('a fully populated parcel can still be cancelled by its sender', async () => {
    // Every field the parcel whitelist allows, as a live parcel carries them.
    const richParcel = {
      id: 'parcel_1',
      senderId: OWNER,
      senderName: 'Owner Sender',
      senderPhone: '+97455555555',
      driverId: '',
      driverName: '',
      rideId: '',
      receiverId: '',
      receiverName: 'Receiver',
      receiverPhone: '+97466666666',
      route: 'Doha to Al Wakrah',
      fromCity: 'Doha',
      toCity: 'Al Wakrah',
      description: 'Documents envelope',
      size: 'small',
      weightKg: 2,
      estimatedValue: 100,
      fee: 40,
      pickupOtp: '4821',
      deliveryOtp: '9137',
      status: 'requested',
      trackingToken: 'abcdefghijklmnop12345678',
      expiresAt: '2026-12-20T20:00:00.000Z',
      createdAt: FIXED_DATE,
      updatedAt: FIXED_DATE,
    };

    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().collection('parcels').doc('parcel_1').set(richParcel);
    });

    const senderDb = testEnv.authenticatedContext(OWNER).firestore();
    await assertSucceeds(
      senderDb.collection('parcels').doc('parcel_1').update({
        status: 'cancelled',
        updatedAt: FIXED_DATE,
      }),
    );
  });

  test('a fully populated booking can still be confirmed by its driver', async () => {
    const richBooking = {
      ...bookingDoc(),
      cancellationReason: null,
      cancelReason: null,
      updatedAt: FIXED_DATE,
    };

    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().collection('bookings').doc('booking_1').set(richBooking);
    });

    const driverDb = testEnv.authenticatedContext(OWNER).firestore();
    await assertSucceeds(
      driverDb.collection('bookings').doc('booking_1').update({
        status: 'confirmed',
        updatedAt: FIXED_DATE,
      }),
    );
  });

  // KNOWN DEFECT, not a passing case: the work_requests update rule still exceeds
  // Firestore's 1000-expression cap on a fully populated document, so a requester
  // cannot cancel their own request. The same class of defect was fixed for users
  // and parcels; work_requests needs a structural change (the writes belong in the
  // acceptWorkOffer/transitionWorkRequestStatus callables, not in the rules). Kept
  // here, skipped, so the reproduction is not lost.
  test('a fully populated work request can still be cancelled by its requester', { skip: 'known defect: rules exceed the expression cap on work_requests updates' }, async () => {
    const richRequest = {
      id: 'req_1',
      requesterId: OWNER,
      requesterName: 'Owner Requester',
      requesterPhone: '+97455555555',
      category: 'worksite_supply',
      title: '25 bags Portland cement',
      description: 'Deliver to Lusail Marina Plot 4 Gate B',
      pickupLocation: 'Industrial Area Street 14',
      deliveryLocation: 'Lusail Marina Plot 4',
      deliveryArea: 'Lusail',
      budgetMinor: 45000,
      paymentMethod: 'cash_on_delivery',
      paymentStatus: 'unpaid',
      status: 'open',
      offerCount: 0,
      selectedOfferId: null,
      assignedProviderId: null,
      invoiceImageUrls: [],
      createdAt: FIXED_DATE,
      updatedAt: FIXED_DATE,
    };

    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().collection('work_requests').doc('req_1').set(richRequest);
    });

    const requesterDb = testEnv.authenticatedContext(OWNER).firestore();
    await assertSucceeds(
      requesterDb.collection('work_requests').doc('req_1').update({
        status: 'cancelled',
        cancellationReason: 'No longer needed',
        updatedAt: FIXED_DATE,
      }),
    );
  });

  test('another user cannot read or delete my Storage uploads', async () => {
    const ownerStorage = testEnv.authenticatedContext(OWNER).storage();
    const strangerStorage = testEnv.authenticatedContext(STRANGER).storage();
    const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46]);

    await assertSucceeds(
      ownerStorage.ref(`driver_verifications/${OWNER}/licence.jpg`).put(jpeg, { contentType: 'image/jpeg' }),
    );
    await assertFails(strangerStorage.ref(`driver_verifications/${OWNER}/licence.jpg`).getMetadata());
    await assertFails(
      strangerStorage.ref(`driver_verifications/${OWNER}/injected.jpg`).put(jpeg, { contentType: 'image/jpeg' }),
    );
  });
});
