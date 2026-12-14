import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';

import { CALLABLE_RUNTIME, FUNCTION_REGION } from '../lib/runtime.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const FUNCTIONS_ROOT = path.resolve(__dirname, '..');
const REPO_ROOT = path.resolve(FUNCTIONS_ROOT, '..');

const packageJson = JSON.parse(fs.readFileSync(path.join(FUNCTIONS_ROOT, 'package.json'), 'utf8'));
const firebaseJson = JSON.parse(fs.readFileSync(path.join(REPO_ROOT, 'firebase.json'), 'utf8'));

describe('Callable runtime configuration', () => {
  test('the functions run on a supported Node runtime, not the end-of-life 20', () => {
    const declared = String(packageJson.engines?.node ?? '');
    const major = Number(declared.replace(/[^0-9]/g, ''));
    assert.ok(
      major >= 22,
      `functions/package.json engines.node is '${declared}'; Node 20 reached end of life in April 2026`,
    );

    const codebase = firebaseJson.functions.find((f) => f.source === 'functions');
    assert.ok(codebase, 'firebase.json declares the functions codebase');
    assert.equal(codebase.runtime, 'nodejs22');
  });

  test('every callable is bounded: timeout, memory, instance ceiling and concurrency', () => {
    assert.equal(CALLABLE_RUNTIME.region, FUNCTION_REGION);
    assert.equal(FUNCTION_REGION, 'europe-west1');

    assert.equal(typeof CALLABLE_RUNTIME.timeoutSeconds, 'number');
    assert.ok(CALLABLE_RUNTIME.timeoutSeconds > 0 && CALLABLE_RUNTIME.timeoutSeconds <= 540);

    assert.match(CALLABLE_RUNTIME.memory, /^(128|256|512)MiB|^[1248]GiB$/);

    assert.equal(typeof CALLABLE_RUNTIME.maxInstances, 'number');
    assert.ok(
      CALLABLE_RUNTIME.maxInstances > 0 && CALLABLE_RUNTIME.maxInstances <= 100,
      'an instance ceiling must exist so one abuser cannot scale the bill without limit',
    );

    assert.equal(typeof CALLABLE_RUNTIME.concurrency, 'number');
    assert.ok(CALLABLE_RUNTIME.concurrency > 0 && CALLABLE_RUNTIME.concurrency <= 1000);
  });

  test('App Check enforcement is not switched on ahead of the client', () => {
    assert.ok(
      !('enforceAppCheck' in CALLABLE_RUNTIME),
      'enforceAppCheck would reject every call from the shipped client, which registers no App Check token',
    );
  });
});
