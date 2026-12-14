import { describe, test } from 'node:test';
import assert from 'node:assert/strict';

import { HttpsError } from 'firebase-functions/v2/https';

import {
  GENERIC_INTERNAL_MESSAGE,
  toCallableError,
} from '../lib/observability.js';
import { DomainError } from '../lib/types.js';

function recorder() {
  const entries = [];
  return {
    entries,
    warn(message, fields) {
      entries.push({ level: 'warn', message, fields });
    },
    error(message, fields) {
      entries.push({ level: 'error', message, fields });
    },
  };
}

describe('Callable error mapping (no internal detail reaches the caller)', () => {
  test('an unexpected error is logged with its stack and returned as a generic message', () => {
    const logger = recorder();
    const raw = new Error(
      "ENOENT: no such file or directory, open '/srv/secrets/mashwar-service-account.json'",
    );

    const mapped = toCallableError(raw, {
      operation: 'createWorkRequest',
      uid: 'uid-alpha',
      logger,
    });

    assert.ok(mapped instanceof HttpsError);
    assert.equal(mapped.code, 'internal');
    assert.equal(mapped.message, GENERIC_INTERNAL_MESSAGE);
    assert.ok(
      !mapped.message.includes('secrets'),
      'the caller must not learn an internal path',
    );

    assert.equal(logger.entries.length, 1);
    const entry = logger.entries[0];
    assert.equal(entry.level, 'error');
    assert.equal(entry.message, 'callable_failed');
    assert.equal(entry.fields.operation, 'createWorkRequest');
    assert.equal(entry.fields.uid, 'uid-alpha');
    assert.equal(entry.fields.errorName, 'Error');
    assert.match(entry.fields.errorMessage, /mashwar-service-account\.json/);
    assert.ok(entry.fields.stack.includes('Error'), 'the stack is recorded');
  });

  test('a Firestore failure message is never echoed to the caller', () => {
    const logger = recorder();
    const raw = new Error(
      '6 ALREADY_EXISTS: Document already exists: projects/mashwar-qatar-2026-ec99d/databases/(default)/documents/work_requests/req_1',
    );

    const mapped = toCallableError(raw, {
      operation: 'createWorkRequest',
      uid: 'uid-beta',
      logger,
    });

    assert.equal(mapped.message, GENERIC_INTERNAL_MESSAGE);
    assert.ok(!mapped.message.includes('work_requests'));
    assert.ok(!mapped.message.includes('mashwar-qatar-2026-ec99d'));
  });

  test('a domain rejection keeps its authored message and is logged as a warning', () => {
    const logger = recorder();

    const mapped = toCallableError(
      new DomainError('permission-denied', 'Only the assigned provider may verify handover.'),
      { operation: 'verifyHandoverAndComplete', uid: 'uid-gamma', logger },
    );

    assert.equal(mapped.code, 'permission-denied');
    assert.equal(mapped.message, 'Only the assigned provider may verify handover.');
    assert.equal(logger.entries.length, 1);
    assert.equal(logger.entries[0].level, 'warn');
    assert.equal(logger.entries[0].message, 'callable_rejected');
    assert.equal(logger.entries[0].fields.operation, 'verifyHandoverAndComplete');
  });

  test('an HttpsError thrown by a handler is returned unchanged', () => {
    const logger = recorder();
    const original = new HttpsError('failed-precondition', 'Handover code has expired.');

    const mapped = toCallableError(original, {
      operation: 'verifyHandoverAndComplete',
      uid: 'uid-delta',
      logger,
    });

    assert.equal(mapped, original);
    assert.equal(logger.entries[0].level, 'warn');
  });

  test('a thrown non-Error value is still handled and logged', () => {
    const logger = recorder();

    const mapped = toCallableError('boom', {
      operation: 'recordPaymentStatus',
      uid: null,
      logger,
    });

    assert.equal(mapped.code, 'internal');
    assert.equal(mapped.message, GENERIC_INTERNAL_MESSAGE);
    assert.equal(logger.entries[0].fields.uid, null);
    assert.equal(logger.entries[0].fields.errorMessage, 'boom');
  });

  test('mapping works without a logger (no crash, same caller-facing result)', () => {
    const mapped = toCallableError(new Error('internal detail'), {
      operation: 'submitWorkOffer',
      uid: 'uid-epsilon',
    });

    assert.equal(mapped.code, 'internal');
    assert.equal(mapped.message, GENERIC_INTERNAL_MESSAGE);
  });
});
