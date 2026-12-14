import crypto from 'node:crypto';
import {
  HANDOVER_MAX_ATTEMPTS,
  HANDOVER_TTL_MS,
  generateHandoverCode,
  generateHandoverSalt,
  hashHandoverCode,
  verifyHandoverCodeHash,
} from './handoverCrypto';
import {
  INVOICE_ATTACHMENT_STATUSES,
  assertPaymentStatusTransition,
  assertWorkRequestTransition,
  isPaymentSettlementStatus,
  isWorkRequestStatus,
} from './stateMachine';
import { DataStore, StoreTransaction } from './store';
import {
  ALLOWED_ADMIN_ROLES,
  AcceptWorkOfferInput,
  AdminAuditLogDoc,
  AdminModerateWorkRequestInput,
  AdminReviewProviderInput,
  AdminRole,
  AdminStaffDoc,
  AuthContext,
  BusinessProfileDoc,
  CreateWorkRequestInput,
  DomainError,
  PARCEL_OTP_TYPES,
  PAYMENT_METHODS,
  PROVIDER_APPROVAL_STATUSES,
  ParcelDoc,
  ParcelOtpType,
  ParcelSecretDoc,
  PaymentMethod,
  ProviderApprovalStatus,
  ProviderProfileDoc,
  ProviderVerificationDoc,
  RatingDoc,
  RecordPaymentStatusInput,
  RequestEventDoc,
  SetUserAccountStatusInput,
  SubmitRequestRatingInput,
  SubmitWorkOfferInput,
  TransitionWorkRequestStatusInput,
  USER_ACCOUNT_STATUSES,
  UserAccountStatus,
  VerifyHandoverAndCompleteInput,
  VerifyParcelOtpInput,
  WithdrawWorkOfferInput,
  WorkOfferDoc,
  WorkRequestDoc,
  WorkRequestHandoverViewDoc,
  WorkRequestSecretDoc,
  WorkRequestStatus,
} from './types';

export interface HandlerDeps {
  now?: () => Date;
  idGenerator?: () => string;
  randomBytes?: (size: number) => Buffer;
  deleteDoc?: (collection: string, id: string) => Promise<void>;
  deleteAuthUser?: (uid: string) => Promise<void>;
  updateAuthUser?: (uid: string, props: { disabled: boolean }) => Promise<void>;
  revokeAuthRefreshTokens?: (uid: string) => Promise<void>;
  purgeStoragePrefix?: (prefixes: string[]) => Promise<number>;
}

export interface DeleteUserAccountInput {
  reason?: unknown;
}

export const ACTIVE_ACCOUNT_DELETION_BLOCKING_STATUSES: ReadonlySet<WorkRequestStatus> =
  new Set<WorkRequestStatus>([
    'accepted',
    'in_progress',
    'picked_up',
    'in_transit',
    'delivered_pending_confirmation',
    'disputed',
  ]);

const MAX_BUDGET_MINOR = 100_000_000;
const MAX_ETA_MINUTES = 10_080; // 7 days
const MAX_IMAGES = 10;

const MODERATION_ADMIN_ROLES: ReadonlySet<AdminRole> = new Set<AdminRole>([
  'superAdmin',
  'reviewAdmin',
  'supportAdmin',
  'compliance',
  'operations',
  'financeAdmin',
]);

const PROVIDER_REVIEW_ADMIN_ROLES: ReadonlySet<AdminRole> = new Set<AdminRole>([
  'superAdmin',
  'reviewAdmin',
  'compliance',
  'operations',
]);

const ACCOUNT_STATUS_ADMIN_ROLES: ReadonlySet<AdminRole> = new Set<AdminRole>([
  'superAdmin',
  'admin',
  'supportAdmin',
]);

function requireAuthUid(context: AuthContext): string {
  if (!context.uid || typeof context.uid !== 'string' || context.uid.trim().length === 0) {
    throw new DomainError('unauthenticated', 'Authentication is required.');
  }
  return context.uid.trim();
}

function requireNonEmptyString(
  value: unknown,
  fieldName: string,
  minLen = 1,
  maxLen = 300,
): string {
  if (typeof value !== 'string') {
    throw new DomainError('invalid-argument', `'${fieldName}' must be a string.`);
  }
  const trimmed = value.trim();
  if (trimmed.length < minLen || trimmed.length > maxLen) {
    throw new DomainError(
      'invalid-argument',
      `'${fieldName}' must be between ${minLen} and ${maxLen} characters.`,
    );
  }
  return trimmed;
}

function optionalString(value: unknown, fieldName: string, maxLen = 1000): string | null {
  if (value === undefined || value === null || value === '') {
    return null;
  }
  if (typeof value !== 'string') {
    throw new DomainError('invalid-argument', `'${fieldName}' must be a string.`);
  }
  const trimmed = value.trim();
  if (trimmed.length > maxLen) {
    throw new DomainError(
      'invalid-argument',
      `'${fieldName}' cannot exceed ${maxLen} characters.`,
    );
  }
  return trimmed.length === 0 ? null : trimmed;
}

function requirePositiveInt(
  value: unknown,
  fieldName: string,
  maxVal = MAX_BUDGET_MINOR,
): number {
  if (
    typeof value !== 'number' ||
    !Number.isInteger(value) ||
    !Number.isFinite(value) ||
    value <= 0 ||
    value > maxVal
  ) {
    throw new DomainError(
      'invalid-argument',
      `'${fieldName}' must be a positive integer <= ${maxVal}.`,
    );
  }
  return value;
}

function requireNonNegativeInt(
  value: unknown,
  fieldName: string,
  maxVal = MAX_BUDGET_MINOR,
): number {
  if (
    typeof value !== 'number' ||
    !Number.isInteger(value) ||
    !Number.isFinite(value) ||
    value < 0 ||
    value > maxVal
  ) {
    throw new DomainError(
      'invalid-argument',
      `'${fieldName}' must be a non-negative integer <= ${maxVal}.`,
    );
  }
  return value;
}

function optionalNonNegativeInt(
  value: unknown,
  fieldName: string,
  maxVal = MAX_BUDGET_MINOR,
): number | null {
  if (value === undefined || value === null) {
    return null;
  }
  return requireNonNegativeInt(value, fieldName, maxVal);
}

function optionalIsoTimestamp(value: unknown, fieldName: string): string | null {
  if (value === undefined || value === null || value === '') {
    return null;
  }
  if (typeof value !== 'string') {
    throw new DomainError('invalid-argument', `'${fieldName}' must be an ISO-8601 date string.`);
  }
  const trimmed = value.trim();
  if (trimmed.length === 0) {
    return null;
  }
  const parsedMs = Date.parse(trimmed);
  if (Number.isNaN(parsedMs)) {
    throw new DomainError('invalid-argument', `'${fieldName}' must be a valid ISO-8601 timestamp.`);
  }
  return new Date(parsedMs).toISOString();
}

function validateRatingTags(value: unknown): string[] {
  if (value === undefined || value === null) {
    return [];
  }
  if (!Array.isArray(value)) {
    throw new DomainError('invalid-argument', "'tags' must be an array of strings.");
  }
  if (value.length > 10) {
    throw new DomainError('invalid-argument', "'tags' may contain at most 10 entries.");
  }
  const cleaned: string[] = [];
  for (const item of value) {
    if (typeof item !== 'string') {
      throw new DomainError('invalid-argument', "Each entry in 'tags' must be a string.");
    }
    const trimmed = item.trim();
    if (trimmed.length === 0 || trimmed.length > 50) {
      throw new DomainError(
        'invalid-argument',
        "Each tag in 'tags' must be between 1 and 50 characters.",
      );
    }
    if (!cleaned.includes(trimmed)) {
      cleaned.push(trimmed);
    }
  }
  return cleaned;
}

function isSafeMediaUrl(url: string): boolean {
  if (url.length === 0 || url.length > 1000) {
    return false;
  }
  return (
    url.startsWith('https://') ||
    url.startsWith('http://') ||
    url.startsWith('gs://')
  );
}

function validateImageUrlList(value: unknown, fieldName: string): string[] {
  if (value === undefined || value === null) {
    return [];
  }
  if (!Array.isArray(value)) {
    throw new DomainError('invalid-argument', `'${fieldName}' must be an array of URLs.`);
  }
  if (value.length > MAX_IMAGES) {
    throw new DomainError(
      'invalid-argument',
      `'${fieldName}' may contain at most ${MAX_IMAGES} images.`,
    );
  }
  const cleaned: string[] = [];
  for (const item of value) {
    if (typeof item !== 'string' || !isSafeMediaUrl(item.trim())) {
      throw new DomainError(
        'invalid-argument',
        `'${fieldName}' contains an invalid image URL.`,
      );
    }
    const normalized = item.trim();
    if (!cleaned.includes(normalized)) {
      cleaned.push(normalized);
    }
  }
  return cleaned;
}

function nextId(prefix: string, deps?: HandlerDeps): string {
  const raw = deps?.idGenerator ? deps.idGenerator() : crypto.randomUUID();
  return `${prefix}_${raw}`;
}

function nowDate(deps?: HandlerDeps): Date {
  return deps?.now ? deps.now() : new Date();
}

async function resolveActiveAdmin(
  tx: StoreTransaction,
  uid: string,
  allowedRoles: ReadonlySet<AdminRole>,
): Promise<AdminStaffDoc | null> {
  let staff = await tx.get<AdminStaffDoc>('admin_staff', uid);
  if (!staff) {
    const matches = await tx.query<AdminStaffDoc>('admin_staff', [
      { field: 'uid', op: '==', value: uid },
    ]);
    staff = matches[0]?.data ?? null;
  }
  if (!staff || staff.isActive !== true) {
    return null;
  }
  if (!(ALLOWED_ADMIN_ROLES as readonly string[]).includes(staff.role)) {
    return null;
  }
  if (!allowedRoles.has(staff.role)) {
    return null;
  }
  return staff;
}

function createEventDoc(
  deps: HandlerDeps | undefined,
  params: {
    requestId: string;
    actorId: string;
    actorRole: RequestEventDoc['actorRole'];
    type: string;
    fromStatus: WorkRequestStatus | null;
    toStatus: WorkRequestStatus;
    note?: string | null;
    metadata?: Record<string, unknown> | null;
    createdAt: string;
  },
): RequestEventDoc {
  return {
    id: nextId('evt', deps),
    requestId: params.requestId,
    actorId: params.actorId,
    actorRole: params.actorRole,
    type: params.type,
    fromStatus: params.fromStatus,
    toStatus: params.toStatus,
    note: params.note ?? null,
    metadata: params.metadata ?? null,
    createdAt: params.createdAt,
  };
}

function createNotificationDoc(
  deps: HandlerDeps | undefined,
  params: {
    userId: string;
    requestId: string | null;
    type: string;
    title: string;
    body: string;
    createdAt: string;
    titleAr?: string;
    titleEn?: string;
    bodyAr?: string;
    bodyEn?: string;
    category?: string;
    targetRoute?: string;
  },
): Record<string, unknown> & { id: string } {
  return {
    id: nextId('ntf', deps),
    userId: params.userId,
    requestId: params.requestId,
    type: params.type,
    ...(params.category ? { category: params.category } : {}),
    ...(params.targetRoute ? { targetRoute: params.targetRoute } : {}),
    title: params.title,
    ...(params.titleAr ? { titleAr: params.titleAr } : {}),
    ...(params.titleEn ? { titleEn: params.titleEn } : {}),
    body: params.body,
    ...(params.bodyAr ? { bodyAr: params.bodyAr } : {}),
    ...(params.bodyEn ? { bodyEn: params.bodyEn } : {}),
    isRead: false,
    createdAt: params.createdAt,
  };
}

async function assertUserNotSuspendedOrBanned(
  tx: { get<T extends Record<string, unknown>>(collection: string, id: string): Promise<T | null> },
  uid: string,
): Promise<void> {
  const userDoc = await tx.get<Record<string, unknown>>('users', uid);
  const accountStatus =
    typeof userDoc?.accountStatus === 'string'
      ? userDoc.accountStatus.trim().toLowerCase()
      : 'active';
  if (accountStatus === 'suspended' || accountStatus === 'banned') {
    throw new DomainError(
      'permission-denied',
      `Account is '${accountStatus}' and cannot perform this action.`,
    );
  }
}

/**
 * Creates a Worksite Supply request in status `'open'` with integer minor-unit budget.
 */
export async function createWorkRequest(
  store: DataStore,
  context: AuthContext,
  input: CreateWorkRequestInput,
  deps?: HandlerDeps,
): Promise<{ requestId: string; request: WorkRequestDoc }> {
  const uid = requireAuthUid(context);

  if (input.paymentStatus !== undefined && input.paymentStatus !== 'unpaid') {
    throw new DomainError(
      'permission-denied',
      "Cannot forge initial paymentStatus; new requests always start 'unpaid'.",
    );
  }

  const title = requireNonEmptyString(input.title, 'title', 2, 160);
  const description = optionalString(input.description, 'description', 2000) ?? '';
  const supplyCategory = optionalString(input.supplyCategory, 'supplyCategory', 80);
  const pickupLocation = requireNonEmptyString(
    input.pickupLocation,
    'pickupLocation',
    2,
    300,
  );
  const deliveryLocation = requireNonEmptyString(
    input.deliveryLocation,
    'deliveryLocation',
    2,
    300,
  );
  const deliveryArea =
    optionalString(input.deliveryArea, 'deliveryArea', 120) ?? deliveryLocation;
  const siteContactName = optionalString(input.siteContactName, 'siteContactName', 120);
  const siteContactPhone = optionalString(input.siteContactPhone, 'siteContactPhone', 30);
  const itemNotes = optionalString(input.itemNotes, 'itemNotes', 2000);
  const budgetMinor = requirePositiveInt(input.budgetMinor, 'budgetMinor');
  const estimatedItemsCostMinor = optionalNonNegativeInt(
    input.estimatedItemsCostMinor,
    'estimatedItemsCostMinor',
  );
  const maxItemsCapMinor = optionalNonNegativeInt(input.maxItemsCapMinor, 'maxItemsCapMinor');
  const deliveryFeeBudgetMinor = optionalNonNegativeInt(
    input.deliveryFeeBudgetMinor,
    'deliveryFeeBudgetMinor',
  );
  const scheduledBy = optionalIsoTimestamp(input.scheduledBy, 'scheduledBy');
  const requesterName = optionalString(input.requesterName, 'requesterName', 100);

  let paymentMethod: PaymentMethod = 'cash_on_delivery';
  if (input.paymentMethod !== undefined) {
    if (
      typeof input.paymentMethod !== 'string' ||
      !(PAYMENT_METHODS as readonly string[]).includes(input.paymentMethod)
    ) {
      throw new DomainError(
        'invalid-argument',
        "Invalid 'paymentMethod'. Allowed: 'cash_on_delivery', 'bank_transfer_manual'.",
      );
    }
    paymentMethod = input.paymentMethod as PaymentMethod;
  }

  const referenceImageUrls = validateImageUrlList(
    input.referenceImageUrls,
    'referenceImageUrls',
  );

  const nowIso = nowDate(deps).toISOString();
  const requestId = nextId('req', deps);

  const requestDoc: WorkRequestDoc = {
    id: requestId,
    requesterId: uid,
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
    itemNotes,
    budgetMinor,
    estimatedItemsCostMinor,
    maxItemsCapMinor,
    deliveryFeeBudgetMinor,
    scheduledBy,
    paymentMethod,
    paymentStatus: 'unpaid',
    paymentProofUrl: null,
    paymentReference: null,
    paymentVerifiedBy: null,
    paymentVerifiedAtUtc: null,
    status: 'open',
    offerCount: 0,
    selectedOfferId: null,
    assignedProviderId: null,
    agreedAmountMinor: null,
    agreedFeeMinor: null,
    actualReceiptTotalMinor: null,
    referenceImageUrls,
    invoiceImageUrls: [],
    cancellationReason: null,
    disputeReason: null,
    moderationNotes: null,
    completedAtUtc: null,
    createdAt: nowIso,
    updatedAt: nowIso,
  };

  const eventDoc = createEventDoc(deps, {
    requestId,
    actorId: uid,
    actorRole: 'requester',
    type: 'request_created',
    fromStatus: null,
    toStatus: 'open',
    note: 'Worksite supply request created.',
    createdAt: nowIso,
  });

  await store.runTransaction(async (tx) => {
    await assertUserNotSuspendedOrBanned(tx, uid);
    await tx.set('work_requests', requestId, requestDoc);
    await tx.set('request_events', eventDoc.id, eventDoc);
  });

  return { requestId, request: requestDoc };
}

/**
 * Approved providers submit an offer against an `'open'` or `'offer_received'` request.
 * Prevents self-bidding and unapproved providers.
 */
export async function submitWorkOffer(
  store: DataStore,
  context: AuthContext,
  input: SubmitWorkOfferInput,
  deps?: HandlerDeps,
): Promise<{
  offerId: string;
  offer: WorkOfferDoc;
  requestStatus: WorkRequestStatus;
  offerCount: number;
}> {
  const uid = requireAuthUid(context);
  const requestId = requireNonEmptyString(input.requestId, 'requestId', 1, 128);
  const totalAmountMinor = requirePositiveInt(input.totalAmountMinor, 'totalAmountMinor');
  const serviceFeeMinor = requireNonNegativeInt(
    input.serviceFeeMinor,
    'serviceFeeMinor',
    totalAmountMinor,
  );
  const etaMinutes = requirePositiveInt(input.etaMinutes, 'etaMinutes', MAX_ETA_MINUTES);
  const notes = optionalString(input.notes, 'notes', 500);

  const nowIso = nowDate(deps).toISOString();
  const offerId = nextId('off', deps);

  return store.runTransaction(async (tx) => {
    await assertUserNotSuspendedOrBanned(tx, uid);

    const request = await tx.get<WorkRequestDoc>('work_requests', requestId);
    if (!request) {
      throw new DomainError('not-found', `Work request '${requestId}' not found.`);
    }

    if (request.requesterId === uid) {
      throw new DomainError(
        'permission-denied',
        'Requester cannot submit an offer on their own work request.',
      );
    }

    const provider = await tx.get<ProviderProfileDoc>('provider_profiles', uid);
    if (!provider || provider.approvalStatus !== 'approved') {
      throw new DomainError(
        'permission-denied',
        "Provider profile must have approvalStatus == 'approved' to submit offers.",
      );
    }

    if (request.status !== 'open' && request.status !== 'offer_received') {
      throw new DomainError(
        'failed-precondition',
        `Cannot submit offer when request status is '${request.status}'.`,
      );
    }

    const nextOfferCount = (request.offerCount ?? 0) + 1;
    const offerDoc: WorkOfferDoc = {
      id: offerId,
      requestId,
      providerId: uid,
      providerName: provider.fullName || 'Verified Provider',
      totalAmountMinor,
      serviceFeeMinor,
      etaMinutes,
      notes,
      status: 'pending',
      createdAt: nowIso,
      updatedAt: nowIso,
    };

    const eventDoc = createEventDoc(deps, {
      requestId,
      actorId: uid,
      actorRole: 'provider',
      type: 'offer_submitted',
      fromStatus: request.status,
      toStatus: 'offer_received',
      note: `Offer ${offerId} submitted (${totalAmountMinor} minor units).`,
      metadata: { offerId, totalAmountMinor, serviceFeeMinor, etaMinutes },
      createdAt: nowIso,
    });

    const notifDoc = createNotificationDoc(deps, {
      userId: request.requesterId,
      requestId,
      type: 'new_offer',
      title: 'New supply offer received',
      body: `${offerDoc.providerName} submitted an offer for '${request.title}'.`,
      createdAt: nowIso,
    });

    await tx.set('work_offers', offerId, offerDoc);
    await tx.update('work_requests', requestId, {
      status: 'offer_received',
      offerCount: nextOfferCount,
      updatedAt: nowIso,
    });
    await tx.set('request_events', eventDoc.id, eventDoc);
    await tx.set('notifications', notifDoc.id, notifDoc);

    return {
      offerId,
      offer: offerDoc,
      requestStatus: 'offer_received',
      offerCount: nextOfferCount,
    };
  });
}

/**
 * Provider atomically withdraws their own pending offer.
 * Decrements `work_requests.offerCount` and reverts `work_requests.status`
 * from `'offer_received'` back to `'open'` when 0 pending offers remain.
 */
export async function withdrawWorkOffer(
  store: DataStore,
  context: AuthContext,
  input: WithdrawWorkOfferInput,
  deps?: HandlerDeps,
): Promise<{
  requestId: string;
  offerId: string;
  offerStatus: 'withdrawn';
  requestStatus: WorkRequestStatus;
  offerCount: number;
}> {
  const uid = requireAuthUid(context);
  const requestId = requireNonEmptyString(input.requestId, 'requestId', 1, 128);
  const offerId = requireNonEmptyString(input.offerId, 'offerId', 1, 128);
  const nowIso = nowDate(deps).toISOString();

  return store.runTransaction(async (tx) => {
    await assertUserNotSuspendedOrBanned(tx, uid);

    const request = await tx.get<WorkRequestDoc>('work_requests', requestId);
    if (!request) {
      throw new DomainError('not-found', `Work request '${requestId}' not found.`);
    }

    const offer = await tx.get<WorkOfferDoc>('work_offers', offerId);
    if (!offer || offer.requestId !== requestId) {
      throw new DomainError(
        'not-found',
        `Offer '${offerId}' does not belong to request '${requestId}'.`,
      );
    }

    if (offer.providerId !== uid) {
      throw new DomainError(
        'permission-denied',
        'Only the offer owner may withdraw their offer.',
      );
    }

    if (offer.status !== 'pending') {
      throw new DomainError(
        'failed-precondition',
        `Only pending offers can be withdrawn (current: '${offer.status}').`,
      );
    }

    if (request.status !== 'open' && request.status !== 'offer_received') {
      throw new DomainError(
        'failed-precondition',
        `Cannot withdraw offer when request status is '${request.status}'.`,
      );
    }

    const allRequestOffers = await tx.query<WorkOfferDoc>('work_offers', [
      { field: 'requestId', op: '==', value: requestId },
    ]);

    const remainingPendingCount = allRequestOffers.filter(
      (o) => o.id !== offerId && o.data.status === 'pending',
    ).length;

    const nextOfferCount = Math.max(0, (request.offerCount ?? 1) - 1);
    const nextRequestStatus: WorkRequestStatus =
      request.status === 'offer_received' && remainingPendingCount === 0
        ? 'open'
        : request.status;

    const eventDoc = createEventDoc(deps, {
      requestId,
      actorId: uid,
      actorRole: 'provider',
      type: 'offer_withdrawn',
      fromStatus: request.status,
      toStatus: nextRequestStatus,
      note: `Offer ${offerId} withdrawn by provider.`,
      metadata: { offerId, remainingPendingCount },
      createdAt: nowIso,
    });

    const notifDoc = createNotificationDoc(deps, {
      userId: request.requesterId,
      requestId,
      type: 'offer_withdrawn',
      title: 'Supply offer withdrawn',
      body: `${offer.providerName} withdrew their offer for '${request.title}'.`,
      createdAt: nowIso,
    });

    // Writes strictly after all reads complete.
    await tx.update('work_offers', offerId, {
      status: 'withdrawn',
      updatedAt: nowIso,
    });
    await tx.update('work_requests', requestId, {
      status: nextRequestStatus,
      offerCount: nextOfferCount,
      updatedAt: nowIso,
    });
    await tx.set('request_events', eventDoc.id, eventDoc);
    await tx.set('notifications', notifDoc.id, notifDoc);

    return {
      requestId,
      offerId,
      offerStatus: 'withdrawn',
      requestStatus: nextRequestStatus,
      offerCount: nextOfferCount,
    };
  });
}

/**
 * Requester accepts one offer, rejects other pending offers, generates salted SHA-256
 * handover secret, and writes requester-only handover view.
 */
export async function acceptWorkOffer(
  store: DataStore,
  context: AuthContext,
  input: AcceptWorkOfferInput,
  deps?: HandlerDeps,
): Promise<{
  requestId: string;
  offerId: string;
  status: WorkRequestStatus;
  assignedProviderId: string;
  agreedAmountMinor: number;
  agreedFeeMinor: number;
  expiresAtUtc: string;
  handoverCode: string;
}> {
  const uid = requireAuthUid(context);
  const requestId = requireNonEmptyString(input.requestId, 'requestId', 1, 128);
  const offerId = requireNonEmptyString(input.offerId, 'offerId', 1, 128);

  const now = nowDate(deps);
  const nowIso = now.toISOString();
  const expiresAtUtc = new Date(now.getTime() + HANDOVER_TTL_MS).toISOString();

  return store.runTransaction(async (tx) => {
    await assertUserNotSuspendedOrBanned(tx, uid);

    const request = await tx.get<WorkRequestDoc>('work_requests', requestId);
    if (!request) {
      throw new DomainError('not-found', `Work request '${requestId}' not found.`);
    }
    if (request.requesterId !== uid) {
      throw new DomainError(
        'permission-denied',
        'Only the request owner may accept an offer.',
      );
    }
    if (request.status !== 'open' && request.status !== 'offer_received') {
      throw new DomainError(
        'failed-precondition',
        `Cannot accept offer when request status is '${request.status}'.`,
      );
    }

    const offer = await tx.get<WorkOfferDoc>('work_offers', offerId);
    if (!offer || offer.requestId !== requestId) {
      throw new DomainError(
        'not-found',
        `Offer '${offerId}' does not belong to request '${requestId}'.`,
      );
    }
    if (offer.status !== 'pending') {
      throw new DomainError(
        'failed-precondition',
        `Offer '${offerId}' is not pending (current: '${offer.status}').`,
      );
    }

    const provider = await tx.get<ProviderProfileDoc>('provider_profiles', offer.providerId);
    if (!provider || provider.approvalStatus !== 'approved') {
      throw new DomainError(
        'failed-precondition',
        'Selected provider is no longer approved.',
      );
    }

    const allRequestOffers = await tx.query<WorkOfferDoc>('work_offers', [
      { field: 'requestId', op: '==', value: requestId },
    ]);

    const handoverCode = generateHandoverCode(deps?.randomBytes);
    const codeSalt = generateHandoverSalt(deps?.randomBytes);
    const codeHash = hashHandoverCode(handoverCode, codeSalt);

    const secretDoc: WorkRequestSecretDoc = {
      requestId,
      codeHash,
      codeSalt,
      expiresAtUtc,
      attemptsRemaining: HANDOVER_MAX_ATTEMPTS,
      maxAttempts: HANDOVER_MAX_ATTEMPTS,
      usedAtUtc: null,
      createdAt: nowIso,
      updatedAt: nowIso,
    };

    const handoverViewDoc: WorkRequestHandoverViewDoc = {
      requestId,
      requesterId: request.requesterId,
      handoverCode,
      expiresAtUtc,
      createdAt: nowIso,
      updatedAt: nowIso,
    };

    const selectedEvent = createEventDoc(deps, {
      requestId,
      actorId: uid,
      actorRole: 'requester',
      type: 'offer_selected',
      fromStatus: request.status,
      toStatus: 'offer_selected',
      note: `Selected offer ${offerId} from provider ${offer.providerId}.`,
      metadata: { offerId, providerId: offer.providerId },
      createdAt: nowIso,
    });

    const acceptedEvent = createEventDoc(deps, {
      requestId,
      actorId: uid,
      actorRole: 'requester',
      type: 'offer_accepted',
      fromStatus: 'offer_selected',
      toStatus: 'accepted',
      note: 'Assigned provider confirmed and handover secret generated.',
      metadata: {
        offerId,
        providerId: offer.providerId,
        agreedAmountMinor: offer.totalAmountMinor,
        agreedFeeMinor: offer.serviceFeeMinor,
      },
      createdAt: nowIso,
    });

    const assignedNotif = createNotificationDoc(deps, {
      userId: offer.providerId,
      requestId,
      type: 'offer_accepted',
      title: 'Offer accepted',
      body: `Your offer for '${request.title}' was accepted. Proceed to fulfillment.`,
      createdAt: nowIso,
    });

    // Writes begin strictly after all reads complete.
    await tx.update('work_requests', requestId, {
      selectedOfferId: offerId,
      assignedProviderId: offer.providerId,
      agreedAmountMinor: offer.totalAmountMinor,
      agreedFeeMinor: offer.serviceFeeMinor,
      status: 'accepted',
      updatedAt: nowIso,
    });

    await tx.update('work_offers', offerId, {
      status: 'accepted',
      updatedAt: nowIso,
    });

    for (const other of allRequestOffers) {
      if (other.id !== offerId && other.data.status === 'pending') {
        await tx.update('work_offers', other.id, {
          status: 'rejected',
          updatedAt: nowIso,
        });
      }
    }

    await tx.set('work_request_secrets', requestId, secretDoc);
    await tx.set('work_request_handover_view', requestId, handoverViewDoc);
    await tx.set('request_events', selectedEvent.id, selectedEvent);
    await tx.set('request_events', acceptedEvent.id, acceptedEvent);
    await tx.set('notifications', assignedNotif.id, assignedNotif);

    return {
      requestId,
      offerId,
      status: 'accepted',
      assignedProviderId: offer.providerId,
      agreedAmountMinor: offer.totalAmountMinor,
      agreedFeeMinor: offer.serviceFeeMinor,
      expiresAtUtc,
      handoverCode,
    };
  });
}

/**
 * Transitions work_requests through fulfillment, cancellation, or dispute stages.
 * Never permits setting `'completed'` directly or tampering with paymentStatus.
 */
export async function transitionWorkRequestStatus(
  store: DataStore,
  context: AuthContext,
  input: TransitionWorkRequestStatusInput,
  deps?: HandlerDeps,
): Promise<{
  requestId: string;
  fromStatus: WorkRequestStatus;
  toStatus: WorkRequestStatus;
}> {
  const uid = requireAuthUid(context);
  const requestId = requireNonEmptyString(input.requestId, 'requestId', 1, 128);

  if (input.paymentStatus !== undefined) {
    throw new DomainError(
      'permission-denied',
      'paymentStatus cannot be modified via transitionWorkRequestStatus.',
    );
  }

  if (!isWorkRequestStatus(input.targetStatus)) {
    throw new DomainError('invalid-argument', 'Invalid targetStatus.');
  }
  const targetStatus = input.targetStatus;
  const reason = optionalString(input.reason, 'reason', 500);
  const newInvoiceUrls = validateImageUrlList(input.invoiceImageUrls, 'invoiceImageUrls');
  const actualReceiptTotalMinor = optionalNonNegativeInt(
    input.actualReceiptTotalMinor,
    'actualReceiptTotalMinor',
  );

  if (newInvoiceUrls.length > 0 && !INVOICE_ATTACHMENT_STATUSES.has(targetStatus)) {
    throw new DomainError(
      'invalid-argument',
      `invoiceImageUrls can only be attached when transitioning to picked_up, in_transit, or delivered_pending_confirmation.`,
    );
  }

  if (actualReceiptTotalMinor !== null && !INVOICE_ATTACHMENT_STATUSES.has(targetStatus)) {
    throw new DomainError(
      'invalid-argument',
      `actualReceiptTotalMinor can only be recorded when transitioning to picked_up, in_transit, or delivered_pending_confirmation.`,
    );
  }

  const nowIso = nowDate(deps).toISOString();

  return store.runTransaction(async (tx) => {
    await assertUserNotSuspendedOrBanned(tx, uid);

    const request = await tx.get<WorkRequestDoc>('work_requests', requestId);
    if (!request) {
      throw new DomainError('not-found', `Work request '${requestId}' not found.`);
    }

    const provider = await tx.get<ProviderProfileDoc>('provider_profiles', uid);
    const admin = await resolveActiveAdmin(tx, uid, MODERATION_ADMIN_ROLES);

    const isRequester = request.requesterId === uid;
    const isAssignedProvider = request.assignedProviderId === uid;
    const isApprovedProvider = provider?.approvalStatus === 'approved';
    const isActiveAdmin = admin !== null;

    const actorRole = assertWorkRequestTransition(request.status, targetStatus, {
      isRequester,
      isAssignedProvider,
      isApprovedProvider,
      isActiveAdmin,
      allowSystemCompletion: false,
    });

    const patch: Record<string, unknown> = {
      status: targetStatus,
      updatedAt: nowIso,
    };

    if (newInvoiceUrls.length > 0) {
      const merged = [...(request.invoiceImageUrls ?? [])];
      for (const url of newInvoiceUrls) {
        if (!merged.includes(url)) {
          merged.push(url);
        }
      }
      if (merged.length > MAX_IMAGES) {
        throw new DomainError(
          'invalid-argument',
          `Total invoiceImageUrls cannot exceed ${MAX_IMAGES}.`,
        );
      }
      patch.invoiceImageUrls = merged;
    }

    if (actualReceiptTotalMinor !== null) {
      patch.actualReceiptTotalMinor = actualReceiptTotalMinor;
    }

    if (targetStatus === 'cancelled' && reason) {
      patch.cancellationReason = reason;
    }
    if (targetStatus === 'disputed' && reason) {
      patch.disputeReason = reason;
    }

    const eventMetadata: Record<string, unknown> = {};
    if (newInvoiceUrls.length > 0) {
      eventMetadata.addedInvoices = newInvoiceUrls.length;
    }
    if (actualReceiptTotalMinor !== null) {
      eventMetadata.actualReceiptTotalMinor = actualReceiptTotalMinor;
    }

    const eventDoc = createEventDoc(deps, {
      requestId,
      actorId: uid,
      actorRole,
      type: 'status_changed',
      fromStatus: request.status,
      toStatus: targetStatus,
      note: reason ?? `Transitioned from '${request.status}' to '${targetStatus}'.`,
      metadata: Object.keys(eventMetadata).length > 0 ? eventMetadata : null,
      createdAt: nowIso,
    });

    const counterpartyId =
      uid === request.requesterId ? request.assignedProviderId : request.requesterId;

    await tx.update('work_requests', requestId, patch);
    await tx.set('request_events', eventDoc.id, eventDoc);

    if (counterpartyId) {
      const notifDoc = createNotificationDoc(deps, {
        userId: counterpartyId,
        requestId,
        type: 'status_update',
        title: `Request status: ${targetStatus}`,
        body: `Work request '${request.title}' moved to '${targetStatus}'.`,
        createdAt: nowIso,
      });
      await tx.set('notifications', notifDoc.id, notifDoc);
    }

    return {
      requestId,
      fromStatus: request.status,
      toStatus: targetStatus,
    };
  });
}

/**
 * Verifies the requester's 6-char handover code in constant time against the
 * salted SHA-256 secret and completes the request atomically.
 * Wrong codes persist `attemptsRemaining - 1` before rejecting with failed-precondition.
 */
export async function verifyHandoverAndComplete(
  store: DataStore,
  context: AuthContext,
  input: VerifyHandoverAndCompleteInput,
  deps?: HandlerDeps,
): Promise<{
  requestId: string;
  status: 'completed';
  completedAtUtc: string;
}> {
  const uid = requireAuthUid(context);
  const requestId = requireNonEmptyString(input.requestId, 'requestId', 1, 128);
  const code = requireNonEmptyString(input.code, 'code', 1, 32);

  const now = nowDate(deps);
  const nowIso = now.toISOString();

  const txResult = await store.runTransaction(async (tx) => {
    const request = await tx.get<WorkRequestDoc>('work_requests', requestId);
    if (!request) {
      throw new DomainError('not-found', `Work request '${requestId}' not found.`);
    }

    if (request.assignedProviderId !== uid) {
      throw new DomainError(
        'permission-denied',
        'Only the assigned provider may verify handover and complete this request.',
      );
    }

    const provider = await tx.get<ProviderProfileDoc>('provider_profiles', uid);
    if (!provider || provider.approvalStatus !== 'approved') {
      throw new DomainError(
        'permission-denied',
        'Assigned provider must remain approved to complete handover.',
      );
    }

    if (request.status !== 'delivered_pending_confirmation') {
      throw new DomainError(
        'failed-precondition',
        `Handover can only be verified when status is 'delivered_pending_confirmation' (current: '${request.status}').`,
      );
    }

    const secret = await tx.get<WorkRequestSecretDoc>('work_request_secrets', requestId);
    if (!secret) {
      throw new DomainError(
        'failed-precondition',
        'No handover verification secret exists for this request.',
      );
    }

    if (secret.usedAtUtc !== null) {
      throw new DomainError(
        'failed-precondition',
        'Handover code has already been used.',
      );
    }

    if (secret.attemptsRemaining <= 0) {
      throw new DomainError(
        'failed-precondition',
        'Handover verification attempts have been exhausted.',
      );
    }

    const expiresAtMs = Date.parse(secret.expiresAtUtc);
    if (Number.isNaN(expiresAtMs) || now.getTime() > expiresAtMs) {
      throw new DomainError('failed-precondition', 'Handover code has expired.');
    }

    const isMatch = verifyHandoverCodeHash(code, secret.codeSalt, secret.codeHash);
    if (!isMatch) {
      const nextAttempts = Math.max(0, secret.attemptsRemaining - 1);
      const failedEvent = createEventDoc(deps, {
        requestId,
        actorId: uid,
        actorRole: 'provider',
        type: 'handover_attempt_failed',
        fromStatus: request.status,
        toStatus: request.status,
        note: `Invalid handover code attempt (${nextAttempts} remaining).`,
        metadata: { attemptsRemaining: nextAttempts },
        createdAt: nowIso,
      });

      await tx.update('work_request_secrets', requestId, {
        attemptsRemaining: nextAttempts,
        updatedAt: nowIso,
      });
      await tx.set('request_events', failedEvent.id, failedEvent);

      return { matched: false as const, attemptsRemaining: nextAttempts };
    }

    assertWorkRequestTransition(request.status, 'completed', {
      isAssignedProvider: true,
      isApprovedProvider: true,
      allowSystemCompletion: true,
    });

    const completedEvent = createEventDoc(deps, {
      requestId,
      actorId: uid,
      actorRole: 'provider',
      type: 'handover_completed',
      fromStatus: 'delivered_pending_confirmation',
      toStatus: 'completed',
      note: 'Handover code verified; delivery confirmed and completed.',
      createdAt: nowIso,
    });

    const requesterNotif = createNotificationDoc(deps, {
      userId: request.requesterId,
      requestId,
      type: 'request_completed',
      title: 'Delivery confirmed',
      body: `Handover for '${request.title}' was verified and marked completed.`,
      createdAt: nowIso,
    });

    await tx.update('work_request_secrets', requestId, {
      usedAtUtc: nowIso,
      updatedAt: nowIso,
    });
    await tx.update('work_requests', requestId, {
      status: 'completed',
      completedAtUtc: nowIso,
      updatedAt: nowIso,
    });
    await tx.update('provider_profiles', uid, {
      completedTasksCount: (provider.completedTasksCount ?? 0) + 1,
      updatedAt: nowIso,
    });
    await tx.set('request_events', completedEvent.id, completedEvent);
    await tx.set('notifications', requesterNotif.id, requesterNotif);

    return { matched: true as const };
  });

  if (!txResult.matched) {
    throw new DomainError(
      'failed-precondition',
      `Invalid handover code. Attempts remaining: ${txResult.attemptsRemaining}.`,
      { attemptsRemaining: txResult.attemptsRemaining },
    );
  }

  return {
    requestId,
    status: 'completed',
    completedAtUtc: nowIso,
  };
}

/**
 * Allows requester or assigned provider on a completed request to submit one rating (1..5),
 * updating the target user's running average atomically.
 */
export async function submitRequestRating(
  store: DataStore,
  context: AuthContext,
  input: SubmitRequestRatingInput,
  deps?: HandlerDeps,
): Promise<{
  ratingId: string;
  toUserId: string;
  stars: number;
  ratingAvg: number;
  ratingCount: number;
}> {
  const uid = requireAuthUid(context);
  const requestId = requireNonEmptyString(input.requestId, 'requestId', 1, 128);
  const stars = requirePositiveInt(input.stars, 'stars', 5);
  const comment = optionalString(input.comment, 'comment', 500);
  const tags = validateRatingTags(input.tags);
  const nowIso = nowDate(deps).toISOString();

  return store.runTransaction(async (tx) => {
    await assertUserNotSuspendedOrBanned(tx, uid);

    const request = await tx.get<WorkRequestDoc>('work_requests', requestId);
    if (!request) {
      throw new DomainError('not-found', `Work request '${requestId}' not found.`);
    }
    if (request.status !== 'completed') {
      throw new DomainError(
        'failed-precondition',
        'Ratings can only be submitted after a request is completed.',
      );
    }

    const isRequester = request.requesterId === uid;
    const isProvider = request.assignedProviderId === uid;
    if (!isRequester && !isProvider) {
      throw new DomainError(
        'permission-denied',
        'Only request participants may submit ratings.',
      );
    }

    const toUserId = isRequester ? request.assignedProviderId : request.requesterId;
    if (!toUserId) {
      throw new DomainError('failed-precondition', 'Target user is missing for rating.');
    }

    const ratingId = `${requestId}_${uid}`;
    const existingRating = await tx.get<RatingDoc>('ratings', ratingId);
    if (existingRating) {
      throw new DomainError(
        'already-exists',
        'You have already submitted a rating for this request.',
      );
    }

    const providerTarget = isRequester
      ? await tx.get<ProviderProfileDoc>('provider_profiles', toUserId)
      : null;
    const businessTarget = !isRequester
      ? await tx.get<BusinessProfileDoc>('business_profiles', toUserId)
      : null;

    const targetCollection = isRequester ? 'provider_profiles' : 'business_profiles';
    const currentProfile = isRequester ? providerTarget : businessTarget;

    const prevCount =
      typeof currentProfile?.ratingCount === 'number' ? currentProfile.ratingCount : 0;
    const prevAvg =
      typeof currentProfile?.ratingAvg === 'number' ? currentProfile.ratingAvg : 0;

    const nextCount = prevCount + 1;
    const nextAvg = Number((((prevAvg * prevCount) + stars) / nextCount).toFixed(2));

    const ratingDoc: RatingDoc = {
      id: ratingId,
      requestId,
      fromUserId: uid,
      toUserId,
      fromRole: isRequester ? 'requester' : 'provider',
      stars,
      comment,
      tags,
      createdAt: nowIso,
    };

    await tx.set('ratings', ratingId, ratingDoc);

    if (currentProfile) {
      await tx.update(targetCollection, toUserId, {
        ratingAvg: nextAvg,
        ratingCount: nextCount,
        updatedAt: nowIso,
      });
    } else if (!isRequester) {
      const createdBusiness: BusinessProfileDoc = {
        id: toUserId,
        userId: toUserId,
        ratingAvg: nextAvg,
        ratingCount: nextCount,
        createdAt: nowIso,
        updatedAt: nowIso,
      };
      await tx.set('business_profiles', toUserId, createdBusiness);
    } else {
      throw new DomainError(
        'not-found',
        `Provider profile '${toUserId}' not found for rating update.`,
      );
    }

    return {
      ratingId,
      toUserId,
      stars,
      ratingAvg: nextAvg,
      ratingCount: nextCount,
    };
  });
}

/**
 * Enforces manual payment settlement state transitions and strict immutability
 * once paymentStatus reaches `'verified_settled'`.
 */
export async function recordPaymentStatus(
  store: DataStore,
  context: AuthContext,
  input: RecordPaymentStatusInput,
  deps?: HandlerDeps,
): Promise<{
  requestId: string;
  paymentStatus: WorkRequestDoc['paymentStatus'];
}> {
  const uid = requireAuthUid(context);
  const requestId = requireNonEmptyString(input.requestId, 'requestId', 1, 128);
  if (!isPaymentSettlementStatus(input.targetPaymentStatus)) {
    throw new DomainError('invalid-argument', 'Invalid targetPaymentStatus.');
  }
  const targetPaymentStatus = input.targetPaymentStatus;
  const paymentProofUrl = optionalString(input.paymentProofUrl, 'paymentProofUrl', 1000);
  if (paymentProofUrl !== null && !isSafeMediaUrl(paymentProofUrl)) {
    throw new DomainError('invalid-argument', 'Invalid paymentProofUrl.');
  }
  const paymentReference = optionalString(
    input.referenceNumber ?? input.paymentReference,
    'referenceNumber',
    128,
  );

  const nowIso = nowDate(deps).toISOString();

  return store.runTransaction(async (tx) => {
    await assertUserNotSuspendedOrBanned(tx, uid);

    const request = await tx.get<WorkRequestDoc>('work_requests', requestId);
    if (!request) {
      throw new DomainError('not-found', `Work request '${requestId}' not found.`);
    }

    const admin = await resolveActiveAdmin(tx, uid, MODERATION_ADMIN_ROLES);
    const actorRole = assertPaymentStatusTransition(
      request.paymentStatus,
      targetPaymentStatus,
      {
        isRequester: request.requesterId === uid,
        isAssignedProvider: request.assignedProviderId === uid,
        isActiveAdmin: admin !== null,
        paymentMethod: request.paymentMethod,
      },
    );

    if (targetPaymentStatus === 'transfer_proof_submitted' && !paymentProofUrl) {
      throw new DomainError(
        'invalid-argument',
        'paymentProofUrl is required when submitting transfer proof.',
      );
    }

    const patch: Record<string, unknown> = {
      paymentStatus: targetPaymentStatus,
      updatedAt: nowIso,
    };

    if (paymentProofUrl) {
      patch.paymentProofUrl = paymentProofUrl;
    }
    if (paymentReference) {
      patch.paymentReference = paymentReference;
    }
    if (targetPaymentStatus === 'verified_settled') {
      patch.paymentVerifiedBy = uid;
      patch.paymentVerifiedAtUtc = nowIso;
    }

    const eventDoc = createEventDoc(deps, {
      requestId,
      actorId: uid,
      actorRole,
      type: 'payment_status_changed',
      fromStatus: request.status,
      toStatus: request.status,
      note: `Payment status updated from '${request.paymentStatus}' to '${targetPaymentStatus}'.`,
      metadata: {
        previousPaymentStatus: request.paymentStatus,
        newPaymentStatus: targetPaymentStatus,
        ...(paymentReference ? { paymentReference } : {}),
      },
      createdAt: nowIso,
    });

    await tx.update('work_requests', requestId, patch);
    await tx.set('request_events', eventDoc.id, eventDoc);

    if (admin && targetPaymentStatus === 'verified_settled') {
      const auditDoc: AdminAuditLogDoc = {
        id: nextId('aud', deps),
        adminUid: uid,
        adminRole: admin.role,
        action: 'verify_payment_settled',
        targetCollection: 'work_requests',
        targetEntityId: requestId,
        previousState: { paymentStatus: request.paymentStatus },
        newState: { paymentStatus: 'verified_settled' },
        reason: null,
        createdAt: nowIso,
      };
      await tx.set('admin_audit_logs', auditDoc.id, auditDoc);
    }

    return {
      requestId,
      paymentStatus: targetPaymentStatus,
    };
  });
}

/**
 * Active admin reviews a provider application/status and appends an immutable audit log.
 */
export async function adminReviewProvider(
  store: DataStore,
  context: AuthContext,
  input: AdminReviewProviderInput,
  deps?: HandlerDeps,
): Promise<{
  providerId: string;
  approvalStatus: ProviderApprovalStatus;
  auditLogId: string;
}> {
  const uid = requireAuthUid(context);
  const providerId = requireNonEmptyString(input.providerId, 'providerId', 1, 128);

  if (
    typeof input.decision !== 'string' ||
    !(PROVIDER_APPROVAL_STATUSES as readonly string[]).includes(input.decision)
  ) {
    throw new DomainError(
      'invalid-argument',
      "Invalid 'decision'. Allowed: pending, approved, rejected, suspended.",
    );
  }
  const decision = input.decision as ProviderApprovalStatus;
  const reason = optionalString(input.reason, 'reason', 500);

  if ((decision === 'rejected' || decision === 'suspended') && !reason) {
    throw new DomainError(
      'invalid-argument',
      `A non-empty 'reason' is required when setting provider status to '${decision}'.`,
    );
  }

  const nowIso = nowDate(deps).toISOString();
  const auditLogId = nextId('aud', deps);

  return store.runTransaction(async (tx) => {
    const admin = await resolveActiveAdmin(tx, uid, PROVIDER_REVIEW_ADMIN_ROLES);
    if (!admin) {
      throw new DomainError(
        'permission-denied',
        'Active authorized admin_staff record is required.',
      );
    }

    const profile = await tx.get<ProviderProfileDoc>('provider_profiles', providerId);
    const verification = await tx.get<ProviderVerificationDoc>(
      'provider_verifications',
      providerId,
    );
    const userDoc = await tx.get<Record<string, unknown>>('users', providerId);

    if (!profile && !verification) {
      throw new DomainError(
        'not-found',
        `Provider profile or verification '${providerId}' not found.`,
      );
    }

    const previousStatus = profile?.approvalStatus ?? verification?.status ?? null;
    const isApproved = decision === 'approved';

    if (profile) {
      await tx.update('provider_profiles', providerId, {
        approvalStatus: decision,
        reviewedBy: uid,
        reviewedAtUtc: nowIso,
        rejectionReason: decision === 'rejected' || decision === 'suspended' ? reason : null,
        updatedAt: nowIso,
      });
    } else {
      const createdProfile: ProviderProfileDoc = {
        id: providerId,
        userId: providerId,
        fullName: verification?.fullName ?? 'Provider',
        approvalStatus: decision,
        completedTasksCount: 0,
        ratingAvg: 0,
        ratingCount: 0,
        reviewedBy: uid,
        reviewedAtUtc: nowIso,
        rejectionReason: decision === 'rejected' || decision === 'suspended' ? reason : null,
        createdAt: nowIso,
        updatedAt: nowIso,
      };
      await tx.set('provider_profiles', providerId, createdProfile);
    }

    if (verification) {
      const verificationStatus = decision === 'suspended' ? 'rejected' : decision;
      await tx.update('provider_verifications', providerId, {
        status: verificationStatus,
        reviewedBy: uid,
        reviewedAtUtc: nowIso,
        rejectionReason: decision === 'rejected' || decision === 'suspended' ? reason : null,
        updatedAt: nowIso,
      });
    }

    if (userDoc) {
      const nextIdVerificationStatus = isApproved
        ? 'verified'
        : decision === 'pending'
          ? 'underReview'
          : 'rejected';
      await tx.update('users', providerId, {
        isVerified: isApproved,
        idVerificationStatus: nextIdVerificationStatus,
        idRejectionReason:
          decision === 'rejected' || decision === 'suspended' ? reason : null,
        updatedAt: nowIso,
      });
    }

    const auditDoc: AdminAuditLogDoc = {
      id: auditLogId,
      adminUid: uid,
      adminRole: admin.role,
      action: 'provider_review',
      targetCollection: 'provider_profiles',
      targetEntityId: providerId,
      previousState: { approvalStatus: previousStatus },
      newState: { approvalStatus: decision },
      reason,
      createdAt: nowIso,
    };

    const titleAr = isApproved
      ? 'تم اعتماد حسابك كمزود توريد في مشوار!'
      : decision === 'suspended'
        ? 'تم تعليق حساب مزود التوريد'
        : decision === 'rejected'
          ? 'تحديث بخصوص طلب اعتماد المزوّد'
          : 'طلب اعتماد المزوّد قيد المراجعة';
    const titleEn = isApproved
      ? 'Your MASHWAR Provider KYC is approved!'
      : decision === 'suspended'
        ? 'Provider Account Suspended'
        : decision === 'rejected'
          ? 'Provider KYC Review Update'
          : 'Provider Application Under Review';
    const bodyAr = isApproved
      ? 'يمكنك الآن تقديم عروضك وتنفيذ طلبات التوريد الميداني عبر قطر.'
      : reason
        ? `السبب: ${reason}`
        : 'يرجى مراجعة بيانات البطاقة القطرية وإعادة التقديم.';
    const bodyEn = isApproved
      ? 'You can now submit offers and fulfill worksite supply orders across Qatar.'
      : reason
        ? `Your provider review status is '${decision}': ${reason}`
        : `Your provider review status is now '${decision}'.`;

    const notifDoc = createNotificationDoc(deps, {
      userId: providerId,
      requestId: null,
      type: 'provider_review',
      category: 'provider_kyc',
      targetRoute: '/worksite/provider/register',
      title: titleAr,
      titleAr,
      titleEn,
      body: bodyAr,
      bodyAr,
      bodyEn,
      createdAt: nowIso,
    });

    await tx.set('admin_audit_logs', auditLogId, auditDoc);
    await tx.set('notifications', notifDoc.id, notifDoc);

    return {
      providerId,
      approvalStatus: decision,
      auditLogId,
    };
  });
}

/**
 * Active admin moderates a work request (cancel, flag dispute, resolve dispute,
 * or verify manual bank transfer settlement) and appends an immutable audit log.
 */
export async function adminModerateWorkRequest(
  store: DataStore,
  context: AuthContext,
  input: AdminModerateWorkRequestInput,
  deps?: HandlerDeps,
): Promise<{
  requestId: string;
  status: WorkRequestStatus;
  paymentStatus: WorkRequestDoc['paymentStatus'];
  auditLogId: string;
}> {
  const uid = requireAuthUid(context);
  const requestId = requireNonEmptyString(input.requestId, 'requestId', 1, 128);
  const action = requireNonEmptyString(input.action, 'action', 1, 64);
  const reason = optionalString(input.reason, 'reason', 500);
  const nowIso = nowDate(deps).toISOString();
  const auditLogId = nextId('aud', deps);

  return store.runTransaction(async (tx) => {
    const admin = await resolveActiveAdmin(tx, uid, MODERATION_ADMIN_ROLES);
    if (!admin) {
      throw new DomainError(
        'permission-denied',
        'Active authorized admin_staff record is required.',
      );
    }

    const request = await tx.get<WorkRequestDoc>('work_requests', requestId);
    if (!request) {
      throw new DomainError('not-found', `Work request '${requestId}' not found.`);
    }

    let nextStatus = request.status;
    let nextPaymentStatus = request.paymentStatus;
    const patch: Record<string, unknown> = { updatedAt: nowIso };

    if (action === 'cancel') {
      assertWorkRequestTransition(request.status, 'cancelled', { isActiveAdmin: true });
      nextStatus = 'cancelled';
      patch.status = 'cancelled';
      if (reason) patch.cancellationReason = reason;
    } else if (action === 'flag_dispute') {
      assertWorkRequestTransition(request.status, 'disputed', { isActiveAdmin: true });
      nextStatus = 'disputed';
      patch.status = 'disputed';
      if (reason) patch.disputeReason = reason;
    } else if (action === 'resolve_dispute') {
      if (request.status !== 'disputed') {
        throw new DomainError(
          'failed-precondition',
          "Can only resolve a dispute when request status is 'disputed'.",
        );
      }
      if (!isWorkRequestStatus(input.targetStatus)) {
        throw new DomainError('invalid-argument', 'Valid targetStatus is required to resolve dispute.');
      }
      if (
        input.targetStatus !== 'cancelled' &&
        input.targetStatus !== 'in_progress' &&
        input.targetStatus !== 'delivered_pending_confirmation' &&
        input.targetStatus !== 'completed'
      ) {
        throw new DomainError(
          'invalid-argument',
          "Dispute resolution targetStatus must be 'cancelled', 'in_progress', 'delivered_pending_confirmation', or 'completed'.",
        );
      }
      nextStatus = input.targetStatus;
      patch.status = input.targetStatus;
      if (input.targetStatus === 'completed') {
        patch.completedAtUtc = nowIso;
      }
      if (reason) patch.moderationNotes = reason;
    } else if (action === 'verify_payment_settled') {
      assertPaymentStatusTransition(request.paymentStatus, 'verified_settled', {
        isActiveAdmin: true,
        paymentMethod: request.paymentMethod,
      });
      nextPaymentStatus = 'verified_settled';
      patch.paymentStatus = 'verified_settled';
      patch.paymentVerifiedBy = uid;
      patch.paymentVerifiedAtUtc = nowIso;
    } else {
      throw new DomainError('invalid-argument', `Unsupported moderation action '${action}'.`);
    }

    const eventDoc = createEventDoc(deps, {
      requestId,
      actorId: uid,
      actorRole: 'admin',
      type: `admin_${action}`,
      fromStatus: request.status,
      toStatus: nextStatus,
      note: reason ?? `Admin moderation action '${action}'.`,
      metadata: {
        action,
        previousPaymentStatus: request.paymentStatus,
        newPaymentStatus: nextPaymentStatus,
      },
      createdAt: nowIso,
    });

    const auditDoc: AdminAuditLogDoc = {
      id: auditLogId,
      adminUid: uid,
      adminRole: admin.role,
      action: `moderate_${action}`,
      targetCollection: 'work_requests',
      targetEntityId: requestId,
      previousState: {
        status: request.status,
        paymentStatus: request.paymentStatus,
      },
      newState: {
        status: nextStatus,
        paymentStatus: nextPaymentStatus,
      },
      reason,
      createdAt: nowIso,
    };

    await tx.update('work_requests', requestId, patch);
    await tx.set('request_events', eventDoc.id, eventDoc);
    await tx.set('admin_audit_logs', auditLogId, auditDoc);

    return {
      requestId,
      status: nextStatus,
      paymentStatus: nextPaymentStatus,
      auditLogId,
    };
  });
}

async function deleteDocFromStore(
  store: DataStore,
  collection: string,
  id: string,
  deps?: HandlerDeps,
): Promise<void> {
  if (deps?.deleteDoc) {
    await deps.deleteDoc(collection, id);
    return;
  }

  const candidate = store as unknown as {
    delete?: (col: string, docId: string) => Promise<void>;
    db?: {
      collection: (col: string) => {
        doc: (docId: string) => { delete: () => Promise<unknown> };
      };
    };
    collections?: Map<string, Map<string, unknown>>;
  };

  if (typeof candidate.delete === 'function') {
    await candidate.delete(collection, id);
    return;
  }

  if (candidate.db && typeof candidate.db.collection === 'function') {
    await candidate.db.collection(collection).doc(id).delete();
    return;
  }

  if (candidate.collections instanceof Map) {
    candidate.collections.get(collection)?.delete(id);
    return;
  }

  throw new DomainError(
    'failed-precondition',
    `DataStore does not support document deletion for '${collection}/${id}'.`,
  );
}

/**
 * Self-service account deletion compliant with Qatar Personal Data Privacy Law No. 13 of 2016:
 * - Requires authenticated caller (`context.uid`).
 * - Rejects with `failed-precondition` if caller has any active `work_requests`
 *   (`accepted`, `in_progress`, `picked_up`, `in_transit`, `delivered_pending_confirmation`, or `disputed`)
 *   either as requester or assigned provider.
 * - Cancels any open/unassigned requests owned by the user (`open`, `offer_received`, `offer_selected`).
 * - Removes the identity documents (user profile, provider/business profiles, provider and
 *   driver verifications, `users/{uid}/private/*`) inside the same transaction that writes the
 *   compliance audit entry, so the audit trail can never claim a deletion that did not happen.
 * - Purges the records that belong to the user alone (notifications, work offers, route alerts,
 *   ratings they wrote) and the Storage prefixes holding their KYC and avatar files.
 * - Writes a completion audit entry with the exact counts, then deletes the Firebase Auth account.
 * - Idempotent: a retry after a partial failure finishes the remaining purge.
 */

/** Firestore allows 500 writes per transaction; leave headroom for the audit entry. */
const MAX_ACCOUNT_DELETION_TX_WRITES = 400;

/** Collections keyed by the user's own id: deleted inside the transaction. */
const IDENTITY_COLLECTIONS = [
  'users',
  'provider_profiles',
  'provider_verifications',
  'business_profiles',
  'driver_verifications',
] as const;

/** Collections that hold the user's own records under an owner field: purged after commit. */
const OWNED_RECORD_COLLECTIONS: ReadonlyArray<{ collection: string; ownerField: string }> = [
  { collection: 'notifications', ownerField: 'userId' },
  { collection: 'work_offers', ownerField: 'providerId' },
  { collection: 'route_alerts', ownerField: 'userId' },
  { collection: 'ratings', ownerField: 'fromUserId' },
];

/** Storage prefixes that hold only this user's uploads. */
function accountStoragePrefixes(uid: string): string[] {
  return [
    `users/${uid}/`,
    `provider_verifications/${uid}/`,
    `driver_verifications/${uid}/`,
    `disputes/${uid}/`,
  ];
}

export async function deleteUserAccount(
  store: DataStore,
  context: AuthContext,
  input: DeleteUserAccountInput = {},
  deps?: HandlerDeps,
): Promise<{
  uid: string;
  deletedCollections: string[];
  cancelledOpenRequestIds: string[];
  auditLogId: string;
  authUserDeleted: boolean;
  deletedAtUtc: string;
  purgedRecords: Record<string, number>;
  storageFilesDeleted: number;
  storagePurgeError: string | null;
}> {
  const uid = requireAuthUid(context);
  const reason = optionalString(input?.reason, 'reason', 500);
  const nowIso = nowDate(deps).toISOString();
  const auditLogId = nextId('aud', deps);

  const txOutcome = await store.runTransaction(async (tx) => {
    // ---- reads (Firestore requires every read before the first write) ----
    const requesterRequests = await tx.query<WorkRequestDoc>('work_requests', [
      { field: 'requesterId', op: '==', value: uid },
    ]);
    const providerRequests = await tx.query<WorkRequestDoc>('work_requests', [
      { field: 'assignedProviderId', op: '==', value: uid },
    ]);

    const seenIds = new Set<string>();
    const activeBlockingIds: string[] = [];
    const activeBlockingStatuses: string[] = [];
    const openOwnedRequests: WorkRequestDoc[] = [];

    for (const match of [...requesterRequests, ...providerRequests]) {
      if (seenIds.has(match.id)) continue;
      seenIds.add(match.id);
      const req = match.data;
      if (ACTIVE_ACCOUNT_DELETION_BLOCKING_STATUSES.has(req.status)) {
        activeBlockingIds.push(match.id);
        activeBlockingStatuses.push(req.status);
      } else if (
        req.requesterId === uid &&
        (req.status === 'open' ||
          req.status === 'offer_received' ||
          req.status === 'offer_selected')
      ) {
        openOwnedRequests.push(req);
      }
    }

    if (activeBlockingIds.length > 0) {
      throw new DomainError(
        'failed-precondition',
        `Cannot delete account while ${activeBlockingIds.length} active worksite request(s) exist (${activeBlockingStatuses.join(', ')}). Complete or resolve active requests first.`,
        {
          activeRequestIds: activeBlockingIds,
          activeBlockingStatuses,
        },
      );
    }

    const userDoc = await tx.get<Record<string, unknown>>('users', uid);
    const providerProfile = await tx.get<ProviderProfileDoc>('provider_profiles', uid);
    const providerVerification = await tx.get<ProviderVerificationDoc>(
      'provider_verifications',
      uid,
    );
    const businessProfile = await tx.get<BusinessProfileDoc>('business_profiles', uid);
    const driverVerification = await tx.get<Record<string, unknown>>(
      'driver_verifications',
      uid,
    );
    const privateDocs = await tx.query<Record<string, unknown>>(
      `users/${uid}/private`,
      [],
    );
    const adminStaff = await resolveActiveAdmin(tx, uid, MODERATION_ADMIN_ROLES);

    const presentIdentityCollections = new Set<string>();
    if (userDoc) presentIdentityCollections.add('users');
    if (providerProfile) presentIdentityCollections.add('provider_profiles');
    if (providerVerification) presentIdentityCollections.add('provider_verifications');
    if (businessProfile) presentIdentityCollections.add('business_profiles');
    if (driverVerification) presentIdentityCollections.add('driver_verifications');

    // Budget the writes: each cancel is two writes (request + event), plus one audit entry.
    const reservedWrites = openOwnedRequests.length * 2 + 1;
    let remainingBudget = MAX_ACCOUNT_DELETION_TX_WRITES - reservedWrites;
    if (remainingBudget < 1) {
      throw new DomainError(
        'failed-precondition',
        'Too many open requests to delete the account in one step. Close or cancel them first.',
      );
    }

    const identityDeletions: Array<{ collection: string; id: string }> = [];
    for (const collection of IDENTITY_COLLECTIONS) {
      if (!presentIdentityCollections.has(collection)) continue;
      if (remainingBudget <= 0) break;
      identityDeletions.push({ collection, id: uid });
      remainingBudget -= 1;
    }
    const deferredPrivateDocIds: string[] = [];
    for (const doc of privateDocs) {
      if (remainingBudget <= 0) {
        deferredPrivateDocIds.push(doc.id);
        continue;
      }
      identityDeletions.push({ collection: `users/${uid}/private`, id: doc.id });
      remainingBudget -= 1;
    }

    // ---- writes ----
    const cancelledOpenIds: string[] = [];
    for (const openReq of openOwnedRequests) {
      cancelledOpenIds.push(openReq.id);
      await tx.update('work_requests', openReq.id, {
        status: 'cancelled',
        cancellationReason: 'Account deleted by requester.',
        updatedAt: nowIso,
      });
      const cancelEvt = createEventDoc(deps, {
        requestId: openReq.id,
        actorId: uid,
        actorRole: 'requester',
        type: 'account_deleted_cancel',
        fromStatus: openReq.status,
        toStatus: 'cancelled',
        note: 'Open request cancelled automatically upon requester account deletion.',
        createdAt: nowIso,
      });
      await tx.set('request_events', cancelEvt.id, cancelEvt);
    }

    // Record the deletion first: the rules consult this tombstone in isActiveUser(), so a
    // session that outlives the profile document cannot keep writing.
    await tx.set('deleted_accounts', uid, {
      id: uid,
      deletedAtUtc: nowIso,
      deletedBy: 'self_service_user',
      auditLogId,
      reason: reason ?? 'User requested permanent account deletion.',
    });

    for (const target of identityDeletions) {
      await tx.delete(target.collection, target.id);
    }

    const auditDoc: AdminAuditLogDoc = {
      id: auditLogId,
      adminUid: uid,
      adminRole: adminStaff?.role ?? 'compliance',
      action: 'delete_user_account',
      targetCollection: 'users',
      targetEntityId: uid,
      previousState: {
        existedInCollections: [...presentIdentityCollections],
        openRequestsCount: openOwnedRequests.length,
        privateDocumentsCount: privateDocs.length,
      },
      newState: {
        deleted: true,
        phase: 'identity_removed',
        actorType: 'self_service_user',
        deletedCollections: [...presentIdentityCollections],
        deletedPrivateDocumentIds: identityDeletions
          .filter((d) => d.collection === `users/${uid}/private`)
          .map((d) => d.id),
        cancelledOpenRequestIds: cancelledOpenIds,
        deferredPrivateDocumentIds: deferredPrivateDocIds,
      },
      reason: reason ?? 'User requested permanent account deletion.',
      createdAt: nowIso,
    };

    await tx.set('admin_audit_logs', auditLogId, auditDoc);

    return {
      existedCollections: [...presentIdentityCollections],
      cancelledOpenIds,
      deferredPrivateDocIds,
    };
  });

  // ---- purge the records that belong to the user alone ----
  // These run after the identity documents are gone. Each step is idempotent, so a retry
  // after a partial failure finishes the rest; the completion entry below records what landed.
  const purgedRecords: Record<string, number> = {};
  for (const { collection, ownerField } of OWNED_RECORD_COLLECTIONS) {
    const matches = await listDocsByField(store, collection, ownerField, uid);
    for (const match of matches) {
      await deleteDocFromStore(store, collection, match.id, deps);
    }
    purgedRecords[collection] = matches.length;
  }

  for (const docId of txOutcome.deferredPrivateDocIds) {
    await deleteDocFromStore(store, `users/${uid}/private`, docId, deps);
    purgedRecords['users_private'] = (purgedRecords['users_private'] ?? 0) + 1;
  }

  let storageFilesDeleted = 0;
  let storagePurgeError: string | null = null;
  if (deps?.purgeStoragePrefix) {
    try {
      storageFilesDeleted = await deps.purgeStoragePrefix(accountStoragePrefixes(uid));
    } catch (err) {
      storagePurgeError = err instanceof Error ? err.message : String(err);
    }
  }

  const completionLogId = nextId('aud', deps);
  const completionDoc: AdminAuditLogDoc = {
    id: completionLogId,
    adminUid: uid,
    adminRole: 'compliance',
    action: 'delete_user_account_completed',
    targetCollection: 'users',
    targetEntityId: uid,
    previousState: {
      auditLogId,
      deletedCollections: txOutcome.existedCollections,
    },
    newState: {
      purgedRecords,
      storageFilesDeleted,
      storagePurgeError,
      cancelledOpenRequestIds: txOutcome.cancelledOpenIds,
    },
    reason: reason ?? 'User requested permanent account deletion.',
    createdAt: nowDate(deps).toISOString(),
  };
  await store.runTransaction(async (tx) => {
    await tx.set('admin_audit_logs', completionDoc.id, completionDoc);
  });

  let authUserDeleted = false;
  if (deps?.deleteAuthUser) {
    await deps.deleteAuthUser(uid);
    authUserDeleted = true;
  }

  return {
    uid,
    deletedCollections: txOutcome.existedCollections,
    cancelledOpenRequestIds: txOutcome.cancelledOpenIds,
    auditLogId,
    authUserDeleted,
    deletedAtUtc: nowIso,
    purgedRecords,
    storageFilesDeleted,
    storagePurgeError,
  };
}

/** Reads a collection filtered by one equality field, for post-commit purges. */
async function listDocsByField(
  store: DataStore,
  collection: string,
  field: string,
  value: unknown,
): Promise<Array<{ id: string; data: Record<string, unknown> }>> {
  let collected: Array<{ id: string; data: Record<string, unknown> }> = [];
  await store.runTransaction(async (tx) => {
    const matches = await tx.query<Record<string, unknown>>(collection, [
      { field, op: '==', value },
    ]);
    collected = matches.map((m) => ({ id: m.id, data: m.data }));
    return null;
  });
  return collected;
}

function timingSafeEqualNormalized(a: string, b: string): boolean {
  const left = Buffer.from(a.trim().toUpperCase(), 'utf8');
  const right = Buffer.from(b.trim().toUpperCase(), 'utf8');
  if (left.length === 0 || left.length !== right.length) {
    return false;
  }
  return crypto.timingSafeEqual(left, right);
}

/**
 * QA-SEC-08: Admin-only user account status management (`active` | `suspended` | `banned`).
 * - Verifies caller has an active `admin_staff` record with role in
 *   `superAdmin`, `admin`, or `supportAdmin`.
 * - Atomically updates `users/{targetUid}.accountStatus` + `suspensionReason`
 *   and records an immutable `admin_audit_logs` entry.
 * - Calls Firebase Auth Admin SDK `updateUser(uid, { disabled: status !== 'active' })`
 *   and `revokeRefreshTokens(uid)` when suspending or banning.
 */
export async function setUserAccountStatus(
  store: DataStore,
  context: AuthContext,
  input: SetUserAccountStatusInput,
  deps?: HandlerDeps,
): Promise<{
  targetUid: string;
  previousStatus: string;
  accountStatus: UserAccountStatus;
  authDisabled: boolean;
  refreshTokensRevoked: boolean;
  auditLogId: string;
  updatedAtUtc: string;
}> {
  const adminUid = requireAuthUid(context);
  const rawTargetUid = input.targetUid ?? input.uid ?? input.userId;
  const targetUid = requireNonEmptyString(rawTargetUid, 'targetUid', 1, 128);

  const rawStatus = input.status ?? input.accountStatus;
  if (
    typeof rawStatus !== 'string' ||
    !(USER_ACCOUNT_STATUSES as readonly string[]).includes(rawStatus)
  ) {
    throw new DomainError(
      'invalid-argument',
      "Invalid 'status'. Allowed: 'active', 'suspended', 'banned'.",
    );
  }
  const status = rawStatus as UserAccountStatus;
  const reason = optionalString(input.reason, 'reason', 500);

  if (targetUid === adminUid && status !== 'active') {
    throw new DomainError(
      'failed-precondition',
      'Administrators cannot suspend or ban their own account.',
    );
  }

  const nowIso = nowDate(deps).toISOString();
  const auditLogId = nextId('aud', deps);

  const txOutcome = await store.runTransaction(async (tx) => {
    const admin = await resolveActiveAdmin(tx, adminUid, ACCOUNT_STATUS_ADMIN_ROLES);
    if (!admin) {
      throw new DomainError(
        'permission-denied',
        "Active admin staff with role 'superAdmin', 'admin', or 'supportAdmin' is required.",
      );
    }

    const userDoc = await tx.get<Record<string, unknown>>('users', targetUid);
    if (!userDoc) {
      throw new DomainError('not-found', `User '${targetUid}' not found.`);
    }

    const previousStatus =
      typeof userDoc.accountStatus === 'string' && userDoc.accountStatus.trim().length > 0
        ? userDoc.accountStatus.trim()
        : 'active';

    const patch: Record<string, unknown> = {
      accountStatus: status,
      suspensionReason: status === 'active' ? null : reason,
      updatedAt: nowIso,
    };

    const auditDoc: AdminAuditLogDoc = {
      id: auditLogId,
      adminUid,
      adminRole: admin.role,
      action: 'set_user_account_status',
      targetCollection: 'users',
      targetEntityId: targetUid,
      previousState: {
        accountStatus: previousStatus,
        suspensionReason: userDoc.suspensionReason ?? null,
      },
      newState: {
        accountStatus: status,
        suspensionReason: status === 'active' ? null : reason,
        authDisabled: status !== 'active',
        refreshTokensRevoked: status !== 'active',
      },
      reason,
      createdAt: nowIso,
    };

    await tx.update('users', targetUid, patch);
    await tx.set('admin_audit_logs', auditLogId, auditDoc);

    return { previousStatus };
  });

  const shouldDisable = status !== 'active';
  if (deps?.updateAuthUser) {
    await deps.updateAuthUser(targetUid, { disabled: shouldDisable });
  }

  let refreshTokensRevoked = false;
  if (shouldDisable && deps?.revokeAuthRefreshTokens) {
    await deps.revokeAuthRefreshTokens(targetUid);
    refreshTokensRevoked = true;
  }

  return {
    targetUid,
    previousStatus: txOutcome.previousStatus,
    accountStatus: status,
    authDisabled: shouldDisable,
    refreshTokensRevoked,
    auditLogId,
    updatedAtUtc: nowIso,
  };
}

/**
 * QA-SEC-01: Server-side parcel OTP verification and atomic status transition.
 * - Verifies `pickupOtp` (`accepted` -> `handedOver`) or `deliveryOtp`
 *   (`handedOver` | `inTransit` -> `delivered`) against `parcel_secrets/{parcelId}`,
 *   falling back to `parcels/{parcelId}` for legacy documents.
 * - Supports both salted SHA-256 hashes (`pickupOtpHash`/`pickupOtpSalt`,
 *   `deliveryOtpHash`/`deliveryOtpSalt`) and constant-time plaintext comparison.
 * - Tracks failed verification attempts in `parcel_secrets/{parcelId}` to prevent brute force
 *   and syncs `parcel_tracking_public/{trackingToken}` when present.
 */
export async function verifyParcelOtp(
  store: DataStore,
  context: AuthContext,
  input: VerifyParcelOtpInput,
  deps?: HandlerDeps,
): Promise<{
  parcelId: string;
  otpType: ParcelOtpType;
  previousStatus: string;
  status: 'handedOver' | 'delivered';
  secretSource: 'parcel_secrets' | 'parcels_legacy';
  verifiedAtUtc: string;
}> {
  const uid = requireAuthUid(context);
  const parcelId = requireNonEmptyString(input.parcelId, 'parcelId', 1, 128);
  const otp = requireNonEmptyString(input.otp ?? input.code, 'otp', 4, 8);

  const rawOtpType = input.otpType ?? input.stage ?? input.type;
  if (
    typeof rawOtpType !== 'string' ||
    !(PARCEL_OTP_TYPES as readonly string[]).includes(rawOtpType)
  ) {
    throw new DomainError(
      'invalid-argument',
      "Invalid 'otpType'. Allowed: 'pickup', 'delivery'.",
    );
  }
  const otpType = rawOtpType as ParcelOtpType;

  const now = nowDate(deps);
  const nowIso = now.toISOString();

  const txResult = await store.runTransaction(async (tx) => {
    await assertUserNotSuspendedOrBanned(tx, uid);

    const parcel = await tx.get<ParcelDoc>('parcels', parcelId);
    if (!parcel) {
      throw new DomainError('not-found', `Parcel '${parcelId}' not found.`);
    }

    if (parcel.driverId !== uid) {
      throw new DomainError(
        'permission-denied',
        'Only the assigned carrier may verify parcel OTP.',
      );
    }

    const expectedTargetStatus: 'handedOver' | 'delivered' =
      otpType === 'pickup' ? 'handedOver' : 'delivered';

    if (otpType === 'pickup' && parcel.status !== 'accepted') {
      throw new DomainError(
        'failed-precondition',
        `Pickup OTP can only be verified when parcel status is 'accepted' (current: '${parcel.status}').`,
      );
    }
    if (
      otpType === 'delivery' &&
      parcel.status !== 'handedOver' &&
      parcel.status !== 'inTransit'
    ) {
      throw new DomainError(
        'failed-precondition',
        `Delivery OTP can only be verified when parcel status is 'handedOver' or 'inTransit' (current: '${parcel.status}').`,
      );
    }

    const secret = await tx.get<ParcelSecretDoc>('parcel_secrets', parcelId);
    const trackingToken =
      typeof parcel.trackingToken === 'string' && parcel.trackingToken.trim().length > 0
        ? parcel.trackingToken.trim()
        : null;
    const publicTracking = trackingToken
      ? await tx.get<Record<string, unknown>>('parcel_tracking_public', trackingToken)
      : null;

    const attemptsField =
      otpType === 'pickup' ? 'pickupAttemptsRemaining' : 'deliveryAttemptsRemaining';
    const usedAtField = otpType === 'pickup' ? 'pickupUsedAtUtc' : 'deliveryUsedAtUtc';

    if (secret) {
      if (secret[usedAtField]) {
        throw new DomainError(
          'failed-precondition',
          `Parcel ${otpType} OTP has already been verified.`,
        );
      }
      if (typeof secret.expiresAtUtc === 'string' && secret.expiresAtUtc.length > 0) {
        const expiresMs = Date.parse(secret.expiresAtUtc);
        if (!Number.isNaN(expiresMs) && now.getTime() > expiresMs) {
          throw new DomainError('failed-precondition', 'Parcel OTP has expired.');
        }
      }
    }

    const rawRemaining = secret?.[attemptsField] ?? secret?.attemptsRemaining;
    const attemptsRemaining =
      typeof rawRemaining === 'number' && Number.isFinite(rawRemaining)
        ? rawRemaining
        : HANDOVER_MAX_ATTEMPTS;

    if (attemptsRemaining <= 0) {
      throw new DomainError(
        'failed-precondition',
        `Parcel ${otpType} OTP verification attempts exhausted.`,
      );
    }

    let isMatch = false;
    let secretSource: 'parcel_secrets' | 'parcels_legacy' | null = null;

    if (otpType === 'pickup') {
      if (
        typeof secret?.pickupOtpHash === 'string' &&
        secret.pickupOtpHash.length > 0 &&
        typeof secret?.pickupOtpSalt === 'string' &&
        secret.pickupOtpSalt.length > 0
      ) {
        secretSource = 'parcel_secrets';
        isMatch = verifyHandoverCodeHash(otp, secret.pickupOtpSalt, secret.pickupOtpHash);
      } else if (typeof secret?.pickupOtp === 'string' && secret.pickupOtp.trim().length >= 4) {
        secretSource = 'parcel_secrets';
        isMatch = timingSafeEqualNormalized(otp, secret.pickupOtp);
      } else if (typeof parcel.pickupOtp === 'string' && parcel.pickupOtp.trim().length >= 4) {
        secretSource = 'parcels_legacy';
        isMatch = timingSafeEqualNormalized(otp, parcel.pickupOtp);
      }
    } else {
      if (
        typeof secret?.deliveryOtpHash === 'string' &&
        secret.deliveryOtpHash.length > 0 &&
        typeof secret?.deliveryOtpSalt === 'string' &&
        secret.deliveryOtpSalt.length > 0
      ) {
        secretSource = 'parcel_secrets';
        isMatch = verifyHandoverCodeHash(otp, secret.deliveryOtpSalt, secret.deliveryOtpHash);
      } else if (
        typeof secret?.deliveryOtp === 'string' &&
        secret.deliveryOtp.trim().length >= 4
      ) {
        secretSource = 'parcel_secrets';
        isMatch = timingSafeEqualNormalized(otp, secret.deliveryOtp);
      } else if (
        typeof parcel.deliveryOtp === 'string' &&
        parcel.deliveryOtp.trim().length >= 4
      ) {
        secretSource = 'parcels_legacy';
        isMatch = timingSafeEqualNormalized(otp, parcel.deliveryOtp);
      }
    }

    if (!secretSource) {
      throw new DomainError(
        'failed-precondition',
        `Parcel ${otpType} OTP is not configured for parcel '${parcelId}'.`,
      );
    }

    if (!isMatch) {
      const nextAttempts = Math.max(0, attemptsRemaining - 1);
      if (secret) {
        await tx.update('parcel_secrets', parcelId, {
          [attemptsField]: nextAttempts,
          updatedAt: nowIso,
        });
      } else {
        await tx.set('parcel_secrets', parcelId, {
          parcelId,
          [attemptsField]: nextAttempts,
          maxAttempts: HANDOVER_MAX_ATTEMPTS,
          updatedAt: nowIso,
        });
      }
      return { matched: false as const, attemptsRemaining: nextAttempts };
    }

    await tx.update('parcels', parcelId, {
      status: expectedTargetStatus,
      updatedAt: nowIso,
    });

    if (secret) {
      await tx.update('parcel_secrets', parcelId, {
        [usedAtField]: nowIso,
        updatedAt: nowIso,
      });
    }

    if (trackingToken && publicTracking) {
      await tx.update('parcel_tracking_public', trackingToken, {
        status: expectedTargetStatus,
        updatedAt: nowIso,
      });
    }

    return {
      matched: true as const,
      previousStatus: parcel.status,
      status: expectedTargetStatus,
      secretSource,
    };
  });

  if (!txResult.matched) {
    throw new DomainError(
      'failed-precondition',
      `Invalid parcel ${otpType} OTP. Attempts remaining: ${txResult.attemptsRemaining}.`,
      { attemptsRemaining: txResult.attemptsRemaining },
    );
  }

  return {
    parcelId,
    otpType,
    previousStatus: txResult.previousStatus,
    status: txResult.status,
    secretSource: txResult.secretSource,
    verifiedAtUtc: nowIso,
  };
}
