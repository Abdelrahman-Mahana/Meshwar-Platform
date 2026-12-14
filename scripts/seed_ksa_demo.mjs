#!/usr/bin/env node
/**
 * MASHWAR Saudi Arabia (KSA) — Env-Secured Multi-Account Firebase Auth + Firestore Demo Seeder & Verifier
 *
 * Targets live Firebase project `mashwar-qatar-2026-ec99d` (Spark-plan safe, zero Cloud Functions required).
 * Authenticates via the local Firebase CLI OAuth session (`firebase-tools/lib`).
 *
 * Security:
 *   NEVER hardcode passwords in this file. Pass credentials via environment variables:
 *     SEED_ADMIN_EMAIL     (optional; defaults to ops.admin@mashwar.sa)
 *     SEED_ADMIN_PASSWORD  (required when seeding; not needed with --verify-only)
 *     SEED_USER_PASSWORD   (required when seeding; not needed with --verify-only)
 *
 * Modes:
 *   node scripts/seed_ksa_demo.mjs                              # Provision/update 12 KSA Auth accounts + seed all KSA docs + verify readback
 *   node scripts/seed_ksa_demo.mjs --wipe-auth                  # Also delete legacy/non-KSA demo Auth accounts (preserving owner account)
 *   node scripts/seed_ksa_demo.mjs --out-credentials <path>     # Export private credentials markdown OUTSIDE the git repository
 *   node scripts/seed_ksa_demo.mjs --verify-only                # Read-only verification of all 12 Auth accounts, claims, counts & invariants
 */

import crypto from 'node:crypto';
import fs from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const DEFAULT_PROJECT_ID = 'mashwar-qatar-2026-ec99d';
const DEFAULT_ADMIN_EMAIL = 'ops.admin@mashwar.sa';
const PROTECTED_OWNER_EMAILS = new Set(['abdelrahmanmahana01@gmail.com']);

function sanitizeChatToken(raw) {
  return String(raw || '')
    .trim()
    .replace(/[^a-zA-Z0-9_-]/g, '_')
    .replace(/_+/g, '_')
    .replace(/^_+|_+$/g, '');
}

/** Exact parity with `IChatRepository.canonicalConversationId` in Dart. */
function canonicalConversationId({
  uidA,
  uidB,
  contextType = 'direct',
  contextId = '',
}) {
  const pair = [sanitizeChatToken(uidA), sanitizeChatToken(uidB)].sort();
  const cleanType =
    sanitizeChatToken(String(contextType || 'direct').toLowerCase()) || 'direct';
  const cleanCtx = sanitizeChatToken(contextId);
  const raw = cleanCtx
    ? `dm_${cleanType}_${cleanCtx}_${pair[0]}_${pair[1]}`
    : `dm_${cleanType}_${pair[0]}_${pair[1]}`;
  return raw.length > 128 ? raw.slice(0, 128) : raw;
}

const HANDOVER_CODES = Object.freeze({
  ksa_wr_04_accepted: 'K7M4P9',
  ksa_wr_05_in_prog: 'Q9R3W8',
  ksa_wr_06_picked_up: 'M4N8X2',
  ksa_wr_07_in_transit: 'H6P2V5',
  ksa_wr_08_deliv_pend: 'T5K9B3',
  ksa_wr_14_reem_in_transit: 'W8V3M6',
});

function buildAccountSpecs({ adminEmail, adminPassword, userPassword }) {
  return Object.freeze([
    {
      key: 'admin',
      label: 'Account 1 — Super Admin / Command Center (الرياض)',
      roleSummary: 'Super Admin (RBAC superAdmin)',
      email: adminEmail,
      password: adminPassword,
      displayName: 'عبدالرحمن المهنا',
      customClaims: { admin: true, role: 'superAdmin' },
    },
    {
      key: 'fahad',
      label: 'Account 2 — Approved Provider & Verified Intercity Captain (الرياض)',
      roleSummary: 'Approved Provider & Intercity Captain',
      email: 'fahad.driver@mashwar.sa',
      password: userPassword,
      displayName: 'فهد العتيبي',
      customClaims: {},
    },
    {
      key: 'saud',
      label: 'Account 3 — Approved Provider & Worksite Supply Specialist (الرياض)',
      roleSummary: 'Approved Provider & Worksite Supplier',
      email: 'saud.supplier@mashwar.sa',
      password: userPassword,
      displayName: 'سعود الدوسري',
      customClaims: {},
    },
    {
      key: 'noura',
      label: 'Account 4 — Ladies-Only Captain & Pending Provider KYC (جدة)',
      roleSummary: 'Ladies-Only Captain (Pending KYC)',
      email: 'noura.traveler@mashwar.sa',
      password: userPassword,
      displayName: 'نورة الشمري',
      customClaims: {},
    },
    {
      key: 'khalid',
      label: 'Account 5 — Active Customer / Project Manager Requester (الرياض)',
      roleSummary: 'Active Customer & Project Manager',
      email: 'khalid.requester@mashwar.sa',
      password: userPassword,
      displayName: 'م. خالد الحربي',
      customClaims: {},
    },
    {
      key: 'sara',
      label: 'Account 6 — Active Ladies-Only Passenger & Parcel Sender (جدة)',
      roleSummary: 'Ladies-Only Passenger & Parcel Sender',
      email: 'sara.passenger@mashwar.sa',
      password: userPassword,
      displayName: 'سارة الغامدي',
      customClaims: {},
    },
    {
      key: 'omar',
      label: 'Account 7 — Contractor / Bulk Worksite Supply Requester (الدمام)',
      roleSummary: 'Eastern Province Contractor & Requester',
      email: 'omar.contractor@mashwar.sa',
      password: userPassword,
      displayName: 'عمر الزهراني',
      customClaims: {},
    },
    {
      key: 'tariq',
      label: 'Account 8 — Fresh Clean-Slate Saudi User (الرياض)',
      roleSummary: 'Clean-Slate New User (0 SAR, 0 Docs)',
      email: 'tariq.new@mashwar.sa',
      password: userPassword,
      displayName: 'طارق السبيعي',
      customClaims: {},
    },
    {
      key: 'yasser',
      label: 'Account 9 — VIP Makkah ↔ Madinah Intercity Captain (مكة المكرمة)',
      roleSummary: 'VIP Intercity Captain (Approved)',
      email: 'yasser.captain@mashwar.sa',
      password: userPassword,
      displayName: 'ياسر الحارثي',
      customClaims: {},
    },
    {
      key: 'reem',
      label: 'Account 10 — Jeddah Corporate Logistics & Parcel Manager (جدة)',
      roleSummary: 'Corporate Logistics & Parcel Manager (Verified)',
      email: 'reem.logistics@mashwar.sa',
      password: userPassword,
      displayName: 'ريم العسيري',
      customClaims: {},
    },
    {
      key: 'majed',
      label: 'Account 11 — Khobar ↔ Jubail Express Parcel Specialist (الخبر)',
      roleSummary: 'Express Parcel Specialist (Approved)',
      email: 'majed.courier@mashwar.sa',
      password: userPassword,
      displayName: 'ماجد الخالدي',
      customClaims: {},
    },
    {
      key: 'bandar',
      label: 'Account 12 — Suspended / 2-Strike Moderation Test Account (الرياض)',
      roleSummary: 'Moderation Test Account (2 Strikes / Suspended)',
      email: 'bandar.review@mashwar.sa',
      password: userPassword,
      displayName: 'بندر القحطاني',
      customClaims: {},
    },
  ]);
}

const EXPECTED_WORK_STATUSES = [
  'open',
  'offer_received',
  'offer_selected',
  'accepted',
  'in_progress',
  'picked_up',
  'in_transit',
  'delivered_pending_confirmation',
  'completed',
  'disputed',
  'cancelled',
];

const EXPECTED_PARCEL_STATUSES = [
  'requested',
  'accepted',
  'handedOver',
  'inTransit',
  'delivered',
  'disputed',
];

function parseArgs(argv) {
  let projectId = process.env.MASHWAR_FIREBASE_PROJECT || DEFAULT_PROJECT_ID;
  let verifyOnly = false;
  let wipeAuth = false;
  let outCredentialsPath = null;

  for (let i = 2; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--verify-only' || arg === '-VerifyOnly') {
      verifyOnly = true;
    } else if (arg === '--wipe-auth' || arg === '-WipeAuth') {
      wipeAuth = true;
    } else if (arg === '--project' && argv[i + 1]) {
      projectId = argv[++i].trim();
    } else if (arg === '--out-credentials' && argv[i + 1]) {
      outCredentialsPath = argv[++i].trim();
    } else if (arg.startsWith('--out-credentials=')) {
      outCredentialsPath = arg.slice('--out-credentials='.length).trim();
    }
  }
  return { projectId, verifyOnly, wipeAuth, outCredentialsPath };
}

function resolveFirebaseToolsLib() {
  const candidates = [];
  if (process.env.MASHWAR_FT_LIB) {
    candidates.push(process.env.MASHWAR_FT_LIB);
  }
  if (process.env.APPDATA) {
    candidates.push(path.join(process.env.APPDATA, 'npm', 'node_modules', 'firebase-tools', 'lib'));
  }
  if (process.env.LOCALAPPDATA) {
    candidates.push(
      path.join(process.env.LOCALAPPDATA, 'npm', 'node_modules', 'firebase-tools', 'lib'),
    );
  }
  for (const dir of candidates) {
    if (
      dir &&
      fs.existsSync(path.join(dir, 'auth.js')) &&
      fs.existsSync(path.join(dir, 'requireAuth.js')) &&
      fs.existsSync(path.join(dir, 'apiv2.js'))
    ) {
      return dir;
    }
  }
  throw new Error(
    'Could not locate firebase-tools/lib (expected at %APPDATA%\\npm\\node_modules\\firebase-tools\\lib).',
  );
}

/** Wraps a Date or ISO string so Firestore REST serializes it as `timestampValue`. */
function ts(dateOrIso) {
  const iso = dateOrIso instanceof Date ? dateOrIso.toISOString() : new Date(dateOrIso).toISOString();
  return { __firestoreTimestamp: iso };
}

/** Wraps a float so Firestore REST serializes it as `doubleValue` even if whole. */
function dbl(value) {
  return { __firestoreDouble: Number(value) };
}

/** Converts major SAR to minor halalas (1 SAR = 100 halalas). */
function sarMinor(majorSar) {
  return Math.round(majorSar * 100);
}

/** Exact salted SHA-256 hex matching `functions/src/handoverCrypto.ts`. */
function hashHandoverCode(code, salt) {
  const normalized = code.trim().toUpperCase();
  return crypto.createHash('sha256').update(`${salt}:${normalized}`, 'utf8').digest('hex');
}

function deterministicSaltForRequest(requestId) {
  return crypto
    .createHash('sha256')
    .update(`mashwar-ksa-2026-handover-salt:${requestId}`, 'utf8')
    .digest('hex')
    .slice(0, 32);
}

function encodeFirestoreValue(val) {
  if (val === null) {
    return { nullValue: null };
  }
  if (typeof val === 'boolean') {
    return { booleanValue: val };
  }
  if (typeof val === 'string') {
    return { stringValue: val };
  }
  if (typeof val === 'number') {
    if (Number.isInteger(val)) {
      return { integerValue: String(val) };
    }
    return { doubleValue: val };
  }
  if (Array.isArray(val)) {
    if (val.length === 0) {
      return { arrayValue: {} };
    }
    return { arrayValue: { values: val.map((item) => encodeFirestoreValue(item)) } };
  }
  if (typeof val === 'object') {
    if (typeof val.__firestoreTimestamp === 'string') {
      return { timestampValue: val.__firestoreTimestamp };
    }
    if (typeof val.__firestoreDouble === 'number') {
      return { doubleValue: val.__firestoreDouble };
    }
    return { mapValue: { fields: encodeFirestoreFields(val) } };
  }
  throw new Error(`Unsupported Firestore value type: ${typeof val}`);
}

function encodeFirestoreFields(obj) {
  const fields = {};
  for (const [k, v] of Object.entries(obj)) {
    if (v === undefined) continue;
    fields[k] = encodeFirestoreValue(v);
  }
  return fields;
}

function decodeFirestoreValue(raw) {
  if (!raw || typeof raw !== 'object') return null;
  if ('nullValue' in raw) return null;
  if ('booleanValue' in raw) return Boolean(raw.booleanValue);
  if ('stringValue' in raw) return String(raw.stringValue);
  if ('integerValue' in raw) return Number(raw.integerValue);
  if ('doubleValue' in raw) return Number(raw.doubleValue);
  if ('timestampValue' in raw) return String(raw.timestampValue);
  if ('arrayValue' in raw) {
    const values = raw.arrayValue?.values;
    return Array.isArray(values) ? values.map(decodeFirestoreValue) : [];
  }
  if ('mapValue' in raw) {
    return decodeFirestoreFields(raw.mapValue?.fields || {});
  }
  return null;
}

function decodeFirestoreFields(fieldsObj) {
  const out = {};
  for (const [k, v] of Object.entries(fieldsObj || {})) {
    out[k] = decodeFirestoreValue(v);
  }
  return out;
}

function parseClaims(customAttributes) {
  if (!customAttributes) return {};
  try {
    const parsed = JSON.parse(customAttributes);
    return parsed && typeof parsed === 'object' ? parsed : {};
  } catch {
    return {};
  }
}

async function listAllAuthUsers({ identityClient, projectId }) {
  const users = [];
  let nextPageToken = '';
  for (let page = 0; page < 20; page += 1) {
    const qs = nextPageToken
      ? `?maxResults=500&nextPageToken=${encodeURIComponent(nextPageToken)}`
      : '?maxResults=500';
    const res = await identityClient.get(
      `/v1/projects/${projectId}/accounts:batchGet${qs}`,
      { headers: { 'x-goog-user-project': projectId } },
    );
    const batch = Array.isArray(res.body?.users) ? res.body.users : [];
    users.push(...batch);
    if (!res.body?.nextPageToken || batch.length === 0) {
      break;
    }
    nextPageToken = res.body.nextPageToken;
  }
  return users;
}

/**
 * Deletes legacy / non-@mashwar.sa demo accounts while NEVER deleting
 * protected owner accounts (`abdelrahmanmahana01@gmail.com`) or the 12 target KSA accounts.
 */
async function wipeLegacyAuthAccounts({ identityClient, projectId, accountSpecs }) {
  const targetSaEmails = new Set(accountSpecs.map((s) => s.email.toLowerCase()));
  const existingUsers = await listAllAuthUsers({ identityClient, projectId });
  console.log(`\n[WIPE-AUTH] Found ${existingUsers.length} existing Firebase Auth user(s) in ${projectId}:`);

  let keptCount = 0;
  let deletedCount = 0;

  for (const user of existingUsers) {
    const uid = user.localId;
    const email = String(user.email || '').trim().toLowerCase();

    if (PROTECTED_OWNER_EMAILS.has(email)) {
      keptCount += 1;
      console.log(`  - [KEPT]    UID: ${uid} | ${email} (protected owner account)`);
      continue;
    }

    if (targetSaEmails.has(email)) {
      keptCount += 1;
      console.log(`  - [KEPT]    UID: ${uid} | ${email} (target KSA demo account; will be updated)`);
      continue;
    }

    await identityClient.post(
      `/v1/projects/${projectId}/accounts:delete`,
      { localId: uid },
      { headers: { 'x-goog-user-project': projectId } },
    );
    deletedCount += 1;
    console.log(`  - [DELETED] UID: ${uid} | ${email || '(no-email)'} (legacy/non-KSA account)`);
  }

  console.log(`[WIPE-AUTH] Summary: kept=${keptCount}, deleted=${deletedCount}`);
  return { keptCount, deletedCount };
}

async function lookupAuthUserByEmail({ identityClient, projectId, email }) {
  const res = await identityClient.post(
    `/v1/projects/${projectId}/accounts:lookup`,
    { email: [email] },
    { headers: { 'x-goog-user-project': projectId } },
  );
  return res.body?.users?.[0] || null;
}

async function provisionOrVerifyAccounts({ identityClient, projectId, verifyOnly, accountSpecs }) {
  const resolved = {};

  for (const spec of accountSpecs) {
    let user = await lookupAuthUserByEmail({ identityClient, projectId, email: spec.email });
    let action = 'verified';

    if (!user) {
      if (verifyOnly) {
        throw new Error(`Account '${spec.email}' does not exist in Firebase Auth (${projectId}).`);
      }
      const createRes = await identityClient.post(
        `/v1/projects/${projectId}/accounts`,
        {
          email: spec.email,
          password: spec.password,
          displayName: spec.displayName,
          emailVerified: true,
        },
        { headers: { 'x-goog-user-project': projectId } },
      );
      const createdUid = createRes.body?.localId;
      if (!createdUid) {
        throw new Error(
          `Failed to create Auth user '${spec.email}': ${JSON.stringify(createRes.body)}`,
        );
      }
      action = 'created';
      user = await lookupAuthUserByEmail({ identityClient, projectId, email: spec.email });
    }

    if (!verifyOnly) {
      await identityClient.post(
        `/v1/projects/${projectId}/accounts:update`,
        {
          localId: user.localId,
          email: spec.email,
          password: spec.password,
          displayName: spec.displayName,
          emailVerified: true,
          customAttributes: JSON.stringify(spec.customClaims),
        },
        { headers: { 'x-goog-user-project': projectId } },
      );
      if (action === 'verified') {
        action = 'updated';
      }
      user = await lookupAuthUserByEmail({ identityClient, projectId, email: spec.email });
    }

    const claims = parseClaims(user.customAttributes);
    if (spec.key === 'admin') {
      if (claims.admin !== true || claims.role !== 'superAdmin') {
        throw new Error(
          `Expected custom claims { admin: true, role: "superAdmin" } on ${spec.email} (${user.localId}), found: ${JSON.stringify(claims)}`,
        );
      }
    } else if (claims.admin === true || claims.role === 'superAdmin' || claims.role === 'admin') {
      throw new Error(
        `Unexpected admin claim on non-admin account ${spec.email} (${user.localId}): ${JSON.stringify(claims)}`,
      );
    }

    if (user.displayName !== spec.displayName) {
      throw new Error(
        `Display name mismatch for ${spec.email}: expected '${spec.displayName}', got '${user.displayName || ''}'`,
      );
    }

    resolved[spec.key] = {
      ...spec,
      uid: user.localId,
      claims,
      action,
    };
  }

  return resolved;
}

/**
 * Queries a root Firestore collection for documents matching `fieldPath == value`.
 * Returns relative document paths (`collection/docId`).
 */
async function queryDocPathsByField({ firestoreClient, projectId, collectionId, fieldPath, value }) {
  const dbRoot = `projects/${projectId}/databases/(default)/documents`;
  const res = await firestoreClient.post(
    `/v1/projects/${projectId}/databases/(default)/documents:runQuery`,
    {
      structuredQuery: {
        from: [{ collectionId }],
        where: {
          fieldFilter: {
            field: { fieldPath },
            op: 'EQUAL',
            value: encodeFirestoreValue(value),
          },
        },
      },
    },
    { headers: { 'x-goog-user-project': projectId } },
  );

  const rows = Array.isArray(res.body) ? res.body : [];
  const paths = [];
  for (const row of rows) {
    if (row.document?.name && row.document.name.startsWith(`${dbRoot}/`)) {
      paths.push(row.document.name.slice(dbRoot.length + 1));
    }
  }
  return paths;
}

/** Lists all document paths inside `users/{uid}/private`. */
async function listUserPrivateDocPaths({ firestoreClient, projectId, uid }) {
  const dbRoot = `projects/${projectId}/databases/(default)/documents`;
  const res = await firestoreClient.get(
    `/v1/projects/${projectId}/databases/(default)/documents/users/${uid}/private`,
    { headers: { 'x-goog-user-project': projectId } },
  );
  const docs = res.body?.documents || [];
  return docs
    .map((d) => d.name)
    .filter((name) => typeof name === 'string' && name.startsWith(`${dbRoot}/`))
    .map((name) => name.slice(dbRoot.length + 1));
}

/**
 * Finds ANY documents belonging to the fresh clean-slate account (`tariq.new@mashwar.sa`)
 * across all user-data collections so it stays 100% clean-slate on every re-run.
 */
async function findStaleDocsForFreshAccount({ firestoreClient, projectId, uidFresh }) {
  const checks = [
    { collectionId: 'notifications', fieldPath: 'userId' },
    { collectionId: 'bookings', fieldPath: 'passengerId' },
    { collectionId: 'bookings', fieldPath: 'driverId' },
    { collectionId: 'rides', fieldPath: 'driverId' },
    { collectionId: 'parcels', fieldPath: 'senderId' },
    { collectionId: 'parcels', fieldPath: 'driverId' },
    { collectionId: 'parcels', fieldPath: 'receiverId' },
    { collectionId: 'parcel_secrets', fieldPath: 'senderId' },
    { collectionId: 'board_ads', fieldPath: 'authorId' },
    { collectionId: 'route_alerts', fieldPath: 'userId' },
    { collectionId: 'wallet_transactions', fieldPath: 'userId' },
    { collectionId: 'work_requests', fieldPath: 'requesterId' },
    { collectionId: 'work_requests', fieldPath: 'assignedProviderId' },
    { collectionId: 'work_offers', fieldPath: 'providerId' },
    { collectionId: 'ratings', fieldPath: 'fromUserId' },
    { collectionId: 'ratings', fieldPath: 'toUserId' },
    { collectionId: 'voice_calls', fieldPath: 'callerId' },
    { collectionId: 'voice_calls', fieldPath: 'calleeId' },
  ];

  const foundSet = new Set();
  for (const check of checks) {
    const paths = await queryDocPathsByField({
      firestoreClient,
      projectId,
      collectionId: check.collectionId,
      fieldPath: check.fieldPath,
      value: uidFresh,
    });
    for (const p of paths) {
      foundSet.add(p);
    }
  }

  // Also check conversations where participantIds array-contains uidFresh
  const dbRoot = `projects/${projectId}/databases/(default)/documents`;
  const convRes = await firestoreClient.post(
    `/v1/projects/${projectId}/databases/(default)/documents:runQuery`,
    {
      structuredQuery: {
        from: [{ collectionId: 'conversations' }],
        where: {
          fieldFilter: {
            field: { fieldPath: 'participantIds' },
            op: 'ARRAY_CONTAINS',
            value: encodeFirestoreValue(uidFresh),
          },
        },
      },
    },
    { headers: { 'x-goog-user-project': projectId } },
  );
  for (const row of Array.isArray(convRes.body) ? convRes.body : []) {
    if (row.document?.name && row.document.name.startsWith(`${dbRoot}/`)) {
      foundSet.add(row.document.name.slice(dbRoot.length + 1));
    }
  }

  // Also check users/{uidFresh}/private subcollection
  try {
    const privPaths = await listUserPrivateDocPaths({ firestoreClient, projectId, uid: uidFresh });
    for (const p of privPaths) {
      foundSet.add(p);
    }
  } catch {
    // Subcollection may not exist; ignore.
  }

  // Always ensure these per-UID singleton docs are absent for uidFresh
  const absentSingletons = [
    `provider_profiles/${uidFresh}`,
    `provider_verifications/${uidFresh}`,
    `business_profiles/${uidFresh}`,
    `admin_staff/${uidFresh}`,
  ];

  return {
    staleQueryPaths: [...foundSet],
    absentSingletons,
  };
}

function buildKsaDataset({ accounts, now = new Date() }) {
  const uidAdmin = accounts.admin.uid;
  const adminEmail = accounts.admin.email;
  const uidFahad = accounts.fahad.uid;
  const uidSaud = accounts.saud.uid;
  const uidNoura = accounts.noura.uid;
  const uidKhalid = accounts.khalid.uid;
  const uidSara = accounts.sara.uid;
  const uidOmar = accounts.omar.uid;
  const uidTariq = accounts.tariq.uid;
  const uidYasser = accounts.yasser.uid;
  const uidReem = accounts.reem.uid;
  const uidMajed = accounts.majed.uid;
  const uidBandar = accounts.bandar.uid;

  const anchorMs = now.getTime();
  const ago = ({ days = 0, hours = 0, minutes = 0, seconds = 0 }) =>
    new Date(anchorMs - (((days * 24 + hours) * 60 + minutes) * 60 + seconds) * 1000);
  const ahead = ({ days = 0, hours = 0, minutes = 0, seconds = 0 }) =>
    new Date(anchorMs + (((days * 24 + hours) * 60 + minutes) * 60 + seconds) * 1000);

  // 0. Platform Global Config (explicitly turns Maintenance Mode OFF so live app is open)
  const platformConfigDocs = [
    {
      docPath: 'platform_config/global',
      collectionKey: 'platform_config',
      data: {
        id: 'global',
        maintenanceMode: false,
        maintenanceMessageAr: '',
        maintenanceMessageEn: '',
        broadcastBannerEnabled: false,
        broadcastBannerAr: '',
        broadcastBannerEn: '',
        commissionRatePct: dbl(15.0),
        minWithdrawalSar: dbl(100.0),
        currency: 'SAR',
        country: 'SA',
        updatedBy: uidAdmin,
        createdAt: ts(ago({ days: 90 })),
        updatedAt: ts(now),
      },
    },
  ];

  // 1. Admin Staff
  const adminStaffDocs = [
    {
      docPath: `admin_staff/${uidAdmin}`,
      collectionKey: 'admin_staff',
      data: {
        id: uidAdmin,
        uid: uidAdmin,
        name: 'عبدالرحمن المهنا',
        email: adminEmail,
        role: 'superAdmin',
        isActive: true,
        createdAt: ts(ago({ days: 90 })),
        updatedAt: ts(now),
      },
    },
  ];

  // 2. Users (all 12 KSA accounts)
  const userDocs = [
    {
      docPath: `users/${uidAdmin}`,
      collectionKey: 'users',
      data: {
        id: uidAdmin,
        fullName: 'عبدالرحمن المهنا',
        phone: '+966500001000',
        email: adminEmail,
        gender: 'male',
        governorate: 'منطقة الرياض',
        city: 'الرياض',
        occupation: 'مركز قيادة عمليات مشوار السعودية',
        ladiesOnlyPreference: false,
        isVerified: true,
        idVerificationStatus: 'verified',
        accountStatus: 'active',
        strikesCount: 0,
        walletBalance: dbl(0.0),
        rating: dbl(5.0),
        completedRides: 0,
        completedParcels: 0,
        hasActiveAlerts: false,
        hasUpcomingBooking: false,
        createdAt: ts(ago({ days: 90 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `users/${uidFahad}`,
      collectionKey: 'users',
      data: {
        id: uidFahad,
        fullName: 'فهد العتيبي',
        phone: '+966501112233',
        email: 'fahad.driver@mashwar.sa',
        gender: 'male',
        governorate: 'منطقة الرياض',
        city: 'الرياض',
        emergencyContactName: 'سلمان العتيبي',
        emergencyContactPhone: '+966501119900',
        occupation: 'تويوتا كامري 2025 · أبيض (أ ب ج 4821)',
        ladiesOnlyPreference: false,
        isVerified: true,
        idVerificationStatus: 'verified',
        walletBalance: dbl(1450.0),
        rating: dbl(4.94),
        completedRides: 56,
        completedParcels: 29,
        hasActiveAlerts: false,
        hasUpcomingBooking: false,
        createdAt: ts(ago({ days: 75 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `users/${uidSaud}`,
      collectionKey: 'users',
      data: {
        id: uidSaud,
        fullName: 'سعود الدوسري',
        phone: '+966552223344',
        email: 'saud.supplier@mashwar.sa',
        gender: 'male',
        governorate: 'منطقة الرياض',
        city: 'الرياض',
        emergencyContactName: 'ماجد الدوسري',
        emergencyContactPhone: '+966552229911',
        occupation: 'فورد رينجر 2025 للنقل والتوريد · رمادي (د هـ و 7742)',
        ladiesOnlyPreference: false,
        isVerified: true,
        idVerificationStatus: 'verified',
        walletBalance: dbl(2180.0),
        rating: dbl(4.96),
        completedRides: 24,
        completedParcels: 41,
        hasActiveAlerts: false,
        hasUpcomingBooking: false,
        createdAt: ts(ago({ days: 80 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `users/${uidNoura}`,
      collectionKey: 'users',
      data: {
        id: uidNoura,
        fullName: 'نورة الشمري',
        phone: '+966543334455',
        email: 'noura.traveler@mashwar.sa',
        gender: 'female',
        governorate: 'منطقة مكة المكرمة',
        city: 'جدة',
        emergencyContactName: 'منى الشمري',
        emergencyContactPhone: '+966543339922',
        occupation: 'هيونداي سوناتا 2024 · لؤلؤي (ح ط ي 5183)',
        ladiesOnlyPreference: true,
        isVerified: true,
        idVerificationStatus: 'verified',
        walletBalance: dbl(420.0),
        rating: dbl(4.89),
        completedRides: 19,
        completedParcels: 7,
        hasActiveAlerts: false,
        hasUpcomingBooking: false,
        createdAt: ts(ago({ days: 45 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `users/${uidKhalid}`,
      collectionKey: 'users',
      data: {
        id: uidKhalid,
        fullName: 'م. خالد الحربي',
        phone: '+966534445566',
        email: 'khalid.requester@mashwar.sa',
        gender: 'male',
        governorate: 'منطقة الرياض',
        city: 'الرياض',
        emergencyContactName: 'بندر الحربي',
        emergencyContactPhone: '+966534449933',
        occupation: 'مدير مشاريع هندسية — كافد والدرعية',
        ladiesOnlyPreference: false,
        isVerified: true,
        idVerificationStatus: 'verified',
        walletBalance: dbl(650.0),
        rating: dbl(4.92),
        completedRides: 14,
        completedParcels: 9,
        hasActiveAlerts: true,
        hasUpcomingBooking: true,
        createdAt: ts(ago({ days: 60 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `users/${uidSara}`,
      collectionKey: 'users',
      data: {
        id: uidSara,
        fullName: 'سارة الغامدي',
        phone: '+966565556677',
        email: 'sara.passenger@mashwar.sa',
        gender: 'female',
        governorate: 'منطقة مكة المكرمة',
        city: 'جدة',
        emergencyContactName: 'ريم الغامدي',
        emergencyContactPhone: '+966565559944',
        occupation: 'مصممة منتجات ومستشارة أعمال',
        ladiesOnlyPreference: true,
        isVerified: true,
        idVerificationStatus: 'verified',
        walletBalance: dbl(310.0),
        rating: dbl(4.91),
        completedRides: 11,
        completedParcels: 8,
        hasActiveAlerts: true,
        hasUpcomingBooking: true,
        createdAt: ts(ago({ days: 40 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `users/${uidOmar}`,
      collectionKey: 'users',
      data: {
        id: uidOmar,
        fullName: 'عمر الزهراني',
        phone: '+966596667788',
        email: 'omar.contractor@mashwar.sa',
        gender: 'male',
        governorate: 'المنطقة الشرقية',
        city: 'الدمام',
        emergencyContactName: 'فيصل الزهراني',
        emergencyContactPhone: '+966596669955',
        occupation: 'مقاول إنشاءات وتوريدات صناعية — الشرقية',
        ladiesOnlyPreference: false,
        isVerified: true,
        idVerificationStatus: 'verified',
        walletBalance: dbl(920.0),
        rating: dbl(4.87),
        completedRides: 6,
        completedParcels: 12,
        hasActiveAlerts: true,
        hasUpcomingBooking: false,
        createdAt: ts(ago({ days: 55 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `users/${uidTariq}`,
      collectionKey: 'users',
      data: {
        id: uidTariq,
        fullName: 'طارق السبيعي',
        phone: '+966507778899',
        email: 'tariq.new@mashwar.sa',
        gender: 'male',
        governorate: 'منطقة الرياض',
        city: 'الرياض',
        ladiesOnlyPreference: false,
        isVerified: false,
        idVerificationStatus: 'unverified',
        walletBalance: dbl(0.0),
        rating: dbl(0.0),
        completedRides: 0,
        completedParcels: 0,
        hasActiveAlerts: false,
        hasUpcomingBooking: false,
        createdAt: ts(now),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `users/${uidYasser}`,
      collectionKey: 'users',
      data: {
        id: uidYasser,
        fullName: 'ياسر الحارثي',
        phone: '+966558881122',
        email: 'yasser.captain@mashwar.sa',
        gender: 'male',
        governorate: 'منطقة مكة المكرمة',
        city: 'مكة المكرمة',
        emergencyContactName: 'سعيد الحارثي',
        emergencyContactPhone: '+966558889900',
        occupation: 'جمس يوكن XL 2025 VIP · أسود (ك ل م 9012)',
        ladiesOnlyPreference: false,
        isVerified: true,
        idVerificationStatus: 'verified',
        accountStatus: 'active',
        strikesCount: 0,
        walletBalance: dbl(1850.0),
        rating: dbl(4.97),
        completedRides: 74,
        completedParcels: 33,
        hasActiveAlerts: false,
        hasUpcomingBooking: true,
        createdAt: ts(ago({ days: 85 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `users/${uidReem}`,
      collectionKey: 'users',
      data: {
        id: uidReem,
        fullName: 'ريم العسيري',
        phone: '+966549992233',
        email: 'reem.logistics@mashwar.sa',
        gender: 'female',
        governorate: 'منطقة مكة المكرمة',
        city: 'جدة',
        emergencyContactName: 'أمل العسيري',
        emergencyContactPhone: '+966549998811',
        occupation: 'مديرة اللوجستيات والطرود المؤسسية — جدة',
        ladiesOnlyPreference: false,
        isVerified: true,
        idVerificationStatus: 'verified',
        accountStatus: 'active',
        strikesCount: 0,
        walletBalance: dbl(1240.0),
        rating: dbl(4.95),
        completedRides: 16,
        completedParcels: 42,
        hasActiveAlerts: true,
        hasUpcomingBooking: true,
        createdAt: ts(ago({ days: 68 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `users/${uidMajed}`,
      collectionKey: 'users',
      data: {
        id: uidMajed,
        fullName: 'ماجد الخالدي',
        phone: '+966537773344',
        email: 'majed.courier@mashwar.sa',
        gender: 'male',
        governorate: 'المنطقة الشرقية',
        city: 'الخبر',
        emergencyContactName: 'نايف الخالدي',
        emergencyContactPhone: '+966537779922',
        occupation: 'تويوتا هايس 2025 للنقل السريع · أبيض (س ع د 3318)',
        ladiesOnlyPreference: false,
        isVerified: true,
        idVerificationStatus: 'verified',
        accountStatus: 'active',
        strikesCount: 0,
        walletBalance: dbl(980.0),
        rating: dbl(4.93),
        completedRides: 18,
        completedParcels: 65,
        hasActiveAlerts: false,
        hasUpcomingBooking: false,
        createdAt: ts(ago({ days: 62 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `users/${uidBandar}`,
      collectionKey: 'users',
      data: {
        id: uidBandar,
        fullName: 'بندر القحطاني',
        phone: '+966561114455',
        email: 'bandar.review@mashwar.sa',
        gender: 'male',
        governorate: 'منطقة الرياض',
        city: 'الرياض',
        emergencyContactName: 'فهد القحطاني',
        emergencyContactPhone: '+966561119933',
        occupation: 'سائق توصيل قيد المراجعة الإدارية',
        ladiesOnlyPreference: false,
        isVerified: true,
        idVerificationStatus: 'verified',
        accountStatus: 'suspended',
        isSuspended: true,
        strikesCount: 2,
        suspensionReason: 'مخالفتان مسجلتان: تأخر غير مبرر في تسليم طرد وتكرار إلغاء بعد التأكيد (قيد مراجعة المشرف).',
        walletBalance: dbl(150.0),
        rating: dbl(3.65),
        completedRides: 9,
        completedParcels: 5,
        hasActiveAlerts: false,
        hasUpcomingBooking: false,
        createdAt: ts(ago({ days: 50 })),
        updatedAt: ts(now),
      },
    },
  ];

  // 3. Provider Profiles & Provider Verifications (fahad & saud approved; noura pending/underReview)
  const providerProfileDocs = [
    {
      docPath: `provider_profiles/${uidFahad}`,
      collectionKey: 'provider_profiles',
      data: {
        id: uidFahad,
        userId: uidFahad,
        fullName: 'فهد العتيبي',
        phone: '+966501112233',
        vehicleType: 'تويوتا كامري 2025 أبيض',
        vehiclePlate: 'أ ب ج 4821',
        serviceAreas: ['الرياض', 'الدمام', 'الخبر', 'القصيم', 'الدرعية', 'كافد'],
        approvalStatus: 'approved',
        completedTasksCount: 28,
        ratingAvg: dbl(4.94),
        ratingCount: 28,
        reviewedBy: uidAdmin,
        reviewedAtUtc: ago({ days: 45 }).toISOString(),
        rejectionReason: null,
        createdAt: ts(ago({ days: 55 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `provider_profiles/${uidSaud}`,
      collectionKey: 'provider_profiles',
      data: {
        id: uidSaud,
        userId: uidSaud,
        fullName: 'سعود الدوسري',
        phone: '+966552223344',
        vehicleType: 'فورد رينجر 2025 للنقل والتوريد',
        vehiclePlate: 'د هـ و 7742',
        serviceAreas: ['الرياض', 'كافد', 'بوابة الدرعية', 'القدية', 'الدمام', 'الخبر', 'الجبيل الصناعية'],
        approvalStatus: 'approved',
        completedTasksCount: 47,
        ratingAvg: dbl(4.96),
        ratingCount: 47,
        reviewedBy: uidAdmin,
        reviewedAtUtc: ago({ days: 50 }).toISOString(),
        rejectionReason: null,
        createdAt: ts(ago({ days: 60 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `provider_profiles/${uidNoura}`,
      collectionKey: 'provider_profiles',
      data: {
        id: uidNoura,
        userId: uidNoura,
        fullName: 'نورة الشمري',
        phone: '+966543334455',
        vehicleType: 'هيونداي سوناتا 2024 لؤلؤي',
        vehiclePlate: 'ح ط ي 5183',
        serviceAreas: ['جدة', 'مكة المكرمة', 'المدينة المنورة', 'الطائف'],
        approvalStatus: 'pending',
        completedTasksCount: 0,
        ratingAvg: dbl(0.0),
        ratingCount: 0,
        reviewedBy: null,
        reviewedAtUtc: null,
        rejectionReason: null,
        createdAt: ts(ago({ hours: 10 })),
        updatedAt: ts(ago({ hours: 4 })),
      },
    },
    {
      docPath: `provider_profiles/${uidYasser}`,
      collectionKey: 'provider_profiles',
      data: {
        id: uidYasser,
        userId: uidYasser,
        fullName: 'ياسر الحارثي',
        phone: '+966558881122',
        vehicleType: 'جمس يوكن XL 2025 VIP أسود',
        vehiclePlate: 'ك ل م 9012',
        serviceAreas: ['مكة المكرمة', 'المدينة المنورة', 'جدة', 'مدينة الملك عبدالله الاقتصادية'],
        approvalStatus: 'approved',
        completedTasksCount: 39,
        ratingAvg: dbl(4.97),
        ratingCount: 39,
        reviewedBy: uidAdmin,
        reviewedAtUtc: ago({ days: 60 }).toISOString(),
        rejectionReason: null,
        createdAt: ts(ago({ days: 70 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `provider_profiles/${uidMajed}`,
      collectionKey: 'provider_profiles',
      data: {
        id: uidMajed,
        userId: uidMajed,
        fullName: 'ماجد الخالدي',
        phone: '+966537773344',
        vehicleType: 'تويوتا هايس 2025 للنقل السريع',
        vehiclePlate: 'س ع د 3318',
        serviceAreas: ['الخبر', 'الدمام', 'الجبيل الصناعية', 'الظهران', 'الأحساء'],
        approvalStatus: 'approved',
        completedTasksCount: 54,
        ratingAvg: dbl(4.93),
        ratingCount: 54,
        reviewedBy: uidAdmin,
        reviewedAtUtc: ago({ days: 48 }).toISOString(),
        rejectionReason: null,
        createdAt: ts(ago({ days: 58 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `provider_profiles/${uidBandar}`,
      collectionKey: 'provider_profiles',
      data: {
        id: uidBandar,
        userId: uidBandar,
        fullName: 'بندر القحطاني',
        phone: '+966561114455',
        vehicleType: 'نيسان صني 2022 فضي',
        vehiclePlate: 'ر ز ت 2241',
        serviceAreas: ['الرياض', 'جدة'],
        approvalStatus: 'suspended',
        completedTasksCount: 5,
        ratingAvg: dbl(3.65),
        ratingCount: 5,
        reviewedBy: uidAdmin,
        reviewedAtUtc: ago({ hours: 6 }).toISOString(),
        rejectionReason: 'إيقاف مؤقت بعد إنذارين ونزاع مفتوح على طرد (ksa_pcl_08_ryd_jed_disputed).',
        createdAt: ts(ago({ days: 45 })),
        updatedAt: ts(ago({ hours: 6 })),
      },
    },
  ];

  const providerVerificationDocs = [
    {
      docPath: `provider_verifications/${uidFahad}`,
      collectionKey: 'provider_verifications',
      data: {
        id: uidFahad,
        providerId: uidFahad,
        fullName: 'فهد العتيبي',
        qidNumber: '1045892311',
        qidFrontUrl: `https://storage.mashwar.sa/kyc/${uidFahad}/national_id_front.jpg`,
        qidBackUrl: `https://storage.mashwar.sa/kyc/${uidFahad}/national_id_back.jpg`,
        selfieUrl: `https://storage.mashwar.sa/kyc/${uidFahad}/selfie.jpg`,
        vehicleLicenseUrl: `https://storage.mashwar.sa/kyc/${uidFahad}/istamara.jpg`,
        status: 'approved',
        rejectionReason: null,
        reviewedBy: uidAdmin,
        reviewedAtUtc: ago({ days: 45 }).toISOString(),
        createdAt: ts(ago({ days: 55 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `provider_verifications/${uidSaud}`,
      collectionKey: 'provider_verifications',
      data: {
        id: uidSaud,
        providerId: uidSaud,
        fullName: 'سعود الدوسري',
        qidNumber: '1078234512',
        qidFrontUrl: `https://storage.mashwar.sa/kyc/${uidSaud}/national_id_front.jpg`,
        qidBackUrl: `https://storage.mashwar.sa/kyc/${uidSaud}/national_id_back.jpg`,
        selfieUrl: `https://storage.mashwar.sa/kyc/${uidSaud}/selfie.jpg`,
        vehicleLicenseUrl: `https://storage.mashwar.sa/kyc/${uidSaud}/istamara.jpg`,
        status: 'approved',
        rejectionReason: null,
        reviewedBy: uidAdmin,
        reviewedAtUtc: ago({ days: 50 }).toISOString(),
        createdAt: ts(ago({ days: 60 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `provider_verifications/${uidNoura}`,
      collectionKey: 'provider_verifications',
      data: {
        id: uidNoura,
        providerId: uidNoura,
        fullName: 'نورة الشمري',
        qidNumber: '1092345613',
        qidFrontUrl: `https://storage.mashwar.sa/kyc/${uidNoura}/national_id_front.jpg`,
        qidBackUrl: `https://storage.mashwar.sa/kyc/${uidNoura}/national_id_back.jpg`,
        selfieUrl: `https://storage.mashwar.sa/kyc/${uidNoura}/selfie.jpg`,
        vehicleLicenseUrl: `https://storage.mashwar.sa/kyc/${uidNoura}/istamara.jpg`,
        status: 'underReview',
        rejectionReason: null,
        reviewedBy: null,
        reviewedAtUtc: null,
        createdAt: ts(ago({ hours: 10 })),
        updatedAt: ts(ago({ hours: 4 })),
      },
    },
    {
      docPath: `provider_verifications/${uidYasser}`,
      collectionKey: 'provider_verifications',
      data: {
        id: uidYasser,
        providerId: uidYasser,
        fullName: 'ياسر الحارثي',
        qidNumber: '1066123490',
        qidFrontUrl: `https://storage.mashwar.sa/kyc/${uidYasser}/national_id_front.jpg`,
        qidBackUrl: `https://storage.mashwar.sa/kyc/${uidYasser}/national_id_back.jpg`,
        selfieUrl: `https://storage.mashwar.sa/kyc/${uidYasser}/selfie.jpg`,
        vehicleLicenseUrl: `https://storage.mashwar.sa/kyc/${uidYasser}/istamara.jpg`,
        status: 'approved',
        rejectionReason: null,
        reviewedBy: uidAdmin,
        reviewedAtUtc: ago({ days: 60 }).toISOString(),
        createdAt: ts(ago({ days: 70 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `provider_verifications/${uidMajed}`,
      collectionKey: 'provider_verifications',
      data: {
        id: uidMajed,
        providerId: uidMajed,
        fullName: 'ماجد الخالدي',
        qidNumber: '1088456721',
        qidFrontUrl: `https://storage.mashwar.sa/kyc/${uidMajed}/national_id_front.jpg`,
        qidBackUrl: `https://storage.mashwar.sa/kyc/${uidMajed}/national_id_back.jpg`,
        selfieUrl: `https://storage.mashwar.sa/kyc/${uidMajed}/selfie.jpg`,
        vehicleLicenseUrl: `https://storage.mashwar.sa/kyc/${uidMajed}/istamara.jpg`,
        status: 'approved',
        rejectionReason: null,
        reviewedBy: uidAdmin,
        reviewedAtUtc: ago({ days: 48 }).toISOString(),
        createdAt: ts(ago({ days: 58 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `provider_verifications/${uidBandar}`,
      collectionKey: 'provider_verifications',
      data: {
        id: uidBandar,
        providerId: uidBandar,
        fullName: 'بندر القحطاني',
        qidNumber: '1055998814',
        qidFrontUrl: `https://storage.mashwar.sa/kyc/${uidBandar}/national_id_front.jpg`,
        qidBackUrl: `https://storage.mashwar.sa/kyc/${uidBandar}/national_id_back.jpg`,
        selfieUrl: `https://storage.mashwar.sa/kyc/${uidBandar}/selfie.jpg`,
        vehicleLicenseUrl: `https://storage.mashwar.sa/kyc/${uidBandar}/istamara.jpg`,
        status: 'rejected',
        rejectionReason: 'إيقاف الحساب مؤقتاً لحين البت في نزاع الطرد وإنذارات الجودة.',
        reviewedBy: uidAdmin,
        reviewedAtUtc: ago({ hours: 6 }).toISOString(),
        createdAt: ts(ago({ days: 45 })),
        updatedAt: ts(ago({ hours: 6 })),
      },
    },
  ];

  // 4. Business Profiles & Saved Worksites (khalid in Riyadh + omar in Dammam/Jubail)
  const businessProfileDocs = [
    {
      docPath: `business_profiles/${uidKhalid}`,
      collectionKey: 'business_profiles',
      data: {
        id: uidKhalid,
        userId: uidKhalid,
        companyName: 'الحربي للمشاريع والإنشاءات الهندسية',
        contactName: 'م. خالد الحربي',
        phone: '+966534445566',
        defaultWorksiteArea: 'كافد الرياض',
        ratingAvg: dbl(4.92),
        ratingCount: 14,
        createdAt: ts(ago({ days: 50 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `business_profiles/${uidOmar}`,
      collectionKey: 'business_profiles',
      data: {
        id: uidOmar,
        userId: uidOmar,
        companyName: 'الزهراني للمقاولات والتوريدات الصناعية',
        contactName: 'عمر الزهراني',
        phone: '+966596667788',
        defaultWorksiteArea: 'الجبيل الصناعية',
        ratingAvg: dbl(4.87),
        ratingCount: 12,
        createdAt: ts(ago({ days: 45 })),
        updatedAt: ts(now),
      },
    },
    {
      docPath: `business_profiles/${uidReem}`,
      collectionKey: 'business_profiles',
      data: {
        id: uidReem,
        userId: uidReem,
        companyName: 'العسيري للخدمات اللوجستية والتوريد المؤسسي',
        contactName: 'ريم العسيري',
        phone: '+966549992233',
        defaultWorksiteArea: 'ميناء جدة الإسلامي / كايك',
        ratingAvg: dbl(4.95),
        ratingCount: 22,
        createdAt: ts(ago({ days: 52 })),
        updatedAt: ts(now),
      },
    },
  ];

  const savedWorksiteDocs = [
    {
      docPath: `users/${uidKhalid}/private/ksa_site_kafd_tower4`,
      collectionKey: 'saved_worksites',
      data: {
        id: 'ksa_site_kafd_tower4',
        docType: 'saved_worksite',
        ownerUserId: uidKhalid,
        businessProfileId: uidKhalid,
        label: 'كافد الرياض - برج الأعمال 4',
        municipality: 'الرياض',
        zoneOrStreet: 'مركز الملك عبدالله المالي (كافد)، طريق الملك فهد، برج 4',
        landmark: 'بوابة المقاولين الشمالية - ممر الخدمات 2',
        gateInstructions: 'الاتصال بـ م. خالد الحربي قبل الوصول بـ 10 دقائق لإصدار تصريح الدخول.',
        siteContactName: 'م. خالد الحربي',
        siteContactPhone: '+966534445566',
        latitude: dbl(24.7648),
        longitude: dbl(46.6408),
        isDefault: true,
        createdAt: ts(ago({ days: 30 })),
        updatedAt: ts(ago({ days: 2 })),
      },
    },
    {
      docPath: `users/${uidKhalid}/private/ksa_site_diriyah_gate`,
      collectionKey: 'saved_worksites',
      data: {
        id: 'ksa_site_diriyah_gate',
        docType: 'saved_worksite',
        ownerUserId: uidKhalid,
        businessProfileId: uidKhalid,
        label: 'بوابة الدرعية - القطاع الشمالي',
        municipality: 'الدرعية',
        zoneOrStreet: 'بوابة الدرعية، طريق الأمير سطام بن عبدالعزيز، موقع البوابة 3',
        landmark: 'بجوار مركز الزوار ومواقف المقاولين',
        gateInstructions: 'إبراز فاتورة الشراء الضريبية لمكتب الأمن عند البوابة.',
        siteContactName: 'بندر الحربي',
        siteContactPhone: '+966534449933',
        latitude: dbl(24.7344),
        longitude: dbl(46.5754),
        isDefault: false,
        createdAt: ts(ago({ days: 20 })),
        updatedAt: ts(ago({ days: 1 })),
      },
    },
    {
      docPath: `users/${uidOmar}/private/ksa_site_jubail_ind`,
      collectionKey: 'saved_worksites',
      data: {
        id: 'ksa_site_jubail_ind',
        docType: 'saved_worksite',
        ownerUserId: uidOmar,
        businessProfileId: uidOmar,
        label: 'الجبيل الصناعية - منطقة الدعم اللوجستي 3',
        municipality: 'الجبيل',
        zoneOrStreet: 'الجبيل الصناعية، طريق الملك فيصل، بوابة المشاريع 3',
        landmark: 'مقابل مستودعات المعدات الثقيلة',
        gateInstructions: 'التأكد من ارتداء خوذة وسترة السلامة قبل دخول الساحة.',
        siteContactName: 'عمر الزهراني',
        siteContactPhone: '+966596667788',
        latitude: dbl(27.0112),
        longitude: dbl(49.6583),
        isDefault: true,
        createdAt: ts(ago({ days: 25 })),
        updatedAt: ts(ago({ days: 1 })),
      },
    },
    {
      docPath: `users/${uidReem}/private/ksa_site_jeddah_kaec`,
      collectionKey: 'saved_worksites',
      data: {
        id: 'ksa_site_jeddah_kaec',
        docType: 'saved_worksite',
        ownerUserId: uidReem,
        businessProfileId: uidReem,
        label: 'ميناء جدة الإسلامي — المنطقة اللوجستية بوابة 6',
        municipality: 'جدة',
        zoneOrStreet: 'طريق الملك فيصل، المنطقة اللوجستية الجنوبية، مستودع 14',
        landmark: 'مقابل ساحة التخليص الجمركي السريع',
        gateInstructions: 'تسليم أوراق البوليصة والفاتورة الضريبية لمكتب ريم العسيري.',
        siteContactName: 'ريم العسيري',
        siteContactPhone: '+966549992233',
        latitude: dbl(21.4858),
        longitude: dbl(39.1725),
        isDefault: true,
        createdAt: ts(ago({ days: 22 })),
        updatedAt: ts(ago({ hours: 12 })),
      },
    },
  ];

  // 5. Worksite Supply Requests (13 requests covering ALL 11 statuses across Saudi mega-projects & hubs)
  function makeWorkRequestDoc({
    id,
    requesterId,
    requesterName,
    supplyCategory,
    title,
    description,
    pickupLocation,
    deliveryLocation,
    deliveryArea,
    siteContactName,
    siteContactPhone,
    itemNotes = null,
    estimatedSar,
    maxCapSar,
    feeBudgetSar,
    agreedFeeSar = null,
    actualReceiptSar = null,
    receiptUrl = null,
    paymentMethod,
    paymentStatus,
    paymentProofUrl = null,
    paymentReference = null,
    status,
    offerCount = 0,
    selectedOfferId = null,
    assignedProviderId = null,
    assignedProviderName = null,
    isHandoverVerified = false,
    cancellationReason = null,
    disputeReason = null,
    scheduledBy = null,
    createdAt,
    updatedAt,
  }) {
    const estimatedItemsCostMinor = sarMinor(estimatedSar);
    const maxItemsCapMinor = sarMinor(maxCapSar);
    const deliveryFeeBudgetMinor = sarMinor(feeBudgetSar);
    const budgetMinor = maxItemsCapMinor + deliveryFeeBudgetMinor;
    return {
      docPath: `work_requests/${id}`,
      collectionKey: 'work_requests',
      data: {
        id,
        requesterId,
        requesterName,
        category: 'worksite_supply',
        supplyCategory,
        title,
        description,
        pickupLocation,
        deliveryLocation,
        deliveryArea,
        siteContactName,
        siteContactPhone,
        ...(itemNotes ? { itemNotes } : {}),
        budgetMinor,
        estimatedItemsCostMinor,
        maxItemsCapMinor,
        deliveryFeeBudgetMinor,
        paymentMethod,
        paymentStatus,
        paymentProofUrl,
        paymentReference,
        status,
        offerCount,
        selectedOfferId,
        assignedProviderId,
        assignedProviderName,
        agreedAmountMinor: actualReceiptSar !== null ? sarMinor(actualReceiptSar) : null,
        agreedFeeMinor: agreedFeeSar !== null ? sarMinor(agreedFeeSar) : null,
        isHandoverVerified,
        cancellationReason,
        disputeReason,
        referenceImageUrls: [],
        invoiceImageUrls: receiptUrl ? [receiptUrl] : [],
        ...(scheduledBy ? { scheduledBy: ts(scheduledBy) } : {}),
        createdAt: ts(createdAt),
        updatedAt: ts(updatedAt),
      },
    };
  }

  const workRequestDocs = [
    // 1. open (khalid -> KAFD Riyadh)
    makeWorkRequestDoc({
      id: 'ksa_wr_01_open',
      requesterId: uidKhalid,
      requesterName: 'م. خالد الحربي',
      supplyCategory: 'electrical',
      title: 'لوحات توزيع كهربائية وقواطع Schneider 32A | Electrical Panels & Breakers',
      description:
        'توريد لوحتي توزيع فرعيتين مع 12 قاطع Schneider 32A وكابلات الرياض نحاس 4مم من شارع الريل إلى كافد الرياض.',
      pickupLocation: 'الرياض - شارع الريل (مؤسسة نجد للكهرباء)',
      deliveryLocation: 'كافد الرياض - برج الأعمال 4',
      deliveryArea: 'كافد الرياض',
      siteContactName: 'م. خالد الحربي',
      siteContactPhone: '+966534445566',
      itemNotes: 'مطلوب فاتورة ضريبية إلكترونية (ZATCA) وختم الوكيل على الكرتون.',
      estimatedSar: 680,
      maxCapSar: 760,
      feeBudgetSar: 85,
      status: 'open',
      paymentMethod: 'cash_on_delivery',
      paymentStatus: 'unpaid',
      createdAt: ago({ minutes: 18 }),
      updatedAt: ago({ minutes: 18 }),
      scheduledBy: ahead({ hours: 3 }),
    }),
    // 2. offer_received (khalid -> 2 competing offers from saud & fahad)
    makeWorkRequestDoc({
      id: 'ksa_wr_02_offers',
      requesterId: uidKhalid,
      requesterName: 'م. خالد الحربي',
      supplyCategory: 'plumbing',
      title: 'مواسير سباكة PPR حرارية 32مم ومحابس نحاس | Thermal PPR Plumbing Pipes',
      description:
        'شراء 30 ماسورة PPR حرارية مقاس 32مم PN20 مع 8 محابس نحاس أصلية وتوصيلها لمشروع بوابة الدرعية.',
      pickupLocation: 'الرياض - طريق الخرج (مجمع السباكة المركزي)',
      deliveryLocation: 'بوابة الدرعية - القطاع الشمالي',
      deliveryArea: 'بوابة الدرعية',
      siteContactName: 'بندر الحربي',
      siteContactPhone: '+966534449933',
      itemNotes: 'مقارنة عروض المزودين المعتمدين واختيار الأنسب وقتاً وسعراً.',
      estimatedSar: 520,
      maxCapSar: 600,
      feeBudgetSar: 75,
      status: 'offer_received',
      offerCount: 2,
      paymentMethod: 'bank_transfer_manual',
      paymentStatus: 'unpaid',
      createdAt: ago({ hours: 2 }),
      updatedAt: ago({ minutes: 14 }),
      scheduledBy: ahead({ hours: 4 }),
    }),
    // 3. offer_selected (khalid -> saud selected for Qiddiya)
    makeWorkRequestDoc({
      id: 'ksa_wr_03_offer_sel',
      requesterId: uidKhalid,
      requesterName: 'م. خالد الحربي',
      supplyCategory: 'tools',
      title: 'مثقاب خرسانة Makita SDS-Plus وطقم ريش | Makita Hammer Drill',
      description:
        'توريد مثقاب خرسانة Makita أصلي مع طقم ريش 8-16مم وأقراص قص ألماس لورشة التركيبات في القدية.',
      pickupLocation: 'الرياض - الصناعية القديمة (وكيل معدات البناء)',
      deliveryLocation: 'القدية - بوابة المقاولين الشرقية 2',
      deliveryArea: 'القدية',
      siteContactName: 'م. خالد الحربي',
      siteContactPhone: '+966534445566',
      estimatedSar: 920,
      maxCapSar: 1000,
      feeBudgetSar: 95,
      agreedFeeSar: 85,
      selectedOfferId: 'ksa_off_03',
      assignedProviderId: uidSaud,
      assignedProviderName: 'سعود الدوسري',
      offerCount: 1,
      status: 'offer_selected',
      paymentMethod: 'cash_on_delivery',
      paymentStatus: 'unpaid',
      createdAt: ago({ hours: 4 }),
      updatedAt: ago({ minutes: 40 }),
    }),
    // 4. accepted (handover code K7M4P9 — omar -> Jubail Industrial)
    makeWorkRequestDoc({
      id: 'ksa_wr_04_accepted',
      requesterId: uidOmar,
      requesterName: 'عمر الزهراني',
      supplyCategory: 'safety_ppe',
      title: 'خوذات سلامة PPE وسترات عاكسة (25 طقم) | Safety PPE Helmets & Vests',
      description:
        'توريد 25 خوذة سلامة معتمدة وسترات عاكسة وأحذية أمان لفريق الصيانة في الجبيل الصناعية.',
      pickupLocation: 'الدمام - طريق الملك سعود (مركز الخليج للسلامة المهنية)',
      deliveryLocation: 'الجبيل الصناعية - منطقة الدعم اللوجستي 3',
      deliveryArea: 'الجبيل الصناعية',
      siteContactName: 'عمر الزهراني',
      siteContactPhone: '+966596667788',
      estimatedSar: 780,
      maxCapSar: 860,
      feeBudgetSar: 110,
      agreedFeeSar: 95,
      selectedOfferId: 'ksa_off_04',
      assignedProviderId: uidSaud,
      assignedProviderName: 'سعود الدوسري',
      offerCount: 1,
      status: 'accepted',
      paymentMethod: 'bank_transfer_manual',
      paymentStatus: 'transfer_proof_submitted',
      paymentProofUrl: 'https://storage.mashwar.sa/demo/proof_ksa_wr_04_rajhi.jpg',
      paymentReference: 'RAJHI-2026-50401',
      createdAt: ago({ hours: 6 }),
      updatedAt: ago({ hours: 2 }),
    }),
    // 5. in_progress (handover code Q9R3W8 — khalid -> Diriyah Gate)
    makeWorkRequestDoc({
      id: 'ksa_wr_05_in_prog',
      requesterId: uidKhalid,
      requesterName: 'م. خالد الحربي',
      supplyCategory: 'civil_materials',
      title: 'أكياس أسمنت اليمامة وجبس مقاوم للرطوبة | Cement & Gypsum Bags',
      description:
        'شراء 30 كيس أسمنت اليمامة و15 كيس جبس مقاوم للرطوبة من مستودع الصناعية الثانية بالرياض.',
      pickupLocation: 'الرياض - المدينة الصناعية الثانية مستودع مواد البناء',
      deliveryLocation: 'بوابة الدرعية - القطاع الشمالي',
      deliveryArea: 'بوابة الدرعية',
      siteContactName: 'بندر الحربي',
      siteContactPhone: '+966534449933',
      estimatedSar: 590,
      maxCapSar: 660,
      feeBudgetSar: 90,
      agreedFeeSar: 80,
      selectedOfferId: 'ksa_off_05',
      assignedProviderId: uidSaud,
      assignedProviderName: 'سعود الدوسري',
      offerCount: 1,
      status: 'in_progress',
      paymentMethod: 'cash_on_delivery',
      paymentStatus: 'unpaid',
      createdAt: ago({ hours: 7 }),
      updatedAt: ago({ hours: 1, minutes: 15 }),
    }),
    // 6. picked_up (handover code M4N8X2 — omar -> Al Khobar Waterfront)
    makeWorkRequestDoc({
      id: 'ksa_wr_06_picked_up',
      requesterId: uidOmar,
      requesterName: 'عمر الزهراني',
      supplyCategory: 'hvac',
      title: 'غاز فريون R410A ومواسير نحاس للتكييف | AC Refrigerant & Copper Tubing',
      description:
        'توريد أسطوانتي غاز فريون R410A أصلي مع 3 لفات مواسير نحاس معزولة وفاتورة ضريبية إلى واجهة الخبر.',
      pickupLocation: 'الدمام - شارع الملك خالد (مركز التبريد والتكييف)',
      deliveryLocation: 'واجهة الخبر - مشروع الصيانة الفندقية بوابة 2',
      deliveryArea: 'واجهة الخبر',
      siteContactName: 'عمر الزهراني',
      siteContactPhone: '+966596667788',
      estimatedSar: 740,
      maxCapSar: 820,
      feeBudgetSar: 80,
      agreedFeeSar: 70,
      actualReceiptSar: 725,
      receiptUrl: 'https://storage.mashwar.sa/demo/inv_ksa_wr_06.jpg',
      selectedOfferId: 'ksa_off_06',
      assignedProviderId: uidSaud,
      assignedProviderName: 'سعود الدوسري',
      offerCount: 1,
      status: 'picked_up',
      paymentMethod: 'bank_transfer_manual',
      paymentStatus: 'transfer_proof_submitted',
      paymentProofUrl: 'https://storage.mashwar.sa/demo/proof_ksa_wr_06_snb.jpg',
      paymentReference: 'SNB-2026-50602',
      createdAt: ago({ hours: 9 }),
      updatedAt: ago({ minutes: 50 }),
    }),
    // 7. in_transit (handover code H6P2V5 — khalid -> KAFD Riyadh)
    makeWorkRequestDoc({
      id: 'ksa_wr_07_in_transit',
      requesterId: uidKhalid,
      requesterName: 'م. خالد الحربي',
      supplyCategory: 'electrical',
      title: 'كشافات LED مقاومة للماء 150W لكافد الرياض | IP66 LED Floodlights',
      description:
        'توريد 12 كشاف LED مقاوم للماء IP66 بقوة 150W للعمل الليلي في موقع كافد الرياض برج 4.',
      pickupLocation: 'الرياض - طريق الملك عبدالعزيز معرض الإنارة الهندسية',
      deliveryLocation: 'كافد الرياض - برج الأعمال 4',
      deliveryArea: 'كافد الرياض',
      siteContactName: 'م. خالد الحربي',
      siteContactPhone: '+966534445566',
      estimatedSar: 640,
      maxCapSar: 710,
      feeBudgetSar: 75,
      agreedFeeSar: 65,
      actualReceiptSar: 625,
      receiptUrl: 'https://storage.mashwar.sa/demo/inv_ksa_wr_07.jpg',
      selectedOfferId: 'ksa_off_07',
      assignedProviderId: uidSaud,
      assignedProviderName: 'سعود الدوسري',
      offerCount: 2,
      status: 'in_transit',
      paymentMethod: 'cash_on_delivery',
      paymentStatus: 'unpaid',
      createdAt: ago({ hours: 11 }),
      updatedAt: ago({ minutes: 22 }),
    }),
    // 8. delivered_pending_confirmation (handover code T5K9B3 — khalid -> Diriyah Gate)
    makeWorkRequestDoc({
      id: 'ksa_wr_08_deliv_pend',
      requesterId: uidKhalid,
      requesterName: 'م. خالد الحربي',
      supplyCategory: 'safety_ppe',
      title: 'إعادة تعبئة طفايات حريق وحساسات دخان | Fire Extinguisher Refill & Sensors',
      description:
        'وصلت الشحنة مع الفاتورة الضريبية الأصلية لبوابة الدرعية بانتظار تأكيد رمز التسليم T5K9B3 أو مسح QR.',
      pickupLocation: 'الرياض - حي الملز مركز السلامة المعتمد',
      deliveryLocation: 'بوابة الدرعية - القطاع الشمالي بوابة 3',
      deliveryArea: 'بوابة الدرعية',
      siteContactName: 'م. خالد الحربي',
      siteContactPhone: '+966534445566',
      itemNotes: 'رمز تأكيد التسليم السري: T5K9B3 لإغلاق المهمة فوراً.',
      estimatedSar: 690,
      maxCapSar: 760,
      feeBudgetSar: 85,
      agreedFeeSar: 75,
      actualReceiptSar: 670,
      receiptUrl: 'https://storage.mashwar.sa/demo/inv_ksa_wr_08.jpg',
      selectedOfferId: 'ksa_off_08',
      assignedProviderId: uidSaud,
      assignedProviderName: 'سعود الدوسري',
      offerCount: 2,
      status: 'delivered_pending_confirmation',
      paymentMethod: 'bank_transfer_manual',
      paymentStatus: 'transfer_proof_submitted',
      paymentProofUrl: 'https://storage.mashwar.sa/demo/proof_ksa_wr_08_sarie.jpg',
      paymentReference: 'SARIE-2026-50803',
      createdAt: ago({ hours: 14 }),
      updatedAt: ago({ minutes: 9 }),
    }),
    // 9. completed (bank_transfer_manual + verified_settled + 5-star rating — khalid -> KAFD)
    makeWorkRequestDoc({
      id: 'ksa_wr_09_comp_bank',
      requesterId: uidKhalid,
      requesterName: 'م. خالد الحربي',
      supplyCategory: 'electrical',
      title: 'كابلات طاقة مدرعة 16مم وقواطع رئيسية | Armored 16mm Power Cables',
      description:
        'توريد كابلات طاقة مدرعة وقواطع رئيسية مع فاتورة ضريبية معتمدة وتسوية تحويل بنكي (سريع) مكتملة.',
      pickupLocation: 'الرياض - الصناعية الثانية مستودع الكابلات',
      deliveryLocation: 'كافد الرياض - برج الأعمال 4',
      deliveryArea: 'كافد الرياض',
      siteContactName: 'م. خالد الحربي',
      siteContactPhone: '+966534445566',
      estimatedSar: 1120,
      maxCapSar: 1200,
      feeBudgetSar: 100,
      agreedFeeSar: 90,
      actualReceiptSar: 1100,
      receiptUrl: 'https://storage.mashwar.sa/demo/inv_ksa_wr_09.jpg',
      selectedOfferId: 'ksa_off_09',
      assignedProviderId: uidSaud,
      assignedProviderName: 'سعود الدوسري',
      offerCount: 2,
      isHandoverVerified: true,
      status: 'completed',
      paymentMethod: 'bank_transfer_manual',
      paymentStatus: 'verified_settled',
      paymentProofUrl: 'https://storage.mashwar.sa/demo/proof_ksa_wr_09_rajhi.jpg',
      paymentReference: 'RAJHI-2026-50904',
      createdAt: ago({ days: 2 }),
      updatedAt: ago({ days: 1, hours: 18 }),
    }),
    // 10. completed (cash_on_delivery -> ready for Quick Reorder! — omar -> Jubail Industrial)
    makeWorkRequestDoc({
      id: 'ksa_wr_10_comp_cod',
      requesterId: uidOmar,
      requesterName: 'عمر الزهراني',
      supplyCategory: 'hardware',
      title: 'مرابط تثبيت فولاذية وأقراص جلي وتقطيع | Steel Anchors & Cutting Discs',
      description:
        'طلب توريد مستهلكات ورشة مكتمل بالدفع النقدي عند الاستلام في الجبيل الصناعية وجاهز لإعادة الطلب السريع.',
      pickupLocation: 'الدمام - سوق العدد والأدوات الصناعية',
      deliveryLocation: 'الجبيل الصناعية - منطقة الدعم اللوجستي 3',
      deliveryArea: 'الجبيل الصناعية',
      siteContactName: 'عمر الزهراني',
      siteContactPhone: '+966596667788',
      estimatedSar: 410,
      maxCapSar: 470,
      feeBudgetSar: 65,
      agreedFeeSar: 55,
      actualReceiptSar: 395,
      receiptUrl: 'https://storage.mashwar.sa/demo/inv_ksa_wr_10.jpg',
      selectedOfferId: 'ksa_off_10',
      assignedProviderId: uidSaud,
      assignedProviderName: 'سعود الدوسري',
      offerCount: 1,
      isHandoverVerified: true,
      status: 'completed',
      paymentMethod: 'cash_on_delivery',
      paymentStatus: 'verified_settled',
      paymentReference: 'COD-2026-51005',
      createdAt: ago({ days: 4 }),
      updatedAt: ago({ days: 3, hours: 20 }),
    }),
    // 11. disputed (disputed porcelain tiles delivery at Jeddah Islamic Port warehouse)
    makeWorkRequestDoc({
      id: 'ksa_wr_11_disputed',
      requesterId: uidKhalid,
      requesterName: 'م. خالد الحربي',
      supplyCategory: 'civil_materials',
      title: 'بلاط بورسلان رمادي 60×60 ولاصق سيراميك | Grey Porcelain Tiles & Adhesive',
      description:
        'توريد 20 كرتون بلاط بورسلان رمادي مطفي 60×60 مع لاصق سيراميك لمستودع مشروع ميناء جدة الإسلامي.',
      pickupLocation: 'جدة - طريق المدينة مستودع السيراميك المركزي',
      deliveryLocation: 'ميناء جدة الإسلامي - بوابة الشحن 4',
      deliveryArea: 'ميناء جدة الإسلامي',
      siteContactName: 'م. خالد الحربي',
      siteContactPhone: '+966534445566',
      estimatedSar: 840,
      maxCapSar: 920,
      feeBudgetSar: 90,
      agreedFeeSar: 80,
      actualReceiptSar: 825,
      receiptUrl: 'https://storage.mashwar.sa/demo/inv_ksa_wr_11.jpg',
      selectedOfferId: 'ksa_off_11',
      assignedProviderId: uidFahad,
      assignedProviderName: 'فهد العتيبي',
      offerCount: 1,
      disputeReason:
        'وصول 3 كراتين بدرجة لون مختلفة عن الكود المطلوب في الفاتورة — قيد المراجعة مع الدعم | 3 boxes delivered in wrong color batch.',
      status: 'disputed',
      paymentMethod: 'bank_transfer_manual',
      paymentStatus: 'disputed',
      paymentProofUrl: 'https://storage.mashwar.sa/demo/proof_ksa_wr_11_snb.jpg',
      paymentReference: 'SNB-2026-51106',
      createdAt: ago({ days: 1, hours: 5 }),
      updatedAt: ago({ hours: 3 }),
    }),
    // 12. cancelled (cancelled request — khalid -> Qiddiya)
    makeWorkRequestDoc({
      id: 'ksa_wr_12_cancelled',
      requesterId: uidKhalid,
      requesterName: 'م. خالد الحربي',
      supplyCategory: 'general_site_supply',
      title: 'لفات بلاستيك حماية أرضيات وشريط تحذير | Floor Protection Rolls & Tape',
      description: 'توريد 15 لفة نايلون حماية للأرضيات قبل أعمال الدهان في موقع القدية.',
      pickupLocation: 'الرياض - طريق الخرج سوق الجملة لمواد التغليف',
      deliveryLocation: 'القدية - بوابة المقاولين الشرقية 2',
      deliveryArea: 'القدية',
      siteContactName: 'م. خالد الحربي',
      siteContactPhone: '+966534445566',
      estimatedSar: 310,
      maxCapSar: 360,
      feeBudgetSar: 55,
      cancellationReason:
        'تم تأمين المواد من مستودع الشركة الداخلي قبل الترسية | Sourced internally from company warehouse.',
      status: 'cancelled',
      paymentMethod: 'cash_on_delivery',
      paymentStatus: 'unpaid',
      createdAt: ago({ days: 5 }),
      updatedAt: ago({ days: 4, hours: 21 }),
    }),
    // 13. open request owned by omar in Dammam / Khobar Waterfront for marketplace variety
    makeWorkRequestDoc({
      id: 'ksa_wr_13_open_omar',
      requesterId: uidOmar,
      requesterName: 'عمر الزهراني',
      supplyCategory: 'general_site_supply',
      title: 'توريد مستلزمات تمديدات وإنارة خارجية لواجهة الخبر | Khobar Waterfront Lighting',
      description:
        'مطلوب شراء كابلات إنارة خارجية وصناديق عزل IP65 ومستلزمات تثبيت من الدمام وتوصيلها لمشروع واجهة الخبر.',
      pickupLocation: 'الدمام - الصناعية الأولى معرض التوريدات الكهربائية',
      deliveryLocation: 'واجهة الخبر - بوابة الأعمال البحرية 1',
      deliveryArea: 'واجهة الخبر',
      siteContactName: 'عمر الزهراني',
      siteContactPhone: '+966596667788',
      itemNotes: 'التسليم لمشرف الموقع عند البوابة مع الفاتورة الضريبية الأصلية.',
      estimatedSar: 560,
      maxCapSar: 640,
      feeBudgetSar: 75,
      status: 'open',
      paymentMethod: 'cash_on_delivery',
      paymentStatus: 'unpaid',
      createdAt: ago({ minutes: 32 }),
      updatedAt: ago({ minutes: 32 }),
      scheduledBy: ahead({ hours: 5 }),
    }),
    // 14. in_transit (reem -> Jeddah Port to KAEC, assigned to yasser, bank transfer proof submitted, code W8V3M6)
    makeWorkRequestDoc({
      id: 'ksa_wr_14_reem_in_transit',
      requesterId: uidReem,
      requesterName: 'ريم العسيري',
      supplyCategory: 'electrical',
      title: 'حساسات تتبع باركود وقارئات ليزر لمستودع جدة | Warehouse Barcode Scanners',
      description:
        'توريد 10 أجهزة مسح باركود صناعية وبطاريات احتياطية مع فاتورة ضريبية من شارع فلسطين إلى المنطقة اللوجستية بميناء جدة.',
      pickupLocation: 'جدة - شارع فلسطين (مركز الأنظمة الذكية)',
      deliveryLocation: 'ميناء جدة الإسلامي — المنطقة اللوجستية بوابة 6',
      deliveryArea: 'ميناء جدة الإسلامي',
      siteContactName: 'ريم العسيري',
      siteContactPhone: '+966549992233',
      itemNotes: 'رمز التسليم السري: W8V3M6 — تم رفع إيصال التحويل البنكي (SNB).',
      estimatedSar: 960,
      maxCapSar: 1050,
      feeBudgetSar: 90,
      agreedFeeSar: 80,
      actualReceiptSar: 940,
      receiptUrl: 'https://storage.mashwar.sa/demo/inv_ksa_wr_14.jpg',
      selectedOfferId: 'ksa_off_14_yasser',
      assignedProviderId: uidYasser,
      assignedProviderName: 'ياسر الحارثي',
      offerCount: 1,
      status: 'in_transit',
      paymentMethod: 'bank_transfer_manual',
      paymentStatus: 'transfer_proof_submitted',
      paymentProofUrl: 'https://storage.mashwar.sa/demo/proof_ksa_wr_14_snb.jpg',
      paymentReference: 'SNB-2026-51408',
      createdAt: ago({ hours: 5 }),
      updatedAt: ago({ minutes: 18 }),
    }),
    // 15. offer_received (omar -> Khobar/Jubail with competing offers from majed & saud)
    makeWorkRequestDoc({
      id: 'ksa_wr_15_omar_offers',
      requesterId: uidOmar,
      requesterName: 'عمر الزهراني',
      supplyCategory: 'hardware',
      title: 'صمامات ضغط ومستلزمات ربط صناعية للجبيل | Industrial Pressure Valves',
      description:
        'شراء 16 صمام ضغط عالي ومفاتيح ربط هيدروليكية من الدمام وتوصيلها السريع إلى بوابة الجبيل الصناعية 3.',
      pickupLocation: 'الدمام - المنطقة الصناعية الثانية (مركز التوريدات الصناعية)',
      deliveryLocation: 'الجبيل الصناعية - منطقة الدعم اللوجستي 3',
      deliveryArea: 'الجبيل الصناعية',
      siteContactName: 'عمر الزهراني',
      siteContactPhone: '+966596667788',
      estimatedSar: 890,
      maxCapSar: 980,
      feeBudgetSar: 110,
      offerCount: 2,
      status: 'offer_received',
      paymentMethod: 'bank_transfer_manual',
      paymentStatus: 'unpaid',
      createdAt: ago({ hours: 1, minutes: 30 }),
      updatedAt: ago({ minutes: 12 }),
      scheduledBy: ahead({ hours: 4 }),
    }),
  ];

  // 6. Work Offers (exact collection name `work_offers`)
  function makeOfferDoc({
    id,
    requestId,
    providerId,
    providerName,
    providerRating,
    providerCompletedJobs,
    feeSar,
    itemsSar,
    etaMinutes,
    notes,
    isSelected,
    status,
    createdAt,
    updatedAt,
  }) {
    const serviceFeeMinor = sarMinor(feeSar);
    const estimatedItemsCostMinor = sarMinor(itemsSar);
    return {
      docPath: `work_offers/${id}`,
      collectionKey: 'work_offers',
      data: {
        id,
        requestId,
        providerId,
        providerName,
        providerRating: dbl(providerRating),
        providerCompletedJobs,
        totalAmountMinor: estimatedItemsCostMinor + serviceFeeMinor,
        serviceFeeMinor,
        estimatedItemsCostMinor,
        etaMinutes,
        notes,
        isSelected,
        status,
        createdAt: ts(createdAt),
        updatedAt: ts(updatedAt),
      },
    };
  }

  const workOfferDocs = [
    // 2 competing pending offers on ksa_wr_02_offers (from saud and fahad)
    makeOfferDoc({
      id: 'ksa_off_02_saud',
      requestId: 'ksa_wr_02_offers',
      providerId: uidSaud,
      providerName: 'سعود الدوسري',
      providerRating: 4.96,
      providerCompletedJobs: 47,
      feeSar: 65,
      itemsSar: 510,
      etaMinutes: 35,
      notes: 'متواجد قرب طريق الخرج بسيارة فورد رينجر، التوصيل لبوابة الدرعية خلال 35 دقيقة مع فاتورة ضريبية.',
      isSelected: false,
      status: 'pending',
      createdAt: ago({ minutes: 45 }),
      updatedAt: ago({ minutes: 45 }),
    }),
    makeOfferDoc({
      id: 'ksa_off_02_fahad',
      requestId: 'ksa_wr_02_offers',
      providerId: uidFahad,
      providerName: 'فهد العتيبي',
      providerRating: 4.94,
      providerCompletedJobs: 28,
      feeSar: 70,
      itemsSar: 520,
      etaMinutes: 45,
      notes: 'خبرة في توريد مستلزمات السباكة الحرارية PN20 مع تغليف وحماية للمحابس.',
      isSelected: false,
      status: 'pending',
      createdAt: ago({ minutes: 20 }),
      updatedAt: ago({ minutes: 20 }),
    }),
    // Accepted offers for requests 03..11
    makeOfferDoc({
      id: 'ksa_off_03',
      requestId: 'ksa_wr_03_offer_sel',
      providerId: uidSaud,
      providerName: 'سعود الدوسري',
      providerRating: 4.96,
      providerCompletedJobs: 47,
      feeSar: 85,
      itemsSar: 920,
      etaMinutes: 45,
      notes: 'تأكدت من توفر المثقاب الأصلي Makita لدى الوكيل وجاهز للتحرك إلى القدية فوراً.',
      isSelected: true,
      status: 'accepted',
      createdAt: ago({ hours: 3 }),
      updatedAt: ago({ minutes: 40 }),
    }),
    makeOfferDoc({
      id: 'ksa_off_04',
      requestId: 'ksa_wr_04_accepted',
      providerId: uidSaud,
      providerName: 'سعود الدوسري',
      providerRating: 4.96,
      providerCompletedJobs: 47,
      feeSar: 95,
      itemsSar: 780,
      etaMinutes: 60,
      notes: 'توريد معدات السلامة المعتمدة وتوصيلها مباشرة لبوابة الجبيل الصناعية 3.',
      isSelected: true,
      status: 'accepted',
      createdAt: ago({ hours: 5 }),
      updatedAt: ago({ hours: 3 }),
    }),
    makeOfferDoc({
      id: 'ksa_off_05',
      requestId: 'ksa_wr_05_in_prog',
      providerId: uidSaud,
      providerName: 'سعود الدوسري',
      providerRating: 4.96,
      providerCompletedJobs: 47,
      feeSar: 80,
      itemsSar: 590,
      etaMinutes: 45,
      notes: 'جارٍ تحميل أكياس أسمنت اليمامة والجبس من الصناعية الثانية بالرياض.',
      isSelected: true,
      status: 'accepted',
      createdAt: ago({ hours: 6 }),
      updatedAt: ago({ hours: 5 }),
    }),
    makeOfferDoc({
      id: 'ksa_off_06',
      requestId: 'ksa_wr_06_picked_up',
      providerId: uidSaud,
      providerName: 'سعود الدوسري',
      providerRating: 4.96,
      providerCompletedJobs: 47,
      feeSar: 70,
      itemsSar: 725,
      etaMinutes: 35,
      notes: 'تم الشراء من مركز التبريد بالدمام ورفع الفاتورة الضريبية بقيمة 725 ر.س.',
      isSelected: true,
      status: 'accepted',
      createdAt: ago({ hours: 8 }),
      updatedAt: ago({ hours: 7 }),
    }),
    makeOfferDoc({
      id: 'ksa_off_07',
      requestId: 'ksa_wr_07_in_transit',
      providerId: uidSaud,
      providerName: 'سعود الدوسري',
      providerRating: 4.96,
      providerCompletedJobs: 47,
      feeSar: 65,
      itemsSar: 625,
      etaMinutes: 30,
      notes: 'في الطريق الآن عبر طريق الملك فهد نحو كافد الرياض - برج 4.',
      isSelected: true,
      status: 'accepted',
      createdAt: ago({ hours: 10 }),
      updatedAt: ago({ hours: 9 }),
    }),
    makeOfferDoc({
      id: 'ksa_off_08',
      requestId: 'ksa_wr_08_deliv_pend',
      providerId: uidSaud,
      providerName: 'سعود الدوسري',
      providerRating: 4.96,
      providerCompletedJobs: 47,
      feeSar: 75,
      itemsSar: 670,
      etaMinutes: 40,
      notes: 'تم الوصول لبوابة الدرعية القطاع الشمالي بانتظار تأكيد التسليم بالرمز.',
      isSelected: true,
      status: 'accepted',
      createdAt: ago({ hours: 13 }),
      updatedAt: ago({ hours: 11 }),
    }),
    makeOfferDoc({
      id: 'ksa_off_09',
      requestId: 'ksa_wr_09_comp_bank',
      providerId: uidSaud,
      providerName: 'سعود الدوسري',
      providerRating: 4.96,
      providerCompletedJobs: 47,
      feeSar: 90,
      itemsSar: 1100,
      etaMinutes: 45,
      notes: 'توريد الكابلات المدرعة إلى كافد الرياض - برج 4.',
      isSelected: true,
      status: 'accepted',
      createdAt: ago({ days: 2 }),
      updatedAt: ago({ days: 1, hours: 18 }),
    }),
    makeOfferDoc({
      id: 'ksa_off_10',
      requestId: 'ksa_wr_10_comp_cod',
      providerId: uidSaud,
      providerName: 'سعود الدوسري',
      providerRating: 4.96,
      providerCompletedJobs: 47,
      feeSar: 55,
      itemsSar: 395,
      etaMinutes: 40,
      notes: 'توريد مستلزمات الورشة إلى الجبيل الصناعية.',
      isSelected: true,
      status: 'accepted',
      createdAt: ago({ days: 4 }),
      updatedAt: ago({ days: 3, hours: 20 }),
    }),
    makeOfferDoc({
      id: 'ksa_off_11',
      requestId: 'ksa_wr_11_disputed',
      providerId: uidFahad,
      providerName: 'فهد العتيبي',
      providerRating: 4.94,
      providerCompletedJobs: 28,
      feeSar: 80,
      itemsSar: 825,
      etaMinutes: 50,
      notes: 'توصيل شحنة البورسلان إلى بوابة الشحن في ميناء جدة الإسلامي.',
      isSelected: true,
      status: 'accepted',
      createdAt: ago({ days: 1, hours: 4 }),
      updatedAt: ago({ days: 1, hours: 2 }),
    }),
    makeOfferDoc({
      id: 'ksa_off_14_yasser',
      requestId: 'ksa_wr_14_reem_in_transit',
      providerId: uidYasser,
      providerName: 'ياسر الحارثي',
      providerRating: 4.97,
      providerCompletedJobs: 39,
      feeSar: 80,
      itemsSar: 940,
      etaMinutes: 30,
      notes: 'تم استلام الأجهزة من شارع فلسطين مع الفاتورة الضريبية ومتجه الآن لبوابة ميناء جدة 6.',
      isSelected: true,
      status: 'accepted',
      createdAt: ago({ hours: 4 }),
      updatedAt: ago({ hours: 3 }),
    }),
    makeOfferDoc({
      id: 'ksa_off_15_majed',
      requestId: 'ksa_wr_15_omar_offers',
      providerId: uidMajed,
      providerName: 'ماجد الخالدي',
      providerRating: 4.93,
      providerCompletedJobs: 54,
      feeSar: 90,
      itemsSar: 880,
      etaMinutes: 45,
      notes: 'سيارة تويوتا هايس جاهزة في الخبر والدمام مع تصريح دخول فوري لبوابات الجبيل الصناعية.',
      isSelected: false,
      status: 'pending',
      createdAt: ago({ minutes: 25 }),
      updatedAt: ago({ minutes: 25 }),
    }),
    makeOfferDoc({
      id: 'ksa_off_15_saud',
      requestId: 'ksa_wr_15_omar_offers',
      providerId: uidSaud,
      providerName: 'سعود الدوسري',
      providerRating: 4.96,
      providerCompletedJobs: 47,
      feeSar: 95,
      itemsSar: 890,
      etaMinutes: 55,
      notes: 'توصيل مؤمّن بفورد رينجر مع فحص كامل لمطابقة أرقام الصمامات.',
      isSelected: false,
      status: 'pending',
      createdAt: ago({ minutes: 12 }),
      updatedAt: ago({ minutes: 12 }),
    }),
  ];

  // 7. Handover Secrets & Requester-Scoped Handover Views (Salted SHA-256)
  const expiresDate = ahead({ hours: 24 });
  const expiresAtUtc = expiresDate.toISOString();
  const reqMap = new Map(workRequestDocs.map((d) => [d.data.id, d.data]));

  const secretDocs = [];
  const handoverViewDocs = [];
  for (const [requestId, plainCode] of Object.entries(HANDOVER_CODES)) {
    const req = reqMap.get(requestId);
    const codeSalt = deterministicSaltForRequest(requestId);
    const codeHash = hashHandoverCode(plainCode, codeSalt);
    secretDocs.push({
      docPath: `work_request_secrets/${requestId}`,
      collectionKey: 'work_request_secrets',
      data: {
        requestId,
        codeHash,
        codeSalt,
        expiresAtUtc,
        expiresAt: ts(expiresDate),
        attemptsRemaining: 5,
        maxAttempts: 5,
        usedAtUtc: null,
        createdAt: ts(now),
        updatedAt: ts(now),
      },
    });
    handoverViewDocs.push({
      docPath: `work_request_handover_view/${requestId}`,
      collectionKey: 'work_request_handover_view',
      data: {
        requestId,
        requesterId: req.requesterId,
        handoverCode: plainCode,
        expiresAtUtc,
        expiresAt: ts(expiresDate),
        createdAt: ts(now),
        updatedAt: ts(now),
      },
    });
  }

  // 8. Request Events (Lifecycle audit trail)
  function makeEvent({
    id,
    requestId,
    actorId,
    actorRole,
    eventType,
    fromStatus = null,
    toStatus,
    note,
    metadata = null,
    createdAt,
  }) {
    return {
      docPath: `request_events/${id}`,
      collectionKey: 'request_events',
      data: {
        id,
        requestId,
        actorId,
        actorRole,
        type: eventType,
        eventType,
        fromStatus,
        toStatus,
        note,
        ...(metadata ? { metadata } : {}),
        createdAt: ts(createdAt),
      },
    };
  }

  const requestEventDocs = [
    makeEvent({
      id: 'ksa_evt_01_1',
      requestId: 'ksa_wr_01_open',
      actorId: uidKhalid,
      actorRole: 'requester',
      eventType: 'request_created',
      toStatus: 'open',
      note: 'تم نشر طلب اللوحات الكهربائية لموقع كافد الرياض بانتظار عروض المزودين.',
      createdAt: ago({ minutes: 18 }),
    }),
    makeEvent({
      id: 'ksa_evt_02_1',
      requestId: 'ksa_wr_02_offers',
      actorId: uidKhalid,
      actorRole: 'requester',
      eventType: 'request_created',
      toStatus: 'open',
      note: 'تم إنشاء طلب مواسير السباكة الحرارية لمشروع بوابة الدرعية.',
      createdAt: ago({ hours: 2 }),
    }),
    makeEvent({
      id: 'ksa_evt_02_2',
      requestId: 'ksa_wr_02_offers',
      actorId: uidSaud,
      actorRole: 'provider',
      eventType: 'offer_submitted',
      fromStatus: 'open',
      toStatus: 'offer_received',
      note: 'تم تقديم عرضين تنافسيين من سعود الدوسري وفهد العتيبي.',
      metadata: { offerId: 'ksa_off_02_saud', feeMinor: 6500 },
      createdAt: ago({ minutes: 45 }),
    }),
    makeEvent({
      id: 'ksa_evt_03_1',
      requestId: 'ksa_wr_03_offer_sel',
      actorId: uidKhalid,
      actorRole: 'requester',
      eventType: 'offer_selected',
      fromStatus: 'offer_received',
      toStatus: 'offer_selected',
      note: 'تم اختيار عرض سعود الدوسري لتوريد مثقاب Makita إلى القدية.',
      metadata: { offerId: 'ksa_off_03', feeMinor: 8500 },
      createdAt: ago({ minutes: 40 }),
    }),
    makeEvent({
      id: 'ksa_evt_04_1',
      requestId: 'ksa_wr_04_accepted',
      actorId: uidSaud,
      actorRole: 'provider',
      eventType: 'offer_accepted',
      fromStatus: 'offer_selected',
      toStatus: 'accepted',
      note: 'تم قبول مهمة توريد معدات السلامة للجبيل الصناعية وإصدار رمز التسليم السري.',
      createdAt: ago({ hours: 3 }),
    }),
    makeEvent({
      id: 'ksa_evt_05_1',
      requestId: 'ksa_wr_05_in_prog',
      actorId: uidSaud,
      actorRole: 'provider',
      eventType: 'status_changed',
      fromStatus: 'accepted',
      toStatus: 'in_progress',
      note: 'المزود سعود الدوسري متواجد في الصناعية الثانية بالرياض لتحميل الأسمنت والجبس.',
      createdAt: ago({ hours: 1, minutes: 15 }),
    }),
    makeEvent({
      id: 'ksa_evt_06_1',
      requestId: 'ksa_wr_06_picked_up',
      actorId: uidSaud,
      actorRole: 'provider',
      eventType: 'status_changed',
      fromStatus: 'in_progress',
      toStatus: 'picked_up',
      note: 'تم شراء الفريون ومواسير النحاس وإرفاق الفاتورة الضريبية (725 ر.س).',
      createdAt: ago({ minutes: 50 }),
    }),
    makeEvent({
      id: 'ksa_evt_07_1',
      requestId: 'ksa_wr_07_in_transit',
      actorId: uidSaud,
      actorRole: 'provider',
      eventType: 'status_changed',
      fromStatus: 'picked_up',
      toStatus: 'in_transit',
      note: 'الشحنة في الطريق عبر طريق الملك فهد نحو كافد الرياض - برج 4.',
      createdAt: ago({ minutes: 22 }),
    }),
    makeEvent({
      id: 'ksa_evt_08_1',
      requestId: 'ksa_wr_08_deliv_pend',
      actorId: uidSaud,
      actorRole: 'provider',
      eventType: 'status_changed',
      fromStatus: 'in_transit',
      toStatus: 'delivered_pending_confirmation',
      note: 'وصل المزود إلى بوابة الدرعية بانتظار تأكيد التسليم بالرمز T5K9B3.',
      createdAt: ago({ minutes: 9 }),
    }),
    makeEvent({
      id: 'ksa_evt_09_1',
      requestId: 'ksa_wr_09_comp_bank',
      actorId: uidSaud,
      actorRole: 'provider',
      eventType: 'handover_completed',
      fromStatus: 'delivered_pending_confirmation',
      toStatus: 'completed',
      note: 'تم التحقق من رمز التسليم وتوثيق التحويل البنكي RAJHI-2026-50904.',
      createdAt: ago({ days: 1, hours: 18 }),
    }),
    makeEvent({
      id: 'ksa_evt_10_1',
      requestId: 'ksa_wr_10_comp_cod',
      actorId: uidSaud,
      actorRole: 'provider',
      eventType: 'handover_completed',
      fromStatus: 'delivered_pending_confirmation',
      toStatus: 'completed',
      note: 'تم التسليم والتحصيل النقدي في الجبيل الصناعية بنجاح.',
      createdAt: ago({ days: 3, hours: 20 }),
    }),
    makeEvent({
      id: 'ksa_evt_11_1',
      requestId: 'ksa_wr_11_disputed',
      actorId: uidKhalid,
      actorRole: 'requester',
      eventType: 'status_changed',
      fromStatus: 'delivered_pending_confirmation',
      toStatus: 'disputed',
      note: 'تم فتح نزاع بخصوص اختلاف درجة لون 3 كراتين بورسلان في شحنة ميناء جدة.',
      createdAt: ago({ hours: 3 }),
    }),
    makeEvent({
      id: 'ksa_evt_12_1',
      requestId: 'ksa_wr_12_cancelled',
      actorId: uidKhalid,
      actorRole: 'requester',
      eventType: 'status_changed',
      fromStatus: 'open',
      toStatus: 'cancelled',
      note: 'أُلغي الطلب بعد تأمين المواد من مستودع الشركة الداخلي.',
      createdAt: ago({ days: 4, hours: 21 }),
    }),
    makeEvent({
      id: 'ksa_evt_13_1',
      requestId: 'ksa_wr_13_open_omar',
      actorId: uidOmar,
      actorRole: 'requester',
      eventType: 'request_created',
      toStatus: 'open',
      note: 'تم نشر طلب توريد مستلزمات الإنارة الخارجية لواجهة الخبر.',
      createdAt: ago({ minutes: 32 }),
    }),
    makeEvent({
      id: 'ksa_evt_14_1',
      requestId: 'ksa_wr_14_reem_in_transit',
      actorId: uidYasser,
      actorRole: 'provider',
      eventType: 'status_changed',
      fromStatus: 'picked_up',
      toStatus: 'in_transit',
      note: 'المزود ياسر الحارثي في الطريق إلى بوابة ميناء جدة 6 مع أجهزة الباركود والفاتورة (940 ر.س).',
      createdAt: ago({ minutes: 18 }),
    }),
    makeEvent({
      id: 'ksa_evt_15_1',
      requestId: 'ksa_wr_15_omar_offers',
      actorId: uidMajed,
      actorRole: 'provider',
      eventType: 'offer_submitted',
      fromStatus: 'open',
      toStatus: 'offer_received',
      note: 'تم تقديم عرضين تنافسيين من ماجد الخالدي وسعود الدوسري لتوريد صمامات الجبيل.',
      metadata: { offerId: 'ksa_off_15_majed', feeMinor: 9000 },
      createdAt: ago({ minutes: 12 }),
    }),
  ];

  // 9. Ratings (2 realistic 5-star ratings on completed Saudi supply orders)
  const ratingDocs = [
    {
      docPath: `ratings/ksa_wr_09_comp_bank_${uidKhalid}`,
      collectionKey: 'ratings',
      data: {
        id: `ksa_wr_09_comp_bank_${uidKhalid}`,
        requestId: 'ksa_wr_09_comp_bank',
        fromUserId: uidKhalid,
        toUserId: uidSaud,
        fromRole: 'requester',
        toRole: 'provider',
        stars: 5,
        comment: 'دقة ممتازة في الموعد ومطابقة كاملة للفاتورة الضريبية في كافد الرياض.',
        tags: ['on_time', 'accurate_invoice', 'verified_handover'],
        createdAt: ts(ago({ days: 1, hours: 17 })),
      },
    },
    {
      docPath: `ratings/ksa_wr_10_comp_cod_${uidOmar}`,
      collectionKey: 'ratings',
      data: {
        id: `ksa_wr_10_comp_cod_${uidOmar}`,
        requestId: 'ksa_wr_10_comp_cod',
        fromUserId: uidOmar,
        toUserId: uidSaud,
        fromRole: 'requester',
        toRole: 'provider',
        stars: 5,
        comment: 'توريد سريع واحترافي لبوابة الجبيل الصناعية مع الالتزام الكامل بتعليمات السلامة.',
        tags: ['on_time', 'verified_handover'],
        createdAt: ts(ago({ days: 3, hours: 19 })),
      },
    },
  ];

  // 10. Shared Intercity Rides (10 Saudi corridors covering active, in_transit, completed — real KSA coordinates)
  const rideDocs = [
    {
      docPath: 'rides/ksa_ride_01',
      collectionKey: 'rides',
      data: {
        id: 'ksa_ride_01',
        driverId: uidFahad,
        driverName: 'فهد العتيبي',
        driverCar: 'تويوتا كامري 2025 · أبيض (أ ب ج 4821)',
        driverPhone: '+966501112233',
        fromCity: 'الرياض',
        toCity: 'الدمام',
        pickupPoint: 'كافد الرياض - بوابة محطة المترو الشمالية',
        dropoffPoint: 'كورنيش الدمام - محطة قطار سار',
        originLat: dbl(24.7648),
        originLng: dbl(46.6408),
        destLat: dbl(26.4207),
        destLng: dbl(50.0888),
        departureTime: '07:00 صباحاً',
        departureDate: 'غداً',
        remainingSeats: 2,
        totalSeats: 3,
        pricePerSeat: 95,
        acceptsParcels: true,
        parcelPrice: 40,
        isVerified: true,
        isLadiesOnly: false,
        isInstantBooking: true,
        driverRating: dbl(4.94),
        status: 'active',
        createdAt: ts(ago({ hours: 5 })),
        updatedAt: ts(ago({ hours: 1 })),
      },
    },
    {
      docPath: 'rides/ksa_ride_02',
      collectionKey: 'rides',
      data: {
        id: 'ksa_ride_02',
        driverId: uidNoura,
        driverName: 'نورة الشمري',
        driverCar: 'هيونداي سوناتا 2024 · لؤلؤي (ح ط ي 5183)',
        driverPhone: '+966543334455',
        fromCity: 'جدة',
        toCity: 'مكة المكرمة',
        pickupPoint: 'جدة - رد سي مول البوابة الرئيسية',
        dropoffPoint: 'مكة المكرمة - محطة قطار الحرمين بالرصيفة',
        originLat: dbl(21.6226),
        originLng: dbl(39.1108),
        destLat: dbl(21.3891),
        destLng: dbl(39.8579),
        departureTime: '08:30 صباحاً',
        departureDate: 'غداً',
        remainingSeats: 2,
        totalSeats: 3,
        pricePerSeat: 45,
        acceptsParcels: true,
        parcelPrice: 25,
        isVerified: true,
        isLadiesOnly: true,
        isInstantBooking: true,
        driverRating: dbl(4.89),
        status: 'active',
        createdAt: ts(ago({ hours: 4 })),
        updatedAt: ts(ago({ minutes: 50 })),
      },
    },
    {
      docPath: 'rides/ksa_ride_03',
      collectionKey: 'rides',
      data: {
        id: 'ksa_ride_03',
        driverId: uidFahad,
        driverName: 'فهد العتيبي',
        driverCar: 'تويوتا كامري 2025 · أبيض (أ ب ج 4821)',
        driverPhone: '+966501112233',
        fromCity: 'الرياض',
        toCity: 'القصيم',
        pickupPoint: 'الرياض - مخرج 5 طريق الملك فهد الشمالي',
        dropoffPoint: 'بريدة - طريق الملك عبدالعزيز',
        originLat: dbl(24.7743),
        originLng: dbl(46.6625),
        destLat: dbl(26.3260),
        destLng: dbl(43.9750),
        departureTime: '03:30 مساءً',
        departureDate: 'اليوم',
        remainingSeats: 3,
        totalSeats: 4,
        pricePerSeat: 85,
        acceptsParcels: true,
        parcelPrice: 35,
        isVerified: true,
        isLadiesOnly: false,
        isInstantBooking: true,
        driverRating: dbl(4.94),
        status: 'active',
        createdAt: ts(ago({ hours: 6 })),
        updatedAt: ts(ago({ hours: 2 })),
      },
    },
    {
      docPath: 'rides/ksa_ride_04',
      collectionKey: 'rides',
      data: {
        id: 'ksa_ride_04',
        driverId: uidSaud,
        driverName: 'سعود الدوسري',
        driverCar: 'فورد رينجر 2025 للنقل والتوريد · رمادي (د هـ و 7742)',
        driverPhone: '+966552223344',
        fromCity: 'الخبر',
        toCity: 'الرياض',
        pickupPoint: 'واجهة الخبر - برج التركي',
        dropoffPoint: 'الرياض - محطة قطار الشرقية (الملز)',
        originLat: dbl(26.2794),
        originLng: dbl(50.2083),
        destLat: dbl(24.6644),
        destLng: dbl(46.7367),
        departureTime: '05:00 مساءً',
        departureDate: 'غداً',
        remainingSeats: 2,
        totalSeats: 3,
        pricePerSeat: 100,
        acceptsParcels: true,
        parcelPrice: 45,
        isVerified: true,
        isLadiesOnly: false,
        isInstantBooking: false,
        driverRating: dbl(4.96),
        status: 'active',
        createdAt: ts(ago({ hours: 3 })),
        updatedAt: ts(ago({ minutes: 35 })),
      },
    },
    {
      docPath: 'rides/ksa_ride_05',
      collectionKey: 'rides',
      data: {
        id: 'ksa_ride_05',
        driverId: uidNoura,
        driverName: 'نورة الشمري',
        driverCar: 'هيونداي سوناتا 2024 · لؤلؤي (ح ط ي 5183)',
        driverPhone: '+966543334455',
        fromCity: 'جدة',
        toCity: 'المدينة المنورة',
        pickupPoint: 'جدة - محطة قطار الحرمين بالسليمانية',
        dropoffPoint: 'المدينة المنورة - طريق الملك عبدالعزيز',
        originLat: dbl(21.5008),
        originLng: dbl(39.2454),
        destLat: dbl(24.4672),
        destLng: dbl(39.6111),
        departureTime: '09:00 صباحاً',
        departureDate: 'الخميس القادم',
        remainingSeats: 3,
        totalSeats: 3,
        pricePerSeat: 110,
        acceptsParcels: true,
        parcelPrice: 40,
        isVerified: true,
        isLadiesOnly: true,
        isInstantBooking: false,
        driverRating: dbl(4.89),
        status: 'active',
        createdAt: ts(ago({ hours: 2 })),
        updatedAt: ts(ago({ minutes: 20 })),
      },
    },
    {
      docPath: 'rides/ksa_ride_06',
      collectionKey: 'rides',
      data: {
        id: 'ksa_ride_06',
        driverId: uidFahad,
        driverName: 'فهد العتيبي',
        driverCar: 'تويوتا كامري 2025 · أبيض (أ ب ج 4821)',
        driverPhone: '+966501112233',
        fromCity: 'الدمام',
        toCity: 'الرياض',
        pickupPoint: 'الدمام - مجمع العثيم مول البوابة 1',
        dropoffPoint: 'الرياض - غرناطة مول طريق الدمام',
        originLat: dbl(26.4090),
        originLng: dbl(50.0998),
        destLat: dbl(24.7815),
        destLng: dbl(46.7296),
        departureTime: '06:30 مساءً',
        departureDate: 'غداً',
        remainingSeats: 3,
        totalSeats: 3,
        pricePerSeat: 95,
        acceptsParcels: true,
        parcelPrice: 40,
        isVerified: true,
        isLadiesOnly: false,
        isInstantBooking: true,
        driverRating: dbl(4.94),
        status: 'active',
        createdAt: ts(ago({ hours: 2 })),
        updatedAt: ts(ago({ minutes: 15 })),
      },
    },
    {
      docPath: 'rides/ksa_ride_07_ryd_jed',
      collectionKey: 'rides',
      data: {
        id: 'ksa_ride_07_ryd_jed',
        driverId: uidFahad,
        driverName: 'فهد العتيبي',
        driverCar: 'تويوتا كامري 2025 · أبيض (أ ب ج 4821)',
        driverPhone: '+966501112233',
        fromCity: 'الرياض',
        toCity: 'جدة',
        pickupPoint: 'الرياض - محطة قطار الشمال (سار)',
        dropoffPoint: 'جدة - طريق الملك عبدالعزيز (أبحر)',
        originLat: dbl(24.7136),
        originLng: dbl(46.6753),
        destLat: dbl(21.5433),
        destLng: dbl(39.1728),
        departureTime: '05:30 صباحاً',
        departureDate: 'غداً',
        remainingSeats: 2,
        totalSeats: 3,
        pricePerSeat: 185,
        acceptsParcels: true,
        parcelPrice: 65,
        isVerified: true,
        isLadiesOnly: false,
        isInstantBooking: true,
        driverRating: dbl(4.94),
        status: 'active',
        createdAt: ts(ago({ hours: 4 })),
        updatedAt: ts(ago({ minutes: 25 })),
      },
    },
    {
      docPath: 'rides/ksa_ride_08_mak_mad_live',
      collectionKey: 'rides',
      data: {
        id: 'ksa_ride_08_mak_mad_live',
        driverId: uidYasser,
        driverName: 'ياسر الحارثي',
        driverCar: 'جمس يوكن XL 2025 VIP · أسود (ك ل م 9012)',
        driverPhone: '+966558881122',
        fromCity: 'مكة المكرمة',
        toCity: 'المدينة المنورة',
        pickupPoint: 'مكة المكرمة - ساحة فندق أبراج الساعة',
        dropoffPoint: 'المدينة المنورة - المنطقة المركزية الشمالية',
        originLat: dbl(21.3891),
        originLng: dbl(39.8579),
        destLat: dbl(24.4672),
        destLng: dbl(39.6111),
        departureTime: '10:00 صباحاً',
        departureDate: 'اليوم',
        remainingSeats: 2,
        totalSeats: 6,
        pricePerSeat: 130,
        acceptsParcels: true,
        parcelPrice: 45,
        isVerified: true,
        isLadiesOnly: false,
        isInstantBooking: true,
        driverRating: dbl(4.97),
        status: 'in_transit',
        createdAt: ts(ago({ hours: 6 })),
        updatedAt: ts(ago({ minutes: 10 })),
      },
    },
    {
      docPath: 'rides/ksa_ride_09_khb_jub',
      collectionKey: 'rides',
      data: {
        id: 'ksa_ride_09_khb_jub',
        driverId: uidMajed,
        driverName: 'ماجد الخالدي',
        driverCar: 'تويوتا هايس 2025 للنقل السريع · أبيض (س ع د 3318)',
        driverPhone: '+966537773344',
        fromCity: 'الخبر',
        toCity: 'الجبيل',
        pickupPoint: 'الخبر - الراشد مول البوابة الشمالية',
        dropoffPoint: 'الجبيل الصناعية - الفناتير بلازا',
        originLat: dbl(26.2794),
        originLng: dbl(50.2083),
        destLat: dbl(27.0112),
        destLng: dbl(49.6583),
        departureTime: '06:45 صباحاً',
        departureDate: 'غداً',
        remainingSeats: 4,
        totalSeats: 6,
        pricePerSeat: 55,
        acceptsParcels: true,
        parcelPrice: 30,
        isVerified: true,
        isLadiesOnly: false,
        isInstantBooking: true,
        driverRating: dbl(4.93),
        status: 'active',
        createdAt: ts(ago({ hours: 3 })),
        updatedAt: ts(ago({ minutes: 18 })),
      },
    },
    {
      docPath: 'rides/ksa_ride_10_mak_mad_done',
      collectionKey: 'rides',
      data: {
        id: 'ksa_ride_10_mak_mad_done',
        driverId: uidYasser,
        driverName: 'ياسر الحارثي',
        driverCar: 'جمس يوكن XL 2025 VIP · أسود (ك ل م 9012)',
        driverPhone: '+966558881122',
        fromCity: 'مكة المكرمة',
        toCity: 'المدينة المنورة',
        pickupPoint: 'مكة المكرمة - محطة قطار الحرمين بالرصيفة',
        dropoffPoint: 'المدينة المنورة - محطة قطار الحرمين',
        originLat: dbl(21.3891),
        originLng: dbl(39.8579),
        destLat: dbl(24.4672),
        destLng: dbl(39.6111),
        departureTime: '08:00 صباحاً',
        departureDate: 'أمس',
        remainingSeats: 0,
        totalSeats: 6,
        pricePerSeat: 130,
        acceptsParcels: true,
        parcelPrice: 45,
        isVerified: true,
        isLadiesOnly: false,
        isInstantBooking: true,
        driverRating: dbl(4.97),
        status: 'completed',
        createdAt: ts(ago({ days: 2 })),
        updatedAt: ts(ago({ days: 1, hours: 14 })),
      },
    },
  ];

  // 11. Bookings (confirmed, pending, and completed across Saudi corridors)
  const bookingDocs = [
    {
      docPath: 'bookings/ksa_bk_01_confirmed',
      collectionKey: 'bookings',
      data: {
        id: 'ksa_bk_01_confirmed',
        rideId: 'ksa_ride_01',
        passengerId: uidKhalid,
        passengerName: 'م. خالد الحربي',
        passengerPhone: '+966534445566',
        driverId: uidFahad,
        seats: 1,
        totalPrice: 95,
        pickupLocation: 'كافد الرياض - بوابة محطة المترو الشمالية',
        dropoffLocation: 'كورنيش الدمام - محطة قطار سار',
        status: 'confirmed',
        otpCode: '4821',
        createdAt: ts(ago({ hours: 2 })),
        updatedAt: ts(ago({ hours: 1 })),
      },
    },
    {
      docPath: 'bookings/ksa_bk_02_confirmed_ladies',
      collectionKey: 'bookings',
      data: {
        id: 'ksa_bk_02_confirmed_ladies',
        rideId: 'ksa_ride_02',
        passengerId: uidSara,
        passengerName: 'سارة الغامدي',
        passengerPhone: '+966565556677',
        driverId: uidNoura,
        seats: 1,
        totalPrice: 45,
        pickupLocation: 'جدة - رد سي مول البوابة الرئيسية',
        dropoffLocation: 'مكة المكرمة - محطة قطار الحرمين بالرصيفة',
        status: 'confirmed',
        otpCode: '7315',
        createdAt: ts(ago({ hours: 3 })),
        updatedAt: ts(ago({ hours: 1 })),
      },
    },
    {
      docPath: 'bookings/ksa_bk_03_pending_ladies',
      collectionKey: 'bookings',
      data: {
        id: 'ksa_bk_03_pending_ladies',
        rideId: 'ksa_ride_05',
        passengerId: uidSara,
        passengerName: 'سارة الغامدي',
        passengerPhone: '+966565556677',
        driverId: uidNoura,
        seats: 1,
        totalPrice: 110,
        pickupLocation: 'جدة - محطة قطار الحرمين بالسليمانية',
        dropoffLocation: 'المدينة المنورة - طريق الملك عبدالعزيز',
        status: 'pending',
        otpCode: '6294',
        createdAt: ts(ago({ minutes: 50 })),
        updatedAt: ts(ago({ minutes: 50 })),
      },
    },
    {
      docPath: 'bookings/ksa_bk_04_completed',
      collectionKey: 'bookings',
      data: {
        id: 'ksa_bk_04_completed',
        rideId: 'ksa_ride_03',
        passengerId: uidKhalid,
        passengerName: 'م. خالد الحربي',
        passengerPhone: '+966534445566',
        driverId: uidFahad,
        seats: 1,
        totalPrice: 85,
        pickupLocation: 'الرياض - مخرج 5 طريق الملك فهد الشمالي',
        dropoffLocation: 'بريدة - طريق الملك عبدالعزيز',
        status: 'completed',
        otpCode: '3190',
        createdAt: ts(ago({ days: 3 })),
        updatedAt: ts(ago({ days: 2 })),
      },
    },
    {
      docPath: 'bookings/ksa_bk_05_reem_vip',
      collectionKey: 'bookings',
      data: {
        id: 'ksa_bk_05_reem_vip',
        rideId: 'ksa_ride_08_mak_mad_live',
        passengerId: uidReem,
        passengerName: 'ريم العسيري',
        passengerPhone: '+966549992233',
        driverId: uidYasser,
        seats: 2,
        totalPrice: 260,
        pickupLocation: 'مكة المكرمة - ساحة فندق أبراج الساعة',
        dropoffLocation: 'المدينة المنورة - المنطقة المركزية الشمالية',
        status: 'confirmed',
        otpCode: '9042',
        createdAt: ts(ago({ hours: 4 })),
        updatedAt: ts(ago({ hours: 2 })),
      },
    },
    {
      docPath: 'bookings/ksa_bk_06_reem_done',
      collectionKey: 'bookings',
      data: {
        id: 'ksa_bk_06_reem_done',
        rideId: 'ksa_ride_10_mak_mad_done',
        passengerId: uidReem,
        passengerName: 'ريم العسيري',
        passengerPhone: '+966549992233',
        driverId: uidYasser,
        seats: 1,
        totalPrice: 130,
        pickupLocation: 'مكة المكرمة - محطة قطار الحرمين بالرصيفة',
        dropoffLocation: 'المدينة المنورة - محطة قطار الحرمين',
        status: 'completed',
        otpCode: '5518',
        createdAt: ts(ago({ days: 2 })),
        updatedAt: ts(ago({ days: 1, hours: 14 })),
      },
    },
  ];

  // 12. Parcels + Parcel Secrets (8 Saudi corridor parcels covering ALL statuses: requested, accepted, handedOver, inTransit, delivered, disputed)
  const parcelDocs = [
    {
      docPath: 'parcels/ksa_pcl_01_requested',
      collectionKey: 'parcels',
      data: {
        id: 'ksa_pcl_01_requested',
        senderId: uidSara,
        senderName: 'سارة الغامدي',
        senderPhone: '+966565556677',
        receiverName: 'هند المالكي',
        receiverPhone: '+966568122334',
        route: 'جدة ← مكة المكرمة',
        fromCity: 'جدة',
        toCity: 'مكة المكرمة',
        originLat: dbl(21.5433),
        originLng: dbl(39.1728),
        destLat: dbl(21.3891),
        destLng: dbl(39.8579),
        description: 'عينات تصاميم وهدايا تغليف فاخرة بعناية',
        size: 'small',
        weightKg: dbl(1.6),
        estimatedValue: 260,
        fee: 30,
        pickupOtp: '2940',
        deliveryOtp: '6412',
        trackingToken: 'MSWKSATRK01JEDMAK2026001',
        status: 'requested',
        createdAt: ts(ago({ hours: 2 })),
        updatedAt: ts(ago({ hours: 2 })),
      },
    },
    {
      docPath: 'parcels/ksa_pcl_02_accepted',
      collectionKey: 'parcels',
      data: {
        id: 'ksa_pcl_02_accepted',
        senderId: uidKhalid,
        senderName: 'م. خالد الحربي',
        senderPhone: '+966534445566',
        driverId: uidFahad,
        driverName: 'فهد العتيبي',
        receiverName: 'م. نايف الشهري',
        receiverPhone: '+966556677881',
        route: 'الرياض ← الدمام',
        fromCity: 'الرياض',
        toCity: 'الدمام',
        originLat: dbl(24.7136),
        originLng: dbl(46.6753),
        destLat: dbl(26.4207),
        destLng: dbl(50.0888),
        description: 'جهاز قياس ليزر ومخططات موقع هندسية معتمدة',
        size: 'medium',
        weightKg: dbl(4.2),
        estimatedValue: 850,
        fee: 45,
        pickupOtp: '5142',
        deliveryOtp: '8390',
        trackingToken: 'MSWKSATRK02RYDDMM2026002',
        status: 'accepted',
        createdAt: ts(ago({ hours: 4 })),
        updatedAt: ts(ago({ hours: 1 })),
      },
    },
    {
      docPath: 'parcels/ksa_pcl_03_handed_over',
      collectionKey: 'parcels',
      data: {
        id: 'ksa_pcl_03_handed_over',
        senderId: uidOmar,
        senderName: 'عمر الزهراني',
        senderPhone: '+966596667788',
        driverId: uidSaud,
        driverName: 'سعود الدوسري',
        receiverName: 'بندر الحربي',
        receiverPhone: '+966534449933',
        route: 'الخبر ← الرياض',
        fromCity: 'الخبر',
        toCity: 'الرياض',
        originLat: dbl(26.2794),
        originLng: dbl(50.2083),
        destLat: dbl(24.7136),
        destLng: dbl(46.6753),
        description: 'صندوق قطع غيار ميكانيكية وصمامات ضغط للمشروع',
        size: 'large',
        weightKg: dbl(8.5),
        estimatedValue: 1450,
        fee: 65,
        pickupOtp: '6214',
        deliveryOtp: '9103',
        submittedOtp: '6214',
        trackingToken: 'MSWKSATRK03KHBRYD2026003',
        status: 'handedOver',
        createdAt: ts(ago({ hours: 6 })),
        updatedAt: ts(ago({ hours: 1, minutes: 30 })),
      },
    },
    {
      docPath: 'parcels/ksa_pcl_04_in_transit',
      collectionKey: 'parcels',
      data: {
        id: 'ksa_pcl_04_in_transit',
        senderId: uidSara,
        senderName: 'سارة الغامدي',
        senderPhone: '+966565556677',
        driverId: uidFahad,
        driverName: 'فهد العتيبي',
        receiverName: 'لمى القحطاني',
        receiverPhone: '+966542233445',
        route: 'الرياض ← جدة',
        fromCity: 'الرياض',
        toCity: 'جدة',
        originLat: dbl(24.7136),
        originLng: dbl(46.6753),
        destLat: dbl(21.5433),
        destLng: dbl(39.1728),
        description: 'مظروف عقود تجارية ومستندات موثقة مختومة',
        size: 'envelope',
        weightKg: dbl(0.5),
        estimatedValue: 150,
        fee: 40,
        pickupOtp: '3319',
        deliveryOtp: '7724',
        submittedOtp: '3319',
        trackingToken: 'MSWKSATRK04RYDJED2026004',
        status: 'inTransit',
        createdAt: ts(ago({ hours: 8 })),
        updatedAt: ts(ago({ minutes: 35 })),
      },
    },
    {
      docPath: 'parcels/ksa_pcl_05_delivered',
      collectionKey: 'parcels',
      data: {
        id: 'ksa_pcl_05_delivered',
        senderId: uidKhalid,
        senderName: 'م. خالد الحربي',
        senderPhone: '+966534445566',
        driverId: uidFahad,
        driverName: 'فهد العتيبي',
        receiverName: 'م. تركي العتيبي',
        receiverPhone: '+966552244667',
        route: 'الرياض ← الدمام',
        fromCity: 'الرياض',
        toCity: 'الدمام',
        originLat: dbl(24.7136),
        originLng: dbl(46.6753),
        destLat: dbl(26.4207),
        destLng: dbl(50.0888),
        description: 'طقم مفاتيح معايرة وأجهزة اختبار كهربائي',
        size: 'small',
        weightKg: dbl(2.1),
        estimatedValue: 480,
        fee: 40,
        pickupOtp: '1845',
        deliveryOtp: '5092',
        submittedOtp: '1845',
        trackingToken: 'MSWKSATRK05RYDDMM2026005',
        status: 'delivered',
        createdAt: ts(ago({ days: 2 })),
        updatedAt: ts(ago({ days: 1, hours: 19 })),
      },
    },
    {
      docPath: 'parcels/ksa_pcl_06_khb_jub_transit',
      collectionKey: 'parcels',
      data: {
        id: 'ksa_pcl_06_khb_jub_transit',
        senderId: uidKhalid,
        senderName: 'م. خالد الحربي',
        senderPhone: '+966534445566',
        driverId: uidMajed,
        driverName: 'ماجد الخالدي',
        receiverName: 'عمر الزهراني',
        receiverPhone: '+966596667788',
        route: 'الخبر ← الجبيل',
        fromCity: 'الخبر',
        toCity: 'الجبيل',
        originLat: dbl(26.2794),
        originLng: dbl(50.2083),
        destLat: dbl(27.0112),
        destLng: dbl(49.6583),
        description: 'حقيبة حساسات تحكم PLC ومستندات معايرة للجبيل الصناعية',
        size: 'medium',
        weightKg: dbl(3.4),
        estimatedValue: 1200,
        fee: 35,
        pickupOtp: '4428',
        deliveryOtp: '8176',
        submittedOtp: '4428',
        trackingToken: 'MSWKSATRK06KHBJUB2026006',
        status: 'inTransit',
        createdAt: ts(ago({ hours: 3 })),
        updatedAt: ts(ago({ minutes: 15 })),
      },
    },
    {
      docPath: 'parcels/ksa_pcl_07_jed_mad_delivered',
      collectionKey: 'parcels',
      data: {
        id: 'ksa_pcl_07_jed_mad_delivered',
        senderId: uidReem,
        senderName: 'ريم العسيري',
        senderPhone: '+966549992233',
        driverId: uidYasser,
        driverName: 'ياسر الحارثي',
        receiverName: 'د. عبدالعزيز الجهني',
        receiverPhone: '+966541122889',
        route: 'جدة ← المدينة المنورة',
        fromCity: 'جدة',
        toCity: 'المدينة المنورة',
        originLat: dbl(21.5433),
        originLng: dbl(39.1728),
        destLat: dbl(24.4672),
        destLng: dbl(39.6111),
        description: 'مستندات تخليص جمركي وعينات تغليف طبية مبردة',
        size: 'small',
        weightKg: dbl(1.9),
        estimatedValue: 620,
        fee: 50,
        pickupOtp: '7193',
        deliveryOtp: '2684',
        submittedOtp: '7193',
        trackingToken: 'MSWKSATRK07JEDMAD2026007',
        status: 'delivered',
        createdAt: ts(ago({ days: 1, hours: 10 })),
        updatedAt: ts(ago({ hours: 18 })),
      },
    },
    {
      docPath: 'parcels/ksa_pcl_08_ryd_jed_disputed',
      collectionKey: 'parcels',
      data: {
        id: 'ksa_pcl_08_ryd_jed_disputed',
        senderId: uidReem,
        senderName: 'ريم العسيري',
        senderPhone: '+966549992233',
        driverId: uidBandar,
        driverName: 'بندر القحطاني',
        receiverName: 'فهد الغامدي',
        receiverPhone: '+966553311447',
        route: 'الرياض ← جدة',
        fromCity: 'الرياض',
        toCity: 'جدة',
        originLat: dbl(24.7136),
        originLng: dbl(46.6753),
        destLat: dbl(21.5433),
        destLng: dbl(39.1728),
        description: 'صندوق أجهزة شبكة راوتر مؤسسية — متنازع عليه بسبب تأخر التسليم وتلف التغليف الخارجي',
        size: 'medium',
        weightKg: dbl(4.8),
        estimatedValue: 1650,
        fee: 60,
        pickupOtp: '9531',
        deliveryOtp: '3847',
        submittedOtp: '9531',
        trackingToken: 'MSWKSATRK08RYDJED2026008',
        isDisputed: true,
        status: 'disputed',
        createdAt: ts(ago({ days: 1, hours: 8 })),
        updatedAt: ts(ago({ hours: 5 })),
      },
    },
  ];

  const parcelSecretDocs = parcelDocs.map((entry) => ({
    docPath: `parcel_secrets/${entry.data.id}`,
    collectionKey: 'parcel_secrets',
    data: {
      parcelId: entry.data.id,
      senderId: entry.data.senderId,
      pickupOtp: entry.data.pickupOtp,
      deliveryOtp: entry.data.deliveryOtp,
      senderPhone: entry.data.senderPhone,
      receiverPhone: entry.data.receiverPhone,
      createdAt: entry.data.createdAt,
      updatedAt: entry.data.updatedAt,
    },
  }));

  // 13. Community Board Ads (6 active Saudi posts across rideOffer, rideRequest, parcelRequest, errandService, goodsDelivery) + Offers
  const boardAdDocs = [
    {
      docPath: 'board_ads/ksa_ad_01',
      collectionKey: 'board_ads',
      data: {
        id: 'ksa_ad_01',
        authorId: uidKhalid,
        type: 'rideRequest',
        authorName: 'م. خالد الحربي',
        isVerified: true,
        tripCount: 14,
        postedAgo: 'منذ 15 دقيقة',
        fromCity: 'الرياض',
        toCity: 'الدمام',
        timeText: 'غداً الساعة 07:00 صباحاً',
        description: 'أبحث عن مقعد مشترك هادئ من كافد الرياض إلى الدمام لحضور اجتماع مشروع.',
        priceOrBudget: 95,
        notes: 'يفضل الانطلاق من بوابة كافد الشمالية.',
        isLadiesOnly: false,
        status: 'active',
        createdAt: ts(ago({ minutes: 15 })),
        updatedAt: ts(ago({ minutes: 15 })),
      },
    },
    {
      docPath: 'board_ads/ksa_ad_02',
      collectionKey: 'board_ads',
      data: {
        id: 'ksa_ad_02',
        authorId: uidFahad,
        type: 'rideOffer',
        authorName: 'فهد العتيبي',
        isVerified: true,
        tripCount: 56,
        postedAgo: 'منذ 30 دقيقة',
        fromCity: 'الرياض',
        toCity: 'القصيم',
        timeText: 'اليوم 03:30 مساءً',
        description: 'متاح 3 مقاعد مريحة ومساحة شنطة في تويوتا كامري 2025 من الرياض إلى بريدة.',
        priceOrBudget: 85,
        notes: 'إمكانية توصيل طرود خفيفة ومستندات على نفس المسار.',
        isLadiesOnly: false,
        status: 'active',
        createdAt: ts(ago({ minutes: 30 })),
        updatedAt: ts(ago({ minutes: 30 })),
      },
    },
    {
      docPath: 'board_ads/ksa_ad_03',
      collectionKey: 'board_ads',
      data: {
        id: 'ksa_ad_03',
        authorId: uidNoura,
        type: 'rideOffer',
        authorName: 'نورة الشمري',
        isVerified: true,
        tripCount: 19,
        postedAgo: 'منذ ساعة',
        fromCity: 'جدة',
        toCity: 'مكة المكرمة',
        timeText: 'غداً 08:30 صباحاً',
        description: 'رحلة سيدات فقط مريحة وآمنة من رد سي مول جدة إلى محطة الحرمين بمكة المكرمة.',
        priceOrBudget: 45,
        notes: 'سيدات فقط — هيونداي سوناتا 2024 مكيفة وهادئة.',
        isLadiesOnly: true,
        status: 'active',
        createdAt: ts(ago({ hours: 1 })),
        updatedAt: ts(ago({ hours: 1 })),
      },
    },
    {
      docPath: 'board_ads/ksa_ad_04',
      collectionKey: 'board_ads',
      data: {
        id: 'ksa_ad_04',
        authorId: uidSara,
        type: 'parcelRequest',
        authorName: 'سارة الغامدي',
        isVerified: true,
        tripCount: 11,
        postedAgo: 'منذ ساعتين',
        fromCity: 'جدة',
        toCity: 'المدينة المنورة',
        timeText: 'اليوم قبل 06:00 مساءً',
        description: 'مطلوب توصيل صندوق عينات تصميم خفيف (2.5 كجم) من حي الشاطئ بجدة إلى المدينة المنورة.',
        priceOrBudget: 50,
        notes: 'التسليم برمز تحقق OTP عند الاستلام.',
        isLadiesOnly: true,
        status: 'active',
        createdAt: ts(ago({ hours: 2 })),
        updatedAt: ts(ago({ hours: 2 })),
      },
    },
    {
      docPath: 'board_ads/ksa_ad_05',
      collectionKey: 'board_ads',
      data: {
        id: 'ksa_ad_05',
        authorId: uidKhalid,
        type: 'errandService',
        authorName: 'م. خالد الحربي',
        isVerified: true,
        tripCount: 14,
        postedAgo: 'منذ 3 ساعات',
        fromCity: 'الرياض',
        toCity: 'الدرعية',
        timeText: 'اليوم خلال ساعتين',
        description: 'مهمة استلام مخططات هندسية مطبوعة من مكتب استشاري بالعليا وإيصالها لبوابة الدرعية.',
        priceOrBudget: 60,
        notes: 'يوجد عرض مقدم بقيمة 50 ر.س قيد المراجعة.',
        isLadiesOnly: false,
        status: 'offerSent',
        myOfferPrice: 50,
        createdAt: ts(ago({ hours: 3 })),
        updatedAt: ts(ago({ hours: 1 })),
      },
    },
    {
      docPath: 'board_ads/ksa_ad_06',
      collectionKey: 'board_ads',
      data: {
        id: 'ksa_ad_06',
        authorId: uidOmar,
        type: 'goodsDelivery',
        authorName: 'عمر الزهراني',
        isVerified: true,
        tripCount: 12,
        postedAgo: 'منذ 4 ساعات',
        fromCity: 'الدمام',
        toCity: 'الجبيل الصناعية',
        timeText: 'غداً 09:00 صباحاً',
        description: 'توريد صناديق أدوات ومستلزمات صيانة صناعية من مستودع الدمام إلى بوابة الجبيل الصناعية 3.',
        priceOrBudget: 120,
        notes: 'يفضل سيارة بيك أب أو وانيت للتنزيل السريع.',
        isLadiesOnly: false,
        status: 'offerSent',
        myOfferPrice: 105,
        createdAt: ts(ago({ hours: 4 })),
        updatedAt: ts(ago({ hours: 1 })),
      },
    },
  ];

  // Subcollection offers on board_ads
  const boardOfferDocs = [
    {
      docPath: 'board_ads/ksa_ad_05/offers/ksa_boff_01',
      collectionKey: 'board_offers',
      data: {
        id: 'ksa_boff_01',
        adId: 'ksa_ad_05',
        driverId: uidFahad,
        driverName: 'فهد العتيبي',
        offerPrice: 50,
        timeText: 'التسليم خلال 40 دقيقة',
        status: 'pending',
        notes: 'قريب من حي العليا ويمكنني استلام المخططات وإيصالها لبوابة الدرعية مباشرة.',
        createdAt: ts(ago({ hours: 1 })),
        updatedAt: ts(ago({ hours: 1 })),
      },
    },
    {
      docPath: 'board_ads/ksa_ad_06/offers/ksa_boff_02',
      collectionKey: 'board_offers',
      data: {
        id: 'ksa_boff_02',
        adId: 'ksa_ad_06',
        driverId: uidSaud,
        driverName: 'سعود الدوسري',
        offerPrice: 105,
        timeText: 'الانطلاق غداً 08:30 صباحاً',
        status: 'pending',
        notes: 'متوفر بسيارة فورد رينجر 2025 ومصرح لدخول بوابات الجبيل الصناعية.',
        createdAt: ts(ago({ hours: 1 })),
        updatedAt: ts(ago({ hours: 1 })),
      },
    },
  ];

  // 14. Route Alerts (khalid, sara, omar; 0 for tariq)
  const routeAlertDocs = [
    {
      docPath: 'route_alerts/ksa_alert_01',
      collectionKey: 'route_alerts',
      data: {
        id: 'ksa_alert_01',
        userId: uidKhalid,
        fromCity: 'الرياض',
        toCity: 'الدمام',
        dateRange: 'طوال الأسبوع',
        category: 'ركاب',
        isActive: true,
        isExpired: false,
        createdAt: ts(ago({ days: 3 })),
        updatedAt: ts(ago({ hours: 2 })),
      },
    },
    {
      docPath: 'route_alerts/ksa_alert_02',
      collectionKey: 'route_alerts',
      data: {
        id: 'ksa_alert_02',
        userId: uidSara,
        fromCity: 'جدة',
        toCity: 'مكة المكرمة',
        dateRange: 'نهاية الأسبوع',
        category: 'ركاب',
        isActive: true,
        isExpired: false,
        createdAt: ts(ago({ days: 2 })),
        updatedAt: ts(ago({ hours: 3 })),
      },
    },
    {
      docPath: 'route_alerts/ksa_alert_03',
      collectionKey: 'route_alerts',
      data: {
        id: 'ksa_alert_03',
        userId: uidOmar,
        fromCity: 'الدمام',
        toCity: 'الرياض',
        dateRange: 'أيام الدوام (الأحد - الخميس)',
        category: 'طرود وتوريد',
        isActive: true,
        isExpired: false,
        createdAt: ts(ago({ days: 4 })),
        updatedAt: ts(ago({ hours: 5 })),
      },
    },
  ];

  // 15. Wallet Transactions (balanced per user in SAR; using PaymentMethodType enum: applePay / cash; 0 for tariq)
  const walletTransactionDocs = [
    // khalid: 830 - 95 - 85 = 650 SAR
    {
      docPath: 'wallet_transactions/ksa_tx_khalid_01',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_khalid_01',
        userId: uidKhalid,
        amount: dbl(830.0),
        type: 'deposit',
        method: 'applePay',
        referenceNumber: 'APAY-KSA-10101',
        status: 'success',
        titleAr: 'شحن رصيد عبر مدى / Apple Pay',
        titleEn: 'Wallet Top-up via Mada / Apple Pay',
        timestamp: ts(ago({ days: 5 })),
        createdAt: ts(ago({ days: 5 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_khalid_02',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_khalid_02',
        userId: uidKhalid,
        amount: dbl(-95.0),
        type: 'ridePayment',
        method: 'applePay',
        referenceNumber: 'RIDE-KSA-10102',
        status: 'success',
        titleAr: 'حجز مقعد مشترك: الرياض ← الدمام',
        titleEn: 'Shared Seat Booking: Riyadh -> Dammam',
        timestamp: ts(ago({ hours: 2 })),
        createdAt: ts(ago({ hours: 2 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_khalid_03',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_khalid_03',
        userId: uidKhalid,
        amount: dbl(-85.0),
        type: 'errandPayment',
        method: 'applePay',
        referenceNumber: 'SUP-KSA-10103',
        status: 'success',
        titleAr: 'رسوم توريد مستلزمات كافد الرياض',
        titleEn: 'KAFD Riyadh Worksite Supply Fee',
        timestamp: ts(ago({ days: 1, hours: 18 })),
        createdAt: ts(ago({ days: 1, hours: 18 })),
      },
    },
    // fahad: 600 + 570 + 280 = 1450 SAR
    {
      docPath: 'wallet_transactions/ksa_tx_fahad_01',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_fahad_01',
        userId: uidFahad,
        amount: dbl(600.0),
        type: 'deposit',
        method: 'applePay',
        referenceNumber: 'APAY-KSA-20101',
        status: 'success',
        titleAr: 'رصيد تشغيلي عبر مدى / Apple Pay',
        titleEn: 'Operating Deposit via Mada / Apple Pay',
        timestamp: ts(ago({ days: 7 })),
        createdAt: ts(ago({ days: 7 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_fahad_02',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_fahad_02',
        userId: uidFahad,
        amount: dbl(570.0),
        type: 'rideEarning',
        method: 'applePay',
        referenceNumber: 'RIDE-KSA-20102',
        status: 'success',
        titleAr: 'أرباح رحلات الرياض ← الدمام والقصيم',
        titleEn: 'Intercity Captain Earnings (Riyadh-Dammam & Qassim)',
        timestamp: ts(ago({ hours: 5 })),
        createdAt: ts(ago({ hours: 5 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_fahad_03',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_fahad_03',
        userId: uidFahad,
        amount: dbl(280.0),
        type: 'parcelEarning',
        method: 'cash',
        referenceNumber: 'PCL-KSA-20103',
        status: 'success',
        titleAr: 'أرباح توصيل طرود بين المدن',
        titleEn: 'Intercity Parcel Delivery Earnings',
        timestamp: ts(ago({ hours: 3 })),
        createdAt: ts(ago({ hours: 3 })),
      },
    },
    // saud: 800 + 1180 + 200 = 2180 SAR
    {
      docPath: 'wallet_transactions/ksa_tx_saud_01',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_saud_01',
        userId: uidSaud,
        amount: dbl(800.0),
        type: 'deposit',
        method: 'applePay',
        referenceNumber: 'APAY-KSA-30101',
        status: 'success',
        titleAr: 'رصيد تشغيلي لمهام التوريد',
        titleEn: 'Supply Operations Deposit',
        timestamp: ts(ago({ days: 8 })),
        createdAt: ts(ago({ days: 8 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_saud_02',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_saud_02',
        userId: uidSaud,
        amount: dbl(1180.0),
        type: 'errandEarning',
        method: 'applePay',
        referenceNumber: 'SUP-KSA-30102',
        status: 'success',
        titleAr: 'أرباح توريد مواقع كافد والجبيل الصناعية',
        titleEn: 'KAFD & Jubail Worksite Supply Earnings',
        timestamp: ts(ago({ days: 1, hours: 17 })),
        createdAt: ts(ago({ days: 1, hours: 17 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_saud_03',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_saud_03',
        userId: uidSaud,
        amount: dbl(200.0),
        type: 'rideEarning',
        method: 'cash',
        referenceNumber: 'RIDE-KSA-30103',
        status: 'success',
        titleAr: 'أرباح رحلة الخبر ← الرياض',
        titleEn: 'Al Khobar -> Riyadh Ride Earnings',
        timestamp: ts(ago({ days: 2 })),
        createdAt: ts(ago({ days: 2 })),
      },
    },
    // noura: 285 + 135 = 420 SAR
    {
      docPath: 'wallet_transactions/ksa_tx_noura_01',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_noura_01',
        userId: uidNoura,
        amount: dbl(285.0),
        type: 'deposit',
        method: 'applePay',
        referenceNumber: 'APAY-KSA-40101',
        status: 'success',
        titleAr: 'شحن رصيد عبر Apple Pay',
        titleEn: 'Wallet Deposit via Apple Pay',
        timestamp: ts(ago({ days: 4 })),
        createdAt: ts(ago({ days: 4 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_noura_02',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_noura_02',
        userId: uidNoura,
        amount: dbl(135.0),
        type: 'rideEarning',
        method: 'applePay',
        referenceNumber: 'RIDE-KSA-40102',
        status: 'success',
        titleAr: 'أرباح رحلات سيدات: جدة ← مكة المكرمة',
        titleEn: 'Ladies-Only Ride Earnings: Jeddah -> Makkah',
        timestamp: ts(ago({ days: 1 })),
        createdAt: ts(ago({ days: 1 })),
      },
    },
    // sara: 395 - 45 - 40 = 310 SAR
    {
      docPath: 'wallet_transactions/ksa_tx_sara_01',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_sara_01',
        userId: uidSara,
        amount: dbl(395.0),
        type: 'deposit',
        method: 'applePay',
        referenceNumber: 'APAY-KSA-50101',
        status: 'success',
        titleAr: 'شحن رصيد عبر Apple Pay',
        titleEn: 'Wallet Deposit via Apple Pay',
        timestamp: ts(ago({ days: 4 })),
        createdAt: ts(ago({ days: 4 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_sara_02',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_sara_02',
        userId: uidSara,
        amount: dbl(-45.0),
        type: 'ridePayment',
        method: 'applePay',
        referenceNumber: 'RIDE-KSA-50102',
        status: 'success',
        titleAr: 'حجز رحلة سيدات: جدة ← مكة المكرمة',
        titleEn: 'Ladies-Only Seat Booking: Jeddah -> Makkah',
        timestamp: ts(ago({ hours: 3 })),
        createdAt: ts(ago({ hours: 3 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_sara_03',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_sara_03',
        userId: uidSara,
        amount: dbl(-40.0),
        type: 'parcelPayment',
        method: 'applePay',
        referenceNumber: 'PCL-KSA-50103',
        status: 'success',
        titleAr: 'شحن مظروف مستندات: الرياض ← جدة',
        titleEn: 'Parcel Delivery Fee: Riyadh -> Jeddah',
        timestamp: ts(ago({ hours: 8 })),
        createdAt: ts(ago({ hours: 8 })),
      },
    },
    // omar: 1040 - 55 - 65 = 920 SAR
    {
      docPath: 'wallet_transactions/ksa_tx_omar_01',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_omar_01',
        userId: uidOmar,
        amount: dbl(1040.0),
        type: 'deposit',
        method: 'applePay',
        referenceNumber: 'APAY-KSA-60101',
        status: 'success',
        titleAr: 'شحن رصيد مشاريع الشرقية عبر مدى',
        titleEn: 'Eastern Province Projects Wallet Top-up',
        timestamp: ts(ago({ days: 6 })),
        createdAt: ts(ago({ days: 6 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_omar_02',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_omar_02',
        userId: uidOmar,
        amount: dbl(-55.0),
        type: 'errandPayment',
        method: 'cash',
        referenceNumber: 'SUP-KSA-60102',
        status: 'success',
        titleAr: 'رسوم توريد مستلزمات الجبيل الصناعية',
        titleEn: 'Jubail Industrial Supply Service Fee',
        timestamp: ts(ago({ days: 3, hours: 20 })),
        createdAt: ts(ago({ days: 3, hours: 20 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_omar_03',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_omar_03',
        userId: uidOmar,
        amount: dbl(-65.0),
        type: 'parcelPayment',
        method: 'applePay',
        referenceNumber: 'PCL-KSA-60103',
        status: 'success',
        titleAr: 'شحن قطع غيار: الخبر ← الرياض',
        titleEn: 'Spare Parts Parcel Fee: Al Khobar -> Riyadh',
        timestamp: ts(ago({ hours: 6 })),
        createdAt: ts(ago({ hours: 6 })),
      },
    },
    // yasser: 600 + 960 + 290 = 1850 SAR
    {
      docPath: 'wallet_transactions/ksa_tx_yasser_01',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_yasser_01',
        userId: uidYasser,
        amount: dbl(600.0),
        type: 'deposit',
        method: 'applePay',
        referenceNumber: 'APAY-KSA-70101',
        status: 'success',
        titleAr: 'رصيد تشغيلي عبر مدى / Apple Pay',
        titleEn: 'Operating Deposit via Mada / Apple Pay',
        timestamp: ts(ago({ days: 6 })),
        createdAt: ts(ago({ days: 6 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_yasser_02',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_yasser_02',
        userId: uidYasser,
        amount: dbl(960.0),
        type: 'rideEarning',
        method: 'applePay',
        referenceNumber: 'RIDE-KSA-70102',
        status: 'success',
        titleAr: 'أرباح رحلات VIP: مكة المكرمة ← المدينة المنورة',
        titleEn: 'VIP Intercity Ride Earnings: Makkah -> Madinah',
        timestamp: ts(ago({ days: 1, hours: 14 })),
        createdAt: ts(ago({ days: 1, hours: 14 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_yasser_03',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_yasser_03',
        userId: uidYasser,
        amount: dbl(290.0),
        type: 'parcelEarning',
        method: 'applePay',
        referenceNumber: 'PCL-KSA-70103',
        status: 'success',
        titleAr: 'أرباح توصيل مستندات جدة ← المدينة المنورة',
        titleEn: 'Parcel Delivery Earnings: Jeddah -> Madinah',
        timestamp: ts(ago({ hours: 18 })),
        createdAt: ts(ago({ hours: 18 })),
      },
    },
    // reem: 1680 - 260 - 130 - 50 = 1240 SAR
    {
      docPath: 'wallet_transactions/ksa_tx_reem_01',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_reem_01',
        userId: uidReem,
        amount: dbl(1680.0),
        type: 'deposit',
        method: 'applePay',
        referenceNumber: 'APAY-KSA-80101',
        status: 'success',
        titleAr: 'شحن رصيد لوجستيات جدة عبر مدى',
        titleEn: 'Jeddah Corporate Logistics Wallet Top-up',
        timestamp: ts(ago({ days: 5 })),
        createdAt: ts(ago({ days: 5 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_reem_02',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_reem_02',
        userId: uidReem,
        amount: dbl(-390.0),
        type: 'ridePayment',
        method: 'applePay',
        referenceNumber: 'RIDE-KSA-80102',
        status: 'success',
        titleAr: 'حجز مقاعد VIP: مكة المكرمة ← المدينة المنورة',
        titleEn: 'VIP Seat Bookings: Makkah -> Madinah',
        timestamp: ts(ago({ hours: 4 })),
        createdAt: ts(ago({ hours: 4 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_reem_03',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_reem_03',
        userId: uidReem,
        amount: dbl(-50.0),
        type: 'parcelPayment',
        method: 'applePay',
        referenceNumber: 'PCL-KSA-80103',
        status: 'success',
        titleAr: 'رسوم شحن مستندات جدة ← المدينة المنورة',
        titleEn: 'Parcel Delivery Fee: Jeddah -> Madinah',
        timestamp: ts(ago({ days: 1, hours: 10 })),
        createdAt: ts(ago({ days: 1, hours: 10 })),
      },
    },
    // majed: 350 + 630 = 980 SAR
    {
      docPath: 'wallet_transactions/ksa_tx_majed_01',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_majed_01',
        userId: uidMajed,
        amount: dbl(350.0),
        type: 'deposit',
        method: 'applePay',
        referenceNumber: 'APAY-KSA-90101',
        status: 'success',
        titleAr: 'رصيد تشغيلي للنقل السريع (الخبر - الجبيل)',
        titleEn: 'Express Courier Operating Deposit',
        timestamp: ts(ago({ days: 7 })),
        createdAt: ts(ago({ days: 7 })),
      },
    },
    {
      docPath: 'wallet_transactions/ksa_tx_majed_02',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_majed_02',
        userId: uidMajed,
        amount: dbl(630.0),
        type: 'parcelEarning',
        method: 'applePay',
        referenceNumber: 'PCL-KSA-90102',
        status: 'success',
        titleAr: 'أرباح طرود سريعة: الخبر ← الجبيل والدمام',
        titleEn: 'Express Parcel Earnings: Khobar -> Jubail & Dammam',
        timestamp: ts(ago({ hours: 5 })),
        createdAt: ts(ago({ hours: 5 })),
      },
    },
    // bandar: 150 SAR (frozen/suspended balance)
    {
      docPath: 'wallet_transactions/ksa_tx_bandar_01',
      collectionKey: 'wallet_transactions',
      data: {
        id: 'ksa_tx_bandar_01',
        userId: uidBandar,
        amount: dbl(150.0),
        type: 'parcelEarning',
        method: 'cash',
        referenceNumber: 'PCL-KSA-95101',
        status: 'success',
        titleAr: 'أرباح توصيل سابقة (الحساب قيد المراجعة الإدارية)',
        titleEn: 'Prior Delivery Earnings (Account Under Admin Review)',
        timestamp: ts(ago({ days: 4 })),
        createdAt: ts(ago({ days: 4 })),
      },
    },
  ];

  // 16. Live Chat (6 rich multi-message Saudi Arabic chat threads with Google Maps pins)
  const chatKhalidFahadId = canonicalConversationId({
    uidA: uidKhalid,
    uidB: uidFahad,
    contextType: 'ride',
    contextId: 'ksa_ride_01',
  });
  const chatKhalidSaudId = canonicalConversationId({
    uidA: uidKhalid,
    uidB: uidSaud,
    contextType: 'work_request',
    contextId: 'ksa_wr_08_deliv_pend',
  });
  const chatSaraNouraId = canonicalConversationId({
    uidA: uidSara,
    uidB: uidNoura,
    contextType: 'ride',
    contextId: 'ksa_ride_02',
  });
  const chatOmarSaudId = canonicalConversationId({
    uidA: uidOmar,
    uidB: uidSaud,
    contextType: 'work_request',
    contextId: 'ksa_wr_13_open_omar',
  });
  const chatYasserReemId = canonicalConversationId({
    uidA: uidYasser,
    uidB: uidReem,
    contextType: 'ride',
    contextId: 'ksa_ride_08_mak_mad_live',
  });
  const chatMajedKhalidId = canonicalConversationId({
    uidA: uidMajed,
    uidB: uidKhalid,
    contextType: 'parcel',
    contextId: 'ksa_pcl_06_khb_jub_transit',
  });

  const conversationDocs = [
    // Thread 1: khalid <-> fahad (Ride: Riyadh -> Dammam, KAFD pin)
    {
      docPath: `conversations/${chatKhalidFahadId}`,
      collectionKey: 'conversations',
      data: {
        id: chatKhalidFahadId,
        participantIds: [uidKhalid, uidFahad].sort(),
        participantNames: {
          [uidKhalid]: 'م. خالد الحربي',
          [uidFahad]: 'فهد العتيبي',
        },
        unreadCounts: {
          [uidKhalid]: 1,
          [uidFahad]: 0,
        },
        contextType: 'ride',
        contextId: 'ksa_ride_01',
        tripRoute: 'الرياض ← الدمام',
        lastMessage:
          'أبشر م. خالد، نقطة التجمع عند بوابة مترو كافد الشمالية، هذا الموقع المباشر: https://www.google.com/maps/search/?api=1&query=24.7648,46.6408',
        lastMessageTimestamp: ts(ago({ minutes: 8 })),
        lastSenderId: uidFahad,
        createdAt: ts(ago({ minutes: 42 })),
        updatedAt: ts(ago({ minutes: 8 })),
      },
    },
    // Thread 2: khalid <-> saud (Supply: Diriyah Gate handover T5K9B3)
    {
      docPath: `conversations/${chatKhalidSaudId}`,
      collectionKey: 'conversations',
      data: {
        id: chatKhalidSaudId,
        participantIds: [uidKhalid, uidSaud].sort(),
        participantNames: {
          [uidKhalid]: 'م. خالد الحربي',
          [uidSaud]: 'سعود الدوسري',
        },
        unreadCounts: {
          [uidKhalid]: 1,
          [uidSaud]: 0,
        },
        contextType: 'work_request',
        contextId: 'ksa_wr_08_deliv_pend',
        tripRoute: 'الملز ← بوابة الدرعية',
        lastMessage:
          'وصلت بوابة الدرعية 3 ومعي الفاتورة الضريبية الأصلية لطفايات الحريق، بانتظار رمز التسليم (T5K9B3) لإغلاق الطلب.',
        lastMessageTimestamp: ts(ago({ minutes: 9 })),
        lastSenderId: uidSaud,
        createdAt: ts(ago({ minutes: 55 })),
        updatedAt: ts(ago({ minutes: 9 })),
      },
    },
    // Thread 3: sara <-> noura (Ladies-Only Ride: Jeddah -> Makkah, Jeddah pin)
    {
      docPath: `conversations/${chatSaraNouraId}`,
      collectionKey: 'conversations',
      data: {
        id: chatSaraNouraId,
        participantIds: [uidSara, uidNoura].sort(),
        participantNames: {
          [uidSara]: 'سارة الغامدي',
          [uidNoura]: 'نورة الشمري',
        },
        unreadCounts: {
          [uidSara]: 1,
          [uidNoura]: 0,
        },
        contextType: 'ride',
        contextId: 'ksa_ride_02',
        tripRoute: 'جدة ← مكة المكرمة',
        lastMessage:
          'أهلاً سارة، السيارة هيونداي سوناتا لؤلؤي عند البوابة الرئيسية لرد سي مول جدة: https://www.google.com/maps/search/?api=1&query=21.5433,39.1728',
        lastMessageTimestamp: ts(ago({ minutes: 14 })),
        lastSenderId: uidNoura,
        createdAt: ts(ago({ hours: 1, minutes: 10 })),
        updatedAt: ts(ago({ minutes: 14 })),
      },
    },
    // Thread 4: omar <-> saud (Dammam / Khobar Supply)
    {
      docPath: `conversations/${chatOmarSaudId}`,
      collectionKey: 'conversations',
      data: {
        id: chatOmarSaudId,
        participantIds: [uidOmar, uidSaud].sort(),
        participantNames: {
          [uidOmar]: 'عمر الزهراني',
          [uidSaud]: 'سعود الدوسري',
        },
        unreadCounts: {
          [uidOmar]: 1,
          [uidSaud]: 0,
        },
        contextType: 'work_request',
        contextId: 'ksa_wr_13_open_omar',
        tripRoute: 'الدمام ← واجهة الخبر',
        lastMessage:
          'ممتاز أخ عمر، سأكون في الدمام صباحاً بسيارة فورد رينجر وأقدر أغطي توريد واجهة الخبر والجبيل، هذا موقع المستودع: https://www.google.com/maps/search/?api=1&query=26.2794,50.2083',
        lastMessageTimestamp: ts(ago({ minutes: 19 })),
        lastSenderId: uidSaud,
        createdAt: ts(ago({ hours: 1, minutes: 5 })),
        updatedAt: ts(ago({ minutes: 19 })),
      },
    },
    // Thread 5: yasser <-> reem (VIP Makkah -> Madinah ride & Jeddah logistics)
    {
      docPath: `conversations/${chatYasserReemId}`,
      collectionKey: 'conversations',
      data: {
        id: chatYasserReemId,
        participantIds: [uidYasser, uidReem].sort(),
        participantNames: {
          [uidYasser]: 'ياسر الحارثي',
          [uidReem]: 'ريم العسيري',
        },
        unreadCounts: {
          [uidYasser]: 0,
          [uidReem]: 1,
        },
        contextType: 'ride',
        contextId: 'ksa_ride_08_mak_mad_live',
        tripRoute: 'مكة المكرمة ← المدينة المنورة',
        lastMessage:
          'تمت مغادرة مكة المكرمة على طريق الهجرة السريع والوصول المتوقع للمنطقة المركزية بالمدينة خلال ساعتين: https://www.google.com/maps/search/?api=1&query=24.4672,39.6111',
        lastMessageTimestamp: ts(ago({ minutes: 11 })),
        lastSenderId: uidYasser,
        createdAt: ts(ago({ hours: 2 })),
        updatedAt: ts(ago({ minutes: 11 })),
      },
    },
    // Thread 6: majed <-> khalid (Khobar -> Jubail Express Parcel)
    {
      docPath: `conversations/${chatMajedKhalidId}`,
      collectionKey: 'conversations',
      data: {
        id: chatMajedKhalidId,
        participantIds: [uidMajed, uidKhalid].sort(),
        participantNames: {
          [uidMajed]: 'ماجد الخالدي',
          [uidKhalid]: 'م. خالد الحربي',
        },
        unreadCounts: {
          [uidMajed]: 0,
          [uidKhalid]: 1,
        },
        contextType: 'parcel',
        contextId: 'ksa_pcl_06_khb_jub_transit',
        tripRoute: 'الخبر ← الجبيل',
        lastMessage:
          'تم استلام حقيبة حساسات PLC برمز الاستلام 4428 وأنا الآن على طريق الجبيل السريع، موقع التسليم: https://www.google.com/maps/search/?api=1&query=27.0112,49.6583',
        lastMessageTimestamp: ts(ago({ minutes: 15 })),
        lastSenderId: uidMajed,
        createdAt: ts(ago({ hours: 1, minutes: 30 })),
        updatedAt: ts(ago({ minutes: 15 })),
      },
    },
  ];

  const messageDocs = [
    // Thread 1 messages (khalid <-> fahad)
    {
      docPath: `conversations/${chatKhalidFahadId}/messages/ksa_msg_kf_01`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_kf_01',
        conversationId: chatKhalidFahadId,
        senderId: uidKhalid,
        senderName: 'م. خالد الحربي',
        text: 'السلام عليكم كابتن فهد، تم تأكيد حجز مقعد رحلة الرياض ← الدمام (رمز الصعود 4821). متى التجمع في كافد؟',
        timestamp: ts(ago({ minutes: 42 })),
        isRead: true,
      },
    },
    {
      docPath: `conversations/${chatKhalidFahadId}/messages/ksa_msg_kf_02`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_kf_02',
        conversationId: chatKhalidFahadId,
        senderId: uidFahad,
        senderName: 'فهد العتيبي',
        text: 'وعليكم السلام م. خالد، حياك الله! الانطلاق بإذن الله 07:00 صباحاً بالضبط على طريق الدمام السريع.',
        timestamp: ts(ago({ minutes: 24 })),
        isRead: true,
      },
    },
    {
      docPath: `conversations/${chatKhalidFahadId}/messages/ksa_msg_kf_03`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_kf_03',
        conversationId: chatKhalidFahadId,
        senderId: uidFahad,
        senderName: 'فهد العتيبي',
        text: 'أبشر م. خالد، نقطة التجمع عند بوابة مترو كافد الشمالية، هذا الموقع المباشر: https://www.google.com/maps/search/?api=1&query=24.7648,46.6408',
        timestamp: ts(ago({ minutes: 8 })),
        isRead: false,
      },
    },

    // Thread 2 messages (khalid <-> saud)
    {
      docPath: `conversations/${chatKhalidSaudId}/messages/ksa_msg_ks_01`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_ks_01',
        conversationId: chatKhalidSaudId,
        senderId: uidKhalid,
        senderName: 'م. خالد الحربي',
        text: 'يعطيك العافية أخ سعود، هل تم استلام طفايات الحريق وحساسات الدخان من مركز السلامة بالملز؟',
        timestamp: ts(ago({ minutes: 55 })),
        isRead: true,
      },
    },
    {
      docPath: `conversations/${chatKhalidSaudId}/messages/ksa_msg_ks_02`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_ks_02',
        conversationId: chatKhalidSaudId,
        senderId: uidSaud,
        senderName: 'سعود الدوسري',
        text: 'الله يعافيك م. خالد، نعم تم الاستلام وإصدار الفاتورة الضريبية بقيمة 670 ر.س وأنا الآن متجه لبوابة الدرعية.',
        timestamp: ts(ago({ minutes: 28 })),
        isRead: true,
      },
    },
    {
      docPath: `conversations/${chatKhalidSaudId}/messages/ksa_msg_ks_03`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_ks_03',
        conversationId: chatKhalidSaudId,
        senderId: uidSaud,
        senderName: 'سعود الدوسري',
        text: 'وصلت بوابة الدرعية 3 ومعي الفاتورة الضريبية الأصلية لطفايات الحريق، بانتظار رمز التسليم (T5K9B3) لإغلاق الطلب.',
        timestamp: ts(ago({ minutes: 9 })),
        isRead: false,
      },
    },

    // Thread 3 messages (sara <-> noura)
    {
      docPath: `conversations/${chatSaraNouraId}/messages/ksa_msg_sn_01`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_sn_01',
        conversationId: chatSaraNouraId,
        senderId: uidSara,
        senderName: 'سارة الغامدي',
        text: 'السلام عليكم أخت نورة، حجزت معك مقعد في رحلة السيدات جدة ← مكة المكرمة (رمز 7315). من أي بوابة نلتقي؟',
        timestamp: ts(ago({ hours: 1, minutes: 10 })),
        isRead: true,
      },
    },
    {
      docPath: `conversations/${chatSaraNouraId}/messages/ksa_msg_sn_02`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_sn_02',
        conversationId: chatSaraNouraId,
        senderId: uidNoura,
        senderName: 'نورة الشمري',
        text: 'وعليكم السلام سارة، تشرفيني! نلتقي 08:20 صباحاً عند البوابة الرئيسية لرد سي مول والانطلاق 08:30 بإذن الله.',
        timestamp: ts(ago({ minutes: 38 })),
        isRead: true,
      },
    },
    {
      docPath: `conversations/${chatSaraNouraId}/messages/ksa_msg_sn_03`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_sn_03',
        conversationId: chatSaraNouraId,
        senderId: uidNoura,
        senderName: 'نورة الشمري',
        text: 'أهلاً سارة، السيارة هيونداي سوناتا لؤلؤي عند البوابة الرئيسية لرد سي مول جدة: https://www.google.com/maps/search/?api=1&query=21.5433,39.1728',
        timestamp: ts(ago({ minutes: 14 })),
        isRead: false,
      },
    },

    // Thread 4 messages (omar <-> saud)
    {
      docPath: `conversations/${chatOmarSaudId}/messages/ksa_msg_os_01`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_os_01',
        conversationId: chatOmarSaudId,
        senderId: uidOmar,
        senderName: 'عمر الزهراني',
        text: 'حياك الله أخ سعود، عندي طلب توريد إنارة خارجية لواجهة الخبر وشحنة سلامة للجبيل الصناعية، هل تناسبك بكرة؟',
        timestamp: ts(ago({ hours: 1, minutes: 5 })),
        isRead: true,
      },
    },
    {
      docPath: `conversations/${chatOmarSaudId}/messages/ksa_msg_os_02`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_os_02',
        conversationId: chatOmarSaudId,
        senderId: uidOmar,
        senderName: 'عمر الزهراني',
        text: 'الكمية تحتاج حوض بيك أب مع ربط جيد للكراتين والفاتورة باسم المؤسسة.',
        timestamp: ts(ago({ minutes: 41 })),
        isRead: true,
      },
    },
    {
      docPath: `conversations/${chatOmarSaudId}/messages/ksa_msg_os_03`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_os_03',
        conversationId: chatOmarSaudId,
        senderId: uidSaud,
        senderName: 'سعود الدوسري',
        text: 'ممتاز أخ عمر، سأكون في الدمام صباحاً بسيارة فورد رينجر وأقدر أغطي توريد واجهة الخبر والجبيل، هذا موقع المستودع: https://www.google.com/maps/search/?api=1&query=26.2794,50.2083',
        timestamp: ts(ago({ minutes: 19 })),
        isRead: false,
      },
    },

    // Thread 5 messages (yasser <-> reem)
    {
      docPath: `conversations/${chatYasserReemId}/messages/ksa_msg_yr_01`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_yr_01',
        conversationId: chatYasserReemId,
        senderId: uidReem,
        senderName: 'ريم العسيري',
        text: 'السلام عليكم كابتن ياسر، حجزت مقعدين VIP في رحلة مكة ← المدينة المنورة (رمز الصعود 9042) ومعنا حقيبتان.',
        timestamp: ts(ago({ hours: 2 })),
        isRead: true,
      },
    },
    {
      docPath: `conversations/${chatYasserReemId}/messages/ksa_msg_yr_02`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_yr_02',
        conversationId: chatYasserReemId,
        senderId: uidYasser,
        senderName: 'ياسر الحارثي',
        text: 'وعليكم السلام أستاذة ريم، أهلاً بكم في الجمس يوكن XL 2025. تم تأكيد المقعدين ومساحة الأمتعة جاهزة بالكامل.',
        timestamp: ts(ago({ hours: 1, minutes: 15 })),
        isRead: true,
      },
    },
    {
      docPath: `conversations/${chatYasserReemId}/messages/ksa_msg_yr_03`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_yr_03',
        conversationId: chatYasserReemId,
        senderId: uidYasser,
        senderName: 'ياسر الحارثي',
        text: 'تمت مغادرة مكة المكرمة على طريق الهجرة السريع والوصول المتوقع للمنطقة المركزية بالمدينة خلال ساعتين: https://www.google.com/maps/search/?api=1&query=24.4672,39.6111',
        timestamp: ts(ago({ minutes: 11 })),
        isRead: false,
      },
    },

    // Thread 6 messages (majed <-> khalid)
    {
      docPath: `conversations/${chatMajedKhalidId}/messages/ksa_msg_mk_01`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_mk_01',
        conversationId: chatMajedKhalidId,
        senderId: uidKhalid,
        senderName: 'م. خالد الحربي',
        text: 'أخ ماجد يعطيك العافية، حقيبة حساسات PLC جاهزة في الخبر ومستعجلة لموقع الجبيل الصناعية (كود الاستلام 4428).',
        timestamp: ts(ago({ hours: 1, minutes: 30 })),
        isRead: true,
      },
    },
    {
      docPath: `conversations/${chatMajedKhalidId}/messages/ksa_msg_mk_02`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_mk_02',
        conversationId: chatMajedKhalidId,
        senderId: uidMajed,
        senderName: 'ماجد الخالدي',
        text: 'أبشر م. خالد، وصلت لنقطة الاستلام في الخبر وتأكدت من تغليف الحقيبة وحمايتها داخل الهايس.',
        timestamp: ts(ago({ minutes: 48 })),
        isRead: true,
      },
    },
    {
      docPath: `conversations/${chatMajedKhalidId}/messages/ksa_msg_mk_03`,
      collectionKey: 'messages',
      data: {
        id: 'ksa_msg_mk_03',
        conversationId: chatMajedKhalidId,
        senderId: uidMajed,
        senderName: 'ماجد الخالدي',
        text: 'تم استلام حقيبة حساسات PLC برمز الاستلام 4428 وأنا الآن على طريق الجبيل السريع، موقع التسليم: https://www.google.com/maps/search/?api=1&query=27.0112,49.6583',
        timestamp: ts(ago({ minutes: 15 })),
        isRead: false,
      },
    },
  ];

  // 16b. Realistic WebRTC Voice Call Logs (voice_calls)
  const voiceCallDocs = [
    {
      docPath: 'voice_calls/ksa_call_01_kf',
      collectionKey: 'voice_calls',
      data: {
        id: 'ksa_call_01_kf',
        callerId: uidKhalid,
        callerName: 'م. خالد الحربي',
        callerPhone: '+966534445566',
        calleeId: uidFahad,
        calleeName: 'فهد العتيبي',
        calleePhone: '+966501112233',
        contextType: 'ride',
        contextId: 'ksa_ride_01',
        tripRoute: 'الرياض ← الدمام',
        status: 'ended',
        startedAt: ago({ hours: 1, minutes: 40 }).toISOString(),
        answeredAt: ago({ hours: 1, minutes: 39, seconds: 52 }).toISOString(),
        endedAt: ago({ hours: 1, minutes: 35, seconds: 47 }).toISOString(),
        endedBy: uidKhalid,
        durationSeconds: 245,
        createdAt: ts(ago({ hours: 1, minutes: 40 })),
        updatedAt: ts(ago({ hours: 1, minutes: 35 })),
      },
    },
    {
      docPath: 'voice_calls/ksa_call_02_so',
      collectionKey: 'voice_calls',
      data: {
        id: 'ksa_call_02_so',
        callerId: uidOmar,
        callerName: 'عمر الزهراني',
        callerPhone: '+966596667788',
        calleeId: uidSaud,
        calleeName: 'سعود الدوسري',
        calleePhone: '+966552223344',
        contextType: 'work_request',
        contextId: 'ksa_wr_06_picked_up',
        tripRoute: 'الدمام ← واجهة الخبر',
        status: 'ended',
        startedAt: ago({ hours: 2, minutes: 20 }).toISOString(),
        answeredAt: ago({ hours: 2, minutes: 19, seconds: 54 }).toISOString(),
        endedAt: ago({ hours: 2, minutes: 16, seconds: 52 }).toISOString(),
        endedBy: uidSaud,
        durationSeconds: 182,
        createdAt: ts(ago({ hours: 2, minutes: 20 })),
        updatedAt: ts(ago({ hours: 2, minutes: 16 })),
      },
    },
    {
      docPath: 'voice_calls/ksa_call_03_yr',
      collectionKey: 'voice_calls',
      data: {
        id: 'ksa_call_03_yr',
        callerId: uidReem,
        callerName: 'ريم العسيري',
        callerPhone: '+966549992233',
        calleeId: uidYasser,
        calleeName: 'ياسر الحارثي',
        calleePhone: '+966558881122',
        contextType: 'ride',
        contextId: 'ksa_ride_08_mak_mad_live',
        tripRoute: 'مكة المكرمة ← المدينة المنورة',
        status: 'ended',
        startedAt: ago({ hours: 1, minutes: 5 }).toISOString(),
        answeredAt: ago({ hours: 1, minutes: 4, seconds: 55 }).toISOString(),
        endedAt: ago({ hours: 1, minutes: 2, seconds: 41 }).toISOString(),
        endedBy: uidReem,
        durationSeconds: 134,
        createdAt: ts(ago({ hours: 1, minutes: 5 })),
        updatedAt: ts(ago({ hours: 1, minutes: 2 })),
      },
    },
    {
      docPath: 'voice_calls/ksa_call_04_mk_missed',
      collectionKey: 'voice_calls',
      data: {
        id: 'ksa_call_04_mk_missed',
        callerId: uidMajed,
        callerName: 'ماجد الخالدي',
        callerPhone: '+966537773344',
        calleeId: uidKhalid,
        calleeName: 'م. خالد الحربي',
        calleePhone: '+966534445566',
        contextType: 'parcel',
        contextId: 'ksa_pcl_06_khb_jub_transit',
        tripRoute: 'الخبر ← الجبيل',
        status: 'missed',
        startedAt: ago({ minutes: 52 }).toISOString(),
        endedAt: ago({ minutes: 51 }).toISOString(),
        endedBy: uidMajed,
        durationSeconds: 0,
        createdAt: ts(ago({ minutes: 52 })),
        updatedAt: ts(ago({ minutes: 51 })),
      },
    },
  ];

  // 17. Owner-Scoped Notifications (for all 6 active non-admin users + 2 admin alerts; STRICTLY 0 for tariq)
  const notificationDocs = [
    // Khalid (4 notifications: 3 unread, 1 read)
    {
      docPath: 'notifications/ksa_ntf_khalid_01',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_khalid_01',
        userId: uidKhalid,
        title: 'عرضان جديدان على طلب مواسير السباكة',
        titleAr: 'عرضان جديدان على طلب مواسير السباكة',
        titleEn: '2 new offers on your Diriyah Gate PPR pipes request',
        body: 'قارن بين عرض سعود الدوسري (65 ر.س) وعرض فهد العتيبي (70 ر.س) لموقع بوابة الدرعية.',
        bodyAr: 'قارن بين عرض سعود الدوسري (65 ر.س) وعرض فهد العتيبي (70 ر.س) لموقع بوابة الدرعية.',
        bodyEn: 'Compare offers from Saud Al-Dosari (65 SAR) and Fahad Al-Otaibi (70 SAR).',
        type: 'new_offer',
        category: 'worksite_supply',
        requestId: 'ksa_wr_02_offers',
        offerId: 'ksa_off_02_saud',
        targetRoute: '/work-requests/ksa_wr_02_offers',
        isRead: false,
        createdAt: ts(ago({ minutes: 14 })),
        updatedAt: ts(ago({ minutes: 14 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_khalid_02',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_khalid_02',
        userId: uidKhalid,
        title: 'الشحنة وصلت بوابة الدرعية — بانتظار رمز التسليم',
        titleAr: 'الشحنة وصلت بوابة الدرعية — بانتظار رمز التسليم',
        titleEn: 'Delivery arrived at Diriyah Gate — handover code required',
        body: 'أعطِ المزود سعود الدوسري رمز التسليم السري (T5K9B3) أو امسح QR لإتمام طلب طفايات الحريق.',
        bodyAr: 'أعطِ المزود سعود الدوسري رمز التسليم السري (T5K9B3) أو امسح QR لإتمام طلب طفايات الحريق.',
        bodyEn: 'Share handover code (T5K9B3) or scan QR with Saud Al-Dosari to complete delivery.',
        type: 'handover_pending',
        category: 'worksite_supply',
        requestId: 'ksa_wr_08_deliv_pend',
        targetRoute: '/work-requests/ksa_wr_08_deliv_pend',
        isRead: false,
        createdAt: ts(ago({ minutes: 9 })),
        updatedAt: ts(ago({ minutes: 9 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_khalid_03',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_khalid_03',
        userId: uidKhalid,
        title: 'كشافات LED في الطريق إلى كافد الرياض',
        titleAr: 'كشافات LED في الطريق إلى كافد الرياض',
        titleEn: 'LED Floodlights are in transit to KAFD Riyadh',
        body: 'سعود الدوسري في الطريق نحو برج 4. رمز التسليم السري: H6P2V5',
        bodyAr: 'سعود الدوسري في الطريق نحو برج 4. رمز التسليم السري: H6P2V5',
        bodyEn: 'Saud Al-Dosari is en route to Tower 4. Secret handover code: H6P2V5',
        type: 'status_update',
        category: 'worksite_supply',
        requestId: 'ksa_wr_07_in_transit',
        targetRoute: '/work-requests/ksa_wr_07_in_transit',
        isRead: false,
        createdAt: ts(ago({ minutes: 22 })),
        updatedAt: ts(ago({ minutes: 22 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_khalid_04',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_khalid_04',
        userId: uidKhalid,
        title: 'تمت تسوية التحويل البنكي وإغلاق طلب كافد',
        titleAr: 'تمت تسوية التحويل البنكي وإغلاق طلب كافد',
        titleEn: 'Bank transfer verified & KAFD cables order completed',
        body: 'تم إغلاق طلب الكابلات المدرعة (RAJHI-2026-50904) وحفظ تقييمك 5 نجوم.',
        bodyAr: 'تم إغلاق طلب الكابلات المدرعة (RAJHI-2026-50904) وحفظ تقييمك 5 نجوم.',
        bodyEn: 'Armored cables order (RAJHI-2026-50904) settled and 5-star rating recorded.',
        type: 'request_completed',
        category: 'worksite_supply',
        requestId: 'ksa_wr_09_comp_bank',
        targetRoute: '/work-requests/ksa_wr_09_comp_bank',
        isRead: true,
        readAt: ts(ago({ days: 1, hours: 16 })),
        createdAt: ts(ago({ days: 1, hours: 18 })),
        updatedAt: ts(ago({ days: 1, hours: 16 })),
      },
    },

    // Fahad (3 notifications: 2 unread, 1 read)
    {
      docPath: 'notifications/ksa_ntf_fahad_01',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_fahad_01',
        userId: uidFahad,
        title: 'حجز مقعد جديد على رحلة الرياض ← الدمام',
        titleAr: 'حجز مقعد جديد على رحلة الرياض ← الدمام',
        titleEn: 'New seat booking on Riyadh -> Dammam ride',
        body: 'حجز م. خالد الحربي مقعداً واحداً (95 ر.س) برمز صعود 4821.',
        bodyAr: 'حجز م. خالد الحربي مقعداً واحداً (95 ر.س) برمز صعود 4821.',
        bodyEn: 'Eng. Khalid Al-Harbi booked 1 seat (95 SAR) with boarding OTP 4821.',
        type: 'booking_confirmed',
        category: 'rides',
        targetRoute: '/rides/ksa_ride_01',
        isRead: false,
        createdAt: ts(ago({ hours: 2 })),
        updatedAt: ts(ago({ hours: 2 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_fahad_02',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_fahad_02',
        userId: uidFahad,
        title: 'طرد جاهز للاستلام: الرياض ← الدمام',
        titleAr: 'طرد جاهز للاستلام: الرياض ← الدمام',
        titleEn: 'Parcel ready for pickup: Riyadh -> Dammam',
        body: 'تم قبول توصيل جهاز قياس ليزر لـ م. خالد الحربي (رسوم 45 ر.س).',
        bodyAr: 'تم قبول توصيل جهاز قياس ليزر لـ م. خالد الحربي (رسوم 45 ر.س).',
        bodyEn: 'Accepted laser meter parcel from Eng. Khalid Al-Harbi (45 SAR fee).',
        type: 'parcel_accepted',
        category: 'parcels',
        targetRoute: '/parcels/ksa_pcl_02_accepted',
        isRead: false,
        createdAt: ts(ago({ hours: 1 })),
        updatedAt: ts(ago({ hours: 1 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_fahad_03',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_fahad_03',
        userId: uidFahad,
        title: 'نزاع مفتوح على شحنة ميناء جدة قيد المراجعة',
        titleAr: 'نزاع مفتوح على شحنة ميناء جدة قيد المراجعة',
        titleEn: 'Jeddah Islamic Port dispute under admin review',
        body: 'يراجع فريق عمليات مشوار السعودية ملاحظة اختلاف اللون في 3 كراتين بورسلان.',
        bodyAr: 'يراجع فريق عمليات مشوار السعودية ملاحظة اختلاف اللون في 3 كراتين بورسلان.',
        bodyEn: 'Mashwar KSA Ops is reviewing the color batch note on 3 porcelain tile boxes.',
        type: 'dispute_opened',
        category: 'worksite_supply',
        requestId: 'ksa_wr_11_disputed',
        targetRoute: '/work-requests/ksa_wr_11_disputed',
        isRead: true,
        readAt: ts(ago({ hours: 2 })),
        createdAt: ts(ago({ hours: 3 })),
        updatedAt: ts(ago({ hours: 2 })),
      },
    },

    // Saud (3 notifications: 2 unread, 1 read)
    {
      docPath: 'notifications/ksa_ntf_saud_01',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_saud_01',
        userId: uidSaud,
        title: 'تم اختيار عرضك لتوريد مثقاب Makita للقدية',
        titleAr: 'تم اختيار عرضك لتوريد مثقاب Makita للقدية',
        titleEn: 'Your offer was selected for Qiddiya Makita Drill',
        body: 'اختار م. خالد الحربي عرضك (85 ر.س) لموقع القدية — أكّد قبول المهمة للبدء.',
        bodyAr: 'اختار م. خالد الحربي عرضك (85 ر.س) لموقع القدية — أكّد قبول المهمة للبدء.',
        bodyEn: 'Eng. Khalid selected your 85 SAR offer for Qiddiya — accept to begin.',
        type: 'offer_selected',
        category: 'worksite_supply',
        requestId: 'ksa_wr_03_offer_sel',
        offerId: 'ksa_off_03',
        targetRoute: '/work-requests/ksa_wr_03_offer_sel',
        isRead: false,
        createdAt: ts(ago({ minutes: 40 })),
        updatedAt: ts(ago({ minutes: 40 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_saud_02',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_saud_02',
        userId: uidSaud,
        title: 'أدخل رمز التسليم لإغلاق مهمة بوابة الدرعية',
        titleAr: 'أدخل رمز التسليم لإغلاق مهمة بوابة الدرعية',
        titleEn: 'Enter handover code to close Diriyah Gate job',
        body: 'اطلب رمز التسليم المكون من 6 خانات من م. خالد الحربي لإغلاق طلب طفايات الحريق.',
        bodyAr: 'اطلب رمز التسليم المكون من 6 خانات من م. خالد الحربي لإغلاق طلب طفايات الحريق.',
        bodyEn: 'Request the 6-char handover code from Eng. Khalid to complete the delivery.',
        type: 'handover_pending',
        category: 'worksite_supply',
        requestId: 'ksa_wr_08_deliv_pend',
        targetRoute: '/work-requests/ksa_wr_08_deliv_pend',
        isRead: false,
        createdAt: ts(ago({ minutes: 9 })),
        updatedAt: ts(ago({ minutes: 9 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_saud_03',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_saud_03',
        userId: uidSaud,
        title: 'تم إيداع أرباح التوريد في محفظتك (1180 ر.س)',
        titleAr: 'تم إيداع أرباح التوريد في محفظتك (1180 ر.س)',
        titleEn: 'Supply payout credited to your wallet (1180 SAR)',
        body: 'تمت تسوية مستحقاتك بعد إغلاق مهام كافد والجبيل الصناعية بنجاح.',
        bodyAr: 'تمت تسوية مستحقاتك بعد إغلاق مهام كافد والجبيل الصناعية بنجاح.',
        bodyEn: 'Your payout for completed KAFD & Jubail Industrial tasks has been settled.',
        type: 'payout_received',
        category: 'wallet',
        requestId: 'ksa_wr_09_comp_bank',
        targetRoute: '/wallet',
        isRead: true,
        readAt: ts(ago({ days: 1, hours: 15 })),
        createdAt: ts(ago({ days: 1, hours: 17 })),
        updatedAt: ts(ago({ days: 1, hours: 15 })),
      },
    },

    // Noura (3 notifications: 2 unread, 1 read)
    {
      docPath: 'notifications/ksa_ntf_noura_01',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_noura_01',
        userId: uidNoura,
        title: 'طلب توثيق مزود الخدمات قيد المراجعة',
        titleAr: 'طلب توثيق مزود الخدمات قيد المراجعة',
        titleEn: 'Provider National ID verification is under review',
        body: 'تم استلام بيانات الهوية الوطنية والاستمارة وجارٍ مراجعتها من إدارة مشوار السعودية.',
        bodyAr: 'تم استلام بيانات الهوية الوطنية والاستمارة وجارٍ مراجعتها من إدارة مشوار السعودية.',
        bodyEn: 'Your Saudi National ID and vehicle license were received and are under admin review.',
        type: 'provider_verification_under_review',
        category: 'provider_kyc',
        targetRoute: '/provider/onboarding',
        isRead: false,
        createdAt: ts(ago({ hours: 4 })),
        updatedAt: ts(ago({ hours: 4 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_noura_02',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_noura_02',
        userId: uidNoura,
        title: 'طلب حجز جديد على رحلة جدة ← المدينة المنورة',
        titleAr: 'طلب حجز جديد على رحلة جدة ← المدينة المنورة',
        titleEn: 'New pending booking on Jeddah -> Madinah ride',
        body: 'طلبت سارة الغامدي مقعداً واحداً (110 ر.س) في رحلة السيدات ليوم الخميس القادم.',
        bodyAr: 'طلبت سارة الغامدي مقعداً واحداً (110 ر.س) في رحلة السيدات ليوم الخميس القادم.',
        bodyEn: 'Sara Al-Ghamdi requested 1 seat (110 SAR) on your Ladies-Only ride.',
        type: 'booking_requested',
        category: 'rides',
        targetRoute: '/rides/ksa_ride_05',
        isRead: false,
        createdAt: ts(ago({ minutes: 50 })),
        updatedAt: ts(ago({ minutes: 50 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_noura_03',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_noura_03',
        userId: uidNoura,
        title: 'تم تأكيد حجز مقعد في رحلة جدة ← مكة المكرمة',
        titleAr: 'تم تأكيد حجز مقعد في رحلة جدة ← مكة المكرمة',
        titleEn: 'Seat confirmed on Jeddah -> Makkah Ladies-Only ride',
        body: 'حجزت سارة الغامدي مقعداً واحداً (45 ر.س) برمز صعود 7315.',
        bodyAr: 'حجزت سارة الغامدي مقعداً واحداً (45 ر.س) برمز صعود 7315.',
        bodyEn: 'Sara Al-Ghamdi confirmed 1 seat (45 SAR) with boarding OTP 7315.',
        type: 'booking_confirmed',
        category: 'rides',
        targetRoute: '/rides/ksa_ride_02',
        isRead: true,
        readAt: ts(ago({ hours: 1 })),
        createdAt: ts(ago({ hours: 3 })),
        updatedAt: ts(ago({ hours: 1 })),
      },
    },

    // Sara (2 notifications: 1 unread, 1 read)
    {
      docPath: 'notifications/ksa_ntf_sara_01',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_sara_01',
        userId: uidSara,
        title: 'مظروف المستندات إلى جدة الآن في الطريق',
        titleAr: 'مظروف المستندات إلى جدة الآن في الطريق',
        titleEn: 'Your parcel to Jeddah is now in transit',
        body: 'الكابتن فهد العتيبي استلم المظروف وهو في الطريق إلى لمى القحطاني (كود التسليم: 7724).',
        bodyAr: 'الكابتن فهد العتيبي استلم المظروف وهو في الطريق إلى لمى القحطاني (كود التسليم: 7724).',
        bodyEn: 'Captain Fahad Al-Otaibi is en route to Jeddah (delivery OTP: 7724).',
        type: 'parcel_in_transit',
        category: 'parcels',
        targetRoute: '/parcels/ksa_pcl_04_in_transit',
        isRead: false,
        createdAt: ts(ago({ minutes: 35 })),
        updatedAt: ts(ago({ minutes: 35 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_sara_02',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_sara_02',
        userId: uidSara,
        title: 'تم تأكيد مقعدك في رحلة سيدات جدة ← مكة المكرمة',
        titleAr: 'تم تأكيد مقعدك في رحلة سيدات جدة ← مكة المكرمة',
        titleEn: 'Ladies-Only ride confirmed: Jeddah -> Makkah',
        body: 'رحلتك مع الكابتن نورة الشمري مؤكدة غداً 08:30 صباحاً من رد سي مول (رمز الصعود: 7315).',
        bodyAr: 'رحلتك مع الكابتن نورة الشمري مؤكدة غداً 08:30 صباحاً من رد سي مول (رمز الصعود: 7315).',
        bodyEn: 'Your ride with Captain Noura Al-Shammari is confirmed for 08:30 AM (OTP: 7315).',
        type: 'booking_confirmed',
        category: 'rides',
        targetRoute: '/rides/ksa_ride_02',
        isRead: true,
        readAt: ts(ago({ hours: 1 })),
        createdAt: ts(ago({ hours: 3 })),
        updatedAt: ts(ago({ hours: 1 })),
      },
    },

    // Omar (2 notifications: 1 unread, 1 read)
    {
      docPath: 'notifications/ksa_ntf_omar_01',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_omar_01',
        userId: uidOmar,
        title: 'تم شراء الفريون ومواسير النحاس لواجهة الخبر',
        titleAr: 'تم شراء الفريون ومواسير النحاس لواجهة الخبر',
        titleEn: 'AC refrigerant & copper tubing picked up for Khobar Waterfront',
        body: 'رفع سعود الدوسري فاتورة الشراء (725 ر.س) وهو جاهز للانطلاق. رمز التسليم: M4N8X2',
        bodyAr: 'رفع سعود الدوسري فاتورة الشراء (725 ر.س) وهو جاهز للانطلاق. رمز التسليم: M4N8X2',
        bodyEn: 'Saud Al-Dosari uploaded the 725 SAR receipt. Handover code: M4N8X2',
        type: 'status_update',
        category: 'worksite_supply',
        requestId: 'ksa_wr_06_picked_up',
        targetRoute: '/work-requests/ksa_wr_06_picked_up',
        isRead: false,
        createdAt: ts(ago({ minutes: 50 })),
        updatedAt: ts(ago({ minutes: 50 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_omar_02',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_omar_02',
        userId: uidOmar,
        title: 'تم قبول مهمة معدات السلامة للجبيل الصناعية',
        titleAr: 'تم قبول مهمة معدات السلامة للجبيل الصناعية',
        titleEn: 'Safety PPE order accepted for Jubail Industrial',
        body: 'قبل سعود الدوسري طلب 25 طقم سلامة (رمز التسليم السري: K7M4P9).',
        bodyAr: 'قبل سعود الدوسري طلب 25 طقم سلامة (رمز التسليم السري: K7M4P9).',
        bodyEn: 'Saud Al-Dosari accepted the 25 PPE sets order (handover code: K7M4P9).',
        type: 'offer_accepted',
        category: 'worksite_supply',
        requestId: 'ksa_wr_04_accepted',
        targetRoute: '/work-requests/ksa_wr_04_accepted',
        isRead: true,
        readAt: ts(ago({ hours: 2 })),
        createdAt: ts(ago({ hours: 3 })),
        updatedAt: ts(ago({ hours: 2 })),
      },
    },

    // Admin alerts (2 notifications: 2 unread)
    {
      docPath: 'notifications/ksa_ntf_admin_01',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_admin_01',
        userId: uidAdmin,
        title: 'طلب توثيق مزود جديد بانتظار المراجعة — نورة الشمري',
        titleAr: 'طلب توثيق مزود جديد بانتظار المراجعة — نورة الشمري',
        titleEn: 'New Provider KYC awaiting review — Noura Al-Shammari',
        body: 'قدّمت نورة الشمري (جدة) الهوية الوطنية 1092345613 واستمارة المركبة للمراجعة.',
        bodyAr: 'قدّمت نورة الشمري (جدة) الهوية الوطنية 1092345613 واستمارة المركبة للمراجعة.',
        bodyEn: 'Noura Al-Shammari (Jeddah) submitted National ID 1092345613 and vehicle license.',
        type: 'admin_kyc_pending',
        category: 'provider_kyc',
        targetRoute: '/admin',
        isRead: false,
        createdAt: ts(ago({ hours: 4 })),
        updatedAt: ts(ago({ hours: 4 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_admin_02',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_admin_02',
        userId: uidAdmin,
        title: 'نزاع توريد مفتوح في ميناء جدة الإسلامي',
        titleAr: 'نزاع توريد مفتوح في ميناء جدة الإسلامي',
        titleEn: 'Open worksite supply dispute at Jeddah Islamic Port',
        body: 'فتح م. خالد الحربي نزاعاً على شحنة البورسلان (ksa_wr_11_disputed) بانتظار قرار الإدارة.',
        bodyAr: 'فتح م. خالد الحربي نزاعاً على شحنة البورسلان (ksa_wr_11_disputed) بانتظار قرار الإدارة.',
        bodyEn: 'Eng. Khalid opened a dispute on porcelain tiles order (ksa_wr_11_disputed).',
        type: 'admin_dispute_alert',
        category: 'worksite_supply',
        requestId: 'ksa_wr_11_disputed',
        targetRoute: '/admin',
        isRead: false,
        createdAt: ts(ago({ hours: 3 })),
        updatedAt: ts(ago({ hours: 3 })),
      },
    },

    // Yasser (2 notifications: 1 unread, 1 read)
    {
      docPath: 'notifications/ksa_ntf_yasser_01',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_yasser_01',
        userId: uidYasser,
        title: 'تم حجز مقعدين VIP على رحلة مكة ← المدينة المنورة',
        titleAr: 'تم حجز مقعدين VIP على رحلة مكة ← المدينة المنورة',
        titleEn: '2 VIP seats booked on Makkah -> Madinah ride',
        body: 'أكدت ريم العسيري حجز مقعدين (260 ر.س) برمز الصعود 9042.',
        bodyAr: 'أكدت ريم العسيري حجز مقعدين (260 ر.س) برمز الصعود 9042.',
        bodyEn: 'Reem Al-Asiri confirmed 2 seats (260 SAR) with boarding OTP 9042.',
        type: 'booking_confirmed',
        category: 'rides',
        targetRoute: '/rides/ksa_ride_08_mak_mad_live',
        isRead: false,
        createdAt: ts(ago({ hours: 2 })),
        updatedAt: ts(ago({ hours: 2 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_yasser_02',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_yasser_02',
        userId: uidYasser,
        title: 'تم استلام إيصال التحويل لتوريد أجهزة الباركود — جدة',
        titleAr: 'تم استلام إيصال التحويل لتوريد أجهزة الباركود — جدة',
        titleEn: 'Bank transfer proof submitted for Jeddah barcode scanners',
        body: 'رفعت ريم العسيري إيصال التحويل البنكي (SNB-2026-51408) لشحنة ميناء جدة.',
        bodyAr: 'رفعت ريم العسيري إيصال التحويل البنكي (SNB-2026-51408) لشحنة ميناء جدة.',
        bodyEn: 'Reem Al-Asiri uploaded SNB transfer proof (SNB-2026-51408) for Jeddah Port.',
        type: 'payment_proof_submitted',
        category: 'worksite_supply',
        requestId: 'ksa_wr_14_reem_in_transit',
        targetRoute: '/work-requests/ksa_wr_14_reem_in_transit',
        isRead: true,
        readAt: ts(ago({ hours: 1 })),
        createdAt: ts(ago({ hours: 2 })),
        updatedAt: ts(ago({ hours: 1 })),
      },
    },

    // Reem (2 notifications: 1 unread, 1 read)
    {
      docPath: 'notifications/ksa_ntf_reem_01',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_reem_01',
        userId: uidReem,
        title: 'أجهزة مسح الباركود في الطريق إلى ميناء جدة بوابة 6',
        titleAr: 'أجهزة مسح الباركود في الطريق إلى ميناء جدة بوابة 6',
        titleEn: 'Barcode scanners en route to Jeddah Port Gate 6',
        body: 'ياسر الحارثي في الطريق الآن. رمز التسليم السري: W8V3M6',
        bodyAr: 'ياسر الحارثي في الطريق الآن. رمز التسليم السري: W8V3M6',
        bodyEn: 'Yasser Al-Harthi is on the way. Secret handover code: W8V3M6',
        type: 'status_update',
        category: 'worksite_supply',
        requestId: 'ksa_wr_14_reem_in_transit',
        targetRoute: '/work-requests/ksa_wr_14_reem_in_transit',
        isRead: false,
        createdAt: ts(ago({ minutes: 18 })),
        updatedAt: ts(ago({ minutes: 18 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_reem_02',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_reem_02',
        userId: uidReem,
        title: 'تم فتح مراجعة إدارية لنزاع شحنة الراوتر (الرياض ← جدة)',
        titleAr: 'تم فتح مراجعة إدارية لنزاع شحنة الراوتر (الرياض ← جدة)',
        titleEn: 'Admin review opened for Riyadh -> Jeddah router parcel dispute',
        body: 'تم تجميد المستحقات وتعليق حساب السائق مؤقتاً لحين البت في البلاغ.',
        bodyAr: 'تم تجميد المستحقات وتعليق حساب السائق مؤقتاً لحين البت في البلاغ.',
        bodyEn: 'Settlement is held and the courier account is under review pending resolution.',
        type: 'dispute_opened',
        category: 'parcels',
        targetRoute: '/parcels/ksa_pcl_08_ryd_jed_disputed',
        isRead: true,
        readAt: ts(ago({ hours: 4 })),
        createdAt: ts(ago({ hours: 5 })),
        updatedAt: ts(ago({ hours: 4 })),
      },
    },

    // Majed (2 notifications: 1 unread, 1 read)
    {
      docPath: 'notifications/ksa_ntf_majed_01',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_majed_01',
        userId: uidMajed,
        title: 'طرد حساسات PLC في الطريق إلى الجبيل الصناعية',
        titleAr: 'طرد حساسات PLC في الطريق إلى الجبيل الصناعية',
        titleEn: 'PLC sensors parcel in transit to Jubail Industrial',
        body: 'تم التحقق من كود الاستلام 4428. اطلب كود التسليم من عمر الزهراني عند الوصول.',
        bodyAr: 'تم التحقق من كود الاستلام 4428. اطلب كود التسليم من عمر الزهراني عند الوصول.',
        bodyEn: 'Pickup OTP 4428 verified. Collect delivery OTP from Omar Al-Zahrani on arrival.',
        type: 'parcel_in_transit',
        category: 'parcels',
        targetRoute: '/parcels/ksa_pcl_06_khb_jub_transit',
        isRead: false,
        createdAt: ts(ago({ minutes: 15 })),
        updatedAt: ts(ago({ minutes: 15 })),
      },
    },
    {
      docPath: 'notifications/ksa_ntf_majed_02',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_majed_02',
        userId: uidMajed,
        title: 'تم إرسال عرضك لتوريد صمامات الجبيل الصناعية',
        titleAr: 'تم إرسال عرضك لتوريد صمامات الجبيل الصناعية',
        titleEn: 'Your offer for Jubail pressure valves was submitted',
        body: 'عرضك بقيمة 90 ر.س قيد المراجعة من عمر الزهراني.',
        bodyAr: 'عرضك بقيمة 90 ر.س قيد المراجعة من عمر الزهراني.',
        bodyEn: 'Your 90 SAR delivery offer is under review by Omar Al-Zahrani.',
        type: 'offer_submitted',
        category: 'worksite_supply',
        requestId: 'ksa_wr_15_omar_offers',
        targetRoute: '/work-requests/ksa_wr_15_omar_offers',
        isRead: true,
        readAt: ts(ago({ minutes: 20 })),
        createdAt: ts(ago({ minutes: 25 })),
        updatedAt: ts(ago({ minutes: 20 })),
      },
    },

    // Bandar (1 unread suspension / moderation alert)
    {
      docPath: 'notifications/ksa_ntf_bandar_01',
      collectionKey: 'notifications',
      data: {
        id: 'ksa_ntf_bandar_01',
        userId: uidBandar,
        title: 'تنبيه إداري: تم تعليق حسابك مؤقتاً بعد إنذارين',
        titleAr: 'تنبيه إداري: تم تعليق حسابك مؤقتاً بعد إنذارين',
        titleEn: 'Admin Notice: Account temporarily suspended (2 strikes)',
        body: 'يرجى التواصل مع فريق عمليات مشوار السعودية لمراجعة نزاع الطرد (ksa_pcl_08_ryd_jed_disputed).',
        bodyAr: 'يرجى التواصل مع فريق عمليات مشوار السعودية لمراجعة نزاع الطرد (ksa_pcl_08_ryd_jed_disputed).',
        bodyEn: 'Please contact Mashwar KSA Operations regarding parcel dispute ksa_pcl_08_ryd_jed_disputed.',
        type: 'account_suspended',
        category: 'moderation',
        targetRoute: '/profile',
        isRead: false,
        createdAt: ts(ago({ hours: 6 })),
        updatedAt: ts(ago({ hours: 6 })),
      },
    },
  ];

  // 18. Admin Notification Center (unread operational alerts in `admin_notifications`)
  const adminNotificationDocs = [
    {
      docPath: 'admin_notifications/ksa_adm_ntf_01_kyc',
      collectionKey: 'admin_notifications',
      data: {
        id: 'ksa_adm_ntf_01_kyc',
        titleAr: 'طلب توثيق مزود جديد بانتظار المراجعة — نورة الشمري',
        titleEn: 'New Provider KYC Awaiting Review — Noura Al-Shammari',
        bodyAr: 'رفعت نورة الشمري (جدة) الهوية الوطنية واستمارة هيونداي سوناتا 2024 للمراجعة.',
        bodyEn: 'Noura Al-Shammari (Jeddah) submitted National ID and 2024 Hyundai Sonata documents.',
        category: 'kyc',
        priority: 'high',
        isRead: false,
        targetModuleIndex: 1,
        targetRecordId: uidNoura,
        sourceEventKey: `kyc:${uidNoura}`,
        createdAt: ts(ago({ hours: 4 })),
      },
    },
    {
      docPath: 'admin_notifications/ksa_adm_ntf_02_dispute_wr',
      collectionKey: 'admin_notifications',
      data: {
        id: 'ksa_adm_ntf_02_dispute_wr',
        titleAr: 'نزاع توريد مفتوح في ميناء جدة الإسلامي (تجميد ضمان)',
        titleEn: 'Open Worksite Supply Dispute at Jeddah Islamic Port (Escrow Frozen)',
        bodyAr: 'فتح م. خالد الحربي نزاعاً على شحنة البورسلان (ksa_wr_11_disputed) بقيمة 905 ر.س.',
        bodyEn: 'Eng. Khalid Al-Harbi opened a dispute on porcelain tiles order ksa_wr_11_disputed (905 SAR).',
        category: 'disputes',
        priority: 'high',
        isRead: false,
        targetModuleIndex: 4,
        targetRecordId: 'ksa_dsp_01_worksite',
        sourceEventKey: 'dispute:ksa_dsp_01_worksite',
        createdAt: ts(ago({ hours: 3 })),
      },
    },
    {
      docPath: 'admin_notifications/ksa_adm_ntf_03_dispute_bandar',
      collectionKey: 'admin_notifications',
      data: {
        id: 'ksa_adm_ntf_03_dispute_bandar',
        titleAr: 'تعليق سائق بعد إنذارين ونزاع طرد — بندر القحطاني',
        titleEn: 'Courier Suspended After 2 Strikes & Parcel Dispute — Bandar Al-Qahtani',
        bodyAr: 'شكوى من ريم العسيري على شحنة الرياض ← جدة (ksa_pcl_08_ryd_jed_disputed) قيد المراجعة.',
        bodyEn: 'Complaint from Reem Al-Asiri on Riyadh -> Jeddah parcel ksa_pcl_08_ryd_jed_disputed.',
        category: 'disputes',
        priority: 'high',
        isRead: false,
        targetModuleIndex: 4,
        targetRecordId: 'ksa_dsp_02_parcel_bandar',
        sourceEventKey: 'dispute:ksa_dsp_02_parcel_bandar',
        createdAt: ts(ago({ hours: 5 })),
      },
    },
    {
      docPath: 'admin_notifications/ksa_adm_ntf_04_finance',
      collectionKey: 'admin_notifications',
      data: {
        id: 'ksa_adm_ntf_04_finance',
        titleAr: 'إيصال تحويل بنكي جديد بانتظار المطابقة — كافد / ميناء جدة',
        titleEn: 'New Bank Transfer Proof Pending Verification — Jeddah Port',
        bodyAr: 'تم رفع إيصال SNB-2026-51408 لطلب أجهزة الباركود (ksa_wr_14_reem_in_transit).',
        bodyEn: 'Transfer proof SNB-2026-51408 uploaded for barcode scanners order ksa_wr_14_reem_in_transit.',
        category: 'finance',
        priority: 'medium',
        isRead: false,
        targetModuleIndex: 13,
        targetRecordId: 'ksa_wr_14_reem_in_transit',
        sourceEventKey: 'transfer:ksa_wr_14_reem_in_transit',
        createdAt: ts(ago({ minutes: 35 })),
      },
    },
    {
      docPath: 'admin_notifications/ksa_adm_ntf_05_inquiry',
      collectionKey: 'admin_notifications',
      data: {
        id: 'ksa_adm_ntf_05_inquiry',
        titleAr: 'طلب شراكة مستثمر جديد من صفحة الهبوط — Startup Saudi / منشآت',
        titleEn: 'New Investor Inquiry from Landing Page — Startup Saudi / Monshaat',
        bodyAr: 'طلب طارق المنصور جلسة عرض ومراجعة النموذج المالي لإطلاق مشوار السعودية.',
        bodyEn: 'Tariq Al-Mansoor requested a pitch & financial model review for Mashwar KSA.',
        category: 'inquiries',
        priority: 'medium',
        isRead: false,
        targetModuleIndex: 12,
        targetRecordId: 'ksa_inq_01_monshaat',
        sourceEventKey: 'inquiry:ksa_inq_01_monshaat',
        createdAt: ts(ago({ hours: 2 })),
      },
    },
  ];

  // 19. Disputes (open, underReview, resolved)
  const disputeDocs = [
    {
      docPath: 'disputes/ksa_dsp_01_worksite',
      collectionKey: 'disputes',
      data: {
        id: 'ksa_dsp_01_worksite',
        type: 'ضمان',
        category: 'اختلاف مواصفات',
        complainantId: uidKhalid,
        complainantName: 'م. خالد الحربي',
        respondentId: uidFahad,
        againstName: 'فهد العتيبي',
        parcelOrRideDetails: 'طلب توريد بلاط بورسلان 60×60 — ميناء جدة الإسلامي (ksa_wr_11_disputed)',
        description: 'وصول 3 كراتين بدرجة لون مختلفة عن الكود المطلوب في الفاتورة الضريبية.',
        status: 'open',
        assignedTo: 'عبدالرحمن المهنا',
        timeline: [
          'تم فتح البلاغ من قبل م. خالد الحربي وإرفاق صور الكراتين.',
          'تم تجميد مبلغ الضمان (ksa_esc_02_frozen) لحين مراجعة الفاتورة مع المورد.',
        ],
        resolutionDecision: null,
        internalNote: 'التواصل مع مستودع السيراميك بجدة لاستبدال الكراتين الثلاثة خلال 24 ساعة.',
        referenceId: 'ksa_esc_02_frozen',
        createdAt: ts(ago({ hours: 3 })),
        updatedAt: ts(ago({ hours: 2 })),
      },
    },
    {
      docPath: 'disputes/ksa_dsp_02_parcel_bandar',
      collectionKey: 'disputes',
      data: {
        id: 'ksa_dsp_02_parcel_bandar',
        type: 'طرد',
        category: 'وصل تالف',
        complainantId: uidReem,
        complainantName: 'ريم العسيري',
        respondentId: uidBandar,
        againstName: 'بندر القحطاني',
        parcelOrRideDetails: 'طرد أجهزة راوتر مؤسسية: الرياض ← جدة (ksa_pcl_08_ryd_jed_disputed)',
        description: 'تأخر في التسليم لأكثر من 9 ساعات مع تلف واضح في الكرتون الخارجي.',
        status: 'underReview',
        assignedTo: 'عبدالرحمن المهنا',
        timeline: [
          'أبلغت ريم العسيري عن تأخر الشحنة وتلف التغليف الخارجي.',
          'تم تسجيل الإنذار الثاني وتعليق حساب السائق بندر القحطاني مؤقتاً.',
        ],
        resolutionDecision: null,
        internalNote: 'التحقق من سلامة الأجهزة الداخلية ومراجعة تعويض رسوم الشحن.',
        referenceId: 'ksa_pcl_08_ryd_jed_disputed',
        createdAt: ts(ago({ hours: 6 })),
        updatedAt: ts(ago({ hours: 4 })),
      },
    },
    {
      docPath: 'disputes/ksa_dsp_03_resolved',
      collectionKey: 'disputes',
      data: {
        id: 'ksa_dsp_03_resolved',
        type: 'رحلة',
        category: 'تأخر انطلاق',
        complainantId: uidSara,
        complainantName: 'سارة الغامدي',
        respondentId: uidNoura,
        againstName: 'نورة الشمري',
        parcelOrRideDetails: 'رحلة جدة ← مكة المكرمة (تأخر 20 دقيقة بسبب زحام طريق الحرمين)',
        description: 'تم التوضيح والاتفاق الودي بين الراكبة والكابتن دون أي ضرر مالي.',
        status: 'resolved',
        assignedTo: 'عبدالرحمن المهنا',
        timeline: [
          'تم تسجيل ملاحظة تأخر 20 دقيقة عند نقطة التجمع.',
          'تم التواصل مع الطرفين وإغلاق البلاغ بالتراضي.',
        ],
        resolutionDecision: 'إغلاق ودي بدون خصم — تحديث تقدير زمن التجمع على التطبيق.',
        internalNote: 'حالة محلولة ومؤرشفة.',
        referenceId: 'ksa_ride_02',
        createdAt: ts(ago({ days: 4 })),
        updatedAt: ts(ago({ days: 3 })),
      },
    },
  ];

  // 20. Escrow Holds (`escrow_holds`: held, frozen, released)
  const escrowHoldDocs = [
    {
      docPath: 'escrow_holds/ksa_esc_01_held',
      collectionKey: 'escrow_holds',
      data: {
        id: 'ksa_esc_01_held',
        referenceType: 'worksite_supply',
        referenceId: 'ksa_wr_08_deliv_pend',
        requesterId: uidKhalid,
        providerId: uidSaud,
        serviceFee: dbl(75.0),
        itemBudget: dbl(670.0),
        amount: dbl(745.0),
        fundingChannel: 'SARIE / Mada',
        receiptImageUrl: 'https://storage.mashwar.sa/demo/inv_ksa_wr_08.jpg',
        receiptApproved: true,
        otpCode: 'T5K9B3',
        status: 'held',
        notes: 'توريد طفايات حريق وحساسات دخان — بوابة الدرعية (بانتظار تأكيد الرمز)',
        createdAt: ts(ago({ hours: 10 })),
        updatedAt: ts(ago({ minutes: 9 })),
      },
    },
    {
      docPath: 'escrow_holds/ksa_esc_02_frozen',
      collectionKey: 'escrow_holds',
      data: {
        id: 'ksa_esc_02_frozen',
        referenceType: 'worksite_supply',
        referenceId: 'ksa_wr_11_disputed',
        requesterId: uidKhalid,
        providerId: uidFahad,
        serviceFee: dbl(80.0),
        itemBudget: dbl(825.0),
        amount: dbl(905.0),
        fundingChannel: 'SNB Transfer',
        receiptImageUrl: 'https://storage.mashwar.sa/demo/inv_ksa_wr_11.jpg',
        receiptApproved: false,
        otpCode: '0000',
        status: 'frozen',
        notes: 'مجمّد بسبب نزاع بلاط البورسلان — ميناء جدة الإسلامي (ksa_dsp_01_worksite)',
        createdAt: ts(ago({ days: 1, hours: 4 })),
        updatedAt: ts(ago({ hours: 3 })),
      },
    },
    {
      docPath: 'escrow_holds/ksa_esc_03_released',
      collectionKey: 'escrow_holds',
      data: {
        id: 'ksa_esc_03_released',
        referenceType: 'worksite_supply',
        referenceId: 'ksa_wr_09_comp_bank',
        requesterId: uidKhalid,
        providerId: uidSaud,
        serviceFee: dbl(90.0),
        itemBudget: dbl(1100.0),
        amount: dbl(1190.0),
        fundingChannel: 'Al Rajhi Bank',
        receiptImageUrl: 'https://storage.mashwar.sa/demo/inv_ksa_wr_09.jpg',
        receiptApproved: true,
        otpCode: 'VERIFIED',
        status: 'released',
        notes: 'تسوية مكتملة — كابلات طاقة مدرعة 16مم لكافد الرياض',
        createdAt: ts(ago({ days: 2 })),
        updatedAt: ts(ago({ days: 1, hours: 18 })),
      },
    },
  ];

  // 21. Investor & Partnership Inquiries (`investor_inquiries`)
  const investorInquiryDocs = [
    {
      docPath: 'investor_inquiries/ksa_inq_01_monshaat',
      collectionKey: 'investor_inquiries',
      data: {
        id: 'ksa_inq_01_monshaat',
        fullName: 'طارق المنصور / Tariq Al-Mansoor',
        organization: 'Startup Saudi / Monshaat Venture',
        email: 'tariq.mansoor@monshaat-demo.sa',
        phone: '+966551288401',
        inquiryType: 'جلسة عرض ومراجعة النموذج المالي (Startup Saudi / VC)',
        notes: 'مراجعة أرقام النمو على محاور الرياض والشرقية وخطة استقطاب مزودي التوريد الميداني.',
        lang: 'ar',
        source: 'landing_page',
        pageUrl: 'https://mashwar-sa.vercel.app/#contact',
        status: 'new',
        createdAtIso: ago({ hours: 2 }).toISOString(),
        createdAt: ts(ago({ hours: 2 })),
      },
    },
    {
      docPath: 'investor_inquiries/ksa_inq_02_kacst',
      collectionKey: 'investor_inquiries',
      data: {
        id: 'ksa_inq_02_kacst',
        fullName: 'Nadia Al-Qahtani',
        organization: 'The Garage / KACST Tech Review',
        email: 'n.alqahtani@kacst-demo.sa',
        phone: '+966544547120',
        inquiryType: 'Request iOS TestFlight / Android APK Build',
        notes: 'Requested reviewer TestFlight invite and Firebase security rules walk-through.',
        lang: 'en',
        source: 'landing_page',
        pageUrl: 'https://mashwar-sa.vercel.app/#contact',
        status: 'contacted',
        createdAtIso: ago({ days: 1, hours: 4 }).toISOString(),
        createdAt: ts(ago({ days: 1, hours: 4 })),
      },
    },
    {
      docPath: 'investor_inquiries/ksa_inq_03_b2b',
      collectionKey: 'investor_inquiries',
      data: {
        id: 'ksa_inq_03_b2b',
        fullName: 'م. خالد العطية',
        organization: 'شركة المدار للمقاولات - كافد والدرعية',
        email: 'khaled@almadar-demo.sa',
        phone: '+966503122901',
        inquiryType: 'شراكة تجارية وتوريد مواقع في السعودية (B2B Pilot)',
        notes: 'توريد قطع غيار ومعدات كهربائية يومياً بين الصناعية الثانية وكافد والدرعية.',
        lang: 'ar',
        source: 'landing_page',
        pageUrl: 'https://mashwar-sa.vercel.app/#contact',
        status: 'new',
        createdAtIso: ago({ days: 2, hours: 6 }).toISOString(),
        createdAt: ts(ago({ days: 2, hours: 6 })),
      },
    },
  ];

  // 22. Pre-Launch Early-Access Waitlist (`early_access_waitlist`)
  const earlyAccessWaitlistDocs = [
    {
      docPath: 'early_access_waitlist/ksa_wl_01_riyadh_pm',
      collectionKey: 'early_access_waitlist',
      data: {
        id: 'ksa_wl_01_riyadh_pm',
        fullName: 'م. سلطان السديري',
        email: 'sultan.alsudairi@example-ksa.sa',
        phone: '+966504411223',
        city: 'الرياض',
        userCategory: 'business',
        serviceInterest: 'worksite',
        consentAccepted: true,
        lang: 'ar',
        source: 'landing_waitlist',
        pageUrl: 'https://mashwar-sa.vercel.app/#waitlist',
        status: 'waitlisted',
        createdAtIso: ago({ hours: 6 }).toISOString(),
        createdAt: ts(ago({ hours: 6 })),
      },
    },
    {
      docPath: 'early_access_waitlist/ksa_wl_02_jeddah_driver',
      collectionKey: 'early_access_waitlist',
      data: {
        id: 'ksa_wl_02_jeddah_driver',
        fullName: 'عبدالله الغامدي',
        email: 'abdullah.ghamdi@example-ksa.sa',
        phone: '+966556622334',
        city: 'جدة',
        userCategory: 'driver',
        serviceInterest: 'all',
        consentAccepted: true,
        lang: 'ar',
        source: 'landing_waitlist',
        pageUrl: 'https://mashwar-sa.vercel.app/#waitlist',
        status: 'waitlisted',
        createdAtIso: ago({ days: 1, hours: 2 }).toISOString(),
        createdAt: ts(ago({ days: 1, hours: 2 })),
      },
    },
    {
      docPath: 'early_access_waitlist/ksa_wl_03_khobar_sender',
      collectionKey: 'early_access_waitlist',
      data: {
        id: 'ksa_wl_03_khobar_sender',
        fullName: 'Lama Al-Dossary',
        email: 'lama.dossary@example-ksa.sa',
        phone: '+966549988776',
        city: 'الخبر',
        userCategory: 'sender',
        serviceInterest: 'parcels',
        consentAccepted: true,
        lang: 'en',
        source: 'landing_waitlist',
        pageUrl: 'https://mashwar-sa.vercel.app/#waitlist',
        status: 'waitlisted',
        createdAtIso: ago({ days: 2 }).toISOString(),
        createdAt: ts(ago({ days: 2 })),
      },
    },
  ];

  return {
    chatIds: {
      khalidFahad: chatKhalidFahadId,
      khalidSaud: chatKhalidSaudId,
      saraNoura: chatSaraNouraId,
      omarSaud: chatOmarSaudId,
      yasserReem: chatYasserReemId,
      majedKhalid: chatMajedKhalidId,
    },
    parcelOtps: parcelDocs.map((p) => ({
      id: p.data.id,
      route: p.data.route,
      status: p.data.status,
      pickupOtp: p.data.pickupOtp,
      deliveryOtp: p.data.deliveryOtp,
    })),
    allDocs: [
      ...platformConfigDocs,
      ...adminStaffDocs,
      ...userDocs,
      ...businessProfileDocs,
      ...savedWorksiteDocs,
      ...providerProfileDocs,
      ...providerVerificationDocs,
      ...workRequestDocs,
      ...workOfferDocs,
      ...secretDocs,
      ...handoverViewDocs,
      ...requestEventDocs,
      ...ratingDocs,
      ...rideDocs,
      ...bookingDocs,
      ...parcelDocs,
      ...parcelSecretDocs,
      ...boardAdDocs,
      ...boardOfferDocs,
      ...routeAlertDocs,
      ...walletTransactionDocs,
      ...conversationDocs,
      ...messageDocs,
      ...voiceCallDocs,
      ...notificationDocs,
      ...adminNotificationDocs,
      ...disputeDocs,
      ...escrowHoldDocs,
      ...investorInquiryDocs,
      ...earlyAccessWaitlistDocs,
    ],
  };
}

async function commitDataset({ firestoreClient, projectId, allDocs, deleteDocPaths }) {
  const dbRoot = `projects/${projectId}/databases/(default)/documents`;
  const writes = [
    ...allDocs.map((entry) => ({
      update: {
        name: `${dbRoot}/${entry.docPath}`,
        fields: encodeFirestoreFields(entry.data),
      },
    })),
    ...deleteDocPaths.map((docPath) => ({
      delete: `${dbRoot}/${docPath}`,
    })),
  ];

  const chunkSize = 200;
  let committed = 0;
  for (let i = 0; i < writes.length; i += chunkSize) {
    const slice = writes.slice(i, i + chunkSize);
    await firestoreClient.post(
      `/v1/projects/${projectId}/databases/(default)/documents:commit`,
      { writes: slice },
      { headers: { 'x-goog-user-project': projectId } },
    );
    committed += slice.length;
  }
  return committed;
}

async function verifyReadback({
  firestoreClient,
  projectId,
  accountSpecs,
  accounts,
  allDocs,
  chatIds,
}) {
  const dbRoot = `projects/${projectId}/databases/(default)/documents`;
  const uidAdmin = accounts.admin.uid;
  const uidFahad = accounts.fahad.uid;
  const uidSaud = accounts.saud.uid;
  const uidNoura = accounts.noura.uid;
  const uidKhalid = accounts.khalid.uid;
  const uidSara = accounts.sara.uid;
  const uidOmar = accounts.omar.uid;
  const uidTariq = accounts.tariq.uid;
  const uidYasser = accounts.yasser.uid;
  const uidReem = accounts.reem.uid;
  const uidMajed = accounts.majed.uid;
  const uidBandar = accounts.bandar.uid;

  const absentPaths = [
    `provider_profiles/${uidTariq}`,
    `provider_verifications/${uidTariq}`,
    `business_profiles/${uidTariq}`,
    `admin_staff/${uidTariq}`,
  ];

  const lookupNames = [
    ...allDocs.map((d) => `${dbRoot}/${d.docPath}`),
    ...absentPaths.map((p) => `${dbRoot}/${p}`),
  ];

  const foundByPath = new Map();
  const chunkSize = 90;
  for (let i = 0; i < lookupNames.length; i += chunkSize) {
    const slice = lookupNames.slice(i, i + chunkSize);
    const res = await firestoreClient.post(
      `/v1/projects/${projectId}/databases/(default)/documents:batchGet`,
      { documents: slice },
      { headers: { 'x-goog-user-project': projectId } },
    );
    const items = Array.isArray(res.body) ? res.body : [];
    for (const item of items) {
      if (item.found?.name) {
        const relPath = item.found.name.slice(dbRoot.length + 1);
        foundByPath.set(relPath, decodeFirestoreFields(item.found.fields || {}));
      }
    }
  }

  const errors = [];
  const countsByCollection = new Map();

  for (const entry of allDocs) {
    if (!countsByCollection.has(entry.collectionKey)) {
      countsByCollection.set(entry.collectionKey, { expected: 0, found: 0 });
    }
    const stat = countsByCollection.get(entry.collectionKey);
    stat.expected += 1;
    if (foundByPath.has(entry.docPath)) {
      stat.found += 1;
    } else {
      errors.push(`Missing seeded document: ${entry.docPath}`);
    }
  }

  // Verify platform_config/global has maintenanceMode === false
  const globalCfg = foundByPath.get('platform_config/global');
  if (!globalCfg || globalCfg.maintenanceMode !== false) {
    errors.push(`platform_config/global maintenanceMode must be false, got ${globalCfg?.maintenanceMode}`);
  }

  // Verify admin_staff/{uidAdmin} is active superAdmin
  const adminStaff = foundByPath.get(`admin_staff/${uidAdmin}`);
  if (!adminStaff || adminStaff.isActive !== true || adminStaff.role !== 'superAdmin') {
    errors.push(`admin_staff/${uidAdmin} must be active superAdmin`);
  }

  // Verify Fresh User (tariq.new@mashwar.sa) has ZERO stale/associated documents anywhere
  const freshCheck = await findStaleDocsForFreshAccount({
    firestoreClient,
    projectId,
    uidFresh: uidTariq,
  });
  if (freshCheck.staleQueryPaths.length > 0) {
    errors.push(
      `tariq.new@mashwar.sa (${uidTariq}) is NOT clean-slate! Found unexpected docs: ${freshCheck.staleQueryPaths.join(', ')}`,
    );
  }
  for (const p of absentPaths) {
    if (foundByPath.has(p)) {
      errors.push(`tariq.new@mashwar.sa (${uidTariq}) has unexpected doc: ${p}`);
    }
  }

  // Verify user profiles readback values (all 12 accounts)
  const expectedWallets = [
    ['admin', uidAdmin, 0],
    ['fahad', uidFahad, 1450],
    ['saud', uidSaud, 2180],
    ['noura', uidNoura, 420],
    ['khalid', uidKhalid, 650],
    ['sara', uidSara, 310],
    ['omar', uidOmar, 920],
    ['tariq', uidTariq, 0],
    ['yasser', uidYasser, 1850],
    ['reem', uidReem, 1240],
    ['majed', uidMajed, 980],
    ['bandar', uidBandar, 150],
  ];
  for (const [key, uid, expectedBal] of expectedWallets) {
    const u = foundByPath.get(`users/${uid}`);
    if (!u || u.walletBalance !== expectedBal) {
      errors.push(`users/${uid} (${key}) walletBalance mismatch: expected ${expectedBal}, got ${u?.walletBalance}`);
    }
  }

  const uNoura = foundByPath.get(`users/${uidNoura}`);
  const uSara = foundByPath.get(`users/${uidSara}`);
  const uTariq = foundByPath.get(`users/${uidTariq}`);
  const uBandar = foundByPath.get(`users/${uidBandar}`);
  if (!uNoura || uNoura.ladiesOnlyPreference !== true) {
    errors.push(`users/${uidNoura} ladiesOnlyPreference mismatch`);
  }
  if (!uSara || uSara.ladiesOnlyPreference !== true) {
    errors.push(`users/${uidSara} ladiesOnlyPreference mismatch`);
  }
  if (!uTariq || uTariq.isVerified !== false || uTariq.completedRides !== 0 || uTariq.completedParcels !== 0) {
    errors.push(`users/${uidTariq} clean-slate fields mismatch`);
  }
  if (!uBandar || uBandar.accountStatus !== 'suspended' || uBandar.strikesCount !== 2) {
    errors.push(`users/${uidBandar} moderation/suspended fields mismatch`);
  }

  // Verify provider approval statuses
  const ppFahad = foundByPath.get(`provider_profiles/${uidFahad}`);
  const pvFahad = foundByPath.get(`provider_verifications/${uidFahad}`);
  const ppSaud = foundByPath.get(`provider_profiles/${uidSaud}`);
  const pvSaud = foundByPath.get(`provider_verifications/${uidSaud}`);
  const ppNoura = foundByPath.get(`provider_profiles/${uidNoura}`);
  const pvNoura = foundByPath.get(`provider_verifications/${uidNoura}`);
  const ppYasser = foundByPath.get(`provider_profiles/${uidYasser}`);
  const pvYasser = foundByPath.get(`provider_verifications/${uidYasser}`);
  const ppMajed = foundByPath.get(`provider_profiles/${uidMajed}`);
  const pvMajed = foundByPath.get(`provider_verifications/${uidMajed}`);
  const ppBandar = foundByPath.get(`provider_profiles/${uidBandar}`);
  const pvBandar = foundByPath.get(`provider_verifications/${uidBandar}`);
  if (ppFahad?.approvalStatus !== 'approved' || pvFahad?.status !== 'approved') {
    errors.push('fahad provider approval/verification not approved');
  }
  if (ppSaud?.approvalStatus !== 'approved' || pvSaud?.status !== 'approved') {
    errors.push('saud provider approval/verification not approved');
  }
  if (ppNoura?.approvalStatus !== 'pending' || pvNoura?.status !== 'underReview') {
    errors.push('noura provider approval/verification not pending/underReview');
  }
  if (ppYasser?.approvalStatus !== 'approved' || pvYasser?.status !== 'approved') {
    errors.push('yasser provider approval/verification not approved');
  }
  if (ppMajed?.approvalStatus !== 'approved' || pvMajed?.status !== 'approved') {
    errors.push('majed provider approval/verification not approved');
  }
  if (ppBandar?.approvalStatus !== 'suspended' || pvBandar?.status !== 'rejected') {
    errors.push('bandar provider approval/verification not suspended/rejected');
  }

  // Verify all 11 work_request statuses exist
  const liveRequests = allDocs
    .filter((d) => d.collectionKey === 'work_requests')
    .map((d) => foundByPath.get(d.docPath))
    .filter(Boolean);
  const seenWrStatuses = new Set(liveRequests.map((r) => r.status));
  for (const st of EXPECTED_WORK_STATUSES) {
    if (!seenWrStatuses.has(st)) {
      errors.push(`Missing work_requests status '${st}'`);
    }
  }

  // Verify all 6 parcel statuses exist
  const liveParcels = allDocs
    .filter((d) => d.collectionKey === 'parcels')
    .map((d) => foundByPath.get(d.docPath))
    .filter(Boolean);
  const seenParcelStatuses = new Set(liveParcels.map((p) => p.status));
  for (const st of EXPECTED_PARCEL_STATUSES) {
    if (!seenParcelStatuses.has(st)) {
      errors.push(`Missing parcels status '${st}'`);
    }
  }

  // Verify salted SHA-256 handover codes
  for (const [requestId, expectedCode] of Object.entries(HANDOVER_CODES)) {
    const secret = foundByPath.get(`work_request_secrets/${requestId}`);
    const view = foundByPath.get(`work_request_handover_view/${requestId}`);
    if (!secret || !view) {
      errors.push(`Missing secret or handover view for ${requestId}`);
      continue;
    }
    if (view.handoverCode !== expectedCode) {
      errors.push(`Handover code mismatch on ${requestId}: expected ${expectedCode}, got ${view.handoverCode}`);
    }
    const recomputed = hashHandoverCode(expectedCode, secret.codeSalt);
    if (recomputed !== secret.codeHash) {
      errors.push(`SHA-256 hash mismatch on work_request_secrets/${requestId}`);
    }
  }

  // Verify notification counts per user via live query
  const ntfCounts = {};
  for (const spec of accountSpecs) {
    const uid = accounts[spec.key].uid;
    const paths = await queryDocPathsByField({
      firestoreClient,
      projectId,
      collectionId: 'notifications',
      fieldPath: 'userId',
      value: uid,
    });
    ntfCounts[spec.key] = paths.length;
  }
  if (ntfCounts.tariq !== 0) {
    errors.push(`Expected 0 notifications for tariq.new@mashwar.sa, found ${ntfCounts.tariq}`);
  }

  // Verify KSA Google Maps pins in chat messages
  const liveKafdMsg = foundByPath.get(`conversations/${chatIds.khalidFahad}/messages/ksa_msg_kf_03`);
  if (!liveKafdMsg || !String(liveKafdMsg.text || '').includes('24.7648,46.6408')) {
    errors.push('KAFD Riyadh Google Maps pin message missing or corrupted');
  }
  const liveJeddahMsg = foundByPath.get(`conversations/${chatIds.saraNoura}/messages/ksa_msg_sn_03`);
  if (!liveJeddahMsg || !String(liveJeddahMsg.text || '').includes('21.5433,39.1728')) {
    errors.push('Jeddah Google Maps pin message missing or corrupted');
  }
  const liveMadinahMsg = foundByPath.get(`conversations/${chatIds.yasserReem}/messages/ksa_msg_yr_03`);
  if (!liveMadinahMsg || !String(liveMadinahMsg.text || '').includes('24.4672,39.6111')) {
    errors.push('Madinah Google Maps pin message missing or corrupted');
  }
  const liveJubailMsg = foundByPath.get(`conversations/${chatIds.majedKhalid}/messages/ksa_msg_mk_03`);
  if (!liveJubailMsg || !String(liveJubailMsg.text || '').includes('27.0112,49.6583')) {
    errors.push('Jubail Google Maps pin message missing or corrupted');
  }

  return { countsByCollection, ntfCounts, errors };
}

function writeCredentialsFile({ outPath, projectId, accountSpecs, accounts, parcelOtps }) {
  const resolvedPath = path.resolve(outPath);
  const parentDir = path.dirname(resolvedPath);
  fs.mkdirSync(parentDir, { recursive: true });

  const lines = [
    '# MASHWAR Saudi Arabia — Private Demo Credentials',
    '',
    `> **CONFIDENTIAL:** Store this file OUTSIDE version control. Generated at \`${new Date().toISOString()}\` for Firebase project \`${projectId}\`.`,
    '',
    '## Demo Accounts (12 Personas)',
    '',
    '| # | Key | Display Name | Email | Password | Role / Persona | UID |',
    '| :--- | :--- | :--- | :--- | :--- | :--- | :--- |',
  ];

  accountSpecs.forEach((spec, idx) => {
    const acc = accounts[spec.key];
    lines.push(
      `| ${idx + 1} | \`${spec.key}\` | ${spec.displayName} | \`${spec.email}\` | \`${spec.password}\` | ${spec.roleSummary} | \`${acc.uid}\` |`,
    );
  });

  lines.push(
    '',
    '## Active Worksite Handover Codes (Salted SHA-256 Verified)',
    '',
    '| Work Request ID | Handover Code |',
    '| :--- | :--- |',
  );
  for (const [reqId, code] of Object.entries(HANDOVER_CODES)) {
    lines.push(`| \`${reqId}\` | \`${code}\` |`);
  }

  lines.push(
    '',
    '## Route Parcel OTP Codes',
    '',
    '| Parcel ID | Corridor | Status | Pickup OTP | Delivery OTP |',
    '| :--- | :--- | :--- | :--- | :--- |',
  );
  for (const p of parcelOtps) {
    lines.push(`| \`${p.id}\` | ${p.route} | \`${p.status}\` | \`${p.pickupOtp}\` | \`${p.deliveryOtp}\` |`);
  }
  lines.push('');

  fs.writeFileSync(resolvedPath, lines.join('\n'), { encoding: 'utf8', mode: 0o600 });
  return resolvedPath;
}

async function main() {
  const args = parseArgs(process.argv);

  const adminEmail = (process.env.SEED_ADMIN_EMAIL || DEFAULT_ADMIN_EMAIL).trim();
  const adminPassword = (process.env.SEED_ADMIN_PASSWORD || '').trim();
  const userPassword = (process.env.SEED_USER_PASSWORD || '').trim();

  if (!args.verifyOnly) {
    if (!adminPassword) {
      throw new Error(
        'Missing required environment variable SEED_ADMIN_PASSWORD. Set SEED_ADMIN_PASSWORD before seeding (not required with --verify-only).',
      );
    }
    if (!userPassword) {
      throw new Error(
        'Missing required environment variable SEED_USER_PASSWORD. Set SEED_USER_PASSWORD before seeding (not required with --verify-only).',
      );
    }
  }

  const accountSpecs = buildAccountSpecs({ adminEmail, adminPassword, userPassword });
  const ftLib = resolveFirebaseToolsLib();

  const auth = require(path.join(ftLib, 'auth'));
  const { requireAuth } = require(path.join(ftLib, 'requireAuth'));
  const apiv2 = require(path.join(ftLib, 'apiv2'));
  const api = require(path.join(ftLib, 'api'));

  const acct = auth.getProjectDefaultAccount(process.cwd()) || auth.getGlobalDefaultAccount();
  if (!acct) {
    throw new Error('No authenticated Firebase CLI account found. Run `firebase login` first.');
  }
  const opts = { project: args.projectId };
  auth.setActiveAccount(opts, acct);
  await requireAuth(opts);

  const identityClient = new apiv2.Client({ urlPrefix: api.identityOrigin(), auth: true });
  const firestoreClient = new apiv2.Client({ urlPrefix: api.firestoreOrigin(), auth: true });

  console.log(
    `=== MASHWAR KSA (Saudi Arabia) Live Demo ${args.verifyOnly ? 'Verifier (--verify-only)' : 'Seeder & Verifier'} [${args.projectId}] ===`,
  );

  // 0. Optional Auth wipe of legacy/non-KSA demo accounts
  if (args.wipeAuth && !args.verifyOnly) {
    await wipeLegacyAuthAccounts({ identityClient, projectId: args.projectId, accountSpecs });
  } else if (args.wipeAuth && args.verifyOnly) {
    console.log('[WIPE-AUTH] Skipped because --verify-only was passed.');
  }

  // 1. Provision or verify all 12 KSA Firebase Auth accounts
  const accounts = await provisionOrVerifyAccounts({
    identityClient,
    projectId: args.projectId,
    verifyOnly: args.verifyOnly,
    accountSpecs,
  });

  console.log(`\n[AUTH] Provisioned / Verified ${accountSpecs.length} KSA Firebase Auth Accounts:`);
  for (const spec of accountSpecs) {
    const a = accounts[spec.key];
    console.log(
      `  - ${a.key.padEnd(8)} | UID: ${a.uid} | ${a.email.padEnd(28)} | Name: ${a.displayName} | Claims: ${JSON.stringify(a.claims)} (${a.action})`,
    );
  }

  // 2. Build deterministic KSA multi-account Firestore dataset
  const dataset = buildKsaDataset({ accounts, now: new Date() });

  // 3. Clean stale tariq.new@mashwar.sa docs + commit all demo docs
  if (!args.verifyOnly) {
    const staleForFresh = await findStaleDocsForFreshAccount({
      firestoreClient,
      projectId: args.projectId,
      uidFresh: accounts.tariq.uid,
    });
    const deleteDocPaths = [
      ...new Set([...staleForFresh.staleQueryPaths, ...staleForFresh.absentSingletons]),
    ];
    const committed = await commitDataset({
      firestoreClient,
      projectId: args.projectId,
      allDocs: dataset.allDocs,
      deleteDocPaths,
    });
    console.log(
      `\n[FIRESTORE] Committed ${committed} idempotent operations (${dataset.allDocs.length} upserts, ${deleteDocPaths.length} clean-slate deletes for tariq.new@mashwar.sa).`,
    );

    if (args.outCredentialsPath) {
      const writtenPath = writeCredentialsFile({
        outPath: args.outCredentialsPath,
        projectId: args.projectId,
        accountSpecs,
        accounts,
        parcelOtps: dataset.parcelOtps,
      });
      console.log(`\n[CREDENTIALS] Private credentials summary written to: ${writtenPath}`);
    }
  } else if (args.outCredentialsPath) {
    console.log('[CREDENTIALS] Skipped --out-credentials because --verify-only was passed.');
  }

  // 4. Full readback verification
  const { countsByCollection, ntfCounts, errors } = await verifyReadback({
    firestoreClient,
    projectId: args.projectId,
    accountSpecs,
    accounts,
    allDocs: dataset.allDocs,
    chatIds: dataset.chatIds,
  });

  console.log('\n[VERIFY] Live Firestore Readback Counts by Collection:');
  for (const [col, stat] of countsByCollection.entries()) {
    console.log(`  - ${col.padEnd(28)}: ${stat.found}/${stat.expected}`);
  }
  console.log(
    `\n[VERIFY] Live Notifications Query Counts -> ${Object.entries(ntfCounts)
      .map(([k, v]) => `${k}: ${v}`)
      .join(', ')}`,
  );
  console.log('\n[VERIFY] Active Handover Codes (SHA-256 Verified):');
  for (const [reqId, code] of Object.entries(HANDOVER_CODES)) {
    console.log(`  - ${reqId.padEnd(28)}: ${code}`);
  }
  console.log('\n[VERIFY] Active Chat Conversation IDs:');
  for (const [label, cid] of Object.entries(dataset.chatIds)) {
    console.log(`  - ${label.padEnd(16)}: ${cid}`);
  }

  if (errors.length > 0) {
    console.error('\n[FAIL] Verification errors:');
    for (const err of errors) {
      console.error(`  * ${err}`);
    }
    process.exit(1);
  }

  console.log(
    `\n[PASS] All ${accountSpecs.length} KSA Firebase Auth accounts, custom claims, maintenanceMode=false, collections, handover SHA-256 hashes, and tariq.new@mashwar.sa clean-slate invariants verified 100%.`,
  );
}

main().catch((err) => {
  console.error('[ERROR]', err && err.stack ? err.stack : String(err));
  process.exit(1);
});
