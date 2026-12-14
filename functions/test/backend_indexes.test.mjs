import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '..', '..');
const indexesFile = path.join(REPO_ROOT, 'firestore.indexes.json');

const parsed = JSON.parse(fs.readFileSync(indexesFile, 'utf8'));

function shape(index) {
  return index.fields.map((f) => f.fieldPath).join(',');
}

function hasIndex(collectionGroup, fieldPaths) {
  const wanted = fieldPaths.join(',');
  return parsed.indexes.some(
    (i) => i.collectionGroup === collectionGroup && shape(i) === wanted,
  );
}

describe('Composite indexes cover the ride search the product runs', () => {
  test('the index file is valid and every entry is a collection-scoped index', () => {
    assert.ok(Array.isArray(parsed.indexes));
    for (const index of parsed.indexes) {
      assert.equal(typeof index.collectionGroup, 'string');
      assert.ok(index.collectionGroup.length > 0);
      assert.ok(['COLLECTION', 'COLLECTION_GROUP'].includes(index.queryScope));
      assert.ok(Array.isArray(index.fields) && index.fields.length >= 2);
      for (const field of index.fields) {
        assert.equal(typeof field.fieldPath, 'string');
        const ordered = ['ASCENDING', 'DESCENDING'].includes(field.order);
        const arrayContains = field.arrayConfig === 'CONTAINS';
        assert.ok(ordered || arrayContains, `field ${field.fieldPath} has no order or arrayConfig`);
      }
    }
  });

  // Each row is a query the app needs on `rides`. The client currently reads 50
  // documents and filters in Dart, which silently truncates results; these are the
  // index shapes that let the filters move into the query instead.
  const requiredRideIndexes = [
    ['status', 'departureDate'],
    ['status', 'remainingSeats', 'departureDate'],
    ['fromCity', 'toCity', 'status', 'departureDate'],
    ['fromCity', 'toCity', 'status', 'remainingSeats', 'departureDate'],
    ['fromCity', 'toCity', 'isLadiesOnly', 'status', 'departureDate'],
    ['driverId', 'status', 'departureDate'],
  ];

  for (const fieldPaths of requiredRideIndexes) {
    test(`rides: ${fieldPaths.join(' + ')} is indexed`, () => {
      assert.ok(
        hasIndex('rides', fieldPaths),
        `missing composite index on rides: ${fieldPaths.join(', ')}`,
      );
    });
  }

  test('no duplicate index is declared twice', () => {
    const seen = new Set();
    for (const index of parsed.indexes) {
      const key = `${index.collectionGroup}|${shape(index)}`;
      assert.ok(!seen.has(key), `duplicate index: ${key}`);
      seen.add(key);
    }
  });
});
