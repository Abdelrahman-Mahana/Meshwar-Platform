import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { CallableRequest, onCall } from 'firebase-functions/v2/https';
import { error as logError, warn as logWarn } from 'firebase-functions/logger';
import {
  DeleteUserAccountInput,
  acceptWorkOffer as acceptWorkOfferHandler,
  adminModerateWorkRequest as adminModerateWorkRequestHandler,
  adminReviewProvider as adminReviewProviderHandler,
  createWorkRequest as createWorkRequestHandler,
  deleteUserAccount as deleteUserAccountHandler,
  recordPaymentStatus as recordPaymentStatusHandler,
  setUserAccountStatus as setUserAccountStatusHandler,
  submitRequestRating as submitRequestRatingHandler,
  submitWorkOffer as submitWorkOfferHandler,
  transitionWorkRequestStatus as transitionWorkRequestStatusHandler,
  verifyHandoverAndComplete as verifyHandoverAndCompleteHandler,
  verifyParcelOtp as verifyParcelOtpHandler,
  withdrawWorkOffer as withdrawWorkOfferHandler,
} from './handlers';
import { toCallableError } from './observability';
import { FirestoreStore } from './store';
import {
  AcceptWorkOfferInput,
  AdminModerateWorkRequestInput,
  AdminReviewProviderInput,
  AuthContext,
  CreateWorkRequestInput,
  RecordPaymentStatusInput,
  SetUserAccountStatusInput,
  SubmitRequestRatingInput,
  SubmitWorkOfferInput,
  TransitionWorkRequestStatusInput,
  VerifyHandoverAndCompleteInput,
  VerifyParcelOtpInput,
  WithdrawWorkOfferInput,
} from './types';

import {
  consumeRateLimit,
  rateLimitExceededError,
} from './rateLimit';
import { CALLABLE_RUNTIME } from './runtime';

function ensureAdminApp(): void {
  if (getApps().length === 0) {
    initializeApp();
  }
}

function getStore(): FirestoreStore {
  ensureAdminApp();
  return new FirestoreStore(getFirestore());
}

function toAuthContext(request: CallableRequest<unknown>): AuthContext {
  return {
    uid: request.auth?.uid ?? null,
    tokenClaims: (request.auth?.token as Record<string, unknown> | undefined) ?? undefined,
  };
}

function wrapCallable<TInput, TResult>(
  operation: string,
  fn: (store: FirestoreStore, context: AuthContext, input: TInput) => Promise<TResult>,
) {
  return onCall<TInput, Promise<TResult>>(
    { ...CALLABLE_RUNTIME },
    async (request) => {
      const uid = request.auth?.uid ?? null;
      try {
        const store = getStore();
        const authContext = toAuthContext(request);

        // Every callable is rate limited per caller before its handler runs, so a
        // new callable cannot be added without a ceiling.
        const rateLimit = await consumeRateLimit(
          store,
          operation,
          uid ?? 'anonymous',
        );
        if (!rateLimit.allowed) {
          throw rateLimitExceededError(rateLimit);
        }

        const input = (request.data ?? {}) as TInput;
        return await fn(store, authContext, input);
      } catch (err) {
        throw toCallableError(err, {
          operation,
          uid,
          logger: {
            warn: (message, fields) => logWarn(message, fields),
            error: (message, fields) => logError(message, fields),
          },
        });
      }
    },
  );
}

export const createWorkRequest = wrapCallable<
  CreateWorkRequestInput,
  Awaited<ReturnType<typeof createWorkRequestHandler>>
>('createWorkRequest', createWorkRequestHandler);

export const submitWorkOffer = wrapCallable<
  SubmitWorkOfferInput,
  Awaited<ReturnType<typeof submitWorkOfferHandler>>
>('submitWorkOffer', submitWorkOfferHandler);

export const withdrawWorkOffer = wrapCallable<
  WithdrawWorkOfferInput,
  Awaited<ReturnType<typeof withdrawWorkOfferHandler>>
>('withdrawWorkOffer', withdrawWorkOfferHandler);

export const acceptWorkOffer = wrapCallable<
  AcceptWorkOfferInput,
  Awaited<ReturnType<typeof acceptWorkOfferHandler>>
>('acceptWorkOffer', acceptWorkOfferHandler);

export const transitionWorkRequestStatus = wrapCallable<
  TransitionWorkRequestStatusInput,
  Awaited<ReturnType<typeof transitionWorkRequestStatusHandler>>
>('transitionWorkRequestStatus', transitionWorkRequestStatusHandler);

export const verifyHandoverAndComplete = wrapCallable<
  VerifyHandoverAndCompleteInput,
  Awaited<ReturnType<typeof verifyHandoverAndCompleteHandler>>
>('verifyHandoverAndComplete', verifyHandoverAndCompleteHandler);

export const submitRequestRating = wrapCallable<
  SubmitRequestRatingInput,
  Awaited<ReturnType<typeof submitRequestRatingHandler>>
>('submitRequestRating', submitRequestRatingHandler);

export const recordPaymentStatus = wrapCallable<
  RecordPaymentStatusInput,
  Awaited<ReturnType<typeof recordPaymentStatusHandler>>
>('recordPaymentStatus', recordPaymentStatusHandler);

export const adminReviewProvider = wrapCallable<
  AdminReviewProviderInput,
  Awaited<ReturnType<typeof adminReviewProviderHandler>>
>('adminReviewProvider', adminReviewProviderHandler);

export const adminModerateWorkRequest = wrapCallable<
  AdminModerateWorkRequestInput,
  Awaited<ReturnType<typeof adminModerateWorkRequestHandler>>
>('adminModerateWorkRequest', adminModerateWorkRequestHandler);

/**
 * Deletes every object under the given Storage prefixes and returns how many were removed.
 * Throws if any object could not be deleted, so the caller's audit entry records the failure
 * and a retry can finish the purge instead of reporting a deletion that did not happen.
 */
async function purgeStoragePrefixes(prefixes: string[]): Promise<number> {
  ensureAdminApp();
  const bucket = getStorage().bucket();
  let deleted = 0;
  const failures: string[] = [];

  for (const prefix of prefixes) {
    const [files] = await bucket.getFiles({ prefix });
    for (const file of files) {
      try {
        await file.delete();
        deleted += 1;
      } catch (err) {
        const code = (err as { code?: number } | null)?.code;
        if (code === 404) continue;
        failures.push(file.name);
      }
    }
  }

  if (failures.length > 0) {
    throw new Error(
      `Could not delete ${failures.length} Storage object(s) for the account (first: ${failures[0]}).`,
    );
  }
  return deleted;
}

export const deleteUserAccount = wrapCallable<
  DeleteUserAccountInput,
  Awaited<ReturnType<typeof deleteUserAccountHandler>>
>('deleteUserAccount', (store, context, input) =>
  deleteUserAccountHandler(store, context, input, {
    deleteAuthUser: async (uid: string) => {
      ensureAdminApp();
      try {
        await getAuth().deleteUser(uid);
      } catch (err) {
        const code = (err as { code?: string } | null)?.code;
        if (code === 'auth/user-not-found') {
          return;
        }
        throw err;
      }
    },
    purgeStoragePrefix: purgeStoragePrefixes,
  }),
);

export const setUserAccountStatus = wrapCallable<
  SetUserAccountStatusInput,
  Awaited<ReturnType<typeof setUserAccountStatusHandler>>
>('setUserAccountStatus', (store, context, input) =>
  setUserAccountStatusHandler(store, context, input, {
    updateAuthUser: async (uid: string, props: { disabled: boolean }) => {
      ensureAdminApp();
      try {
        await getAuth().updateUser(uid, props);
      } catch (err) {
        const code = (err as { code?: string } | null)?.code;
        if (code === 'auth/user-not-found') {
          return;
        }
        throw err;
      }
    },
    revokeAuthRefreshTokens: async (uid: string) => {
      ensureAdminApp();
      try {
        await getAuth().revokeRefreshTokens(uid);
      } catch (err) {
        const code = (err as { code?: string } | null)?.code;
        if (code === 'auth/user-not-found') {
          return;
        }
        throw err;
      }
    },
  }),
);

export const verifyParcelOtp = wrapCallable<
  VerifyParcelOtpInput,
  Awaited<ReturnType<typeof verifyParcelOtpHandler>>
>('verifyParcelOtp', verifyParcelOtpHandler);
