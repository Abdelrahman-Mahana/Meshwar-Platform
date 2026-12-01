import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../models/parcel_model.dart';
import '../../../services/firebase_firestore_service.dart';
import '../../contracts/i_parcels_repository.dart';
import '../../firebase_notification_writer.dart';

class FirebaseParcelsRepository
    implements
        IParcelsRepository,
        IParcelsLiveRepository,
        IParcelsRideLinkRepository {
  final FirebaseFirestore? _injectedFirestore;
  final fb_auth.FirebaseAuth? _injectedAuth;

  String? _lastError;
  String? get lastError => _lastError;

  FirebaseParcelsRepository({
    FirebaseFirestore? firestore,
    fb_auth.FirebaseAuth? auth,
  })  : _injectedFirestore = firestore,
        _injectedAuth = auth;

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

  fb_auth.User? get _currentUser {
    try {
      final injected = _injectedAuth;
      if (injected != null) return injected.currentUser;
      if (Firebase.apps.isEmpty) return null;
      return fb_auth.FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  void _logError(String op, Object err) {
    _lastError = err.toString();
    if (kDebugMode) {
      debugPrint('[FirebaseParcelsRepository] $op failed: $err');
    }
  }

  @override
  Future<List<ParcelModel>> getParcels() async {
    _lastError = null;
    try {
      final user = _currentUser;
      if (user == null || user.uid.isEmpty) {
        return const [];
      }
      Future<QuerySnapshot<Map<String, dynamic>>> fetchUserQuery(
        String field,
      ) async {
        try {
          return await _firestore
              .collection(FirestoreCollections.parcels)
              .where(field, isEqualTo: user.uid)
              .orderBy('createdAt', descending: true)
              .limit(80)
              .get();
        } catch (_) {
          return _firestore
              .collection(FirestoreCollections.parcels)
              .where(field, isEqualTo: user.uid)
              .get();
        }
      }

      final senderSnap = await fetchUserQuery('senderId');
      final driverSnap = await fetchUserQuery('driverId');

      final byId = <String, ParcelModel>{};
      for (final doc in [...senderSnap.docs, ...driverSnap.docs]) {
        final model = ParcelModel.fromJson(
          normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
        );
        if (model.id.isNotEmpty) {
          byId[model.id] = model;
        }
      }

      // Also merge open unassigned route parcel requests so carriers can accept them.
      try {
        QuerySnapshot<Map<String, dynamic>> openSnap;
        try {
          openSnap = await _firestore
              .collection(FirestoreCollections.parcels)
              .where('status', isEqualTo: ParcelStatusStep.requested.name)
              .orderBy('createdAt', descending: true)
              .limit(40)
              .get();
        } catch (_) {
          openSnap = await _firestore
              .collection(FirestoreCollections.parcels)
              .where('status', isEqualTo: ParcelStatusStep.requested.name)
              .limit(40)
              .get();
        }
        for (final doc in openSnap.docs) {
          final model = ParcelModel.fromJson(
            normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
          );
          final assignedDriver = model.driverId?.trim() ?? '';
          if (model.id.isNotEmpty &&
              !model.isCancelled &&
              !model.isDisputed &&
              (!model.isExpiredAt() || model.senderId == user.uid) &&
              (assignedDriver.isEmpty ||
                  assignedDriver == user.uid ||
                  model.senderId == user.uid)) {
            byId.putIfAbsent(model.id, () => model);
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[FirebaseParcelsRepository] getParcels open query warning: $e');
        }
      }

      final sorted = byId.values.toList()
        ..sort((a, b) {
          final aMs = a.createdAt?.millisecondsSinceEpoch ?? 0;
          final bMs = b.createdAt?.millisecondsSinceEpoch ?? 0;
          return bMs.compareTo(aMs);
        });
      return sorted;
    } catch (e) {
      _logError('getParcels', e);
      return const [];
    }
  }

  /// Real-time merged stream of parcels where `senderId == uid`, `driverId == uid`,
  /// AND open unassigned `status == 'requested'` parcels (with unordered fallback
  /// on `failed-precondition`).
  @override
  Stream<List<ParcelModel>> streamParcelsForUser(String uid) {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty || !_hasFirestoreRuntime) {
      return Stream<List<ParcelModel>>.value(const []);
    }

    return Stream<List<ParcelModel>>.multi((subscriber) {
      final bySender = <String, ParcelModel>{};
      final byDriver = <String, ParcelModel>{};
      final byOpen = <String, ParcelModel>{};

      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? senderSub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? senderFallbackSub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? driverSub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? driverFallbackSub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? openSub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? openFallbackSub;

      void emitMerged() {
        if (subscriber.isClosed) return;
        final merged = <String, ParcelModel>{
          ...byOpen,
          ...byDriver,
          ...bySender,
        };
        subscriber.add(List<ParcelModel>.unmodifiable(merged.values));
      }

      void parseInto(
        Map<String, ParcelModel> bucket,
        QuerySnapshot<Map<String, dynamic>> snap, {
        bool onlyUnassignedOrMine = false,
      }) {
        bucket.clear();
        for (final doc in snap.docs) {
          final model = ParcelModel.fromJson(
            normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
          );
          if (model.id.isEmpty) continue;
          if (onlyUnassignedOrMine) {
            final assignedDriver = model.driverId?.trim() ?? '';
            if (model.isCancelled || model.isDisputed) continue;
            // Expired open requests leave the public pool (sender keeps own).
            if (model.isExpiredAt() && model.senderId != cleanUid) continue;
            if (assignedDriver.isNotEmpty &&
                assignedDriver != cleanUid &&
                model.senderId != cleanUid) {
              continue;
            }
          }
          bucket[model.id] = model;
        }
        emitMerged();
      }

      void startSenderFallback() {
        if (senderFallbackSub != null) return;
        senderFallbackSub = _firestore
            .collection(FirestoreCollections.parcels)
            .where('senderId', isEqualTo: cleanUid)
            .limit(30)
            .snapshots()
            .listen(
              (snap) => parseInto(bySender, snap),
              onError: (Object err) =>
                  _logError('streamParcelsForUser.senderFallback($cleanUid)', err),
            );
      }

      void startDriverFallback() {
        if (driverFallbackSub != null) return;
        driverFallbackSub = _firestore
            .collection(FirestoreCollections.parcels)
            .where('driverId', isEqualTo: cleanUid)
            .limit(30)
            .snapshots()
            .listen(
              (snap) => parseInto(byDriver, snap),
              onError: (Object err) =>
                  _logError('streamParcelsForUser.driverFallback($cleanUid)', err),
            );
      }

      void startOpenFallback({bool filterDriverNull = false}) {
        if (openFallbackSub != null) return;
        Query<Map<String, dynamic>> q = _firestore
            .collection(FirestoreCollections.parcels)
            .where('status', isEqualTo: ParcelStatusStep.requested.name);
        if (filterDriverNull) {
          q = q.where('driverId', isNull: true);
        }
        openFallbackSub = q.limit(30).snapshots().listen(
          (snap) => parseInto(byOpen, snap, onlyUnassignedOrMine: true),
          onError: (Object err) =>
              _logError('streamParcelsForUser.openFallback($cleanUid)', err),
        );
      }

      try {
        senderSub = _firestore
            .collection(FirestoreCollections.parcels)
            .where('senderId', isEqualTo: cleanUid)
            .orderBy('createdAt', descending: true)
            .limit(30)
            .snapshots()
            .listen(
              (snap) => parseInto(bySender, snap),
              onError: (Object err) {
                if (err is FirebaseException &&
                    err.code == 'failed-precondition') {
                  unawaited(senderSub?.cancel());
                  startSenderFallback();
                  return;
                }
                _logError('streamParcelsForUser.sender($cleanUid)', err);
              },
            );

        driverSub = _firestore
            .collection(FirestoreCollections.parcels)
            .where('driverId', isEqualTo: cleanUid)
            .orderBy('createdAt', descending: true)
            .limit(30)
            .snapshots()
            .listen(
              (snap) => parseInto(byDriver, snap),
              onError: (Object err) {
                if (err is FirebaseException &&
                    err.code == 'failed-precondition') {
                  unawaited(driverSub?.cancel());
                  startDriverFallback();
                  return;
                }
                _logError('streamParcelsForUser.driver($cleanUid)', err);
              },
            );

        openSub = _firestore
            .collection(FirestoreCollections.parcels)
            .where('status', isEqualTo: ParcelStatusStep.requested.name)
            .orderBy('createdAt', descending: true)
            .limit(30)
            .snapshots()
            .listen(
              (snap) => parseInto(byOpen, snap, onlyUnassignedOrMine: true),
              onError: (Object err) {
                if (err is FirebaseException &&
                    err.code == 'failed-precondition') {
                  unawaited(openSub?.cancel());
                  startOpenFallback();
                  return;
                }
                if (err is FirebaseException &&
                    err.code == 'permission-denied') {
                  unawaited(openSub?.cancel());
                  startOpenFallback(filterDriverNull: true);
                  return;
                }
                _logError('streamParcelsForUser.open($cleanUid)', err);
              },
            );
      } catch (err) {
        _logError('streamParcelsForUser($cleanUid)', err);
      }

      subscriber.onCancel = () async {
        await senderSub?.cancel();
        await senderFallbackSub?.cancel();
        await driverSub?.cancel();
        await driverFallbackSub?.cancel();
        await openSub?.cancel();
        await openFallbackSub?.cancel();
      };
    });
  }

  @override
  Future<ParcelModel?> getParcelDetails(String parcelId) async {
    _lastError = null;
    try {
      final doc = await _firestore
          .collection(FirestoreCollections.parcels)
          .doc(parcelId)
          .get();
      if (doc.exists && doc.data() != null) {
        return ParcelModel.fromJson(
          normalizeFirestoreDocument(doc.data()!, fallbackId: doc.id),
        );
      }
      return null;
    } catch (e) {
      _logError('getParcelDetails($parcelId)', e);
      return null;
    }
  }

  @override
  Future<ParcelModel> createParcel(ParcelModel parcel) async {
    _lastError = null;
    final user = _currentUser;
    final resolvedSenderId = (user != null && user.uid.isNotEmpty)
        ? user.uid
        : ((parcel.senderId != null && parcel.senderId!.trim().isNotEmpty)
            ? parcel.senderId!.trim()
            : 'usr_sender_01');
    final resolvedSenderName = (parcel.senderName != null &&
            parcel.senderName!.trim().length >= 2)
        ? parcel.senderName!.trim()
        : ((user?.displayName != null && user!.displayName!.trim().length >= 2)
            ? user.displayName!.trim()
            : null);

    final resolvedParcel = parcel.copyWith(
      senderId: resolvedSenderId,
      senderName: resolvedSenderName,
    );

    final payload = <String, dynamic>{
      ...resolvedParcel.toJson(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      await _firestore
          .collection(FirestoreCollections.parcels)
          .doc(resolvedParcel.id)
          .set(payload);

      final targetDriverId = resolvedParcel.driverId?.trim() ?? '';
      if (targetDriverId.isNotEmpty && targetDriverId != resolvedSenderId) {
        await FirebaseNotificationWriter.send(
          firestore: _firestore,
          auth: _injectedAuth,
          recipientId: targetDriverId,
          senderId: resolvedSenderId,
          senderName: resolvedSenderName,
          type: 'parcel_requested',
          category: 'parcels',
          title: 'طلب شحن طرد بانتظار موافقتك (${resolvedParcel.route})',
          titleAr: 'طلب شحن طرد بانتظار موافقتك (${resolvedParcel.route})',
          titleEn: 'New parcel request awaiting your approval (${resolvedParcel.route})',
          body:
              '${resolvedSenderName ?? "مرسل"} يطلب توصيل: ${resolvedParcel.description} (${resolvedParcel.fee} ر.ق) — افتح الطلب للقبول أو الرفض.',
          bodyAr:
              '${resolvedSenderName ?? "مرسل"} يطلب توصيل: ${resolvedParcel.description} (${resolvedParcel.fee} ر.ق) — افتح الطلب للقبول أو الرفض.',
          bodyEn:
              '${resolvedSenderName ?? "Sender"} requested parcel delivery: ${resolvedParcel.description} (${resolvedParcel.fee} QAR) — open to accept or decline.',
          parcelId: resolvedParcel.id,
          targetRoute: '/parcels/${resolvedParcel.id}',
        );
      }
    } catch (e) {
      _logError('createParcel(${resolvedParcel.id})', e);
      rethrow;
    }
    return resolvedParcel;
  }

  @override
  Future<bool> verifyPickupOtp(String parcelId, String otp) async {
    _lastError = null;
    try {
      final parcelDoc = await _firestore
          .collection(FirestoreCollections.parcels)
          .doc(parcelId)
          .get();
      if (!parcelDoc.exists || parcelDoc.data() == null) return false;

      final data = parcelDoc.data()!;
      final rawStored = data['pickupOtp']?.toString() ?? '';
      final storedClean = rawStored.replaceAll(' ', '').trim();
      final inputClean = otp.replaceAll(' ', '').trim();

      if (storedClean.isNotEmpty && storedClean == inputClean) {
        await _firestore
            .collection(FirestoreCollections.parcels)
            .doc(parcelId)
            .update({
          'status': ParcelStatusStep.handedOver.name,
          'submittedOtp': rawStored,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        final senderId = data['senderId']?.toString().trim() ?? '';
        final driverId = data['driverId']?.toString().trim() ?? '';
        final callerUid = _currentUser?.uid.trim() ?? '';
        final counterparty =
            (callerUid.isNotEmpty && callerUid == senderId) ? driverId : senderId;
        final route = data['route']?.toString().trim() ?? parcelId;
        await FirebaseNotificationWriter.send(
          firestore: _firestore,
          auth: _injectedAuth,
          recipientId: counterparty,
          senderId: callerUid.isNotEmpty ? callerUid : null,
          senderName: _currentUser?.displayName ?? data['driverName']?.toString(),
          type: 'parcel_picked_up',
          category: 'parcels',
          title: 'تم تأكيد استلام الطرد بكود الأمان ($route)',
          titleAr: 'تم تأكيد استلام الطرد بكود الأمان ($route)',
          titleEn: 'Parcel pickup OTP verified ($route)',
          body: 'تم تسليم الطرد للمسافر وتوثيق رمز الاستلام بنجاح.',
          bodyAr: 'تم تسليم الطرد للمسافر وتوثيق رمز الاستلام بنجاح.',
          bodyEn: 'The parcel has been handed over to the carrier with verified pickup OTP.',
          parcelId: parcelId,
          targetRoute: '/parcels/$parcelId',
        );
        return true;
      }
      return false;
    } catch (e) {
      _logError('verifyPickupOtp($parcelId)', e);
      return false;
    }
  }

  @override
  Future<bool> verifyDeliveryOtp(String parcelId, String otp) async {
    _lastError = null;
    try {
      final parcelDoc = await _firestore
          .collection(FirestoreCollections.parcels)
          .doc(parcelId)
          .get();
      if (!parcelDoc.exists || parcelDoc.data() == null) return false;

      final data = parcelDoc.data()!;
      final rawDeliveryOtp = data['deliveryOtp']?.toString() ?? '';
      final storedClean = rawDeliveryOtp.replaceAll(' ', '').trim();
      final cleanInput = otp.replaceAll(' ', '').trim();
      // Fail closed when deliveryOtp is missing/empty or input does not match.
      if (storedClean.isEmpty ||
          cleanInput.isEmpty ||
          storedClean != cleanInput) {
        return false;
      }

      // Strictly write `submittedDeliveryOtp` matching `firestore.rules`.
      await _firestore
          .collection(FirestoreCollections.parcels)
          .doc(parcelId)
          .update({
        'status': ParcelStatusStep.delivered.name,
        'submittedDeliveryOtp': rawDeliveryOtp,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final senderId = data['senderId']?.toString().trim() ?? '';
      final driverId = data['driverId']?.toString().trim() ?? '';
      final callerUid = _currentUser?.uid.trim() ?? '';
      final counterparty =
          (callerUid.isNotEmpty && callerUid == senderId) ? driverId : senderId;
      final route = data['route']?.toString().trim() ?? parcelId;
      await FirebaseNotificationWriter.send(
        firestore: _firestore,
        auth: _injectedAuth,
        recipientId: counterparty,
        senderId: callerUid.isNotEmpty ? callerUid : null,
        senderName: _currentUser?.displayName ?? data['driverName']?.toString(),
        type: 'parcel_delivered',
        category: 'parcels',
        title: 'تم تسليم الطرد بنجاح ($route)',
        titleAr: 'تم تسليم الطرد بنجاح ($route)',
        titleEn: 'Parcel delivered ($route)',
        body: 'تم التحقق من رمز التسليم النهائي وإغلاق شحنة الطرد.',
        bodyAr: 'تم التحقق من رمز التسليم النهائي وإغلاق شحنة الطرد.',
        bodyEn: 'Delivery OTP verified and parcel shipment is now complete.',
        parcelId: parcelId,
        targetRoute: '/parcels/$parcelId',
      );
      return true;
    } catch (e) {
      _logError('verifyDeliveryOtp($parcelId)', e);
      return false;
    }
  }

  /// Assigns a verified carrier (`driverId`) to an open parcel request and
  /// transitions status to `accepted`, strictly sending ONLY whitelisted fields
  /// `['driverId', 'driverName', 'status', 'updatedAt']` per `firestore.rules`.
  @override
  Future<bool> assignDriver({
    required String parcelId,
    required String driverId,
    String? driverName,
    String? route,
    int? fee,
  }) async {
    _lastError = null;
    final effectiveDriverId = driverId.trim().isNotEmpty
        ? driverId.trim()
        : (_currentUser?.uid ?? '');
    if (effectiveDriverId.isEmpty) {
      _lastError = 'Missing driverId';
      return false;
    }

    try {
      final parcelRef =
          _firestore.collection(FirestoreCollections.parcels).doc(parcelId);
      final snap = await parcelRef.get();
      final prevData = snap.data();

      final resolvedDriverName = (driverName != null && driverName.trim().length >= 2)
          ? driverName.trim()
          : (_currentUser?.displayName?.trim().length ?? 0) >= 2
              ? _currentUser!.displayName!.trim()
              : null;

      // Strictly emit ONLY `driverId`, `driverName`, `status`, `updatedAt`.
      final patch = <String, dynamic>{
        'driverId': effectiveDriverId,
        if (resolvedDriverName != null) 'driverName': resolvedDriverName,
        'status': ParcelStatusStep.accepted.name,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      await parcelRef.update(patch);

      final senderId = prevData?['senderId']?.toString().trim() ?? '';
      final parcelRoute = prevData?['route']?.toString().trim() ?? route ?? parcelId;
      await FirebaseNotificationWriter.send(
        firestore: _firestore,
        auth: _injectedAuth,
        recipientId: senderId,
        senderId: effectiveDriverId,
        senderName: resolvedDriverName,
        type: 'parcel_assigned',
        category: 'parcels',
        title: 'تم قبول توصيل طردك ($parcelRoute)',
        titleAr: 'تم قبول توصيل طردك ($parcelRoute)',
        titleEn: 'A carrier accepted your parcel ($parcelRoute)',
        body:
            'قبل المسافر ${resolvedDriverName ?? ""} توصيل طردك. جهّز كود الاستلام.',
        bodyAr:
            'قبل المسافر ${resolvedDriverName ?? ""} توصيل طردك. جهّز كود الاستلام.',
        bodyEn:
            'Carrier ${resolvedDriverName ?? ""} accepted your parcel. Prepare the pickup OTP.',
        parcelId: parcelId,
        targetRoute: '/parcels/$parcelId',
      );
      return true;
    } catch (e) {
      _logError('assignDriver($parcelId)', e);
      return false;
    }
  }

  /// Requests a specific traveler/carrier to carry an existing parcel while
  /// keeping status strictly `requested` (NEVER auto-approving!) and sends a
  /// bilingual `parcel_requested` notification to the requested carrier.
  @override
  Future<bool> requestTravelerForParcel({
    required String parcelId,
    required String driverId,
    String? driverName,
    String? route,
    int? fee,
    String? rideId,
    DateTime? expiresAt,
  }) async {
    _lastError = null;
    final cleanId = parcelId.trim();
    final targetDriverId = driverId.trim();
    if (cleanId.isEmpty || targetDriverId.isEmpty) {
      _lastError = 'Missing parcelId or driverId';
      return false;
    }

    try {
      final parcelRef =
          _firestore.collection(FirestoreCollections.parcels).doc(cleanId);
      final snap = await parcelRef.get();
      final data = snap.data();

      final resolvedDriverName =
          (driverName != null && driverName.trim().length >= 2)
              ? driverName.trim()
              : null;
      final cleanRideId = rideId?.trim();
      final patch = <String, dynamic>{
        'driverId': targetDriverId,
        if (resolvedDriverName != null) 'driverName': resolvedDriverName,
        if (cleanRideId != null && cleanRideId.isNotEmpty)
          'rideId': cleanRideId,
        if (expiresAt != null)
          'expiresAt': expiresAt.toUtc().toIso8601String(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      try {
        await parcelRef.update(patch);
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            '[FirebaseParcelsRepository] requestTravelerForParcel($cleanId) update warning: $e',
          );
        }
      }

      final callerUid = _currentUser?.uid.trim() ?? '';
      final senderId = callerUid.isNotEmpty
          ? callerUid
          : (data?['senderId']?.toString().trim() ?? '');
      final senderName = _currentUser?.displayName?.trim().isNotEmpty == true
          ? _currentUser!.displayName!.trim()
          : data?['senderName']?.toString().trim();
      final parcelRoute =
          route?.trim().isNotEmpty == true ? route!.trim() : (data?['route']?.toString().trim() ?? cleanId);
      final description = data?['description']?.toString().trim() ?? 'طرد على المسار';
      final effectiveFee = fee ?? (data?['fee'] as num?)?.toInt() ?? 25;

      if (targetDriverId != senderId) {
        await FirebaseNotificationWriter.send(
          firestore: _firestore,
          auth: _injectedAuth,
          recipientId: targetDriverId,
          senderId: senderId.isNotEmpty ? senderId : null,
          senderName: senderName,
          type: 'parcel_requested',
          category: 'parcels',
          title: 'طلب شحن طرد بانتظار موافقتك ($parcelRoute)',
          titleAr: 'طلب شحن طرد بانتظار موافقتك ($parcelRoute)',
          titleEn: 'New parcel request awaiting your approval ($parcelRoute)',
          body:
              '${senderName ?? "مرسل"} يطلب توصيل: $description ($effectiveFee ر.ق) — افتح الطلب للقبول أو الرفض.',
          bodyAr:
              '${senderName ?? "مرسل"} يطلب توصيل: $description ($effectiveFee ر.ق) — افتح الطلب للقبول أو الرفض.',
          bodyEn:
              '${senderName ?? "Sender"} requested parcel delivery: $description ($effectiveFee QAR) — open to accept or decline.',
          parcelId: cleanId,
          targetRoute: '/parcels/$cleanId',
        );
      }
      return true;
    } catch (e) {
      _logError('requestTravelerForParcel($cleanId)', e);
      return false;
    }
  }

  /// Carrier declines a pending parcel request:
  /// - If pre-selected to the current user (`driverId == uid && status in ['requested', 'pending']`),
  ///   marks the parcel `cancelled` with `declinedByCarrier: true` (and optional `declineReason`)
  ///   and sends a bilingual `parcel_declined` notification to `senderId`.
  /// - If open unassigned (`driverId == null || driverId == ''`), returns `true` so the carrier
  ///   simply passes on the open pool without cancelling it for other carriers.
  @override
  Future<bool> declineParcelRequest({
    required String parcelId,
    String? reason,
  }) async {
    _lastError = null;
    final cleanId = parcelId.trim();
    if (cleanId.isEmpty) {
      _lastError = 'Invalid parcelId';
      return false;
    }

    final uid = _currentUser?.uid.trim() ?? '';
    final cleanReason = reason?.trim() ?? '';
    final boundedReason =
        cleanReason.length > 500 ? cleanReason.substring(0, 500) : cleanReason;

    try {
      final parcelRef =
          _firestore.collection(FirestoreCollections.parcels).doc(cleanId);
      final snap = await parcelRef.get();
      if (!snap.exists || snap.data() == null) {
        _lastError = 'Parcel not found';
        return false;
      }

      final data = snap.data()!;
      final assignedDriverId = data['driverId']?.toString().trim() ?? '';
      final currentStatus = data['status']?.toString().trim() ?? '';
      final senderId = data['senderId']?.toString().trim() ?? '';
      final route = data['route']?.toString().trim() ?? cleanId;

      // Open unassigned pool parcel: carrier simply passes without cancelling for others.
      if (assignedDriverId.isEmpty) {
        return true;
      }

      if (uid.isEmpty ||
          assignedDriverId != uid ||
          (currentStatus != 'requested' && currentStatus != 'pending')) {
        _lastError =
            'Only the requested carrier can decline a pending parcel request.';
        return false;
      }

      final patch = <String, dynamic>{
        'status': 'cancelled',
        'declinedByCarrier': true,
        if (boundedReason.isNotEmpty) 'declineReason': boundedReason,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      await parcelRef.update(patch);

      if (senderId.isNotEmpty && senderId != uid) {
        final carrierName = _currentUser?.displayName?.trim().isNotEmpty == true
            ? _currentUser!.displayName!.trim()
            : (data['driverName']?.toString().trim() ?? '');
        final reasonSuffix =
            boundedReason.isNotEmpty ? ' ($boundedReason)' : '';
        await FirebaseNotificationWriter.send(
          firestore: _firestore,
          auth: _injectedAuth,
          recipientId: senderId,
          senderId: uid,
          senderName: carrierName.isNotEmpty ? carrierName : null,
          type: 'parcel_declined',
          category: 'parcels',
          title: 'تم رفض طلب الطرد ($route)',
          titleAr: 'تم رفض طلب الطرد ($route)',
          titleEn: 'Parcel request declined ($route)',
          body:
              'اعتذر المسافر${carrierName.isNotEmpty ? " $carrierName" : ""} عن توصيل طردك$reasonSuffix.',
          bodyAr:
              'اعتذر المسافر${carrierName.isNotEmpty ? " $carrierName" : ""} عن توصيل طردك$reasonSuffix.',
          bodyEn:
              '${carrierName.isNotEmpty ? carrierName : "The carrier"} declined your parcel request$reasonSuffix.',
          parcelId: cleanId,
          targetRoute: '/parcels/$cleanId',
        );
      }
      return true;
    } catch (e) {
      _logError('declineParcelRequest($cleanId)', e);
      return false;
    }
  }

  /// Persists a real `cancelled` status transition on `parcels/{parcelId}` and
  /// notifies the counterparty.
  Future<bool> cancelParcel(String parcelId) async {
    _lastError = null;
    try {
      final parcelRef =
          _firestore.collection(FirestoreCollections.parcels).doc(parcelId);
      final snap = await parcelRef.get();
      final data = snap.data();

      await parcelRef.update({
        'status': 'cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final senderId = data?['senderId']?.toString().trim() ?? '';
      final driverId = data?['driverId']?.toString().trim() ?? '';
      final callerUid = _currentUser?.uid.trim() ?? '';
      final counterparty =
          (callerUid.isNotEmpty && callerUid == driverId) ? senderId : driverId;
      final route = data?['route']?.toString().trim() ?? parcelId;
      if (counterparty.isNotEmpty) {
        await FirebaseNotificationWriter.send(
          firestore: _firestore,
          auth: _injectedAuth,
          recipientId: counterparty,
          senderId: callerUid.isNotEmpty ? callerUid : null,
          senderName: _currentUser?.displayName,
          type: 'parcel_cancelled',
          category: 'parcels',
          title: 'تم إلغاء شحنة الطرد ($route)',
          titleAr: 'تم إلغاء شحنة الطرد ($route)',
          titleEn: 'Parcel shipment cancelled ($route)',
          body: 'تم إلغاء طلب شحن الطرد من قبل الطرف الآخر.',
          bodyAr: 'تم إلغاء طلب شحن الطرد من قبل الطرف الآخر.',
          bodyEn: 'The parcel shipment has been cancelled by the counterparty.',
          parcelId: parcelId,
          targetRoute: '/parcels/$parcelId',
        );
      }

      await _closeLinkedBoardAds(parcelId);
      return true;
    } catch (e) {
      _logError('cancelParcel($parcelId)', e);
      return false;
    }
  }

  /// Best-effort: closes the caller's own mirrored `board_ads`
  /// (`linkedParcelId == parcelId`) so a cancelled parcel never lingers on the
  /// public Board.
  Future<void> _closeLinkedBoardAds(String parcelId) async {
    final uid = _currentUser?.uid.trim() ?? '';
    if (uid.isEmpty || parcelId.trim().isEmpty) return;
    try {
      final snap = await _firestore
          .collection(FirestoreCollections.boardAds)
          .where('authorId', isEqualTo: uid)
          .where('linkedParcelId', isEqualTo: parcelId)
          .get();
      for (final doc in snap.docs) {
        final status = doc.data()['status']?.toString() ?? '';
        if (status != 'active' &&
            status != 'offerSent' &&
            status != 'matched') {
          continue;
        }
        try {
          await doc.reference.update({
            'status': 'cancelled',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } catch (e) {
          if (kDebugMode) {
            debugPrint(
              '[FirebaseParcelsRepository] close linked board ad (${doc.id}) skipped: $e',
            );
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseParcelsRepository] _closeLinkedBoardAds($parcelId) skipped: $e',
        );
      }
    }
  }

  /// Creates a schema-compliant dispute document in `disputes/{disputeId}`
  /// matching `isValidDispute` in `firestore.rules` and notifies counterparty.
  Future<bool> submitDispute({
    required String disputeId,
    required String parcelId,
    required String category,
    required String description,
    String? complainantId,
    String? complainantName,
    String? respondentId,
    String? againstName,
    String? parcelDetails,
    List<String> evidenceUrls = const [],
  }) async {
    _lastError = null;
    final user = _currentUser;
    final resolvedComplainantId = (user != null && user.uid.isNotEmpty)
        ? user.uid
        : (complainantId?.trim() ?? '');
    if (resolvedComplainantId.isEmpty) return false;

    final rawName = complainantName?.trim().isNotEmpty == true
        ? complainantName!.trim()
        : (user?.displayName?.trim() ?? '');
    final resolvedComplainantName =
        rawName.length >= 2 ? rawName : 'MASHWAR User';

    final cleanDisputeId = disputeId
        .replaceAll('#', '')
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .trim();
    final effectiveId = cleanDisputeId.isNotEmpty
        ? cleanDisputeId
        : 'dsp_${DateTime.now().millisecondsSinceEpoch}';
    final cleanCategory = category.trim().isNotEmpty
        ? (category.trim().length > 100
            ? category.trim().substring(0, 100)
            : category.trim())
        : 'Parcel Dispute';
    final cleanDescription = description.trim().length > 2000
        ? description.trim().substring(0, 2000)
        : description.trim();

    final payload = <String, dynamic>{
      'id': effectiveId,
      'type': 'parcel',
      'category': cleanCategory,
      'complainantId': resolvedComplainantId,
      'complainantName': resolvedComplainantName,
      'status': 'open',
      if (respondentId != null && respondentId.trim().isNotEmpty)
        'respondentId': respondentId.trim(),
      if (againstName != null && againstName.trim().isNotEmpty)
        'againstName': againstName.trim(),
      if (parcelId.trim().isNotEmpty) 'referenceId': parcelId.trim(),
      if (parcelDetails != null && parcelDetails.trim().isNotEmpty)
        'parcelOrRideDetails': parcelDetails.trim().length > 500
            ? parcelDetails.trim().substring(0, 500)
            : parcelDetails.trim(),
      if (cleanDescription.isNotEmpty) 'description': cleanDescription,
      if (evidenceUrls.isNotEmpty)
        'evidenceUrls': evidenceUrls.take(10).toList(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      await _firestore
          .collection(FirestoreCollections.disputes)
          .doc(effectiveId)
          .set(payload);

      final cleanParcelId = parcelId.trim();
      if (cleanParcelId.isNotEmpty) {
        try {
          await _firestore
              .collection(FirestoreCollections.parcels)
              .doc(cleanParcelId)
              .update({
            'status': 'disputed',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } catch (e) {
          if (kDebugMode) {
            debugPrint(
              '[FirebaseParcelsRepository] submitDispute parcel status sync ($cleanParcelId) warning: $e',
            );
          }
        }
      }

      String targetRespondent = respondentId?.trim() ?? '';
      if (targetRespondent.isEmpty && parcelId.trim().isNotEmpty) {
        final pSnap = await _firestore
            .collection(FirestoreCollections.parcels)
            .doc(parcelId.trim())
            .get();
        final pData = pSnap.data();
        if (pData != null) {
          final sId = pData['senderId']?.toString().trim() ?? '';
          final dId = pData['driverId']?.toString().trim() ?? '';
          targetRespondent =
              resolvedComplainantId == sId ? dId : sId;
        }
      }

      if (targetRespondent.isNotEmpty) {
        await FirebaseNotificationWriter.send(
          firestore: _firestore,
          auth: _injectedAuth,
          recipientId: targetRespondent,
          senderId: resolvedComplainantId,
          senderName: resolvedComplainantName,
          type: 'parcel_dispute',
          category: 'parcels',
          title: 'تنبيه بلاغ على طرد ($cleanCategory)',
          titleAr: 'تنبيه بلاغ على طرد ($cleanCategory)',
          titleEn: 'Parcel dispute filed ($cleanCategory)',
          body: cleanDescription.isNotEmpty
              ? cleanDescription
              : 'تم فتح بلاغ نزاع قيد مراجعة فريق الدعم.',
          bodyAr: cleanDescription.isNotEmpty
              ? cleanDescription
              : 'تم فتح بلاغ نزاع قيد مراجعة فريق الدعم.',
          bodyEn: cleanDescription.isNotEmpty
              ? cleanDescription
              : 'A dispute report has been opened for Trust & Safety review.',
          parcelId: parcelId.trim().isNotEmpty ? parcelId.trim() : null,
          targetRoute: parcelId.trim().isNotEmpty
              ? '/parcels/${parcelId.trim()}'
              : '/notifications',
        );
      }
      return true;
    } catch (e) {
      _logError('submitDispute($effectiveId)', e);
      return false;
    }
  }

  @override
  Future<bool> updateParcelStatus(
    String parcelId,
    ParcelStatusStep status,
  ) async {
    _lastError = null;
    try {
      final parcelRef =
          _firestore.collection(FirestoreCollections.parcels).doc(parcelId);
      final snap = await parcelRef.get();
      final data = snap.data();

      await parcelRef.update({
        'status': status.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final senderId = data?['senderId']?.toString().trim() ?? '';
      final driverId = data?['driverId']?.toString().trim() ?? '';
      final callerUid = _currentUser?.uid.trim() ?? '';
      final counterparty =
          (callerUid.isNotEmpty && callerUid == senderId) ? driverId : senderId;
      if (counterparty.isNotEmpty) {
        final route = data?['route']?.toString().trim() ?? parcelId;
        await FirebaseNotificationWriter.send(
          firestore: _firestore,
          auth: _injectedAuth,
          recipientId: counterparty,
          senderId: callerUid.isNotEmpty ? callerUid : null,
          senderName: _currentUser?.displayName,
          type: 'parcel_status_updated',
          category: 'parcels',
          title: 'تحديث حالة الطرد ($route)',
          titleAr: 'تحديث حالة الطرد ($route)',
          titleEn: 'Parcel status updated ($route)',
          body: 'حالة الطرد الآن: ${status.name}',
          bodyAr: 'حالة الطرد الآن: ${status.name}',
          bodyEn: 'Parcel status is now: ${status.name}',
          parcelId: parcelId,
          targetRoute: '/parcels/$parcelId',
        );
      }
      return true;
    } catch (e) {
      _logError('updateParcelStatus($parcelId -> ${status.name})', e);
      return false;
    }
  }
}
