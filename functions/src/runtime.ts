/**
 * Runtime configuration for the Worksite Supply callables.
 *
 * Before this file existed every callable was declared as
 * `onCall({ region: 'europe-west1' })` and nothing else: no timeout, no memory
 * class, no instance ceiling and no concurrency limit. Once deployed that means
 * one abuser can scale the bill without limit, and a slow transaction runs to
 * the platform default.
 *
 * `enforceAppCheck` is deliberately absent. Turning it on before the Flutter
 * client registers App Check would reject every call from the shipped app, so it
 * belongs with the client change, not ahead of it.
 */
export const FUNCTION_REGION = 'europe-west1';

export const CALLABLE_RUNTIME = {
  region: FUNCTION_REGION,
  /** A transaction-backed callable finishes well inside this; anything slower is a fault. */
  timeoutSeconds: 60,
  /** Smallest class that comfortably holds a Firestore transaction and a crypto hash. */
  memory: '256MiB' as const,
  /** Ceiling on parallel instances: bounds the blast radius of an abusive caller. */
  maxInstances: 20,
  /** Requests handled per instance before another instance is added. */
  concurrency: 40,
} as const;
