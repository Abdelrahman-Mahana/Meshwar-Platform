import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../models/worksite_models.dart';
import '../../../services/firebase_firestore_service.dart';
import '../../contracts/i_worksite_repository.dart';
import '../../firebase_notification_writer.dart';

/// Persistence gateway used by [FirebaseWorksiteRepository] so unit tests can
/// validate Firestore queries, Cloud Functions handoffs, and error propagation.
@visibleForTesting
abstract interface class FirebaseWorksiteStore {
  Future<List<Map<String, dynamic>>> queryWorkRequests({
    WorkRequestStatus? status,
    String? municipality,
    String? requesterId,
    String? assignedProviderId,
    int limit = 50,
  });

  Future<Map<String, dynamic>?> getWorkRequestDoc(String requestId);

  Future<List<Map<String, dynamic>>> queryWorkOffers(String requestId);

  Future<Map<String, dynamic>?> getHandoverViewDoc(String requestId);

  Future<List<Map<String, dynamic>>> queryRequestEvents(String requestId);
}

/// Client-permitted direct Firestore write gateway used ONLY as a Spark-plan
/// fallback when Cloud Functions v2 are not deployed (`not-found` / `unavailable`).
@visibleForTesting
abstract interface class SparkWorksiteWriteGateway {
  Future<void> createRequestAndEvent({
    required String requestId,
    required Map<String, dynamic> requestDoc,
    required String eventId,
    required Map<String, dynamic> eventDoc,
  });

  Future<void> createWorkOffer({
    required String offerId,
    required Map<String, dynamic> offerDoc,
  });

  Future<void> withdrawWorkOffer({
    required String offerId,
    required Map<String, dynamic> patch,
  });

  Future<void> updateWorkRequestAndAppendEvent({
    required String requestId,
    required Map<String, dynamic> requestPatch,
    String? eventId,
    Map<String, dynamic>? eventDoc,
  });

  Future<void> createRating({
    required String ratingId,
    required Map<String, dynamic> ratingDoc,
  });

  Future<Map<String, dynamic>?> getProviderProfileDoc(String uid);

  Future<Map<String, dynamic>?> getWorkOfferDoc(String offerId);

  Future<void> markNotificationReadDoc({
    required String notificationId,
    required Map<String, dynamic> patch,
  });
}

/// Optional notification read gateway implemented by live [_FirestoreWorksiteStore]
/// and injectable in tests without modifying existing [FirebaseWorksiteStore] mocks.
@visibleForTesting
abstract interface class FirebaseNotificationStore {
  Future<List<Map<String, dynamic>>> queryUserNotifications(
    String userId, {
    int limit = 30,
  });
}

/// Optional provider-scoped work_offers read gateway implemented by live
/// [_FirestoreWorksiteStore] so non-requester/non-admin callers filter by
/// `providerId == uid` without breaking existing [FirebaseWorksiteStore] test mocks.
@visibleForTesting
abstract interface class FirebaseScopedWorkOfferStore {
  Future<List<Map<String, dynamic>>> queryWorkOffersForProvider(
    String requestId,
    String providerId,
  );

  Future<bool> isCurrentUserAdmin();
}

/// Optional requester-scoped `work_request_secrets/{requestId}` gateway
/// implemented by live [_FirestoreWorksiteStore] so Spark fallback stores and
/// reads `handoverCode` outside public `work_requests/{requestId}` docs (`QA-SEC-02`).
@visibleForTesting
abstract interface class FirebaseWorkRequestSecretStore {
  Future<Map<String, dynamic>?> getWorkRequestSecretDoc(String requestId);

  Future<void> setWorkRequestSecretDoc(
    String requestId,
    Map<String, dynamic> secretDoc,
  );
}

class _FirestoreWorksiteStore
    implements
        FirebaseWorksiteStore,
        SparkWorksiteWriteGateway,
        FirebaseNotificationStore,
        FirebaseScopedWorkOfferStore,
        FirebaseWorkRequestSecretStore {
  final FirebaseFirestore? _injectedFirestore;
  final fb_auth.FirebaseAuth? _injectedAuth;

  _FirestoreWorksiteStore([this._injectedFirestore, this._injectedAuth]);

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  bool get _hasFirestoreRuntime {
    if (_injectedFirestore != null) return true;
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> queryWorkRequests({
    WorkRequestStatus? status,
    String? municipality,
    String? requesterId,
    String? assignedProviderId,
    int limit = 50,
  }) async {
    Query<Map<String, dynamic>> baseQuery =
        _firestore.collection(FirestoreCollections.workRequests);

    final cleanReq = requesterId?.trim();
    final cleanProv = assignedProviderId?.trim();
    final cleanArea = municipality?.trim();

    // Select a single composite-indexed Firestore query path to prevent missing-index failures.
    if (cleanReq != null && cleanReq.isNotEmpty) {
      baseQuery = baseQuery.where('requesterId', isEqualTo: cleanReq);
    } else if (cleanProv != null && cleanProv.isNotEmpty) {
      baseQuery = baseQuery.where('assignedProviderId', isEqualTo: cleanProv);
    } else if (status != null && cleanArea != null && cleanArea.isNotEmpty) {
      baseQuery = baseQuery
          .where('status', isEqualTo: status.value)
          .where('deliveryArea', isEqualTo: cleanArea);
    } else if (status != null) {
      baseQuery = baseQuery.where('status', isEqualTo: status.value);
    }

    try {
      final snap = await baseQuery
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();
      return snap.docs
          .map((doc) => normalizeFirestoreDocument(doc.data(), fallbackId: doc.id))
          .toList();
    } on FirebaseException catch (e) {
      if (e.code != 'failed-precondition') rethrow;
      // Resilient fallback when a composite index on createdAt is missing or still building.
      final snap = await baseQuery.limit(limit).get();
      final docs = snap.docs
          .map((doc) => normalizeFirestoreDocument(doc.data(), fallbackId: doc.id))
          .toList();
      docs.sort(
        (a, b) => (b['createdAt']?.toString() ?? '')
            .compareTo(a['createdAt']?.toString() ?? ''),
      );
      return docs;
    }
  }

  @override
  Future<Map<String, dynamic>?> getWorkRequestDoc(String requestId) async {
    final snap = await _firestore
        .collection(FirestoreCollections.workRequests)
        .doc(requestId)
        .get();
    if (!snap.exists || snap.data() == null) return null;
    return normalizeFirestoreDocument(snap.data()!, fallbackId: snap.id);
  }

  @override
  Future<List<Map<String, dynamic>>> queryWorkOffers(String requestId) async {
    try {
      final snap = await _firestore
          .collection(FirestoreCollections.workOffers)
          .where('requestId', isEqualTo: requestId)
          .orderBy('createdAt', descending: true)
          .get();
      return snap.docs
          .map((doc) => normalizeFirestoreDocument(doc.data(), fallbackId: doc.id))
          .toList();
    } on FirebaseException catch (e) {
      if (e.code != 'failed-precondition') rethrow;
      final snap = await _firestore
          .collection(FirestoreCollections.workOffers)
          .where('requestId', isEqualTo: requestId)
          .get();
      final docs = snap.docs
          .map((doc) => normalizeFirestoreDocument(doc.data(), fallbackId: doc.id))
          .toList();
      docs.sort(
        (a, b) => (b['createdAt']?.toString() ?? '')
            .compareTo(a['createdAt']?.toString() ?? ''),
      );
      return docs;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> queryWorkOffersForProvider(
    String requestId,
    String providerId,
  ) async {
    try {
      final snap = await _firestore
          .collection(FirestoreCollections.workOffers)
          .where('requestId', isEqualTo: requestId)
          .where('providerId', isEqualTo: providerId)
          .orderBy('createdAt', descending: true)
          .get();
      return snap.docs
          .map(
            (doc) => normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
          )
          .toList();
    } on FirebaseException catch (e) {
      if (e.code != 'failed-precondition') rethrow;
      // Graceful fallback if composite index (requestId, providerId, createdAt) is still building.
      final snap = await _firestore
          .collection(FirestoreCollections.workOffers)
          .where('requestId', isEqualTo: requestId)
          .where('providerId', isEqualTo: providerId)
          .get();
      final docs = snap.docs
          .map(
            (doc) => normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
          )
          .toList();
      docs.sort(
        (a, b) => (b['createdAt']?.toString() ?? '')
            .compareTo(a['createdAt']?.toString() ?? ''),
      );
      return docs;
    }
  }

  @override
  Future<bool> isCurrentUserAdmin() async {
    try {
      final user =
          (_injectedAuth ?? fb_auth.FirebaseAuth.instance).currentUser;
      if (user == null) return false;
      final tokenResult = await user.getIdTokenResult();
      final claims = tokenResult.claims ?? const <String, dynamic>{};
      final role = claims['role']?.toString() ?? '';
      return claims['admin'] == true ||
          role == 'admin' ||
          role == 'superAdmin';
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Map<String, dynamic>?> getHandoverViewDoc(String requestId) async {
    final snap = await _firestore
        .collection(FirestoreCollections.workRequestHandoverView)
        .doc(requestId)
        .get();
    if (!snap.exists || snap.data() == null) return null;
    return normalizeFirestoreDocument(snap.data()!, fallbackId: snap.id);
  }

  @override
  Future<Map<String, dynamic>?> getWorkRequestSecretDoc(
    String requestId,
  ) async {
    final snap = await _firestore
        .collection(FirestoreCollections.workRequestSecrets)
        .doc(requestId)
        .get();
    if (!snap.exists || snap.data() == null) return null;
    return normalizeFirestoreDocument(snap.data()!, fallbackId: snap.id);
  }

  @override
  Future<void> setWorkRequestSecretDoc(
    String requestId,
    Map<String, dynamic> secretDoc,
  ) async {
    await _firestore
        .collection(FirestoreCollections.workRequestSecrets)
        .doc(requestId)
        .set(secretDoc);
  }

  @override
  Future<List<Map<String, dynamic>>> queryRequestEvents(String requestId) async {
    try {
      final snap = await _firestore
          .collection(FirestoreCollections.requestEvents)
          .where('requestId', isEqualTo: requestId)
          .orderBy('createdAt', descending: false)
          .get();
      return snap.docs
          .map((doc) => normalizeFirestoreDocument(doc.data(), fallbackId: doc.id))
          .toList();
    } on FirebaseException catch (e) {
      if (e.code != 'failed-precondition') rethrow;
      final snap = await _firestore
          .collection(FirestoreCollections.requestEvents)
          .where('requestId', isEqualTo: requestId)
          .get();
      final docs = snap.docs
          .map((doc) => normalizeFirestoreDocument(doc.data(), fallbackId: doc.id))
          .toList();
      docs.sort(
        (a, b) => (a['createdAt']?.toString() ?? '')
            .compareTo(b['createdAt']?.toString() ?? ''),
      );
      return docs;
    }
  }

  @override
  Future<void> createRequestAndEvent({
    required String requestId,
    required Map<String, dynamic> requestDoc,
    required String eventId,
    required Map<String, dynamic> eventDoc,
  }) async {
    await _firestore
        .collection(FirestoreCollections.workRequests)
        .doc(requestId)
        .set(requestDoc);
    try {
      await _firestore
          .collection(FirestoreCollections.requestEvents)
          .doc(eventId)
          .set(eventDoc);
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') rethrow;
    }
  }

  @override
  Future<void> createWorkOffer({
    required String offerId,
    required Map<String, dynamic> offerDoc,
  }) async {
    await _firestore
        .collection(FirestoreCollections.workOffers)
        .doc(offerId)
        .set(offerDoc);
  }

  @override
  Future<void> withdrawWorkOffer({
    required String offerId,
    required Map<String, dynamic> patch,
  }) async {
    await _firestore
        .collection(FirestoreCollections.workOffers)
        .doc(offerId)
        .update(patch);
  }

  @override
  Future<void> updateWorkRequestAndAppendEvent({
    required String requestId,
    required Map<String, dynamic> requestPatch,
    String? eventId,
    Map<String, dynamic>? eventDoc,
  }) async {
    await _firestore
        .collection(FirestoreCollections.workRequests)
        .doc(requestId)
        .update(requestPatch);
    if (eventId != null && eventDoc != null) {
      try {
        await _firestore
            .collection(FirestoreCollections.requestEvents)
            .doc(eventId)
            .set(eventDoc);
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
      }
    }
  }

  @override
  Future<void> createRating({
    required String ratingId,
    required Map<String, dynamic> ratingDoc,
  }) async {
    await _firestore
        .collection(FirestoreCollections.ratings)
        .doc(ratingId)
        .set(ratingDoc);
  }

  @override
  Future<Map<String, dynamic>?> getProviderProfileDoc(String uid) async {
    final snap = await _firestore
        .collection(FirestoreCollections.providerProfiles)
        .doc(uid)
        .get();
    if (!snap.exists || snap.data() == null) return null;
    return normalizeFirestoreDocument(snap.data()!, fallbackId: snap.id);
  }

  @override
  Future<Map<String, dynamic>?> getWorkOfferDoc(String offerId) async {
    final snap = await _firestore
        .collection(FirestoreCollections.workOffers)
        .doc(offerId)
        .get();
    if (!snap.exists || snap.data() == null) return null;
    return normalizeFirestoreDocument(snap.data()!, fallbackId: snap.id);
  }

  @override
  Future<void> markNotificationReadDoc({
    required String notificationId,
    required Map<String, dynamic> patch,
  }) async {
    await _firestore
        .collection(FirestoreCollections.notifications)
        .doc(notificationId)
        .update(patch);
  }

  @override
  Future<List<Map<String, dynamic>>> queryUserNotifications(
    String userId, {
    int limit = 50,
  }) async {
    try {
      final snap = await _firestore
          .collection(FirestoreCollections.notifications)
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();
      return snap.docs
          .map((doc) => normalizeFirestoreDocument(doc.data(), fallbackId: doc.id))
          .toList();
    } on FirebaseException catch (e) {
      if (e.code != 'failed-precondition') rethrow;
      // Resilient fallback while composite index (userId ASC, createdAt DESC) builds.
      final snap = await _firestore
          .collection(FirestoreCollections.notifications)
          .where('userId', isEqualTo: userId)
          .limit(limit)
          .get();
      final docs = snap.docs
          .map((doc) => normalizeFirestoreDocument(doc.data(), fallbackId: doc.id))
          .toList();
      docs.sort(
        (a, b) => (b['createdAt']?.toString() ?? '')
            .compareTo(a['createdAt']?.toString() ?? ''),
      );
      return docs;
    }
  }

  Stream<List<AppNotificationModel>> streamUserNotifications(
    String userId, {
    int limit = 50,
  }) {
    final cleanUid = userId.trim();
    if (cleanUid.isEmpty) {
      return Stream<List<AppNotificationModel>>.value(const []);
    }

    return Stream<List<AppNotificationModel>>.multi((subscriber) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? primarySub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? fallbackSub;

      void emitSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
        final items = snap.docs
            .map(
              (doc) => AppNotificationModel.fromJson(
                normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
              ),
            )
            .where((n) => n.id.isNotEmpty)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        if (!subscriber.isClosed) {
          subscriber.add(List<AppNotificationModel>.unmodifiable(items));
        }
      }

      void startUnorderedFallback() {
        if (fallbackSub != null) return;
        fallbackSub = _firestore
            .collection(FirestoreCollections.notifications)
            .where('userId', isEqualTo: cleanUid)
            .limit(limit)
            .snapshots()
            .listen(
              emitSnapshot,
              onError: (Object err, StackTrace st) {
                if (kDebugMode) {
                  debugPrint(
                    '[FirebaseWorksiteRepository] Fallback notifications stream error: $err',
                  );
                }
                if (!subscriber.isClosed) {
                  subscriber.addError(err, st);
                }
              },
            );
      }

      try {
        primarySub = _firestore
            .collection(FirestoreCollections.notifications)
            .where('userId', isEqualTo: cleanUid)
            .orderBy('createdAt', descending: true)
            .limit(limit)
            .snapshots()
            .listen(
              emitSnapshot,
              onError: (Object err, StackTrace st) {
                if (err is FirebaseException &&
                    err.code == 'failed-precondition') {
                  if (kDebugMode) {
                    debugPrint(
                      '[FirebaseWorksiteRepository] notifications index still building, switching to unordered stream fallback.',
                    );
                  }
                  unawaited(primarySub?.cancel());
                  startUnorderedFallback();
                  return;
                }
                if (kDebugMode) {
                  debugPrint(
                    '[FirebaseWorksiteRepository] notifications stream error: $err',
                  );
                }
                if (!subscriber.isClosed) {
                  subscriber.addError(err, st);
                }
              },
            );
      } catch (err, st) {
        if (err is FirebaseException && err.code == 'failed-precondition') {
          startUnorderedFallback();
        } else if (!subscriber.isClosed) {
          subscriber.addError(err, st);
        }
      }

      subscriber.onCancel = () async {
        await primarySub?.cancel();
        await fallbackSub?.cancel();
      };
    });
  }

  Future<void> incrementRequestOfferCountSpark({
    required String requestId,
    required bool transitionFromOpen,
  }) async {
    final patch = <String, dynamic>{
      'offerCount': FieldValue.increment(1),
      if (transitionFromOpen) 'status': WorkRequestStatus.offerReceived.value,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    await _firestore
        .collection(FirestoreCollections.workRequests)
        .doc(requestId)
        .update(patch);
  }

  Future<void> acceptOfferSpark({
    required String requestId,
    required String offerId,
    required Map<String, dynamic> offerPatch,
    required Map<String, dynamic> requestPatch,
    required Map<String, dynamic> secretDoc,
    required String eventId,
    required Map<String, dynamic> eventDoc,
  }) async {
    await _firestore
        .collection(FirestoreCollections.workOffers)
        .doc(offerId)
        .update(offerPatch);
    await _firestore
        .collection(FirestoreCollections.workRequests)
        .doc(requestId)
        .update(requestPatch);
    await setWorkRequestSecretDoc(requestId, secretDoc);
    try {
      await _firestore
          .collection(FirestoreCollections.requestEvents)
          .doc(eventId)
          .set(eventDoc);
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') rethrow;
    }
  }

  Future<void> rejectWorkOfferSpark({
    required String offerId,
    required dynamic ts,
  }) async {
    await _firestore
        .collection(FirestoreCollections.workOffers)
        .doc(offerId)
        .update({
      'status': 'rejected',
      'isSelected': false,
      'respondedAt': ts,
      'updatedAt': ts,
    });
  }

  Future<void> updateRequestAfterOfferRejectionSpark({
    required String requestId,
    required int remainingPendingCount,
    required dynamic ts,
  }) async {
    await _firestore
        .collection(FirestoreCollections.workRequests)
        .doc(requestId)
        .update({
      'offerCount': remainingPendingCount,
      'status': remainingPendingCount == 0
          ? WorkRequestStatus.open.value
          : WorkRequestStatus.offerReceived.value,
      'updatedAt': ts,
    });
  }

  Stream<List<WorkRequest>> streamWorkRequests({
    WorkRequestStatus? status,
    String? municipality,
    String? requesterId,
    String? assignedProviderId,
    int limit = 50,
  }) {
    if (!_hasFirestoreRuntime) {
      return Stream<List<WorkRequest>>.value(const []);
    }

    final cleanReq = requesterId?.trim();
    final cleanProv = assignedProviderId?.trim();
    final cleanArea = municipality?.trim();

    Query<Map<String, dynamic>> buildBaseQuery() {
      Query<Map<String, dynamic>> query =
          _firestore.collection(FirestoreCollections.workRequests);
      if (cleanReq != null && cleanReq.isNotEmpty) {
        query = query.where('requesterId', isEqualTo: cleanReq);
      } else if (cleanProv != null && cleanProv.isNotEmpty) {
        query = query.where('assignedProviderId', isEqualTo: cleanProv);
      } else if (status != null && cleanArea != null && cleanArea.isNotEmpty) {
        query = query
            .where('status', isEqualTo: status.value)
            .where('deliveryArea', isEqualTo: cleanArea);
      } else if (status != null) {
        query = query.where('status', isEqualTo: status.value);
      }
      return query;
    }

    return Stream<List<WorkRequest>>.multi((subscriber) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? primarySub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? fallbackSub;

      void emit(QuerySnapshot<Map<String, dynamic>> snap) {
        final items = snap.docs
            .map((doc) {
              final raw = normalizeFirestoreDocument(doc.data(), fallbackId: doc.id);
              final parsed = WorkRequest.fromJson(raw);
              if (raw['isHandoverVerified'] == null &&
                  parsed.status == WorkRequestStatus.completed) {
                return parsed.copyWith(isHandoverVerified: true);
              }
              return parsed;
            })
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        if (!subscriber.isClosed) {
          subscriber.add(List<WorkRequest>.unmodifiable(items));
        }
      }

      void startUnorderedFallback() {
        if (fallbackSub != null) return;
        fallbackSub = buildBaseQuery().limit(limit).snapshots().listen(
          emit,
          onError: (Object err, StackTrace st) {
            if (!subscriber.isClosed) subscriber.addError(err, st);
          },
        );
      }

      try {
        primarySub = buildBaseQuery()
            .orderBy('createdAt', descending: true)
            .limit(limit)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                if (err is FirebaseException &&
                    err.code == 'failed-precondition') {
                  unawaited(primarySub?.cancel());
                  startUnorderedFallback();
                  return;
                }
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      } catch (err, st) {
        if (err is FirebaseException && err.code == 'failed-precondition') {
          startUnorderedFallback();
        } else if (!subscriber.isClosed) {
          subscriber.addError(err, st);
        }
      }

      subscriber.onCancel = () async {
        await primarySub?.cancel();
        await fallbackSub?.cancel();
      };
    });
  }

  Stream<WorkRequest?> streamWorkRequestDoc(String requestId) {
    final cleanId = requestId.trim();
    if (cleanId.isEmpty || !_hasFirestoreRuntime) {
      return Stream<WorkRequest?>.value(null);
    }
    return _firestore
        .collection(FirestoreCollections.workRequests)
        .doc(cleanId)
        .snapshots()
        .map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      final raw = normalizeFirestoreDocument(snap.data()!, fallbackId: snap.id);
      final parsed = WorkRequest.fromJson(raw);
      if (raw['isHandoverVerified'] == null &&
          parsed.status == WorkRequestStatus.completed) {
        return parsed.copyWith(isHandoverVerified: true);
      }
      return parsed;
    });
  }

  Stream<List<WorkOffer>> streamWorkOffers(
    String requestId, {
    String? providerIdFilter,
  }) {
    final cleanId = requestId.trim();
    if (cleanId.isEmpty || !_hasFirestoreRuntime) {
      return Stream<List<WorkOffer>>.value(const []);
    }
    final cleanProv = providerIdFilter?.trim();

    Query<Map<String, dynamic>> buildBaseQuery() {
      Query<Map<String, dynamic>> q = _firestore
          .collection(FirestoreCollections.workOffers)
          .where('requestId', isEqualTo: cleanId);
      if (cleanProv != null && cleanProv.isNotEmpty) {
        q = q.where('providerId', isEqualTo: cleanProv);
      }
      return q;
    }

    return Stream<List<WorkOffer>>.multi((subscriber) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? primarySub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? fallbackSub;

      void emit(QuerySnapshot<Map<String, dynamic>> snap) {
        final offers = snap.docs
            .map(
              (doc) => WorkOffer.fromJson(
                normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
              ),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        if (!subscriber.isClosed) {
          subscriber.add(List<WorkOffer>.unmodifiable(offers));
        }
      }

      void startUnorderedFallback() {
        if (fallbackSub != null) return;
        fallbackSub = buildBaseQuery().snapshots().listen(
          emit,
          onError: (Object err, StackTrace st) {
            if (!subscriber.isClosed) subscriber.addError(err, st);
          },
        );
      }

      try {
        primarySub = buildBaseQuery()
            .orderBy('createdAt', descending: true)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                if (err is FirebaseException &&
                    err.code == 'failed-precondition') {
                  unawaited(primarySub?.cancel());
                  startUnorderedFallback();
                  return;
                }
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      } catch (err, st) {
        if (err is FirebaseException && err.code == 'failed-precondition') {
          startUnorderedFallback();
        } else if (!subscriber.isClosed) {
          subscriber.addError(err, st);
        }
      }

      subscriber.onCancel = () async {
        await primarySub?.cancel();
        await fallbackSub?.cancel();
      };
    });
  }

  Future<List<Map<String, dynamic>>> queryMySubmittedOffers(
    String providerId, {
    int limit = 100,
  }) async {
    final cleanProv = providerId.trim();
    if (cleanProv.isEmpty || !_hasFirestoreRuntime) return const [];
    try {
      final snap = await _firestore
          .collection(FirestoreCollections.workOffers)
          .where('providerId', isEqualTo: cleanProv)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();
      return snap.docs
          .map(
            (doc) => normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
          )
          .toList();
    } on FirebaseException catch (e) {
      if (e.code != 'failed-precondition') rethrow;
      // Graceful fallback while composite index (providerId ASC, createdAt DESC) builds.
      final snap = await _firestore
          .collection(FirestoreCollections.workOffers)
          .where('providerId', isEqualTo: cleanProv)
          .limit(limit)
          .get();
      final docs = snap.docs
          .map(
            (doc) => normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
          )
          .toList();
      docs.sort(
        (a, b) => (b['createdAt']?.toString() ?? '')
            .compareTo(a['createdAt']?.toString() ?? ''),
      );
      return docs;
    }
  }

  Stream<List<WorkOffer>> streamMySubmittedOffers(
    String providerId, {
    int limit = 100,
  }) {
    final cleanProv = providerId.trim();
    if (cleanProv.isEmpty || !_hasFirestoreRuntime) {
      return Stream<List<WorkOffer>>.value(const []);
    }

    Query<Map<String, dynamic>> buildBaseQuery() {
      return _firestore
          .collection(FirestoreCollections.workOffers)
          .where('providerId', isEqualTo: cleanProv);
    }

    return Stream<List<WorkOffer>>.multi((subscriber) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? primarySub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? fallbackSub;

      void emit(QuerySnapshot<Map<String, dynamic>> snap) {
        final offers = snap.docs
            .map(
              (doc) => WorkOffer.fromJson(
                normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
              ),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        if (!subscriber.isClosed) {
          subscriber.add(List<WorkOffer>.unmodifiable(offers));
        }
      }

      void startUnorderedFallback() {
        if (fallbackSub != null) return;
        fallbackSub = buildBaseQuery().limit(limit).snapshots().listen(
          emit,
          onError: (Object err, StackTrace st) {
            if (!subscriber.isClosed) subscriber.addError(err, st);
          },
        );
      }

      try {
        primarySub = buildBaseQuery()
            .orderBy('createdAt', descending: true)
            .limit(limit)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                if (err is FirebaseException &&
                    err.code == 'failed-precondition') {
                  unawaited(primarySub?.cancel());
                  startUnorderedFallback();
                  return;
                }
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      } catch (err, st) {
        if (err is FirebaseException && err.code == 'failed-precondition') {
          startUnorderedFallback();
        } else if (!subscriber.isClosed) {
          subscriber.addError(err, st);
        }
      }

      subscriber.onCancel = () async {
        await primarySub?.cancel();
        await fallbackSub?.cancel();
      };
    });
  }
}

/// Production Cloud Firestore + Cloud Functions v2 implementation of [IWorksiteRepository].
///
/// All privileged writes (`createWorkRequest`, `submitWorkOffer`, `acceptWorkOffer`,
/// `transitionWorkRequestStatus`, `verifyHandoverAndComplete`, `submitRequestRating`,
/// `recordPaymentStatus`) execute through authenticated Cloud Functions v2 HTTP
/// callable endpoints first, and—when running against live [_FirestoreWorksiteStore]
/// on a Firebase Spark project where Cloud Functions return `not-found` /
/// `unavailable`—fall back cleanly to rule-compliant direct Firestore writes for
/// client-permitted actions while surfacing clear bilingual errors for server-only ops.
class FirebaseWorksiteRepository
    implements IWorksiteRepository, IWorksiteLiveRepository {
  static const String _handoverAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static String _generateSparkHandoverCode() {
    final rng = Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < 6; i++) {
      buffer.write(_handoverAlphabet[rng.nextInt(_handoverAlphabet.length)]);
    }
    return buffer.toString();
  }
  static const Set<WorkRequestStatus> _invoiceAttachmentStatuses = {
    WorkRequestStatus.pickedUp,
    WorkRequestStatus.inTransit,
    WorkRequestStatus.deliveredPendingConfirmation,
  };

  static const Set<WorkRequestStatus> _activeDisputableStatuses = {
    WorkRequestStatus.accepted,
    WorkRequestStatus.inProgress,
    WorkRequestStatus.pickedUp,
    WorkRequestStatus.inTransit,
    WorkRequestStatus.deliveredPendingConfirmation,
  };

  static const Map<WorkRequestStatus, WorkRequestStatus> _providerLinearNext = {
    WorkRequestStatus.accepted: WorkRequestStatus.inProgress,
    WorkRequestStatus.inProgress: WorkRequestStatus.pickedUp,
    WorkRequestStatus.pickedUp: WorkRequestStatus.inTransit,
    WorkRequestStatus.inTransit: WorkRequestStatus.deliveredPendingConfirmation,
  };

  final Future<String?> Function() _currentUidProvider;
  final FirebaseFunctionsCallableClient _functionsClient;
  final FirebaseWorksiteStore _store;
  final SparkWorksiteWriteGateway? _sparkGatewayOverride;
  final FirebaseNotificationStore? _notificationStoreOverride;

  FirebaseWorksiteRepository({
    fb_auth.FirebaseAuth? firebaseAuth,
    FirebaseFirestore? firestore,
    FirebaseFunctionsCallableClient? functionsClient,
  })  : _currentUidProvider = (() async =>
            (firebaseAuth ?? fb_auth.FirebaseAuth.instance).currentUser?.uid),
        _functionsClient = functionsClient ??
            FirebaseFunctionsCallableClient(
              idTokenProvider: () async =>
                  (firebaseAuth ?? fb_auth.FirebaseAuth.instance)
                      .currentUser
                      ?.getIdToken(),
            ),
        _store = _FirestoreWorksiteStore(firestore, firebaseAuth),
        _sparkGatewayOverride = null,
        _notificationStoreOverride = null;

  @visibleForTesting
  FirebaseWorksiteRepository.withDeps({
    required Future<String?> Function() currentUidProvider,
    required FirebaseFunctionsCallableClient functionsClient,
    required FirebaseWorksiteStore store,
    SparkWorksiteWriteGateway? sparkFallbackGateway,
    FirebaseNotificationStore? notificationStore,
  })  : _currentUidProvider = currentUidProvider,
        _functionsClient = functionsClient,
        _store = store,
        _sparkGatewayOverride = sparkFallbackGateway,
        _notificationStoreOverride = notificationStore;

  SparkWorksiteWriteGateway? get _sparkGateway {
    if (_sparkGatewayOverride != null) return _sparkGatewayOverride;
    final store = _store;
    if (store is _FirestoreWorksiteStore) return store;
    return null;
  }

  FirebaseNotificationStore? get _notificationStore {
    if (_notificationStoreOverride != null) return _notificationStoreOverride;
    final store = _store;
    if (store is FirebaseNotificationStore) {
      return store as FirebaseNotificationStore;
    }
    final gateway = _sparkGatewayOverride;
    if (gateway is FirebaseNotificationStore) {
      return gateway as FirebaseNotificationStore;
    }
    return null;
  }

  bool _isSparkFallbackTrigger(Object error) {
    return error is WorksiteRepositoryException &&
        (error.code == 'not-found' || error.code == 'unavailable') &&
        _sparkGateway != null;
  }

  dynamic _timestampToken() {
    if (_store is _FirestoreWorksiteStore) {
      return FieldValue.serverTimestamp();
    }
    return DateTime.now().toUtc().toIso8601String();
  }

  dynamic _scheduledByToken(DateTime scheduledBy) {
    if (_store is _FirestoreWorksiteStore) {
      return Timestamp.fromDate(scheduledBy.toUtc());
    }
    return scheduledBy.toUtc().toIso8601String();
  }

  String _generateClientId(String prefix) {
    final micros = DateTime.now().toUtc().microsecondsSinceEpoch;
    return '${prefix}_$micros';
  }

  Future<String> _requireSignedInUid({String? expectedUid}) async {
    final uid = (await _currentUidProvider())?.trim();
    if (uid == null || uid.isEmpty) {
      throw WorksiteRepositoryException.unauthenticated();
    }
    if (expectedUid != null &&
        expectedUid.trim().isNotEmpty &&
        expectedUid.trim() != uid) {
      throw const WorksiteRepositoryException(
        code: 'permission-denied',
        messageAr: 'لا يمكنك تنفيذ هذا الإجراء نيابةً عن مستخدم آخر.',
        messageEn: 'Authenticated UID does not match actor UID.',
      );
    }
    return uid;
  }

  WorkRequest _parseWorkRequest(Map<String, dynamic> json) {
    final parsed = WorkRequest.fromJson(json);
    if (json['isHandoverVerified'] == null &&
        parsed.status == WorkRequestStatus.completed) {
      return parsed.copyWith(isHandoverVerified: true);
    }
    return parsed;
  }

  WorksiteRepositoryException _mapSparkPermissionError(
    Object error, {
    required String permissionDeniedAr,
    required String permissionDeniedEn,
  }) {
    final wrapped = WorksiteRepositoryException.fromFirebase(error);
    if (wrapped.code == 'permission-denied') {
      return WorksiteRepositoryException(
        code: 'permission-denied',
        messageAr: permissionDeniedAr,
        messageEn: permissionDeniedEn,
      );
    }
    return wrapped;
  }

  @override
  Future<WorkRequest> createRequest(WorkRequest request) async {
    final uid = await _requireSignedInUid(expectedUid: request.requesterId);

    final itemsBudget = request.maxItemsCapMinor.minorUnits > 0
        ? request.maxItemsCapMinor.minorUnits
        : request.estimatedItemsCostMinor.minorUnits;
    final budgetMinor = itemsBudget + request.deliveryFeeBudgetMinor.minorUnits;
    if (budgetMinor <= 0) {
      throw const WorksiteRepositoryException(
        code: 'invalid-argument',
        messageAr: 'يجب أن تكون الميزانية التقديرية أكبر من صفر.',
        messageEn: 'Total budget minor units must be a positive integer.',
      );
    }

    final cleanTitle = request.title.trim();
    final cleanDesc = request.description.trim().isNotEmpty
        ? request.description.trim()
        : (request.itemNotes?.trim().isNotEmpty == true
            ? request.itemNotes!.trim()
            : cleanTitle);
    final cleanPickup = request.pickupLocation.trim();
    final cleanDropoff = request.dropoffWorksite.trim();
    final cleanArea = request.municipality.trim();

    try {
      final result = await _functionsClient.call('createWorkRequest', {
        'title': cleanTitle,
        'description': cleanDesc,
        'pickupLocation': cleanPickup,
        'deliveryLocation': cleanDropoff,
        'deliveryArea': cleanArea,
        'budgetMinor': budgetMinor,
        'paymentMethod': request.paymentMethod.value,
        if (request.requesterName.trim().isNotEmpty)
          'requesterName': request.requesterName.trim(),
        if (request.supplyCategory.trim().isNotEmpty)
          'supplyCategory': request.supplyCategory.trim(),
        if (request.siteContactName?.trim().isNotEmpty == true)
          'siteContactName': request.siteContactName!.trim(),
        if (request.siteContactPhone?.trim().isNotEmpty == true)
          'siteContactPhone': request.siteContactPhone!.trim(),
        if (request.itemNotes?.trim().isNotEmpty == true)
          'itemNotes': request.itemNotes!.trim(),
        'estimatedItemsCostMinor': request.estimatedItemsCostMinor.minorUnits,
        'maxItemsCapMinor': request.maxItemsCapMinor.minorUnits,
        'deliveryFeeBudgetMinor': request.deliveryFeeBudgetMinor.minorUnits,
        if (request.scheduledBy != null)
          'scheduledBy': request.scheduledBy!.toUtc().toIso8601String(),
        if (request.referenceImageUrls.isNotEmpty)
          'referenceImageUrls': request.referenceImageUrls.take(5).toList(),
      });

      final rawRequest = result['request'];
      if (rawRequest is Map) {
        return _parseWorkRequest(
          normalizeFirestoreDocument(
            rawRequest.map((k, v) => MapEntry(k.toString(), v)),
            fallbackId: result['requestId']?.toString(),
          ),
        );
      }

      final createdId = result['requestId']?.toString() ?? '';
      if (createdId.isNotEmpty) {
        final fetched = await getRequestById(createdId);
        if (fetched != null) return fetched;
      }

      throw const WorksiteRepositoryException(
        code: 'internal',
        messageAr: 'تعذّر قراءة بيانات الطلب بعد إنشائه.',
        messageEn: 'Server response did not include created WorkRequest.',
      );
    } on WorksiteRepositoryException catch (e) {
      if (!_isSparkFallbackTrigger(e)) rethrow;

      final gateway = _sparkGateway!;
      final requestId = request.id.trim().isNotEmpty
          ? request.id.trim()
          : _generateClientId('req');
      final eventId = _generateClientId('evt');
      final ts = _timestampToken();

      // Spark client create strictly omits server-locked/nullable meta fields and uses
      // string pickupLocation/deliveryLocation to stay well under the 1,000 AST cap.
      final doc = <String, dynamic>{
        'id': requestId,
        'requesterId': uid,
        if (request.requesterName.trim().isNotEmpty)
          'requesterName': request.requesterName.trim(),
        'category': 'worksite_supply',
        if (request.supplyCategory.trim().isNotEmpty)
          'supplyCategory': request.supplyCategory.trim(),
        'title': cleanTitle,
        'description': cleanDesc,
        'pickupLocation': cleanPickup,
        'deliveryLocation': cleanDropoff,
        'deliveryArea': cleanArea,
        if (request.siteContactName?.trim().isNotEmpty == true)
          'siteContactName': request.siteContactName!.trim(),
        if (request.siteContactPhone?.trim().isNotEmpty == true)
          'siteContactPhone': request.siteContactPhone!.trim(),
        if (request.itemNotes?.trim().isNotEmpty == true)
          'itemNotes': request.itemNotes!.trim(),
        'budgetMinor': budgetMinor,
        'estimatedItemsCostMinor': request.estimatedItemsCostMinor.minorUnits,
        'maxItemsCapMinor': request.maxItemsCapMinor.minorUnits,
        'deliveryFeeBudgetMinor': request.deliveryFeeBudgetMinor.minorUnits,
        'paymentMethod': request.paymentMethod.value,
        'paymentStatus': PaymentSettlementStatus.unpaid.value,
        'paymentProofUrl': null,
        'paymentReference': null,
        'status': WorkRequestStatus.open.value,
        'offerCount': 0,
        'selectedOfferId': null,
        'assignedProviderId': null,
        'assignedProviderName': null,
        'agreedAmountMinor': null,
        'agreedFeeMinor': null,
        'isHandoverVerified': false,
        'cancellationReason': null,
        'disputeReason': null,
        if (request.referenceImageUrls.isNotEmpty)
          'referenceImageUrls': request.referenceImageUrls.take(5).toList(),
        if (request.scheduledBy != null)
          'scheduledBy': _scheduledByToken(request.scheduledBy!),
        'createdAt': ts,
        'updatedAt': ts,
      };

      final eventDoc = <String, dynamic>{
        'id': eventId,
        'requestId': requestId,
        'actorId': uid,
        'actorRole': 'requester',
        'type': 'request_created',
        'eventType': 'request_created',
        'toStatus': WorkRequestStatus.open.value,
        'note': 'تم إنشاء طلب التوريد بنجاح.',
        'createdAt': ts,
      };

      try {
        await gateway.createRequestAndEvent(
          requestId: requestId,
          requestDoc: doc,
          eventId: eventId,
          eventDoc: eventDoc,
        );
      } catch (err) {
        throw _mapSparkPermissionError(
          err,
          permissionDeniedAr:
              'تعذّر إنشاء الطلب بسبب قيود صلاحيات Firestore. تحقق من تسجيل الدخول وصحة الحقول.',
          permissionDeniedEn:
              'Firestore rules denied creating this work request. Check sign-in status and required fields.',
        );
      }

      final fetched = await getRequestById(requestId);
      if (fetched != null) return fetched;

      final nowUtc = DateTime.now().toUtc();
      return request.copyWith(
        id: requestId,
        requesterId: uid,
        status: WorkRequestStatus.open,
        paymentSettlementStatus: PaymentSettlementStatus.unpaid,
        offerCount: 0,
        createdAt: nowUtc,
        updatedAt: nowUtc,
      );
    }
  }

  @override
  Future<List<WorkRequest>> listRequests({
    WorkRequestStatus? status,
    String? municipality,
    String? requesterId,
    String? assignedProviderId,
    int limit = 50,
  }) async {
    await _requireSignedInUid();
    try {
      final hasSecondaryFilter =
          (requesterId != null && requesterId.trim().isNotEmpty) &&
                  (status != null ||
                      (municipality != null && municipality.trim().isNotEmpty)) ||
              (assignedProviderId != null &&
                      assignedProviderId.trim().isNotEmpty) &&
                  (status != null ||
                      (municipality != null && municipality.trim().isNotEmpty)) ||
              (municipality != null &&
                  municipality.trim().isNotEmpty &&
                  status == null);
      final fetchLimit = hasSecondaryFilter ? limit * 2 : limit;

      final docs = await _store.queryWorkRequests(
        status: status,
        municipality: municipality,
        requesterId: requesterId,
        assignedProviderId: assignedProviderId,
        limit: fetchLimit,
      );

      final cleanArea = municipality?.trim().toLowerCase();
      final cleanReq = requesterId?.trim();
      final cleanProv = assignedProviderId?.trim();

      final filtered = docs.map(_parseWorkRequest).where((r) {
        if (status != null && r.status != status) return false;
        if (cleanArea != null &&
            cleanArea.isNotEmpty &&
            r.municipality.trim().toLowerCase() != cleanArea &&
            !r.municipality.toLowerCase().contains(cleanArea)) {
          return false;
        }
        if (cleanReq != null && cleanReq.isNotEmpty && r.requesterId != cleanReq) {
          return false;
        }
        if (cleanProv != null &&
            cleanProv.isNotEmpty &&
            r.assignedProviderId != cleanProv) {
          return false;
        }
        return true;
      }).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return filtered.take(limit).toList();
    } catch (e) {
      throw WorksiteRepositoryException.fromFirebase(e);
    }
  }

  @override
  Future<WorkRequest?> getRequestById(String requestId) async {
    await _requireSignedInUid();
    final cleanId = requestId.trim();
    if (cleanId.isEmpty) {
      throw const WorksiteRepositoryException(
        code: 'invalid-argument',
        messageAr: 'معرف الطلب مطلوب.',
        messageEn: 'requestId is required.',
      );
    }
    try {
      final doc = await _store.getWorkRequestDoc(cleanId);
      if (doc == null) return null;
      return _parseWorkRequest(doc);
    } catch (e) {
      throw WorksiteRepositoryException.fromFirebase(e);
    }
  }

  @override
  Future<List<WorkOffer>> listOffersForRequest(String requestId) async {
    final uid = await _requireSignedInUid();
    final cleanId = requestId.trim();
    if (cleanId.isEmpty) {
      throw const WorksiteRepositoryException(
        code: 'invalid-argument',
        messageAr: 'معرف الطلب مطلوب.',
        messageEn: 'requestId is required.',
      );
    }
    try {
      final store = _store;
      if (store is FirebaseScopedWorkOfferStore) {
        final scopedStore = store as FirebaseScopedWorkOfferStore;
        final reqDoc = await _store.getWorkRequestDoc(cleanId);
        final isRequester = reqDoc != null && reqDoc['requesterId'] == uid;
        if (isRequester || await scopedStore.isCurrentUserAdmin()) {
          final docs = await _store.queryWorkOffers(cleanId);
          return docs.map(WorkOffer.fromJson).toList();
        }
        final scopedDocs =
            await scopedStore.queryWorkOffersForProvider(cleanId, uid);
        return scopedDocs.map(WorkOffer.fromJson).toList();
      }
      final docs = await _store.queryWorkOffers(cleanId);
      return docs.map(WorkOffer.fromJson).toList();
    } catch (e) {
      throw WorksiteRepositoryException.fromFirebase(e);
    }
  }

  @override
  Future<WorkOffer> submitOffer(WorkOffer offer) async {
    final uid = await _requireSignedInUid(expectedUid: offer.providerId);
    final serviceFeeMinor = offer.proposedFeeMinor.minorUnits;
    final totalAmountMinor =
        (offer.estimatedItemsCostMinor?.minorUnits ?? 0) + serviceFeeMinor;
    if (serviceFeeMinor < 0 || totalAmountMinor <= 0) {
      throw const WorksiteRepositoryException(
        code: 'invalid-argument',
        messageAr: 'قيمة العرض ورسوم التوصيل يجب أن تكون أرقاماً صحيحة موجبة.',
        messageEn: 'Offer totalAmountMinor must be > 0 and fee >= 0.',
      );
    }

    final cleanReqId = offer.requestId.trim();

    try {
      final result = await _functionsClient.call('submitWorkOffer', {
        'requestId': cleanReqId,
        'totalAmountMinor': totalAmountMinor,
        'serviceFeeMinor': serviceFeeMinor,
        'etaMinutes': offer.estimatedEtaMinutes,
        if (offer.notes != null && offer.notes!.trim().isNotEmpty)
          'notes': offer.notes!.trim(),
      });

      final rawOffer = result['offer'];
      if (rawOffer is Map) {
        return WorkOffer.fromJson(
          normalizeFirestoreDocument(
            rawOffer.map((k, v) => MapEntry(k.toString(), v)),
            fallbackId: result['offerId']?.toString(),
          ),
        );
      }

      return offer.copyWith(
        id: result['offerId']?.toString() ?? offer.id,
        status: 'pending',
      );
    } on WorksiteRepositoryException catch (e) {
      if (!_isSparkFallbackTrigger(e)) rethrow;

      final gateway = _sparkGateway!;
      final reqDoc = await _store.getWorkRequestDoc(cleanReqId);
      if (reqDoc == null) {
        throw const WorksiteRepositoryException(
          code: 'not-found',
          messageAr: 'طلب التوريد غير موجود.',
          messageEn: 'Work request not found.',
        );
      }
      if (reqDoc['requesterId'] == uid) {
        throw const WorksiteRepositoryException(
          code: 'permission-denied',
          messageAr: 'لا يمكنك تقديم عرض على طلب قمت بإنشائه.',
          messageEn: 'Requester cannot submit an offer on their own request.',
        );
      }
      final statusStr = reqDoc['status']?.toString() ?? '';
      if (statusStr != 'open' && statusStr != 'offer_received') {
        throw WorksiteRepositoryException(
          code: 'failed-precondition',
          messageAr: 'لا يمكن تقديم عرض في حالة الطلب الحالية.',
          messageEn: "Cannot submit offer when request status is '$statusStr'.",
        );
      }

      final provDoc = await gateway.getProviderProfileDoc(uid);
      if (provDoc == null || provDoc['approvalStatus'] != 'approved') {
        throw const WorksiteRepositoryException(
          code: 'permission-denied',
          messageAr:
              'تقديم العروض متاح فقط للمزودين المعتمدين بالهوية الوطنية / الإقامة.',
          messageEn:
              'Provider profile must have approvalStatus == approved to submit offers.',
        );
      }

      final offerId = offer.id.trim().isNotEmpty
          ? offer.id.trim()
          : _generateClientId('off');
      final resolvedName = offer.providerName.trim().isNotEmpty
          ? offer.providerName.trim()
          : (provDoc['fullName']?.toString().trim().isNotEmpty == true
              ? provDoc['fullName'].toString().trim()
              : 'مزود معتمد');
      final resolvedRating =
          (provDoc['ratingAvg'] as num?)?.toDouble() ?? offer.providerRating;
      final resolvedJobs =
          (provDoc['completedTasksCount'] as num?)?.toInt() ??
              offer.providerCompletedJobs;
      final ts = _timestampToken();

      final offerDoc = <String, dynamic>{
        'id': offerId,
        'requestId': cleanReqId,
        'providerId': uid,
        'providerName': resolvedName,
        'providerRating': resolvedRating,
        'providerCompletedJobs': resolvedJobs,
        'totalAmountMinor': totalAmountMinor,
        'serviceFeeMinor': serviceFeeMinor,
        if (offer.estimatedItemsCostMinor != null)
          'estimatedItemsCostMinor': offer.estimatedItemsCostMinor!.minorUnits,
        'etaMinutes': offer.estimatedEtaMinutes,
        if (offer.notes != null && offer.notes!.trim().isNotEmpty)
          'notes': offer.notes!.trim(),
        'isSelected': false,
        'status': 'pending',
        'createdAt': ts,
        'updatedAt': ts,
      };

      try {
        await gateway.createWorkOffer(offerId: offerId, offerDoc: offerDoc);
      } catch (err) {
        throw _mapSparkPermissionError(
          err,
          permissionDeniedAr:
              'يتطلب تقديم العروض اعتماد حساب المزود، كما يتطلب تحديث عداد الطلب تفعيل Cloud Functions (خطة Blaze).',
          permissionDeniedEn:
              'Offer submission denied by Firestore rules. Provider approval and Cloud Functions (Blaze) are required for offerCount updates.',
        );
      }

      final store = _store;
      if (store is _FirestoreWorksiteStore) {
        try {
          await store.incrementRequestOfferCountSpark(
            requestId: cleanReqId,
            transitionFromOpen: statusStr == 'open',
          );
        } catch (err) {
          if (kDebugMode) {
            debugPrint(
              '[FirebaseWorksiteRepository] Spark offerCount/status update skipped: $err',
            );
          }
        }
        final requesterId = reqDoc['requesterId']?.toString().trim() ?? '';
        final reqTitle = reqDoc['title']?.toString().trim() ?? 'طلب التوريد';
        final feeQar = offer.proposedFeeMinor.format(isArabic: true);
        final feeQarEn = offer.proposedFeeMinor.format(isArabic: false);
        await FirebaseNotificationWriter.send(
          firestore: store._firestore,
          auth: store._injectedAuth,
          recipientId: requesterId,
          senderId: uid,
          senderName: resolvedName,
          type: 'worksite_offer_received',
          category: 'worksite_supply',
          title: 'عرض جديد على طلبك: $reqTitle',
          titleAr: 'عرض جديد على طلبك: $reqTitle',
          titleEn: 'New offer on your request: $reqTitle',
          body: 'قدّم $resolvedName عرضاً برسوم توصيل $feeQar.',
          bodyAr: 'قدّم $resolvedName عرضاً برسوم توصيل $feeQar.',
          bodyEn: '$resolvedName submitted an offer ($feeQarEn delivery fee).',
          requestId: cleanReqId,
          offerId: offerId,
          targetRoute: '/work-requests/$cleanReqId',
        );
      }

      return offer.copyWith(
        id: offerId,
        requestId: cleanReqId,
        providerId: uid,
        providerName: resolvedName,
        providerRating: resolvedRating,
        providerCompletedJobs: resolvedJobs,
        isSelected: false,
        status: 'pending',
        updatedAt: DateTime.now().toUtc(),
      );
    }
  }

  /// Withdraws a pending offer owned by [providerId] via Cloud Function
  /// `withdrawWorkOffer`, falling back to rule-compliant Spark direct write when
  /// Cloud Functions are unavailable.
  @override
  Future<void> withdrawOffer({
    required String requestId,
    required String offerId,
    required String providerId,
  }) async {
    final uid = await _requireSignedInUid(expectedUid: providerId);
    final cleanReqId = requestId.trim();
    final cleanOfferId = offerId.trim();

    try {
      await _functionsClient.call('withdrawWorkOffer', {
        'requestId': cleanReqId,
        'offerId': cleanOfferId,
      });
      return;
    } on WorksiteRepositoryException catch (e) {
      if (!_isSparkFallbackTrigger(e)) rethrow;
    }

    final gateway = _sparkGateway;
    if (gateway == null) {
      throw const WorksiteRepositoryException(
        code: 'unavailable',
        messageAr: 'خدمة سحب العرض غير متاحة في هذه البيئة.',
        messageEn: 'Offer withdrawal is unavailable in this store configuration.',
      );
    }
    final existing = await gateway.getWorkOfferDoc(cleanOfferId);
    if (existing == null || existing['requestId'] != cleanReqId) {
      throw const WorksiteRepositoryException(
        code: 'not-found',
        messageAr: 'العرض المطلوب غير موجود.',
        messageEn: 'Offer not found.',
      );
    }
    if (existing['providerId'] != uid) {
      throw const WorksiteRepositoryException(
        code: 'permission-denied',
        messageAr: 'صاحب العرض فقط يمكنه سحب عرضه.',
        messageEn: 'Only the offer owner may withdraw it.',
      );
    }
    if (existing['status'] != 'pending') {
      throw const WorksiteRepositoryException(
        code: 'failed-precondition',
        messageAr: 'يمكن سحب العروض المعلقة فقط.',
        messageEn: 'Only pending offers can be withdrawn.',
      );
    }
    try {
      await gateway.withdrawWorkOffer(
        offerId: cleanOfferId,
        patch: {
          'status': 'withdrawn',
          'updatedAt': _timestampToken(),
        },
      );
      final store = _store;
      if (store is _FirestoreWorksiteStore) {
        final reqDoc = await _store.getWorkRequestDoc(cleanReqId);
        final requesterId = reqDoc?['requesterId']?.toString().trim() ?? '';
        final reqTitle = reqDoc?['title']?.toString().trim() ?? 'طلب التوريد';
        final providerName =
            existing['providerName']?.toString().trim() ?? 'المزود';
        await FirebaseNotificationWriter.send(
          firestore: store._firestore,
          auth: store._injectedAuth,
          recipientId: requesterId,
          senderId: uid,
          senderName: providerName,
          type: 'worksite_offer_withdrawn',
          category: 'worksite_supply',
          title: 'تم سحب عرض على طلبك: $reqTitle',
          titleAr: 'تم سحب عرض على طلبك: $reqTitle',
          titleEn: 'An offer was withdrawn on: $reqTitle',
          body: 'قام $providerName بسحب عرضه على طلبك.',
          bodyAr: 'قام $providerName بسحب عرضه على طلبك.',
          bodyEn: '$providerName withdrew their offer on your request.',
          requestId: cleanReqId,
          offerId: cleanOfferId,
          targetRoute: '/work-requests/$cleanReqId',
        );
      }
    } catch (err) {
      throw _mapSparkPermissionError(
        err,
        permissionDeniedAr: 'لا يمكن سحب هذا العرض في حالته الحالية.',
        permissionDeniedEn: 'Cannot withdraw offer in its current state.',
      );
    }
  }

  /// Requester declines an individual pending offer (Spark-safe), updating
  /// `work_offers/{offerId}` to `rejected`, recalculating `work_requests/{requestId}`
  /// `offerCount` & `status` (`open` if 0 remaining pending offers, else `offer_received`),
  /// and sending a bilingual `worksite_offer_rejected` notification to the provider.
  @override
  Future<bool> rejectOffer({
    required String requestId,
    required String offerId,
    String? reason,
  }) async {
    final uid = await _requireSignedInUid();
    final cleanReqId = requestId.trim();
    final cleanOfferId = offerId.trim();
    final cleanReason = reason?.trim() ?? '';
    if (cleanReqId.isEmpty || cleanOfferId.isEmpty) {
      throw const WorksiteRepositoryException(
        code: 'invalid-argument',
        messageAr: 'معرف الطلب ومعرف العرض مطلوبان.',
        messageEn: 'requestId and offerId are required.',
      );
    }

    final reqDoc = await _store.getWorkRequestDoc(cleanReqId);
    if (reqDoc == null) {
      throw const WorksiteRepositoryException(
        code: 'not-found',
        messageAr: 'طلب التوريد غير موجود.',
        messageEn: 'Work request not found.',
      );
    }
    if (reqDoc['requesterId']?.toString().trim() != uid) {
      throw const WorksiteRepositoryException(
        code: 'permission-denied',
        messageAr: 'صاحب الطلب فقط يمكنه رفض العرض.',
        messageEn: 'Only the request owner may decline an offer.',
      );
    }

    final gateway = _sparkGateway;
    Map<String, dynamic>? offerDoc;
    if (gateway != null) {
      offerDoc = await gateway.getWorkOfferDoc(cleanOfferId);
    }
    if (offerDoc == null) {
      final allOffers = await _store.queryWorkOffers(cleanReqId);
      for (final item in allOffers) {
        if (item['id']?.toString().trim() == cleanOfferId) {
          offerDoc = item;
          break;
        }
      }
    }
    if (offerDoc == null || offerDoc['requestId']?.toString().trim() != cleanReqId) {
      throw const WorksiteRepositoryException(
        code: 'not-found',
        messageAr: 'العرض المطلوب غير موجود.',
        messageEn: 'Offer not found.',
      );
    }
    if (offerDoc['status']?.toString().trim() != 'pending') {
      throw const WorksiteRepositoryException(
        code: 'failed-precondition',
        messageAr: 'يمكن رفض العروض المعلقة فقط.',
        messageEn: 'Only pending offers can be declined.',
      );
    }

    final ts = _timestampToken();
    final store = _store;
    try {
      if (store is _FirestoreWorksiteStore) {
        await store.rejectWorkOfferSpark(offerId: cleanOfferId, ts: ts);
      } else if (gateway != null) {
        await gateway.withdrawWorkOffer(
          offerId: cleanOfferId,
          patch: {
            'status': 'rejected',
            'isSelected': false,
            'respondedAt': ts,
            'updatedAt': ts,
          },
        );
      } else {
        throw const WorksiteRepositoryException(
          code: 'unavailable',
          messageAr: 'خدمة رفض العرض غير متاحة في هذه البيئة.',
          messageEn: 'Offer rejection is unavailable in this store configuration.',
        );
      }
    } catch (err) {
      if (err is WorksiteRepositoryException) rethrow;
      throw _mapSparkPermissionError(
        err,
        permissionDeniedAr: 'تعذّر رفض العرض وفق قواعد أمان Firestore.',
        permissionDeniedEn: 'Firestore rules denied rejecting this work offer.',
      );
    }

    // Recompute remaining pending offers and sync work_requests/{requestId}.
    try {
      final allOffers = await _store.queryWorkOffers(cleanReqId);
      final remainingCount = allOffers
          .where(
            (o) =>
                o['id']?.toString().trim() != cleanOfferId &&
                o['status']?.toString().trim() == 'pending',
          )
          .length;
      if (store is _FirestoreWorksiteStore) {
        await store.updateRequestAfterOfferRejectionSpark(
          requestId: cleanReqId,
          remainingPendingCount: remainingCount,
          ts: ts,
        );
      } else if (gateway != null) {
        await gateway.updateWorkRequestAndAppendEvent(
          requestId: cleanReqId,
          requestPatch: {
            'offerCount': remainingCount,
            'status': remainingCount == 0
                ? WorkRequestStatus.open.value
                : WorkRequestStatus.offerReceived.value,
            'updatedAt': ts,
          },
        );
      }
    } catch (err) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseWorksiteRepository] rejectOffer($cleanReqId/$cleanOfferId) request offerCount/status sync warning: $err',
        );
      }
    }

    if (store is _FirestoreWorksiteStore) {
      final providerId = offerDoc['providerId']?.toString().trim() ?? '';
      final reqTitle = reqDoc['title']?.toString().trim().isNotEmpty == true
          ? reqDoc['title'].toString().trim()
          : 'طلب التوريد';
      final requesterName = reqDoc['requesterName']?.toString().trim();
      final reasonSuffix = cleanReason.isNotEmpty ? ' ($cleanReason)' : '';
      if (providerId.isNotEmpty && providerId != uid) {
        await FirebaseNotificationWriter.send(
          firestore: store._firestore,
          auth: store._injectedAuth,
          recipientId: providerId,
          senderId: uid,
          senderName: requesterName,
          type: 'worksite_offer_rejected',
          category: 'worksite_supply',
          title: 'تم رفض عرضك: $reqTitle',
          titleAr: 'تم رفض عرضك: $reqTitle',
          titleEn: 'Your offer was declined: $reqTitle',
          body: 'قام صاحب الطلب برفض عرضك المقدم على $reqTitle$reasonSuffix.',
          bodyAr: 'قام صاحب الطلب برفض عرضك المقدم على $reqTitle$reasonSuffix.',
          bodyEn: 'The requester declined your offer on $reqTitle$reasonSuffix.',
          requestId: cleanReqId,
          offerId: cleanOfferId,
          targetRoute: '/work-requests/$cleanReqId',
        );
      }
    }

    return true;
  }

  /// Cancels an open/offer-received request owned by [requesterId], appending
  /// an audit event, marking pending `work_offers` as `rejected`, and notifying each runner.
  @override
  Future<WorkRequest> cancelRequest({
    required String requestId,
    required String requesterId,
    String? reason,
  }) async {
    final cleanReqId = requestId.trim();
    final cleanReason = reason?.trim();
    final updated = await updateFulfillmentStatus(
      requestId: cleanReqId,
      nextStatus: WorkRequestStatus.cancelled,
      actorId: requesterId,
      actorRole: 'requester',
      note:
          (cleanReason != null && cleanReason.isNotEmpty) ? cleanReason : null,
    );

    final store = _store;
    if (store is _FirestoreWorksiteStore) {
      try {
        final offerDocs = await _store.queryWorkOffers(cleanReqId);
        final ts = _timestampToken();
        final reqTitle = updated.title.trim().isNotEmpty
            ? updated.title.trim()
            : 'طلب التوريد';
        for (final offerDoc in offerDocs) {
          if (offerDoc['status']?.toString() != 'pending') continue;
          final offerId = offerDoc['id']?.toString().trim() ?? '';
          final runnerId = offerDoc['providerId']?.toString().trim() ?? '';
          if (offerId.isEmpty) continue;
          try {
            await store.rejectWorkOfferSpark(offerId: offerId, ts: ts);
          } catch (e) {
            if (kDebugMode) {
              debugPrint(
                '[FirebaseWorksiteRepository] cancelRequest reject pending offer ($offerId) warning: $e',
              );
            }
          }
          if (runnerId.isNotEmpty) {
            await FirebaseNotificationWriter.send(
              firestore: store._firestore,
              auth: store._injectedAuth,
              recipientId: runnerId,
              senderId: requesterId.trim(),
              senderName: updated.requesterName,
              type: 'worksite_offer_rejected',
              category: 'worksite_supply',
              title: 'تم إلغاء طلب التوريد: $reqTitle',
              titleAr: 'تم إلغاء طلب التوريد: $reqTitle',
              titleEn: 'Worksite request cancelled: $reqTitle',
              body: 'قام صاحب الطلب بإلغاء الطلب، وتم إغلاق عرضك المعلق.',
              bodyAr: 'قام صاحب الطلب بإلغاء الطلب، وتم إغلاق عرضك المعلق.',
              bodyEn:
                  'The requester cancelled this request and your pending offer was closed.',
              requestId: cleanReqId,
              offerId: offerId,
              targetRoute: '/work-requests/$cleanReqId',
            );
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            '[FirebaseWorksiteRepository] cancelRequest($cleanReqId) pending offers cleanup warning: $e',
          );
        }
      }
    }

    return updated;
  }

  @override
  Future<WorkRequest> acceptOffer({
    required String requestId,
    required String offerId,
    required String requesterId,
  }) async {
    await _requireSignedInUid(expectedUid: requesterId);
    try {
      await _functionsClient.call('acceptWorkOffer', {
        'requestId': requestId.trim(),
        'offerId': offerId.trim(),
      });

      final refreshed = await getRequestById(requestId);
      if (refreshed == null) {
        throw const WorksiteRepositoryException(
          code: 'not-found',
          messageAr: 'تعذر تحميل تفاصيل الطلب بعد قبول العرض.',
          messageEn: 'Work request not found after accepting offer.',
        );
      }
      return refreshed;
    } on WorksiteRepositoryException catch (e) {
      if (!_isSparkFallbackTrigger(e)) rethrow;
      final store = _store;
      if (store is! _FirestoreWorksiteStore) {
        throw const WorksiteRepositoryException(
          code: 'failed-precondition',
          messageAr:
              'قبول العرض وإصدار رمز التسليم السري (6 خانات) يتطلب تفعيل Cloud Functions على خطة Firebase Blaze أو التنفيذ عبر الخادم.',
          messageEn:
              'Accepting an offer and minting the cryptographic 6-char handover code requires deployed Cloud Functions (Firebase Blaze plan).',
        );
      }

      final cleanReqId = requestId.trim();
      final cleanOfferId = offerId.trim();
      final reqDoc = await _store.getWorkRequestDoc(cleanReqId);
      if (reqDoc == null) {
        throw const WorksiteRepositoryException(
          code: 'not-found',
          messageAr: 'طلب التوريد غير موجود.',
          messageEn: 'Work request not found.',
        );
      }
      if (reqDoc['requesterId'] != requesterId.trim()) {
        throw const WorksiteRepositoryException(
          code: 'permission-denied',
          messageAr: 'صاحب الطلب فقط يمكنه قبول العرض.',
          messageEn: 'Only the request owner may accept an offer.',
        );
      }
      final offerDoc = await store.getWorkOfferDoc(cleanOfferId);
      if (offerDoc == null || offerDoc['requestId'] != cleanReqId) {
        throw const WorksiteRepositoryException(
          code: 'not-found',
          messageAr: 'العرض المطلوب غير موجود.',
          messageEn: 'Offer not found.',
        );
      }
      final providerId = offerDoc['providerId']?.toString().trim() ?? '';
      final providerName = offerDoc['providerName']?.toString().trim() ?? 'المزود';
      final totalAmountMinor = (offerDoc['totalAmountMinor'] as num?)?.toInt();
      final serviceFeeMinor = (offerDoc['serviceFeeMinor'] as num?)?.toInt();
      final ts = _timestampToken();
      final eventId = _generateClientId('evt');
      final handoverCode = _generateSparkHandoverCode();

      try {
        await store.acceptOfferSpark(
          requestId: cleanReqId,
          offerId: cleanOfferId,
          offerPatch: {
            'status': 'accepted',
            'isSelected': true,
            'respondedAt': ts,
            'updatedAt': ts,
          },
          requestPatch: {
            'status': WorkRequestStatus.accepted.value,
            'selectedOfferId': cleanOfferId,
            'acceptedOfferId': cleanOfferId,
            'assignedProviderId': providerId,
            'assignedProviderName': providerName,
            if (totalAmountMinor != null && totalAmountMinor > 0)
              'agreedAmountMinor': totalAmountMinor,
            if (serviceFeeMinor != null && serviceFeeMinor >= 0)
              'agreedFeeMinor': serviceFeeMinor,
            'updatedAt': ts,
          },
          secretDoc: {
            'requestId': cleanReqId,
            'requesterId': requesterId.trim(),
            'assignedProviderId': providerId,
            'handoverCode': handoverCode,
            'createdAt': ts,
            'updatedAt': ts,
          },
          eventId: eventId,
          eventDoc: {
            'id': eventId,
            'requestId': cleanReqId,
            'actorId': requesterId.trim(),
            'actorRole': 'requester',
            'type': 'offer_accepted',
            'eventType': 'offer_accepted',
            'fromStatus': reqDoc['status']?.toString(),
            'toStatus': WorkRequestStatus.accepted.value,
            'note': 'تم قبول عرض $providerName وإصدار رمز التسليم.',
            'createdAt': ts,
          },
        );
      } catch (err) {
        throw _mapSparkPermissionError(
          err,
          permissionDeniedAr:
              'تعذّر قبول العرض وفق قواعد أمان Firestore.',
          permissionDeniedEn:
              'Firestore rules denied accepting this work offer.',
        );
      }

      final reqTitle = reqDoc['title']?.toString().trim() ?? 'طلب التوريد';
      final requesterName = reqDoc['requesterName']?.toString().trim();

      // Reject all competing pending offers and notify rejected runners.
      try {
        final siblingOffers = await _store.queryWorkOffers(cleanReqId);
        for (final sibling in siblingOffers) {
          final siblingId = sibling['id']?.toString().trim() ?? '';
          if (siblingId.isEmpty || siblingId == cleanOfferId) continue;
          if (sibling['status']?.toString() != 'pending') continue;
          try {
            await store.rejectWorkOfferSpark(offerId: siblingId, ts: ts);
          } catch (rejectErr) {
            if (kDebugMode) {
              debugPrint(
                '[FirebaseWorksiteRepository] Spark reject competing offer ($siblingId) warning: $rejectErr',
              );
            }
          }
          final rejectedRunnerId =
              sibling['providerId']?.toString().trim() ?? '';
          if (rejectedRunnerId.isNotEmpty && rejectedRunnerId != providerId) {
            await FirebaseNotificationWriter.send(
              firestore: store._firestore,
              auth: store._injectedAuth,
              recipientId: rejectedRunnerId,
              senderId: requesterId.trim(),
              senderName: requesterName,
              type: 'worksite_offer_rejected',
              category: 'worksite_supply',
              title: 'تم اختيار عرض آخر: $reqTitle',
              titleAr: 'تم اختيار عرض آخر: $reqTitle',
              titleEn: 'Another offer was selected: $reqTitle',
              body: 'قام صاحب الطلب بقبول عرض آخر لطلب التوريد.',
              bodyAr: 'قام صاحب الطلب بقبول عرض آخر لطلب التوريد.',
              bodyEn:
                  'The requester selected another provider offer for this worksite request.',
              requestId: cleanReqId,
              offerId: siblingId,
              targetRoute: '/work-requests/$cleanReqId',
            );
          }
        }
      } catch (siblingErr) {
        if (kDebugMode) {
          debugPrint(
            '[FirebaseWorksiteRepository] Spark competing offers query warning ($cleanReqId): $siblingErr',
          );
        }
      }

      await FirebaseNotificationWriter.send(
        firestore: store._firestore,
        auth: store._injectedAuth,
        recipientId: providerId,
        senderId: requesterId.trim(),
        senderName: requesterName,
        type: 'worksite_offer_accepted',
        category: 'worksite_supply',
        title: 'تم قبول عرضك على: $reqTitle',
        titleAr: 'تم قبول عرضك على: $reqTitle',
        titleEn: 'Your offer was accepted: $reqTitle',
        body: 'تم ترسية طلب التوريد عليك، يمكنك البدء بالتنفيذ الآن.',
        bodyAr: 'تم ترسية طلب التوريد عليك، يمكنك البدء بالتنفيذ الآن.',
        bodyEn: 'You have been assigned to this worksite request. You may begin fulfillment.',
        requestId: cleanReqId,
        offerId: cleanOfferId,
        targetRoute: '/work-requests/$cleanReqId',
      );

      final refreshed = await getRequestById(cleanReqId);
      if (refreshed == null) {
        throw const WorksiteRepositoryException(
          code: 'not-found',
          messageAr: 'تعذر تحميل تفاصيل الطلب بعد قبول العرض.',
          messageEn: 'Work request not found after accepting offer.',
        );
      }
      return refreshed;
    }
  }

  @override
  Future<WorkRequest> updateFulfillmentStatus({
    required String requestId,
    required WorkRequestStatus nextStatus,
    required String actorId,
    required String actorRole,
    String? note,
    String? receiptImageUrl,
    MoneyMinor? actualReceiptTotalMinor,
  }) async {
    final uid = await _requireSignedInUid(expectedUid: actorId);
    if (nextStatus == WorkRequestStatus.completed) {
      throw const WorksiteRepositoryException(
        code: 'failed-precondition',
        messageAr:
            'لا يمكن إكمال الطلب مباشرةً؛ يجب إدخال رمز التسليم الصحيح.',
        messageEn:
            "Status 'completed' can only be set by verifyHandoverCode.",
      );
    }

    final cleanReqId = requestId.trim();
    final cleanReceipt = receiptImageUrl?.trim();
    final cleanNote = note?.trim();

    try {
      await _functionsClient.call('transitionWorkRequestStatus', {
        'requestId': cleanReqId,
        'targetStatus': nextStatus.value,
        if (cleanNote != null && cleanNote.isNotEmpty) 'reason': cleanNote,
        if (cleanReceipt != null && cleanReceipt.isNotEmpty)
          'invoiceImageUrls': [cleanReceipt],
        if (actualReceiptTotalMinor != null)
          'actualReceiptTotalMinor': actualReceiptTotalMinor.minorUnits,
      });

      final refreshed = await getRequestById(cleanReqId);
      if (refreshed == null) {
        throw const WorksiteRepositoryException(
          code: 'not-found',
          messageAr: 'تعذر تحديث بيانات الطلب.',
          messageEn: 'Work request not found after status update.',
        );
      }
      return refreshed;
    } on WorksiteRepositoryException catch (e) {
      if (!_isSparkFallbackTrigger(e)) rethrow;

      final gateway = _sparkGateway!;
      final prevDoc = await _store.getWorkRequestDoc(cleanReqId);
      if (prevDoc == null) {
        throw const WorksiteRepositoryException(
          code: 'not-found',
          messageAr: 'طلب التوريد غير موجود.',
          messageEn: 'Work request not found.',
        );
      }

      final prevStatus =
          WorkRequestStatus.tryParse(prevDoc['status']?.toString()) ??
              WorkRequestStatus.open;
      final isRequester = prevDoc['requesterId'] == uid;
      final isAssignedProvider = prevDoc['assignedProviderId'] == uid;
      final role = actorRole.trim().toLowerCase();

      if (cleanReceipt != null && cleanReceipt.isNotEmpty) {
        if (!_invoiceAttachmentStatuses.contains(nextStatus)) {
          throw const WorksiteRepositoryException(
            code: 'invalid-argument',
            messageAr:
                'لا يمكن إرفاق الفاتورة إلا عند الاستلام أو التوصيل أو انتظار التأكيد.',
            messageEn:
                'Invoice URL can only be attached on picked_up, in_transit, or delivered_pending_confirmation.',
          );
        }
        if (!_isSafeMvpUrl(cleanReceipt)) {
          throw const WorksiteRepositoryException(
            code: 'invalid-argument',
            messageAr: 'رابط صورة الفاتورة غير صالح (مطلوب HTTPS أو GS).',
            messageEn: 'Valid HTTPS/HTTP/GS invoice URL is required.',
          );
        }
      }

      final ts = _timestampToken();
      final Map<String, dynamic> patch;
      final String resolvedEventRole;

      if (nextStatus == WorkRequestStatus.cancelled &&
          isRequester &&
          (prevStatus == WorkRequestStatus.open ||
              prevStatus == WorkRequestStatus.offerReceived)) {
        resolvedEventRole = 'requester';
        patch = {
          'status': WorkRequestStatus.cancelled.value,
          if (cleanNote != null && cleanNote.isNotEmpty)
            'cancellationReason': cleanNote,
          'updatedAt': ts,
        };
      } else if ((_providerLinearNext[prevStatus] == nextStatus ||
              (prevStatus == nextStatus &&
                  _invoiceAttachmentStatuses.contains(nextStatus) &&
                  cleanReceipt != null &&
                  cleanReceipt.isNotEmpty)) &&
          isAssignedProvider &&
          (role == 'provider' || role == 'admin')) {
        resolvedEventRole = 'provider';
        final existingInvoices = prevDoc['invoiceImageUrls'] is Iterable
            ? (prevDoc['invoiceImageUrls'] as Iterable)
                .map((item) => item.toString())
                .where((url) => url.isNotEmpty)
                .toList()
            : <String>[];
        if (cleanReceipt != null &&
            cleanReceipt.isNotEmpty &&
            !existingInvoices.contains(cleanReceipt) &&
            existingInvoices.length < 5) {
          existingInvoices.add(cleanReceipt);
        }
        patch = {
          'status': nextStatus.value,
          if (cleanReceipt != null && cleanReceipt.isNotEmpty)
            'invoiceImageUrls': existingInvoices,
          'updatedAt': ts,
        };
      } else if (nextStatus == WorkRequestStatus.disputed &&
          _activeDisputableStatuses.contains(prevStatus) &&
          (isRequester || isAssignedProvider)) {
        resolvedEventRole = isRequester ? 'requester' : 'provider';
        patch = {
          'status': WorkRequestStatus.disputed.value,
          if (cleanNote != null && cleanNote.isNotEmpty)
            'disputeReason': cleanNote,
          'updatedAt': ts,
        };
      } else {
        throw WorksiteRepositoryException(
          code: 'permission-denied',
          messageAr:
              'هذا الانتقال (${prevStatus.value} → ${nextStatus.value}) يتطلب صلاحية الإدارة أو Cloud Functions (خطة Blaze).',
          messageEn:
              "Transition '${prevStatus.value}' -> '${nextStatus.value}' requires Admin authorization or Cloud Functions (Firebase Blaze plan).",
        );
      }

      final eventId = _generateClientId('evt');
      final eventDoc = <String, dynamic>{
        'id': eventId,
        'requestId': cleanReqId,
        'actorId': uid,
        'actorRole': resolvedEventRole,
        'type': 'status_changed',
        'eventType': 'status_changed',
        'fromStatus': prevStatus.value,
        'toStatus': nextStatus.value,
        if (cleanNote != null && cleanNote.isNotEmpty) 'note': cleanNote,
        'createdAt': ts,
      };

      try {
        await gateway.updateWorkRequestAndAppendEvent(
          requestId: cleanReqId,
          requestPatch: patch,
          eventId: eventId,
          eventDoc: eventDoc,
        );
      } catch (err) {
        throw _mapSparkPermissionError(
          err,
          permissionDeniedAr:
              'تعذّر تحديث حالة الطلب وفق قواعد أمان Firestore (تأكد من اعتماد المزود وصلاحية الانتقال أو تفعيل Blaze Cloud Functions).',
          permissionDeniedEn:
              'Firestore rules denied this status update (verify approved provider status or deploy Cloud Functions on Blaze).',
        );
      }

      final refreshed = await getRequestById(cleanReqId);
      if (refreshed == null) {
        throw const WorksiteRepositoryException(
          code: 'not-found',
          messageAr: 'تعذر تحديث بيانات الطلب.',
          messageEn: 'Work request not found after status update.',
        );
      }
      final store = _store;
      if (nextStatus == WorkRequestStatus.cancelled &&
          store is _FirestoreWorksiteStore) {
        // Batch-reject any remaining pending offers so runners' `نشاطي` clears cleanly.
        try {
          final pendingOffers = await _store.queryWorkOffers(cleanReqId);
          final reqTitle = prevDoc['title']?.toString().trim() ?? 'طلب التوريد';
          final requesterName = prevDoc['requesterName']?.toString().trim();
          for (final offer in pendingOffers) {
            final offerId = offer['id']?.toString().trim() ?? '';
            if (offerId.isEmpty || offer['status']?.toString() != 'pending') {
              continue;
            }
            try {
              await store.rejectWorkOfferSpark(offerId: offerId, ts: ts);
            } catch (rejectErr) {
              if (kDebugMode) {
                debugPrint(
                  '[FirebaseWorksiteRepository] Spark reject pending offer ($offerId) on cancel warning: $rejectErr',
                );
              }
            }
            final runnerId = offer['providerId']?.toString().trim() ?? '';
            if (runnerId.isNotEmpty && runnerId != uid) {
              await FirebaseNotificationWriter.send(
                firestore: store._firestore,
                auth: store._injectedAuth,
                recipientId: runnerId,
                senderId: uid,
                senderName: requesterName,
                type: 'worksite_offer_rejected',
                category: 'worksite_supply',
                title: 'تم إلغاء طلب التوريد: $reqTitle',
                titleAr: 'تم إلغاء طلب التوريد: $reqTitle',
                titleEn: 'Worksite request cancelled: $reqTitle',
                body: 'قام صاحب الطلب بإلغاء طلب التوريد وإغلاق العروض المعلقة.',
                bodyAr: 'قام صاحب الطلب بإلغاء طلب التوريد وإغلاق العروض المعلقة.',
                bodyEn: 'The requester cancelled this worksite request and closed pending offers.',
                requestId: cleanReqId,
                offerId: offerId,
                targetRoute: '/work-requests/$cleanReqId',
              );
            }
          }
        } catch (offerErr) {
          if (kDebugMode) {
            debugPrint(
              '[FirebaseWorksiteRepository] Spark cancel pending offers warning ($cleanReqId): $offerErr',
            );
          }
        }
      }
      if (store is _FirestoreWorksiteStore) {
        final counterpartyId = isRequester
            ? (prevDoc['assignedProviderId']?.toString().trim() ?? '')
            : (prevDoc['requesterId']?.toString().trim() ?? '');
        final reqTitle = prevDoc['title']?.toString().trim() ?? 'طلب التوريد';
        final statusAr = nextStatus.label(isArabic: true);
        final statusEn = nextStatus.label(isArabic: false);
        await FirebaseNotificationWriter.send(
          firestore: store._firestore,
          auth: store._injectedAuth,
          recipientId: counterpartyId,
          senderId: uid,
          senderName: isRequester
              ? prevDoc['requesterName']?.toString()
              : prevDoc['assignedProviderName']?.toString(),
          type: nextStatus == WorkRequestStatus.disputed
              ? 'dispute_alert'
              : (nextStatus == WorkRequestStatus.deliveredPendingConfirmation
                  ? 'handover_pending'
                  : 'worksite_status_updated'),
          category: 'worksite_supply',
          title: 'تحديث حالة الطلب: $reqTitle',
          titleAr: 'تحديث حالة الطلب: $reqTitle',
          titleEn: 'Request status updated: $reqTitle',
          body: 'الحالة الجديدة: $statusAr${cleanNote != null && cleanNote.isNotEmpty ? " — $cleanNote" : ""}',
          bodyAr: 'الحالة الجديدة: $statusAr${cleanNote != null && cleanNote.isNotEmpty ? " — $cleanNote" : ""}',
          bodyEn: 'New status: $statusEn${cleanNote != null && cleanNote.isNotEmpty ? " — $cleanNote" : ""}',
          requestId: cleanReqId,
          targetRoute: '/work-requests/$cleanReqId',
        );
      }
      return refreshed;
    }
  }

  @override
  Future<String> getRequesterHandoverCode({
    required String requestId,
    required String requesterId,
  }) async {
    final uid = await _requireSignedInUid(expectedUid: requesterId);
    final cleanReqId = requestId.trim();
    try {
      Map<String, dynamic>? view;
      try {
        view = await _store.getHandoverViewDoc(cleanReqId);
      } on FirebaseException catch (fe) {
        if (fe.code != 'not-found' && fe.code != 'permission-denied') rethrow;
      }

      if (view != null) {
        final owner = view['requesterId']?.toString();
        if (owner != null && owner.isNotEmpty && owner != uid) {
          throw const WorksiteRepositoryException(
            code: 'permission-denied',
            messageAr: 'رمز التسليم متاح لصاحب الطلب فقط.',
            messageEn: 'Only the request owner may read the handover code.',
          );
        }
        final code = (view['handoverCode'] ?? '').toString().trim();
        if (code.isNotEmpty) return code;
      }

      // Spark fallback (`QA-SEC-02`): read `handoverCode` from requester-scoped
      // `work_request_secrets/{requestId}` when `work_request_handover_view` doc
      // is absent (never from the public `work_requests/{requestId}` doc).
      final reqDoc = await _store.getWorkRequestDoc(cleanReqId);
      if (reqDoc != null) {
        final reqOwner = reqDoc['requesterId']?.toString().trim() ?? '';
        if (reqOwner.isNotEmpty && reqOwner != uid) {
          throw const WorksiteRepositoryException(
            code: 'permission-denied',
            messageAr: 'رمز التسليم متاح لصاحب الطلب فقط.',
            messageEn: 'Only the request owner may read the handover code.',
          );
        }
      }

      final secretStore = _store is FirebaseWorkRequestSecretStore
          ? _store as FirebaseWorkRequestSecretStore
          : null;
      if (secretStore != null) {
        Map<String, dynamic>? secretDoc;
        try {
          secretDoc = await secretStore.getWorkRequestSecretDoc(cleanReqId);
        } on FirebaseException catch (fe) {
          if (fe.code != 'not-found' && fe.code != 'permission-denied') rethrow;
        }
        if (secretDoc != null) {
          final secretOwner = secretDoc['requesterId']?.toString().trim() ?? '';
          if (secretOwner.isNotEmpty && secretOwner != uid) {
            throw const WorksiteRepositoryException(
              code: 'permission-denied',
              messageAr: 'رمز التسليم متاح لصاحب الطلب فقط.',
              messageEn: 'Only the request owner may read the handover code.',
            );
          }
          final sparkCode = (secretDoc['handoverCode'] ?? '').toString().trim();
          if (sparkCode.isNotEmpty) return sparkCode;
        }
      }

      throw const WorksiteRepositoryException(
        code: 'not-found',
        messageAr: 'لا يوجد رمز تسليم نشط لهذا الطلب.',
        messageEn: 'No active handover view exists for this request.',
      );
    } catch (e) {
      throw WorksiteRepositoryException.fromFirebase(e);
    }
  }

  @override
  Future<HandoverVerificationResult> verifyHandoverCode({
    required String requestId,
    required String providerId,
    required String code,
  }) async {
    final uid = await _requireSignedInUid(expectedUid: providerId);
    final cleanReqId = requestId.trim();
    final cleanCode = code.trim();
    if (cleanCode.isEmpty) {
      throw const WorksiteRepositoryException(
        code: 'invalid-argument',
        messageAr: 'يرجى إدخال رمز التسليم.',
        messageEn: 'Handover code is required.',
      );
    }

    try {
      final result = await _functionsClient.call('verifyHandoverAndComplete', {
        'requestId': cleanReqId,
        'code': cleanCode,
      });

      final completedAt = DateTime.tryParse(
        (result['completedAtUtc'] ?? '').toString(),
      )?.toUtc();
      final store = _store;
      if (store is _FirestoreWorksiteStore) {
        final reqDoc = await _store.getWorkRequestDoc(cleanReqId);
        final requesterId = reqDoc?['requesterId']?.toString().trim() ?? '';
        final reqTitle = reqDoc?['title']?.toString().trim() ?? 'طلب التوريد';
        await FirebaseNotificationWriter.send(
          firestore: store._firestore,
          auth: store._injectedAuth,
          recipientId: requesterId,
          senderId: uid,
          senderName: reqDoc?['assignedProviderName']?.toString(),
          type: 'request_completed',
          category: 'worksite_supply',
          title: 'تم تأكيد التسليم وإغلاق الطلب: $reqTitle',
          titleAr: 'تم تأكيد التسليم وإغلاق الطلب: $reqTitle',
          titleEn: 'Delivery confirmed and closed: $reqTitle',
          body: 'تم التحقق من رمز التسليم بنجاح وإغلاق طلب التوريد.',
          bodyAr: 'تم التحقق من رمز التسليم بنجاح وإغلاق طلب التوريد.',
          bodyEn: 'Handover code verified and the worksite request is now completed.',
          requestId: cleanReqId,
          targetRoute: '/work-requests/$cleanReqId',
        );
      }
      return HandoverVerificationResult(
        verified: true,
        requestId: cleanReqId,
        resultingStatus: WorkRequestStatus.completed,
        message:
            'تم تأكيد التسليم وإغلاق الطلب بنجاح | Delivery verified and completed.',
        verifiedAt: completedAt ?? DateTime.now().toUtc(),
        verifiedByProviderId: uid,
      );
    } on WorksiteRepositoryException catch (e) {
      if (!_isSparkFallbackTrigger(e)) rethrow;

      final gateway = _sparkGateway!;
      final reqDoc = await _store.getWorkRequestDoc(cleanReqId);
      if (reqDoc == null) {
        throw const WorksiteRepositoryException(
          code: 'not-found',
          messageAr: 'طلب التوريد غير موجود.',
          messageEn: 'Work request not found.',
        );
      }

      final requesterId = reqDoc['requesterId']?.toString().trim() ?? '';
      final assignedProviderId =
          reqDoc['assignedProviderId']?.toString().trim() ?? '';
      final isRequester = requesterId == uid;
      final isAssignedProvider = assignedProviderId == uid;
      if (!isRequester && !isAssignedProvider) {
        throw const WorksiteRepositoryException(
          code: 'permission-denied',
          messageAr: 'أطراف الطلب فقط يمكنهم تأكيد رمز التسليم.',
          messageEn:
              'Only the assigned provider or requester may verify handover.',
        );
      }

      final prevStatusStr = reqDoc['status']?.toString().trim() ?? '';
      if (prevStatusStr == WorkRequestStatus.completed.value ||
          prevStatusStr == WorkRequestStatus.cancelled.value) {
        throw WorksiteRepositoryException(
          code: 'failed-precondition',
          messageAr: 'لا يمكن التحقق من رمز التسليم بعد إغلاق الطلب.',
          messageEn: "Request is already in terminal status '$prevStatusStr'.",
        );
      }

      Map<String, dynamic>? secretDoc;
      final secretStore = _store is FirebaseWorkRequestSecretStore
          ? _store as FirebaseWorkRequestSecretStore
          : null;
      if (secretStore != null) {
        try {
          secretDoc = await secretStore.getWorkRequestSecretDoc(cleanReqId);
        } on FirebaseException catch (fe) {
          if (fe.code != 'not-found' && fe.code != 'permission-denied') rethrow;
        }
      }

      final expectedCode =
          (secretDoc?['handoverCode'] ?? '').toString().trim().toUpperCase();
      if (expectedCode.isEmpty) {
        throw const WorksiteRepositoryException(
          code: 'failed-precondition',
          messageAr: 'لا يوجد رمز تسليم مسجل لهذا الطلب.',
          messageEn: 'No handover code is recorded for this request.',
        );
      }

      final normalizedInput = cleanCode.toUpperCase();
      if (normalizedInput != expectedCode) {
        throw const WorksiteRepositoryException(
          code: 'failed-precondition',
          messageAr: 'رمز التسليم غير صحيح. يرجى التأكد من الرمز المكون من 6 خانات.',
          messageEn: 'Invalid handover code. Please verify the 6-character code.',
        );
      }

      final nowUtc = DateTime.now().toUtc();
      final ts = _timestampToken();
      final eventId = _generateClientId('evt');
      final eventDoc = <String, dynamic>{
        'id': eventId,
        'requestId': cleanReqId,
        'actorId': uid,
        'actorRole': isRequester ? 'requester' : 'provider',
        'type': 'handover_verified',
        'eventType': 'handover_verified',
        'fromStatus': prevStatusStr,
        'toStatus': WorkRequestStatus.completed.value,
        'note': 'تم التحقق من رمز التسليم وإغلاق الطلب بنجاح.',
        'createdAt': ts,
      };

      final fullPatch = <String, dynamic>{
        'status': WorkRequestStatus.completed.value,
        'submittedHandoverCode': normalizedInput,
        'isHandoverVerified': true,
        'completedAt': ts,
        'completedAtUtc': nowUtc.toIso8601String(),
        'updatedAt': ts,
      };

      try {
        try {
          await gateway.updateWorkRequestAndAppendEvent(
            requestId: cleanReqId,
            requestPatch: fullPatch,
            eventId: eventId,
            eventDoc: eventDoc,
          );
        } on FirebaseException catch (fe) {
          if (fe.code != 'permission-denied') rethrow;
          final fallbackPatch = Map<String, dynamic>.from(fullPatch)
            ..remove('submittedHandoverCode');
          await gateway.updateWorkRequestAndAppendEvent(
            requestId: cleanReqId,
            requestPatch: fallbackPatch,
            eventId: eventId,
            eventDoc: eventDoc,
          );
        }
      } catch (err) {
        throw _mapSparkPermissionError(
          err,
          permissionDeniedAr:
              'تعذّر إتمام التسليم وفق قواعد أمان Firestore.',
          permissionDeniedEn:
              'Firestore rules denied completing handover verification.',
        );
      }

      final store = _store;
      if (store is _FirestoreWorksiteStore) {
        final counterpartyId = isRequester ? assignedProviderId : requesterId;
        final reqTitle = reqDoc['title']?.toString().trim() ?? 'طلب التوريد';
        final senderName = isRequester
            ? reqDoc['requesterName']?.toString()
            : reqDoc['assignedProviderName']?.toString();
        if (counterpartyId.isNotEmpty) {
          await FirebaseNotificationWriter.send(
            firestore: store._firestore,
            auth: store._injectedAuth,
            recipientId: counterpartyId,
            senderId: uid,
            senderName: senderName,
            type: 'request_completed',
            category: 'worksite_supply',
            title: 'تم تأكيد التسليم وإغلاق الطلب: $reqTitle',
            titleAr: 'تم تأكيد التسليم وإغلاق الطلب: $reqTitle',
            titleEn: 'Delivery confirmed and closed: $reqTitle',
            body: 'تم التحقق من رمز التسليم بنجاح وإغلاق طلب التوريد.',
            bodyAr: 'تم التحقق من رمز التسليم بنجاح وإغلاق طلب التوريد.',
            bodyEn:
                'Handover code verified and the worksite request is now completed.',
            requestId: cleanReqId,
            targetRoute: '/work-requests/$cleanReqId',
          );
        }
      }

      return HandoverVerificationResult(
        verified: true,
        requestId: cleanReqId,
        resultingStatus: WorkRequestStatus.completed,
        message:
            'تم تأكيد التسليم وإغلاق الطلب بنجاح | Delivery verified and completed.',
        verifiedAt: nowUtc,
        verifiedByProviderId: uid,
      );
    }
  }

  @override
  Future<RequestRating> submitRating(RequestRating rating) async {
    final uid = await _requireSignedInUid(expectedUid: rating.raterUserId);
    if (rating.score < 1 || rating.score > 5) {
      throw const WorksiteRepositoryException(
        code: 'invalid-argument',
        messageAr: 'التقييم يجب أن يكون من 1 إلى 5 نجوم.',
        messageEn: 'Rating stars must be between 1 and 5.',
      );
    }

    final cleanReqId = rating.requestId.trim();

    try {
      final result = await _functionsClient.call('submitRequestRating', {
        'requestId': cleanReqId,
        'stars': rating.score,
        if (rating.comment != null && rating.comment!.trim().isNotEmpty)
          'comment': rating.comment!.trim(),
        if (rating.tags.isNotEmpty) 'tags': rating.tags.take(10).toList(),
      });

      return rating.copyWith(
        id: result['ratingId']?.toString() ?? '${cleanReqId}_$uid',
        raterUserId: uid,
      );
    } on WorksiteRepositoryException catch (e) {
      if (!_isSparkFallbackTrigger(e)) rethrow;

      final gateway = _sparkGateway!;
      final reqDoc = await _store.getWorkRequestDoc(cleanReqId);
      if (reqDoc == null) {
        throw const WorksiteRepositoryException(
          code: 'not-found',
          messageAr: 'طلب التوريد غير موجود.',
          messageEn: 'Work request not found.',
        );
      }
      if (reqDoc['status'] != WorkRequestStatus.completed.value) {
        throw const WorksiteRepositoryException(
          code: 'failed-precondition',
          messageAr: 'يمكن إرسال التقييم فقط بعد اكتمال التسليم.',
          messageEn:
              'Ratings can only be submitted after a request is completed.',
        );
      }

      final isRequester = reqDoc['requesterId'] == uid;
      final isProvider = reqDoc['assignedProviderId'] == uid;
      if (!isRequester && !isProvider) {
        throw const WorksiteRepositoryException(
          code: 'permission-denied',
          messageAr: 'أطراف الطلب فقط يمكنهم تقديم التقييم.',
          messageEn: 'Only request participants may submit ratings.',
        );
      }

      final toUserId = isRequester
          ? (reqDoc['assignedProviderId']?.toString() ?? '')
          : (reqDoc['requesterId']?.toString() ?? '');
      if (toUserId.isEmpty) {
        throw const WorksiteRepositoryException(
          code: 'failed-precondition',
          messageAr: 'تعذر تحديد الطرف المستهدف للتقييم.',
          messageEn: 'Target user is missing for rating.',
        );
      }

      final ratingId = '${cleanReqId}_$uid';
      final ts = _timestampToken();
      final ratingDoc = <String, dynamic>{
        'id': ratingId,
        'requestId': cleanReqId,
        'fromUserId': uid,
        'toUserId': toUserId,
        'fromRole': isRequester ? 'requester' : 'provider',
        'toRole': isRequester ? 'provider' : 'requester',
        'stars': rating.score,
        if (rating.comment != null && rating.comment!.trim().isNotEmpty)
          'comment': rating.comment!.trim(),
        if (rating.tags.isNotEmpty) 'tags': rating.tags.take(10).toList(),
        'createdAt': ts,
      };

      try {
        await gateway.createRating(ratingId: ratingId, ratingDoc: ratingDoc);
      } catch (err) {
        throw _mapSparkPermissionError(
          err,
          permissionDeniedAr:
              'لا يمكن إرسال التقييم (قد يكون مرسلاً مسبقاً أو الطلب غير مكتمل).',
          permissionDeniedEn:
              'Rating submission denied by Firestore rules (duplicate rating or request not completed).',
        );
      }

      return rating.copyWith(
        id: ratingId,
        raterUserId: uid,
        raterRole: isRequester ? 'requester' : 'provider',
        targetUserId: toUserId,
      );
    }
  }

  @override
  Future<WorkRequest> reportDispute({
    required String requestId,
    required String reporterId,
    required String reporterRole,
    required String reason,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw const WorksiteRepositoryException(
        code: 'invalid-argument',
        messageAr: 'يرجى توضيح سبب النزاع.',
        messageEn: 'Dispute reason is required.',
      );
    }
    final updated = await updateFulfillmentStatus(
      requestId: requestId,
      nextStatus: WorkRequestStatus.disputed,
      actorId: reporterId,
      actorRole: reporterRole,
      note: cleanReason,
    );

    // Best-effort mirror into top-level `disputes/{id}` so AdminDisputesScreen
    // displays Worksite Supply disputes live alongside parcel/ride disputes.
    if (Firebase.apps.isNotEmpty) {
      try {
        final authUser = fb_auth.FirebaseAuth.instance.currentUser;
        final complainantUid = (authUser?.uid.trim().isNotEmpty == true)
            ? authUser!.uid.trim()
            : reporterId.trim();
        if (complainantUid.isNotEmpty) {
          final isRequesterReporter = complainantUid == updated.requesterId;
          final rawComplainantName = isRequesterReporter
              ? (updated.requesterName.trim().length >= 2
                  ? updated.requesterName.trim()
                  : (authUser?.displayName?.trim() ?? ''))
              : ((updated.assignedProviderName ?? '').trim().length >= 2
                  ? updated.assignedProviderName!.trim()
                  : (authUser?.displayName?.trim() ?? ''));
          final complainantName = rawComplainantName.length >= 2
              ? (rawComplainantName.length > 100
                  ? rawComplainantName.substring(0, 100)
                  : rawComplainantName)
              : 'عضو رفيقك';
          final respondentId = isRequesterReporter
              ? (updated.assignedProviderId?.trim() ?? '')
              : updated.requesterId.trim();
          final rawAgainstName = isRequesterReporter
              ? (updated.assignedProviderName?.trim() ?? '')
              : updated.requesterName.trim();
          final againstName = rawAgainstName.isNotEmpty
              ? (rawAgainstName.length > 100
                  ? rawAgainstName.substring(0, 100)
                  : rawAgainstName)
              : null;
          final rawDetails =
              '${updated.title} · ${updated.pickupLocation} ← ${updated.dropoffWorksite}';
          final details = rawDetails.length > 500
              ? rawDetails.substring(0, 500)
              : rawDetails;
          final clampedReason = cleanReason.length > 2000
              ? cleanReason.substring(0, 2000)
              : cleanReason;
          final disputeId =
              'disp_ws_${updated.id}_${DateTime.now().toUtc().millisecondsSinceEpoch}';
          final clampedId =
              disputeId.length > 128 ? disputeId.substring(0, 128) : disputeId;

          await FirebaseFirestore.instance
              .collection(FirestoreCollections.disputes)
              .doc(clampedId)
              .set({
            'id': clampedId,
            'type': 'worksite_supply',
            'category': 'نزاع توريد مواقع',
            'complainantId': complainantUid,
            'complainantName': complainantName,
            if (respondentId.isNotEmpty) 'respondentId': respondentId,
            if (againstName != null) 'againstName': againstName,
            'referenceId': updated.id,
            'parcelOrRideDetails': details,
            'description': clampedReason,
            'status': 'open',
            'timeline': <String>['تم فتح نزاع توريد مواقع: $clampedReason'],
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      } catch (_) {
        // Best-effort mirror: never fail the primary work_requests dispute update.
      }
    }

    return updated;
  }

  @override
  Future<List<RequestEvent>> listRequestEvents(String requestId) async {
    await _requireSignedInUid();
    try {
      final docs = await _store.queryRequestEvents(requestId.trim());
      return docs.map(RequestEvent.fromJson).toList();
    } catch (e) {
      throw WorksiteRepositoryException.fromFirebase(e);
    }
  }

  @override
  Future<WorkRequest> recordPaymentStatus({
    required String requestId,
    required PaymentMethod method,
    required PaymentSettlementStatus settlementStatus,
    required String actorId,
    required String actorRole,
    String? proofUrl,
    String? referenceNumber,
  }) async {
    final uid = await _requireSignedInUid(expectedUid: actorId);
    final cleanReqId = requestId.trim();
    final cleanProof = proofUrl?.trim();
    final cleanRef = referenceNumber?.trim();

    try {
      await _functionsClient.call('recordPaymentStatus', {
        'requestId': cleanReqId,
        'targetPaymentStatus': settlementStatus.value,
        if (cleanProof != null && cleanProof.isNotEmpty)
          'paymentProofUrl': cleanProof,
        if (cleanRef != null && cleanRef.isNotEmpty)
          'referenceNumber': cleanRef,
      });

      final refreshed = await getRequestById(cleanReqId);
      if (refreshed == null) {
        throw const WorksiteRepositoryException(
          code: 'not-found',
          messageAr: 'تعذر تحديث بيانات السداد.',
          messageEn: 'Work request not found after recording payment status.',
        );
      }
      return refreshed;
    } on WorksiteRepositoryException catch (e) {
      if (!_isSparkFallbackTrigger(e)) rethrow;

      final gateway = _sparkGateway!;
      if (settlementStatus != PaymentSettlementStatus.transferProofSubmitted) {
        throw const WorksiteRepositoryException(
          code: 'permission-denied',
          messageAr:
              'توثيق تسوية الدفع النهائية (verified_settled) أو النزاع المالي يتطلب لوحة الإدارة أو Cloud Functions (خطة Blaze).',
          messageEn:
              'Settling payment status (verified_settled) requires Admin Portal verification or Cloud Functions (Firebase Blaze plan).',
        );
      }
      if (method != PaymentMethod.bankTransferManual) {
        throw const WorksiteRepositoryException(
          code: 'failed-precondition',
          messageAr:
              'رفع إيصال التحويل البنكي متاح فقط لطلبات التحويل البنكي اليدوي.',
          messageEn:
              'Transfer proof can only be submitted on bank_transfer_manual requests.',
        );
      }
      if (cleanProof == null || !_isSafeMvpUrl(cleanProof)) {
        throw const WorksiteRepositoryException(
          code: 'invalid-argument',
          messageAr: 'رابط إيصال التحويل البنكي مطلوب بصيغة صالحة.',
          messageEn: 'Valid HTTPS/HTTP/GS paymentProofUrl is required.',
        );
      }

      final prevDoc = await _store.getWorkRequestDoc(cleanReqId);
      if (prevDoc == null) {
        throw const WorksiteRepositoryException(
          code: 'not-found',
          messageAr: 'طلب التوريد غير موجود.',
          messageEn: 'Work request not found.',
        );
      }
      if (prevDoc['requesterId'] != uid) {
        throw const WorksiteRepositoryException(
          code: 'permission-denied',
          messageAr: 'صاحب الطلب فقط يمكنه رفع إيصال التحويل البنكي.',
          messageEn: 'Only the request owner may submit bank transfer proof.',
        );
      }
      if (prevDoc['paymentMethod'] != PaymentMethod.bankTransferManual.value ||
          prevDoc['paymentStatus'] != PaymentSettlementStatus.unpaid.value) {
        throw const WorksiteRepositoryException(
          code: 'failed-precondition',
          messageAr:
              'يمكن رفع إيصال التحويل فقط للطلبات غير المسددة بطريقة التحويل البنكي اليدوي.',
          messageEn:
              'Transfer proof can only be submitted on unpaid bank_transfer_manual requests.',
        );
      }

      final ts = _timestampToken();
      final eventId = _generateClientId('evt');
      final patch = <String, dynamic>{
        'paymentStatus': PaymentSettlementStatus.transferProofSubmitted.value,
        'paymentProofUrl': cleanProof,
        if (cleanRef != null && cleanRef.isNotEmpty)
          'paymentReference': cleanRef,
        'updatedAt': ts,
      };
      final eventDoc = <String, dynamic>{
        'id': eventId,
        'requestId': cleanReqId,
        'actorId': uid,
        'actorRole': 'requester',
        'type': 'payment_status_changed',
        'eventType': 'payment_status_changed',
        'fromStatus': prevDoc['status']?.toString(),
        'toStatus': prevDoc['status']?.toString(),
        'note': cleanRef != null && cleanRef.isNotEmpty
            ? 'تم رفع إيصال التحويل البنكي (مرجع: $cleanRef).'
            : 'تم رفع إيصال التحويل البنكي.',
        'createdAt': ts,
      };

      try {
        await gateway.updateWorkRequestAndAppendEvent(
          requestId: cleanReqId,
          requestPatch: patch,
          eventId: eventId,
          eventDoc: eventDoc,
        );
      } catch (err) {
        throw _mapSparkPermissionError(
          err,
          permissionDeniedAr:
              'تعذّر حفظ إيصال التحويل البنكي وفق قواعد Firestore.',
          permissionDeniedEn:
              'Firestore rules denied updating payment transfer proof.',
        );
      }

      final refreshed = await getRequestById(cleanReqId);
      if (refreshed == null) {
        throw const WorksiteRepositoryException(
          code: 'not-found',
          messageAr: 'تعذر تحديث بيانات السداد.',
          messageEn: 'Work request not found after recording payment status.',
        );
      }
      final store = _store;
      if (store is _FirestoreWorksiteStore) {
        final assignedProviderId =
            prevDoc['assignedProviderId']?.toString().trim() ?? '';
        final reqTitle = prevDoc['title']?.toString().trim() ?? 'طلب التوريد';
        await FirebaseNotificationWriter.send(
          firestore: store._firestore,
          auth: store._injectedAuth,
          recipientId: assignedProviderId,
          senderId: uid,
          senderName: prevDoc['requesterName']?.toString(),
          type: 'worksite_payment_proof',
          category: 'worksite_supply',
          title: 'تم رفع إيصال التحويل البنكي: $reqTitle',
          titleAr: 'تم رفع إيصال التحويل البنكي: $reqTitle',
          titleEn: 'Bank transfer proof uploaded: $reqTitle',
          body: cleanRef != null && cleanRef.isNotEmpty
              ? 'مرجع التحويل: $cleanRef'
              : 'قام صاحب الطلب برفع إيصال التحويل البنكي.',
          bodyAr: cleanRef != null && cleanRef.isNotEmpty
              ? 'مرجع التحويل: $cleanRef'
              : 'قام صاحب الطلب برفع إيصال التحويل البنكي.',
          bodyEn: cleanRef != null && cleanRef.isNotEmpty
              ? 'Transfer reference: $cleanRef'
              : 'The requester uploaded bank transfer payment proof.',
          requestId: cleanReqId,
          targetRoute: '/work-requests/$cleanReqId',
        );
      }
      return refreshed;
    }
  }

  @override
  Stream<List<WorkRequest>> streamRequests({
    WorkRequestStatus? status,
    String? municipality,
    String? requesterId,
    String? assignedProviderId,
    int limit = 50,
  }) {
    final store = _store;
    if (store is _FirestoreWorksiteStore) {
      return store.streamWorkRequests(
        status: status,
        municipality: municipality,
        requesterId: requesterId,
        assignedProviderId: assignedProviderId,
        limit: limit,
      );
    }
    return const Stream<List<WorkRequest>>.empty();
  }

  @override
  Stream<WorkRequest?> streamRequestById(String requestId) {
    final store = _store;
    if (store is _FirestoreWorksiteStore) {
      return store.streamWorkRequestDoc(requestId);
    }
    return const Stream<WorkRequest?>.empty();
  }

  @override
  Stream<List<WorkOffer>> streamOffersForRequest(String requestId) {
    final cleanId = requestId.trim();
    if (cleanId.isEmpty) {
      return Stream<List<WorkOffer>>.value(const []);
    }
    final store = _store;
    if (store is! _FirestoreWorksiteStore) {
      return const Stream<List<WorkOffer>>.empty();
    }

    return Stream<List<WorkOffer>>.multi((subscriber) {
      StreamSubscription<List<WorkOffer>>? innerSub;
      var cancelled = false;

      unawaited(() async {
        try {
          final uid = (await _currentUidProvider())?.trim() ?? '';
          if (cancelled || uid.isEmpty) {
            if (!subscriber.isClosed) subscriber.add(const []);
            return;
          }
          final reqDoc = await _store.getWorkRequestDoc(cleanId);
          final isRequester = reqDoc != null && reqDoc['requesterId'] == uid;
          final isAdmin = await store.isCurrentUserAdmin();
          if (cancelled) return;

          innerSub = store
              .streamWorkOffers(
                cleanId,
                providerIdFilter: (isRequester || isAdmin) ? null : uid,
              )
              .listen(
                (offers) {
                  if (!subscriber.isClosed) subscriber.add(offers);
                },
                onError: (Object err, StackTrace st) {
                  if (!subscriber.isClosed) subscriber.addError(err, st);
                },
              );
        } catch (err, st) {
          if (!subscriber.isClosed) subscriber.addError(err, st);
        }
      }());

      subscriber.onCancel = () async {
        cancelled = true;
        await innerSub?.cancel();
      };
    });
  }

  @override
  Stream<List<WorkOffer>> streamMySubmittedOffers({
    required String providerId,
  }) {
    final cleanProv = providerId.trim();
    if (cleanProv.isEmpty) {
      return Stream<List<WorkOffer>>.value(const []);
    }
    final store = _store;
    if (store is _FirestoreWorksiteStore) {
      return store.streamMySubmittedOffers(cleanProv);
    }
    return const Stream<List<WorkOffer>>.empty();
  }

  @override
  Future<List<WorkOffer>> listMySubmittedOffers({
    required String providerId,
  }) async {
    final uid = await _requireSignedInUid(expectedUid: providerId);
    final store = _store;
    if (store is _FirestoreWorksiteStore) {
      try {
        final docs = await store.queryMySubmittedOffers(uid);
        final offers = docs.map(WorkOffer.fromJson).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return List<WorkOffer>.unmodifiable(offers);
      } catch (e) {
        throw WorksiteRepositoryException.fromFirebase(e);
      }
    }
    return const [];
  }

  @override
  Stream<List<AppNotificationModel>> streamNotifications({
    required String userId,
    int limit = 50,
  }) {
    final cleanUid = userId.trim();
    if (cleanUid.isEmpty) {
      return Stream<List<AppNotificationModel>>.value(const []);
    }
    final store = _store;
    if (store is _FirestoreWorksiteStore) {
      return store.streamUserNotifications(cleanUid, limit: limit);
    }
    final notifStore = _notificationStore;
    if (notifStore != null) {
      return Stream<List<AppNotificationModel>>.fromFuture(
        notifStore.queryUserNotifications(cleanUid, limit: limit).then(
              (docs) => docs
                  .map(AppNotificationModel.fromJson)
                  .where((n) => n.id.isNotEmpty)
                  .toList(),
            ),
      );
    }
    return Stream<List<AppNotificationModel>>.value(const []);
  }

  /// Lists notifications owned by the signed-in user from `notifications`.
  Future<List<Map<String, dynamic>>> listNotifications({
    String? userId,
    int limit = 50,
  }) async {
    final uid = await _requireSignedInUid(expectedUid: userId);
    final store = _notificationStore;
    if (store == null) return const [];
    try {
      return await store.queryUserNotifications(uid, limit: limit);
    } catch (e) {
      throw WorksiteRepositoryException.fromFirebase(e);
    }
  }

  /// Marks a user notification as read (`isRead: true`, `readAt`, `updatedAt`) in Firestore,
  /// conforming to `notifications/{id}` owner-update security rules.
  @override
  Future<void> markNotificationRead(
    String notificationId, {
    String? userId,
  }) async {
    await _requireSignedInUid(expectedUid: userId);
    final cleanId = notificationId.trim();
    if (cleanId.isEmpty) {
      throw const WorksiteRepositoryException(
        code: 'invalid-argument',
        messageAr: 'معرف الإشعار مطلوب.',
        messageEn: 'notificationId is required.',
      );
    }
    final gateway = _sparkGateway;
    if (gateway == null) {
      throw const WorksiteRepositoryException(
        code: 'unavailable',
        messageAr: 'تحديث الإشعار غير متاح في هذه البيئة.',
        messageEn:
            'Notification update is unavailable in this store configuration.',
      );
    }
    final ts = _timestampToken();
    try {
      await gateway.markNotificationReadDoc(
        notificationId: cleanId,
        patch: {
          'isRead': true,
          'readAt': ts,
          'updatedAt': ts,
        },
      );
    } on FirebaseException catch (err) {
      if (err.code == 'permission-denied') {
        try {
          await gateway.markNotificationReadDoc(
            notificationId: cleanId,
            patch: const {'isRead': true},
          );
          return;
        } catch (fallbackErr) {
          throw _mapSparkPermissionError(
            fallbackErr,
            permissionDeniedAr: 'يمكن لصاحب الإشعار فقط تحديده كمقروء.',
            permissionDeniedEn:
                'Only the notification owner may mark this notification as read.',
          );
        }
      }
      throw _mapSparkPermissionError(
        err,
        permissionDeniedAr: 'يمكن لصاحب الإشعار فقط تحديده كمقروء.',
        permissionDeniedEn:
            'Only the notification owner may mark this notification as read.',
      );
    } catch (err) {
      throw _mapSparkPermissionError(
        err,
        permissionDeniedAr: 'يمكن لصاحب الإشعار فقط تحديده كمقروء.',
        permissionDeniedEn:
            'Only the notification owner may mark this notification as read.',
      );
    }
  }

  bool _isSafeMvpUrl(String url) {
    return url.length >= 8 &&
        url.length <= 2000 &&
        (url.startsWith('https://') ||
            url.startsWith('http://') ||
            url.startsWith('gs://'));
  }
}
