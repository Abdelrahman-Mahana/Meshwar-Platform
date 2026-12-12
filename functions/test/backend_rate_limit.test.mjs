import { beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';

import {
  DEFAULT_RATE_LIMIT,
  RATE_LIMITS,
  consumeRateLimit,
  rateLimitExceededError,
  rateLimitFor,
  rateLimitWindowId,
} from '../lib/rateLimit.js';
import { InMemoryStore } from '../lib/store.js';

const NOW = new Date('2026-12-12T20:00:00.000Z');

describe('Per-caller rate limits', () => {
  let store;

  beforeEach(() => {
    store = new InMemoryStore();
  });

  test('every callable has a rule, and an unknown one falls back to a bounded default', () => {
    const operations = [
      'createWorkRequest',
      'submitWorkOffer',
      'withdrawWorkOffer',
      'acceptWorkOffer',
      'transitionWorkRequestStatus',
      'verifyHandoverAndComplete',
      'submitRequestRating',
      'recordPaymentStatus',
      'adminReviewProvider',
      'adminModerateWorkRequest',
      'setUserAccountStatus',
      'verifyParcelOtp',
      'deleteUserAccount',
    ];
    for (const operation of operations) {
      const rule = RATE_LIMITS[operation];
      assert.ok(rule, `${operation} has no rate limit`);
      assert.ok(rule.limit > 0 && rule.windowSeconds > 0);
    }

    assert.equal(rateLimitFor('someFutureCallable'), DEFAULT_RATE_LIMIT);
    assert.ok(DEFAULT_RATE_LIMIT.limit > 0);
  });

  test('calls up to the limit are allowed and the next one is refused', async () => {
    const rule = RATE_LIMITS.createWorkRequest;

    for (let i = 1; i <= rule.limit; i += 1) {
      const outcome = await consumeRateLimit(store, 'createWorkRequest', 'uid-alpha', NOW);
      assert.equal(outcome.allowed, true, `call ${i} should be allowed`);
      assert.equal(outcome.used, i);
    }

    const refused = await consumeRateLimit(store, 'createWorkRequest', 'uid-alpha', NOW);
    assert.equal(refused.allowed, false);
    assert.equal(refused.used, rule.limit);
    assert.ok(refused.retryAfterSeconds > 0);
  });

  test('one caller cannot spend another caller\'s budget', async () => {
    const rule = RATE_LIMITS.createWorkRequest;
    for (let i = 0; i < rule.limit; i += 1) {
      await consumeRateLimit(store, 'createWorkRequest', 'uid-alpha', NOW);
    }

    const other = await consumeRateLimit(store, 'createWorkRequest', 'uid-beta', NOW);
    assert.equal(other.allowed, true);
  });

  test('each operation has its own window', async () => {
    const rule = RATE_LIMITS.createWorkRequest;
    for (let i = 0; i < rule.limit; i += 1) {
      await consumeRateLimit(store, 'createWorkRequest', 'uid-alpha', NOW);
    }

    const otherOperation = await consumeRateLimit(store, 'submitWorkOffer', 'uid-alpha', NOW);
    assert.equal(otherOperation.allowed, true);
  });

  test('the counter resets in the next window', async () => {
    const rule = RATE_LIMITS.createWorkRequest;
    for (let i = 0; i < rule.limit; i += 1) {
      await consumeRateLimit(store, 'createWorkRequest', 'uid-alpha', NOW);
    }

    const nextWindow = new Date(NOW.getTime() + rule.windowSeconds * 1000 + 1000);
    const allowed = await consumeRateLimit(store, 'createWorkRequest', 'uid-alpha', nextWindow);
    assert.equal(allowed.allowed, true);
    assert.equal(allowed.used, 1);
  });

  test('the window id is stable inside a window and changes across it', () => {
    const rule = RATE_LIMITS.deleteUserAccount;
    const a = rateLimitWindowId('deleteUserAccount', 'uid-alpha', NOW, rule);
    const b = rateLimitWindowId('deleteUserAccount', 'uid-alpha', new Date(NOW.getTime() + 1000), rule);
    const c = rateLimitWindowId(
      'deleteUserAccount',
      'uid-alpha',
      new Date(NOW.getTime() + rule.windowSeconds * 1000),
      rule,
    );
    assert.equal(a, b);
    assert.notEqual(a, c);
  });

  test('a refused call maps to resource-exhausted with a retry hint', async () => {
    const rule = RATE_LIMITS.deleteUserAccount;
    for (let i = 0; i < rule.limit; i += 1) {
      await consumeRateLimit(store, 'deleteUserAccount', 'uid-alpha', NOW);
    }

    const refused = await consumeRateLimit(store, 'deleteUserAccount', 'uid-alpha', NOW);
    const error = rateLimitExceededError(refused);

    assert.equal(error.code, 'resource-exhausted');
    assert.match(error.message, /Too many 'deleteUserAccount' calls/);
    assert.equal(error.details.retryAfterSeconds, refused.retryAfterSeconds);
  });

  test('a broken counter store fails open rather than blocking the product', async () => {
    const broken = {
      runTransaction: async () => {
        throw new Error('firestore unavailable');
      },
    };

    const outcome = await consumeRateLimit(broken, 'createWorkRequest', 'uid-alpha', NOW);
    assert.equal(outcome.allowed, true);
  });
});
