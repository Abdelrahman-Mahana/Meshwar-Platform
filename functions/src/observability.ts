import { HttpsError } from 'firebase-functions/v2/https';
import { DomainError } from './types';

/**
 * Minimal logging surface so handlers and the callable wrapper can be tested
 * without a live Cloud Logging sink. `firebase-functions/logger` satisfies this
 * interface in production; tests inject a recorder.
 */
export interface StructuredLogger {
  warn(message: string, fields?: Record<string, unknown>): void;
  error(message: string, fields?: Record<string, unknown>): void;
}

export interface FailureContext {
  operation: string;
  uid: string | null;
  logger?: StructuredLogger;
}

export const GENERIC_INTERNAL_MESSAGE =
  'An internal error occurred. Please try again.';

/**
 * Maps any thrown value to the HttpsError a caller receives.
 *
 * - `DomainError` messages are authored by this codebase and are safe to return.
 * - `HttpsError` values thrown by a handler are already caller-facing.
 * - Anything else (database failures, SDK errors, programming errors) is logged
 *   with its stack and returned to the caller as a generic message, so internal
 *   paths, collection names and vendor error strings never reach the client.
 */
export function toCallableError(err: unknown, context: FailureContext): HttpsError {
  const logger = context.logger;
  const fields: Record<string, unknown> = {
    operation: context.operation,
    uid: context.uid,
  };

  if (err instanceof DomainError) {
    logger?.warn('callable_rejected', {
      ...fields,
      code: err.code,
      reason: err.message,
    });
    return new HttpsError(err.code, err.message, err.details);
  }

  if (err instanceof HttpsError) {
    logger?.warn('callable_rejected', {
      ...fields,
      code: err.code,
      reason: err.message,
    });
    return err;
  }

  const error = err instanceof Error ? err : new Error(String(err));
  logger?.error('callable_failed', {
    ...fields,
    errorName: error.name,
    errorMessage: error.message,
    stack: error.stack,
  });

  return new HttpsError('internal', GENERIC_INTERNAL_MESSAGE);
}
