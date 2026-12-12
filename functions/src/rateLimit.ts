import { DomainError } from './types';
import { DataStore, StoreTransaction } from './store';

/**
 * Per-caller rate limits for the callables.
 *
 * The audit's finding: nothing in the backend slows an abusive caller down. The
 * callables are invoked directly, each one writes several documents, and no
 * product-level limit exists, so one script can create requests and offers until
 * the Firestore bill notices.
 *
 * Each (operation, uid, window) gets one counter document in `rate_limits`. The
 * window is a fixed slice of time, so the counter is a single document read and
 * write rather than a query, and old counters are disposable.
 */
export interface RateLimitRule {
  /** Calls allowed inside one window. */
  limit: number;
  /** Window length in seconds. */
  windowSeconds: number;
}

const HOUR = 3600;
const DAY = 86_400;

export const RATE_LIMITS: Readonly<Record<string, RateLimitRule>> = {
  createWorkRequest: { limit: 10, windowSeconds: HOUR },
  submitWorkOffer: { limit: 40, windowSeconds: HOUR },
  withdrawWorkOffer: { limit: 40, windowSeconds: HOUR },
  acceptWorkOffer: { limit: 20, windowSeconds: HOUR },
  transitionWorkRequestStatus: { limit: 60, windowSeconds: HOUR },
  verifyHandoverAndComplete: { limit: 20, windowSeconds: HOUR },
  submitRequestRating: { limit: 20, windowSeconds: HOUR },
  recordPaymentStatus: { limit: 30, windowSeconds: HOUR },
  adminReviewProvider: { limit: 100, windowSeconds: HOUR },
  adminModerateWorkRequest: { limit: 100, windowSeconds: HOUR },
  setUserAccountStatus: { limit: 100, windowSeconds: HOUR },
  verifyParcelOtp: { limit: 30, windowSeconds: HOUR },
  deleteUserAccount: { limit: 3, windowSeconds: DAY },
};

/** Applies to any callable without its own rule, so a new one is never unlimited. */
export const DEFAULT_RATE_LIMIT: RateLimitRule = { limit: 60, windowSeconds: HOUR };

export interface RateLimitOutcome {
  allowed: boolean;
  operation: string;
  used: number;
  limit: number;
  windowId: string;
  retryAfterSeconds: number;
}

export function rateLimitFor(operation: string): RateLimitRule {
  return RATE_LIMITS[operation] ?? DEFAULT_RATE_LIMIT;
}

export function rateLimitWindowId(operation: string, uid: string, now: Date, rule: RateLimitRule): string {
  const slice = Math.floor(now.getTime() / 1000 / rule.windowSeconds);
  return `${operation}_${uid}_${slice}`;
}

/**
 * Counts one call against the caller's window.
 *
 * Returns the outcome instead of throwing so the wrapper can log a refusal. A
 * failure to read or write the counter is reported as `allowed: true`: a
 * Firestore hiccup must not stop the product, and the caller's own handler
 * transaction still enforces the business rules.
 */
export async function consumeRateLimit(
  store: DataStore,
  operation: string,
  uid: string,
  now: Date = new Date(),
): Promise<RateLimitOutcome> {
  const rule = rateLimitFor(operation);
  const windowId = rateLimitWindowId(operation, uid, now, rule);
  const retryAfterSeconds = Math.max(
    1,
    Math.ceil(((Math.floor(now.getTime() / 1000 / rule.windowSeconds) + 1) * rule.windowSeconds) - now.getTime() / 1000),
  );

  try {
    return await store.runTransaction(async (tx: StoreTransaction) => {
      const existing = await tx.get<{ count?: number }>('rate_limits', windowId);
      const used = typeof existing?.count === 'number' && existing.count > 0 ? existing.count : 0;

      if (used >= rule.limit) {
        return {
          allowed: false,
          operation,
          used,
          limit: rule.limit,
          windowId,
          retryAfterSeconds,
        };
      }

      await tx.set('rate_limits', windowId, {
        id: windowId,
        uid,
        operation,
        count: used + 1,
        limit: rule.limit,
        windowSeconds: rule.windowSeconds,
        updatedAtUtc: now.toISOString(),
      });

      return {
        allowed: true,
        operation,
        used: used + 1,
        limit: rule.limit,
        windowId,
        retryAfterSeconds,
      };
    });
  } catch {
    return {
      allowed: true,
      operation,
      used: 0,
      limit: rule.limit,
      windowId,
      retryAfterSeconds,
    };
  }
}

export function rateLimitExceededError(outcome: RateLimitOutcome): DomainError {
  return new DomainError(
    'resource-exhausted',
    `Too many '${outcome.operation}' calls. Try again in ${outcome.retryAfterSeconds} seconds.`,
    { retryAfterSeconds: outcome.retryAfterSeconds, limit: outcome.limit },
  );
}
