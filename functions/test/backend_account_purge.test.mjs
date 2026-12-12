import { beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';

import { deleteUserAccount } from '../lib/handlers.js';
import { InMemoryStore } from '../lib/store.js';

const UID = 'uid-account-owner';
const NOW = new Date('2026-12-12T20:00:00.000Z');

function context(uid = UID) {
  return { uid, tokenClaims: { admin: false } };
}

function seedUserData(store) {
  store.seed('users', UID, {
    id: UID,
    fullName: 'Account Owner',
    phone: '+97455555555',
    isVerified: true,
    walletBalance: 0,
    accountStatus: 'active',
    createdAt: NOW,
    updatedAt: NOW,
  });
  store.seed('provider_profiles', UID, {
    id: UID,
    userId: UID,
    approvalStatus: 'approved',
    ratingAvg: 4.5,
    ratingCount: 2,
    createdAt: NOW,
    updatedAt: NOW,
  });
  store.seed('provider_verifications', UID, {
    id: UID,
    providerId: UID,
    qidNumber: '29663401842',
    qidFrontUrl: 'https://example.invalid/front.jpg',
    status: 'approved',
    createdAt: NOW,
    updatedAt: NOW,
  });
  store.seed('business_profiles', UID, {
    id: UID,
    userId: UID,
    companyName: 'Al Maha Contracting',
    createdAt: NOW,
    updatedAt: NOW,
  });
  store.seed('driver_verifications', UID, {
    id: UID,
    userId: UID,
    licenseUrl: 'https://example.invalid/licence.jpg',
    status: 'approved',
    createdAt: NOW,
  });
  store.seed(`users/${UID}/private`, 'national_id', {
    nationalId: '29663401842',
    updatedAt: NOW,
  });
  store.seed(`users/${UID}/private`, 'emergency_contact', {
    phone: '+97450000000',
    updatedAt: NOW,
  });

  // Records that belong to the user alone.
  store.seed('notifications', 'ntf-1', { id: 'ntf-1', userId: UID, title: 'a', body: 'b' });
  store.seed('notifications', 'ntf-2', { id: 'ntf-2', userId: UID, title: 'c', body: 'd' });
  store.seed('notifications', 'ntf-other', {
    id: 'ntf-other',
    userId: 'uid-someone-else',
    title: 'keep',
    body: 'keep',
  });
  store.seed('work_offers', 'offer-1', {
    id: 'offer-1',
    requestId: 'req-keep',
    providerId: UID,
    status: 'withdrawn',
  });
  store.seed('route_alerts', 'alert-1', { id: 'alert-1', userId: UID, isActive: true });
  store.seed('ratings', 'rating-1', {
    id: 'rating-1',
    requestId: 'req-keep',
    fromUserId: UID,
    toUserId: 'uid-other',
    stars: 5,
  });
  store.seed('ratings', 'rating-keep', {
    id: 'rating-keep',
    requestId: 'req-keep',
    fromUserId: 'uid-other',
    toUserId: UID,
    stars: 4,
  });
}

describe('deleteUserAccount purges the whole account', () => {
  let store;

  beforeEach(() => {
    store = new InMemoryStore();
  });

  test('removes identity documents, private documents and the user-owned records', async () => {
    seedUserData(store);

    const result = await deleteUserAccount(store, context(), {}, {
      now: () => NOW,
      purgeStoragePrefix: async () => 3,
    });

    // Identity documents are gone.
    assert.equal(store.getDoc('users', UID), null);
    assert.equal(store.getDoc('provider_profiles', UID), null);
    assert.equal(store.getDoc('provider_verifications', UID), null);
    assert.equal(store.getDoc('business_profiles', UID), null);
    assert.equal(store.getDoc('driver_verifications', UID), null);
    assert.equal(store.getDoc(`users/${UID}/private`, 'national_id'), null);
    assert.equal(store.getDoc(`users/${UID}/private`, 'emergency_contact'), null);

    // Records the user alone owned are purged; other users' rows are untouched.
    assert.equal(store.getDoc('notifications', 'ntf-1'), null);
    assert.equal(store.getDoc('notifications', 'ntf-2'), null);
    assert.notEqual(store.getDoc('notifications', 'ntf-other'), null);
    assert.equal(store.getDoc('work_offers', 'offer-1'), null);
    assert.equal(store.getDoc('route_alerts', 'alert-1'), null);
    assert.equal(store.getDoc('ratings', 'rating-1'), null);
    assert.notEqual(store.getDoc('ratings', 'rating-keep'), null);

    assert.equal(result.purgedRecords.notifications, 2);
    assert.equal(result.purgedRecords.work_offers, 1);
    assert.equal(result.purgedRecords.route_alerts, 1);
    assert.equal(result.purgedRecords.ratings, 1);
    assert.equal(result.storageFilesDeleted, 3);
    assert.equal(result.storagePurgeError, null);
  });

  test('passes the account Storage prefixes to the purge and records the count', async () => {
    seedUserData(store);
    const seen = [];

    const result = await deleteUserAccount(store, context(), {}, {
      now: () => NOW,
      purgeStoragePrefix: async (prefixes) => {
        seen.push(...prefixes);
        return 7;
      },
    });

    assert.deepEqual(seen.sort(), [
      `disputes/${UID}/`,
      `driver_verifications/${UID}/`,
      `provider_verifications/${UID}/`,
      `users/${UID}/`,
    ]);
    assert.equal(result.storageFilesDeleted, 7);
  });

  test('a Storage failure is recorded in the completion entry, not thrown', async () => {
    seedUserData(store);

    const result = await deleteUserAccount(store, context(), {}, {
      now: () => NOW,
      purgeStoragePrefix: async () => {
        throw new Error('bucket mashwar-qatar-2026-ec99d.firebasestorage.app does not exist');
      },
    });

    assert.equal(result.storageFilesDeleted, 0);
    assert.match(result.storagePurgeError, /does not exist/);
  });

  test('writes a start entry inside the transaction and a completion entry with the counts', async () => {
    seedUserData(store);

    const result = await deleteUserAccount(store, context(), {}, {
      now: () => NOW,
      purgeStoragePrefix: async () => 0,
    });

    const audit = store.listCollection('admin_audit_logs').map((m) => m.data);
    const start = audit.find((d) => d.action === 'delete_user_account');
    const completion = audit.find((d) => d.action === 'delete_user_account_completed');

    assert.ok(start, 'the start entry is written with the identity deletion');
    assert.equal(start.targetEntityId, UID);
    assert.equal(start.newState.phase, 'identity_removed');
    assert.deepEqual(
      [...start.newState.deletedPrivateDocumentIds].sort(),
      ['emergency_contact', 'national_id'],
    );

    assert.ok(completion, 'the completion entry records the purge');
    assert.equal(completion.newState.purgedRecords.notifications, 2);
    assert.equal(completion.previousState.auditLogId, result.auditLogId);
  });

  test('cancels the caller open requests and keeps the request history', async () => {
    seedUserData(store);
    store.seed('work_requests', 'req-open', {
      id: 'req-open',
      requesterId: UID,
      title: 'Cement delivery',
      status: 'open',
      budgetMinor: 45000,
    });

    const result = await deleteUserAccount(store, context(), {}, { now: () => NOW });

    const request = store.getDoc('work_requests', 'req-open');
    assert.equal(request.status, 'cancelled');
    assert.equal(request.cancellationReason, 'Account deleted by requester.');
    assert.deepEqual(result.cancelledOpenRequestIds, ['req-open']);

    const events = store
      .listCollection('request_events')
      .map((m) => m.data)
      .filter((e) => e.type === 'account_deleted_cancel');
    assert.equal(events.length, 1);
    assert.equal(events[0].requestId, 'req-open');
  });

  test('refuses to delete while an active request exists and changes nothing', async () => {
    seedUserData(store);
    store.seed('work_requests', 'req-active', {
      id: 'req-active',
      requesterId: UID,
      title: 'Cement delivery',
      status: 'in_transit',
    });

    await assert.rejects(
      () => deleteUserAccount(store, context(), {}, { now: () => NOW }),
      (err) => err.code === 'failed-precondition' && /active worksite request/.test(err.message),
    );

    assert.notEqual(store.getDoc('users', UID), null);
    assert.notEqual(store.getDoc(`users/${UID}/private`, 'national_id'), null);
    assert.equal(store.listCollection('admin_audit_logs').length, 0);
  });

  test('a failed write rolls the transaction back: no audit entry, no half-deleted profile', async () => {
    seedUserData(store);
    const broken = {
      runTransaction: async (fn) =>
        store.runTransaction(async (tx) => {
          const originalSet = tx.set;
          tx.set = async (collection, id, data) => {
            if (collection === 'admin_audit_logs') {
              throw new Error('permission denied writing admin_audit_logs');
            }
            return originalSet(collection, id, data);
          };
          return fn(tx);
        }),
    };

    await assert.rejects(
      () => deleteUserAccount(broken, context(), {}, { now: () => NOW }),
      /permission denied/,
    );

    assert.notEqual(store.getDoc('users', UID), null, 'the profile survives');
    assert.notEqual(store.getDoc(`users/${UID}/private`, 'national_id'), null);
  });

  test('is idempotent: a second run on an already-purged account does nothing harmful', async () => {
    seedUserData(store);
    await deleteUserAccount(store, context(), {}, { now: () => NOW });
    const before = store.listCollection('admin_audit_logs').length;

    const second = await deleteUserAccount(store, context(), {}, { now: () => NOW });

    assert.deepEqual(second.deletedCollections, []);
    assert.deepEqual(second.cancelledOpenRequestIds, []);
    assert.equal(second.purgedRecords.notifications, 0);
    assert.equal(store.listCollection('admin_audit_logs').length, before + 2);
  });
});
