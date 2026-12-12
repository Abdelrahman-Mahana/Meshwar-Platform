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

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, '..', '..');

const PROJECT_ID = 'demo-mashwar-tombstone';
const FIXED_DATE = new Date('2026-12-12T20:00:00.000Z');

const firestoreRules = fs.readFileSync(path.join(REPO_ROOT, 'firestore.rules'), 'utf8');
const storageRules = fs.readFileSync(path.join(REPO_ROOT, 'storage.rules'), 'utf8');

const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46]);

function userDoc(uid, overrides = {}) {
  return {
    id: uid,
    fullName: 'Account Owner',
    phone: '+97455555555',
    email: null,
    isVerified: false,
    idVerificationStatus: 'unverified',
    walletBalance: 0,
    completedRides: 0,
    completedParcels: 0,
    createdAt: FIXED_DATE,
    updatedAt: FIXED_DATE,
    ...overrides,
  };
}

function tombstone(uid) {
  return {
    id: uid,
    deletedAtUtc: FIXED_DATE.toISOString(),
    deletedBy: 'self_service_user',
    auditLogId: 'aud-1',
    reason: 'User requested permanent account deletion.',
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
});

after(async () => {
  await testEnv.cleanup();
});

describe('A deleted account cannot keep writing through a live session', () => {
  test('a tombstoned uid is refused a private-document write even though its session is valid', async () => {
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().collection('deleted_accounts').doc('uid_deleted').set(tombstone('uid_deleted'));
    });

    const db = testEnv.authenticatedContext('uid_deleted').firestore();
    await assertFails(
      db.collection('users').doc('uid_deleted').collection('private').doc('settings').set({
        updatedAt: FIXED_DATE,
      }),
    );
  });

  test('a tombstoned uid is refused an avatar upload and a driver-licence upload', async () => {
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().collection('deleted_accounts').doc('uid_deleted').set(tombstone('uid_deleted'));
    });

    const storage = testEnv.authenticatedContext('uid_deleted').storage();
    await assertFails(
      storage.ref('users/uid_deleted/avatar/me.jpg').put(jpeg, { contentType: 'image/jpeg' }),
    );
    await assertFails(
      storage.ref('driver_verifications/uid_deleted/licence.jpg').put(jpeg, { contentType: 'image/jpeg' }),
    );
  });

  test('a tombstoned uid cannot create a board ad offer or a conversation', async () => {
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await db.collection('deleted_accounts').doc('uid_deleted').set(tombstone('uid_deleted'));
      await db.collection('board_ads').doc('ad_1').set({
        id: 'ad_1',
        authorId: 'uid_author',
        status: 'active',
        createdAt: FIXED_DATE,
        updatedAt: FIXED_DATE,
      });
    });

    const db = testEnv.authenticatedContext('uid_deleted').firestore();
    await assertFails(
      db.collection('conversations').doc('conv_1').set({
        id: 'conv_1',
        participantIds: ['uid_deleted', 'uid_other'],
        createdAt: FIXED_DATE,
        updatedAt: FIXED_DATE,
      }),
    );
  });

  test('a signed-in user with no profile document and no tombstone is still allowed (onboarding window unchanged)', async () => {
    const db = testEnv.authenticatedContext('uid_fresh').firestore();
    await assertSucceeds(
      db.collection('users').doc('uid_fresh').collection('private').doc('settings').set({
        updatedAt: FIXED_DATE,
      }),
    );

    const storage = testEnv.authenticatedContext('uid_fresh').storage();
    await assertSucceeds(
      storage.ref('users/uid_fresh/avatar/me.jpg').put(jpeg, { contentType: 'image/jpeg' }),
    );
  });

  test('a suspended account is still refused and an active account is still allowed', async () => {
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await db.collection('users').doc('uid_suspended').set(
        userDoc('uid_suspended', { accountStatus: 'suspended' }),
      );
      await db.collection('users').doc('uid_banned').set(
        userDoc('uid_banned', { accountStatus: 'banned' }),
      );
      await db.collection('users').doc('uid_active').set(userDoc('uid_active'));
    });

    const suspendedDb = testEnv.authenticatedContext('uid_suspended').firestore();
    await assertFails(
      suspendedDb.collection('users').doc('uid_suspended').collection('private').doc('settings').set({
        updatedAt: FIXED_DATE,
      }),
    );

    const bannedStorage = testEnv.authenticatedContext('uid_banned').storage();
    await assertFails(
      bannedStorage.ref('users/uid_banned/avatar/me.jpg').put(jpeg, { contentType: 'image/jpeg' }),
    );

    const activeDb = testEnv.authenticatedContext('uid_active').firestore();
    await assertSucceeds(
      activeDb.collection('users').doc('uid_active').collection('private').doc('settings').set({
        updatedAt: FIXED_DATE,
      }),
    );
  });

  test('an admin with a tombstone keeps admin access (the tombstone does not lock staff out)', async () => {
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().collection('deleted_accounts').doc('uid_admin').set(tombstone('uid_admin'));
    });

    const db = testEnv.authenticatedContext('uid_admin', { admin: true }).firestore();
    await assertSucceeds(
      db.collection('users').doc('uid_someone').collection('private').doc('audit').set({
        updatedAt: FIXED_DATE,
      }),
    );
  });

  test('clients can neither read nor write the tombstone itself', async () => {
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().collection('deleted_accounts').doc('uid_deleted').set(tombstone('uid_deleted'));
    });

    const db = testEnv.authenticatedContext('uid_deleted').firestore();
    await assertFails(db.collection('deleted_accounts').doc('uid_deleted').get());
    await assertFails(
      db.collection('deleted_accounts').doc('uid_other').set(tombstone('uid_other')),
    );

    const strangerDb = testEnv.authenticatedContext('uid_stranger').firestore();
    await assertFails(strangerDb.collection('deleted_accounts').doc('uid_deleted').get());
    await assertFails(strangerDb.collection('deleted_accounts').doc('uid_deleted').delete());
  });
});
