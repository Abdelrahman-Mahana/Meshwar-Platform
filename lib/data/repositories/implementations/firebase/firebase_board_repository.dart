import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../models/board_ad_model.dart';
import '../../../services/firebase_firestore_service.dart';
import '../../contracts/i_board_repository.dart';
import '../../firebase_notification_writer.dart';

class FirebaseBoardRepository
    implements
        IBoardRepository,
        IBoardLiveRepository,
        IBoardLifecycleRepository {
  final FirebaseFirestore? _injectedFirestore;
  final fb_auth.FirebaseAuth? _injectedAuth;

  String? _lastError;
  String? get lastError => _lastError;

  FirebaseBoardRepository({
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
      debugPrint('[FirebaseBoardRepository] $op failed: $err');
    }
  }

  @override
  Future<List<BoardAdModel>> getBoardAds({
    BoardAdType? type,
    String? fromCity,
    String? toCity,
  }) async {
    _lastError = null;
    try {
      Query<Map<String, dynamic>> query = _firestore
          .collection(FirestoreCollections.boardAds)
          .where('status', isEqualTo: BoardAdStatus.active.name);

      if (type != null && type != BoardAdType.all) {
        query = query.where('type', isEqualTo: type.name);
      }
      if (fromCity != null && fromCity.trim().isNotEmpty) {
        query = query.where('fromCity', isEqualTo: fromCity.trim());
      }
      if (toCity != null && toCity.trim().isNotEmpty) {
        query = query.where('toCity', isEqualTo: toCity.trim());
      }

      final snapshot = await query.limit(50).get();
      return snapshot.docs
          .map(
            (doc) => BoardAdModel.fromJson(
              normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
            ),
          )
          .where((ad) => ad.isOpenForOffers && !ad.isExpiredAt())
          .toList();
    } catch (e) {
      _logError('getBoardAds', e);
      return const [];
    }
  }

  @override
  Future<BoardAdModel> createBoardAd(BoardAdModel ad) async {
    _lastError = null;
    final user = _currentUser;
    final resolvedAuthorId = (user != null && user.uid.isNotEmpty)
        ? user.uid
        : ((ad.authorId != null && ad.authorId!.trim().isNotEmpty)
            ? ad.authorId!.trim()
            : 'usr_author_01');
    final resolvedAuthorName = (ad.authorName.trim().length >= 2)
        ? ad.authorName.trim()
        : ((user?.displayName != null && user!.displayName!.trim().length >= 2)
            ? user.displayName!.trim()
            : 'عضو مشوار');

    final resolvedAd = ad.copyWith(
      authorId: resolvedAuthorId,
      authorName: resolvedAuthorName,
    );

    final payload = <String, dynamic>{
      ...resolvedAd.toJson(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      await _firestore
          .collection(FirestoreCollections.boardAds)
          .doc(resolvedAd.id)
          .set(payload);
      return resolvedAd;
    } catch (e) {
      _logError('createBoardAd(${resolvedAd.id})', e);
      rethrow;
    }
  }

  @override
  Future<bool> makeOffer({
    required String adId,
    required int offerPrice,
    required String timeText,
    required String driverName,
    String? note,
    String? driverId,
    String? driverPhone,
    double? driverRating,
  }) async {
    _lastError = null;
    final cleanAdId = adId.trim();
    if (cleanAdId.isEmpty) {
      _lastError = 'Invalid adId';
      return false;
    }

    final user = _currentUser;
    final resolvedDriverId = (user != null && user.uid.isNotEmpty)
        ? user.uid
        : ((driverId != null && driverId.trim().isNotEmpty)
            ? driverId.trim()
            : '');
    if (resolvedDriverId.isEmpty) {
      _lastError = 'Authentication required to submit an offer.';
      return false;
    }

    final resolvedDriverName = driverName.trim().length >= 2
        ? driverName.trim()
        : ((user?.displayName != null && user!.displayName!.trim().length >= 2)
            ? user.displayName!.trim()
            : 'مسافر مشوار');
    final resolvedDriverPhone = (driverPhone != null &&
            driverPhone.trim().isNotEmpty)
        ? driverPhone.trim()
        : (user?.phoneNumber?.trim().isNotEmpty == true
            ? user!.phoneNumber!.trim()
            : null);
    final cleanNote = (note != null && note.trim().isNotEmpty)
        ? (note.trim().length > 500 ? note.trim().substring(0, 500) : note.trim())
        : null;
    final clampedPrice = offerPrice.clamp(1, 50000);
    final cleanTimeText =
        timeText.trim().isNotEmpty ? timeText.trim() : 'Flexible';

    final offersCollection = _firestore
        .collection(FirestoreCollections.boardAds)
        .doc(cleanAdId)
        .collection(FirestoreCollections.boardOffers);

    // Withdraw any existing pending offer by the same driver on this ad to
    // prevent duplicate pending offers when editing/resubmitting an offer.
    try {
      final existingMine = await offersCollection
          .where('driverId', isEqualTo: resolvedDriverId)
          .get();
      for (final doc in existingMine.docs) {
        if (doc.data()['status']?.toString() == 'pending') {
          await doc.reference.update({
            'status': 'withdrawn',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseBoardRepository] Withdraw prior pending offers warning for $cleanAdId: $e',
        );
      }
    }

    final offerRef = offersCollection.doc();

    final offerData = <String, dynamic>{
      'id': offerRef.id,
      'adId': cleanAdId,
      'driverId': resolvedDriverId,
      'driverName': resolvedDriverName,
      if (resolvedDriverPhone != null) 'driverPhone': resolvedDriverPhone,
      'offerPrice': clampedPrice,
      'timeText': cleanTimeText,
      'status': 'pending',
      if (cleanNote != null) 'notes': cleanNote,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      try {
        await offerRef.set(offerData);
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied' ||
            !offerData.containsKey('driverPhone')) {
          rethrow;
        }
        final fallbackOfferData = Map<String, dynamic>.from(offerData)
          ..remove('driverPhone');
        await offerRef.set(fallbackOfferData);
      }
    } catch (e) {
      _logError('makeOffer($cleanAdId)', e);
      return false;
    }

    // Never attempt to mutate parent board_ads/{adId}.status as a non-author.
    // Instead, read the parent ad to notify its author in real time.
    try {
      final adSnap = await _firestore
          .collection(FirestoreCollections.boardAds)
          .doc(cleanAdId)
          .get();
      final adData = adSnap.data();
      final authorId = adData?['authorId']?.toString().trim() ?? '';
      if (authorId.isNotEmpty && authorId != resolvedDriverId) {
        final fromCity = adData?['fromCity']?.toString().trim() ?? '';
        final toCity = adData?['toCity']?.toString().trim() ?? '';
        final routeText = (fromCity.isNotEmpty && toCity.isNotEmpty)
            ? '$fromCity ← $toCity'
            : cleanAdId;
        final routeTextEn = (fromCity.isNotEmpty && toCity.isNotEmpty)
            ? '$fromCity -> $toCity'
            : cleanAdId;
        final noteSuffixAr = cleanNote != null ? ' — "$cleanNote"' : '';
        final noteSuffixEn = cleanNote != null ? ' — "$cleanNote"' : '';

        await FirebaseNotificationWriter.send(
          firestore: _firestore,
          auth: _injectedAuth,
          recipientId: authorId,
          senderId: resolvedDriverId,
          senderName: resolvedDriverName,
          type: 'board_offer_received',
          category: 'board',
          title: 'عرض جديد على إعلانك ($routeText)',
          titleAr: 'عرض جديد على إعلانك ($routeText)',
          titleEn: 'New offer on your ad ($routeTextEn)',
          body: 'قدّم $resolvedDriverName عرضاً بقيمة $clampedPrice ر.س$noteSuffixAr',
          bodyAr: 'قدّم $resolvedDriverName عرضاً بقيمة $clampedPrice ر.س$noteSuffixAr',
          bodyEn: '$resolvedDriverName offered $clampedPrice SAR$noteSuffixEn',
          adId: cleanAdId,
          offerId: offerRef.id,
          targetRoute: '/board/ads/$cleanAdId/offers',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseBoardRepository] Post-offer notification lookup warning for $cleanAdId: $e',
        );
      }
    }

    return true;
  }

  @override
  Stream<List<BoardOfferModel>> streamOffersForAd(String adId) {
    final cleanAdId = adId.trim();
    if (cleanAdId.isEmpty || !_hasFirestoreRuntime) {
      return Stream<List<BoardOfferModel>>.value(const []);
    }

    return Stream<List<BoardOfferModel>>.multi((subscriber) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? primarySub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? fallbackSub;

      void emit(QuerySnapshot<Map<String, dynamic>> snap) {
        final offers = snap.docs
            .map(
              (doc) => BoardOfferModel.fromJson(
                normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
              ),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        if (!subscriber.isClosed) {
          subscriber.add(List<BoardOfferModel>.unmodifiable(offers));
        }
      }

      void startUnorderedFallback() {
        if (fallbackSub != null) return;
        fallbackSub = _firestore
            .collection(FirestoreCollections.boardAds)
            .doc(cleanAdId)
            .collection(FirestoreCollections.boardOffers)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                _logError('streamOffersForAd.fallback($cleanAdId)', err);
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      }

      try {
        primarySub = _firestore
            .collection(FirestoreCollections.boardAds)
            .doc(cleanAdId)
            .collection(FirestoreCollections.boardOffers)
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
                _logError('streamOffersForAd($cleanAdId)', err);
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      } catch (err, st) {
        _logError('streamOffersForAd($cleanAdId)', err);
        if (!subscriber.isClosed) subscriber.addError(err, st);
      }

      subscriber.onCancel = () async {
        await primarySub?.cancel();
        await fallbackSub?.cancel();
      };
    });
  }

  @override
  Future<List<BoardOfferModel>> getOffersForAd(String adId) async {
    _lastError = null;
    final cleanAdId = adId.trim();
    if (cleanAdId.isEmpty) return const [];

    try {
      final snap = await _firestore
          .collection(FirestoreCollections.boardAds)
          .doc(cleanAdId)
          .collection(FirestoreCollections.boardOffers)
          .orderBy('createdAt', descending: true)
          .get();
      return snap.docs
          .map(
            (doc) => BoardOfferModel.fromJson(
              normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
            ),
          )
          .toList();
    } on FirebaseException catch (e) {
      if (e.code == 'failed-precondition') {
        try {
          final snap = await _firestore
              .collection(FirestoreCollections.boardAds)
              .doc(cleanAdId)
              .collection(FirestoreCollections.boardOffers)
              .get();
          final offers = snap.docs
              .map(
                (doc) => BoardOfferModel.fromJson(
                  normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
                ),
              )
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return offers;
        } catch (fallbackErr) {
          _logError('getOffersForAd.fallback($cleanAdId)', fallbackErr);
          return const [];
        }
      }
      _logError('getOffersForAd($cleanAdId)', e);
      return const [];
    } catch (e) {
      _logError('getOffersForAd($cleanAdId)', e);
      return const [];
    }
  }

  @override
  Future<bool> respondToOffer({
    required String adId,
    required String offerId,
    required String status,
    String? offererId,
    String? adTitle,
    String? responderName,
  }) async {
    _lastError = null;
    final cleanAdId = adId.trim();
    final cleanOfferId = offerId.trim();
    final cleanStatus = status.trim();
    if (cleanAdId.isEmpty ||
        cleanOfferId.isEmpty ||
        (cleanStatus != 'accepted' && cleanStatus != 'rejected')) {
      _lastError = 'Invalid respondToOffer arguments';
      return false;
    }

    final offerRef = _firestore
        .collection(FirestoreCollections.boardAds)
        .doc(cleanAdId)
        .collection(FirestoreCollections.boardOffers)
        .doc(cleanOfferId);

    String resolvedOffererId = offererId?.trim() ?? '';
    String resolvedOffererName = '';
    int? offerPrice;
    try {
      final offerSnap = await offerRef.get();
      final offerData = offerSnap.data();
      if (offerData != null) {
        if (resolvedOffererId.isEmpty) {
          resolvedOffererId = offerData['driverId']?.toString().trim() ?? '';
        }
        offerPrice = (offerData['offerPrice'] as num?)?.toInt();
        resolvedOffererName = offerData['driverName']?.toString().trim() ?? '';
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseBoardRepository] Offer prefetch warning ($cleanOfferId): $e',
        );
      }
    }

    final autoRejectedOfferers = <({String offerId, String driverId})>[];
    try {
      try {
        await offerRef.update({
          'status': cleanStatus,
          'updatedAt': FieldValue.serverTimestamp(),
          'respondedAt': FieldValue.serverTimestamp(),
        });
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
        // Fallback when rules whitelist omits optional `respondedAt`.
        await offerRef.update({
          'status': cleanStatus,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      if (cleanStatus == 'accepted') {
        // Auto-reject all competing pending sibling offers on this ad.
        try {
          final siblingSnap = await _firestore
              .collection(FirestoreCollections.boardAds)
              .doc(cleanAdId)
              .collection(FirestoreCollections.boardOffers)
              .get();
          for (final siblingDoc in siblingSnap.docs) {
            if (siblingDoc.id == cleanOfferId) continue;
            final sData = siblingDoc.data();
            if (sData['status']?.toString() != 'pending') continue;
            try {
              await siblingDoc.reference.update({
                'status': 'rejected',
                'updatedAt': FieldValue.serverTimestamp(),
                'respondedAt': FieldValue.serverTimestamp(),
              });
            } on FirebaseException catch (se) {
              if (se.code != 'permission-denied') rethrow;
              await siblingDoc.reference.update({
                'status': 'rejected',
                'updatedAt': FieldValue.serverTimestamp(),
              });
            }
            final siblingDriverId = sData['driverId']?.toString().trim() ?? '';
            if (siblingDriverId.isNotEmpty &&
                siblingDriverId != resolvedOffererId) {
              autoRejectedOfferers.add(
                (offerId: siblingDoc.id, driverId: siblingDriverId),
              );
            }
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint(
              '[FirebaseBoardRepository] Auto-reject sibling offers warning ($cleanAdId): $e',
            );
          }
        }

        // Transition to `matched` (NOT `completed`): both author and offerer
        // keep the deal in Active until `completeMatchedAd`.
        final adRef = _firestore
            .collection(FirestoreCollections.boardAds)
            .doc(cleanAdId);
        try {
          await adRef.update({
            'status': BoardAdStatus.matched.name,
            if (offerPrice != null && offerPrice >= 0)
              'myOfferPrice': offerPrice,
            'acceptedOfferId': cleanOfferId,
            if (resolvedOffererId.isNotEmpty)
              'acceptedOffererId': resolvedOffererId,
            if (resolvedOffererName.isNotEmpty)
              'acceptedOffererName': resolvedOffererName,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } on FirebaseException catch (e) {
          if (e.code != 'permission-denied') rethrow;
          // Fallback when deployed rules do not whitelist accepted* fields yet.
          await adRef.update({
            'status': BoardAdStatus.matched.name,
            if (offerPrice != null && offerPrice >= 0)
              'myOfferPrice': offerPrice,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }
    } catch (e) {
      _logError('respondToOffer($cleanAdId/$cleanOfferId -> $cleanStatus)', e);
      return false;
    }

    final user = _currentUser;
    final actorName = (responderName != null && responderName.trim().length >= 2)
        ? responderName.trim()
        : (user?.displayName?.trim().isNotEmpty == true
            ? user!.displayName!.trim()
            : 'صاحب الإعلان');
    final titleContext = (adTitle != null && adTitle.trim().isNotEmpty)
        ? adTitle.trim()
        : cleanAdId;

    if (resolvedOffererId.isNotEmpty) {
      final isAccepted = cleanStatus == 'accepted';
      await FirebaseNotificationWriter.send(
        firestore: _firestore,
        auth: _injectedAuth,
        recipientId: resolvedOffererId,
        senderId: user?.uid,
        senderName: actorName,
        type: isAccepted ? 'board_offer_accepted' : 'board_offer_rejected',
        category: 'board',
        title: isAccepted
            ? 'تم قبول عرضك ($titleContext)'
            : 'تم رفض عرضك ($titleContext)',
        titleAr: isAccepted
            ? 'تم قبول عرضك ($titleContext)'
            : 'تم رفض عرضك ($titleContext)',
        titleEn: isAccepted
            ? 'Your offer was accepted ($titleContext)'
            : 'Your offer was declined ($titleContext)',
        body: isAccepted
            ? 'وافق $actorName على عرضك. يمكنك التواصل والبدء بالتنسيق الآن.'
            : 'قام $actorName برفض عرضك على الإعلان.',
        bodyAr: isAccepted
            ? 'وافق $actorName على عرضك. يمكنك التواصل والبدء بالتنسيق الآن.'
            : 'قام $actorName برفض عرضك على الإعلان.',
        bodyEn: isAccepted
            ? '$actorName accepted your offer. You can coordinate in chat now.'
            : '$actorName declined your offer on the ad.',
        adId: cleanAdId,
        offerId: cleanOfferId,
        targetRoute: '/board/ads/$cleanAdId',
      );
    }

    for (final rejected in autoRejectedOfferers) {
      await FirebaseNotificationWriter.send(
        firestore: _firestore,
        auth: _injectedAuth,
        recipientId: rejected.driverId,
        senderId: user?.uid,
        senderName: actorName,
        type: 'board_offer_rejected',
        category: 'board',
        title: 'تم اختيار عرض آخر ($titleContext)',
        titleAr: 'تم اختيار عرض آخر ($titleContext)',
        titleEn: 'Another offer was selected ($titleContext)',
        body: 'تم إغلاق الإعلان بعد قبول عرض آخر. شكراً لتقديم عرضك.',
        bodyAr: 'تم إغلاق الإعلان بعد قبول عرض آخر. شكراً لتقديم عرضك.',
        bodyEn: 'This board ad was closed after another offer was accepted.',
        adId: cleanAdId,
        offerId: rejected.offerId,
        targetRoute: '/board/ads/$cleanAdId',
      );
    }

    return true;
  }

  @override
  Future<bool> withdrawOffer(String adId) async {
    _lastError = null;
    final user = _currentUser;
    var withdrewOwnOffer = false;
    try {
      if (user != null && user.uid.isNotEmpty) {
        final myOffers = await _firestore
            .collection(FirestoreCollections.boardAds)
            .doc(adId)
            .collection(FirestoreCollections.boardOffers)
            .where('driverId', isEqualTo: user.uid)
            .get();
        for (final doc in myOffers.docs) {
          await doc.reference.update({
            'status': 'withdrawn',
            'updatedAt': FieldValue.serverTimestamp(),
          });
          withdrewOwnOffer = true;
        }
      }
    } catch (e) {
      _logError('withdrawOffer($adId)', e);
    }

    return withdrewOwnOffer;
  }

  @override
  Future<bool> completeMatchedAd({
    required String adId,
    String? peerUserId,
    String? adTitle,
  }) async {
    _lastError = null;
    final cleanAdId = adId.trim();
    if (cleanAdId.isEmpty) {
      _lastError = 'Invalid adId';
      return false;
    }
    final user = _currentUser;
    final callerUid = user?.uid.trim() ?? '';
    final adRef =
        _firestore.collection(FirestoreCollections.boardAds).doc(cleanAdId);

    String peerId = peerUserId?.trim() ?? '';
    String routeLabel = (adTitle != null && adTitle.trim().isNotEmpty)
        ? adTitle.trim()
        : cleanAdId;
    try {
      final snap = await adRef.get();
      final data = snap.data();
      if (data == null) {
        _lastError = 'Ad not found';
        return false;
      }
      final status = data['status']?.toString() ?? '';
      if (status == BoardAdStatus.completed.name) return true;
      if (status != BoardAdStatus.matched.name) {
        _lastError = 'Ad is not in matched state ($status)';
        return false;
      }
      if (peerId.isEmpty) {
        final authorId = data['authorId']?.toString().trim() ?? '';
        final offererId = data['acceptedOffererId']?.toString().trim() ?? '';
        peerId = (callerUid.isNotEmpty && callerUid == authorId)
            ? offererId
            : authorId;
      }
      if (adTitle == null || adTitle.trim().isEmpty) {
        final from = data['fromCity']?.toString().trim() ?? '';
        final to = data['toCity']?.toString().trim() ?? '';
        if (from.isNotEmpty && to.isNotEmpty) routeLabel = '$from ← $to';
      }
      await adRef.update({
        'status': BoardAdStatus.completed.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      _logError('completeMatchedAd($cleanAdId)', e);
      return false;
    }

    if (peerId.isNotEmpty && peerId != callerUid) {
      final actorName = (user?.displayName?.trim().isNotEmpty == true)
          ? user!.displayName!.trim()
          : 'عضو مشوار';
      await FirebaseNotificationWriter.send(
        firestore: _firestore,
        auth: _injectedAuth,
        recipientId: peerId,
        senderId: callerUid.isNotEmpty ? callerUid : null,
        senderName: actorName,
        type: 'board_deal_completed',
        category: 'board',
        title: 'اكتملت الصفقة ($routeLabel)',
        titleAr: 'اكتملت الصفقة ($routeLabel)',
        titleEn: 'Deal completed ($routeLabel)',
        body: 'أكّد $actorName اكتمال الصفقة. تم نقلها إلى السجل.',
        bodyAr: 'أكّد $actorName اكتمال الصفقة. تم نقلها إلى السجل.',
        bodyEn: '$actorName marked the deal as completed. It moved to history.',
        adId: cleanAdId,
        targetRoute: '/board/ads/$cleanAdId',
      );
    }
    return true;
  }

  Future<void> _rejectPendingOffersForAd(String adId) async {
    final cleanAdId = adId.trim();
    if (cleanAdId.isEmpty) return;
    try {
      final pendingSnap = await _firestore
          .collection(FirestoreCollections.boardAds)
          .doc(cleanAdId)
          .collection(FirestoreCollections.boardOffers)
          .where('status', isEqualTo: 'pending')
          .get();
      for (final doc in pendingSnap.docs) {
        try {
          await doc.reference.update({
            'status': 'rejected',
            'respondedAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } catch (e) {
          if (kDebugMode) {
            debugPrint(
              '[FirebaseBoardRepository] reject pending offer (${doc.id}) on $cleanAdId skipped: $e',
            );
          }
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseBoardRepository] _rejectPendingOffersForAd($cleanAdId) skipped: $e',
        );
      }
    }
  }

  Future<bool> updateMyAdStatus(
    String adId,
    BoardAdStatus status, {
    int? acceptedPrice,
  }) async {
    _lastError = null;
    try {
      await _firestore
          .collection(FirestoreCollections.boardAds)
          .doc(adId)
          .update({
        'status': status.name,
        if (acceptedPrice != null && acceptedPrice >= 0)
          'myOfferPrice': acceptedPrice,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (status == BoardAdStatus.cancelled ||
          status == BoardAdStatus.completed ||
          status == BoardAdStatus.expired) {
        await _rejectPendingOffersForAd(adId);
      }
      return true;
    } catch (e) {
      _logError('updateMyAdStatus($adId)', e);
      return false;
    }
  }

  @override
  Future<List<BoardAdModel>> getMyAds() async {
    _lastError = null;
    try {
      final user = _currentUser;
      if (user == null || user.uid.isEmpty) {
        return const [];
      }
      final snapshot = await _firestore
          .collection(FirestoreCollections.boardAds)
          .where('authorId', isEqualTo: user.uid)
          .limit(30)
          .get();
      return snapshot.docs
          .map(
            (doc) => BoardAdModel.fromJson(
              normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
            ).applyExpiry(),
          )
          .toList();
    } catch (e) {
      _logError('getMyAds', e);
      return const [];
    }
  }

  @override
  Future<List<BoardAdModel>> getMySentOffers() async {
    _lastError = null;
    final user = _currentUser;
    if (user == null || user.uid.isEmpty) {
      return const [];
    }
    try {
      // Strictly scope sent offers to the authenticated user's own `driverId`
      // via the `offers` collectionGroup to prevent cross-user IDOR leakage.
      final offersSnap = await _firestore
          .collectionGroup(FirestoreCollections.boardOffers)
          .where('driverId', isEqualTo: user.uid)
          .limit(30)
          .get();

      final offers = offersSnap.docs
          .map(
            (doc) => BoardOfferModel.fromJson(
              normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
            ),
          )
          .where((o) => o.status != 'withdrawn' && o.adId.trim().isNotEmpty)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return await _resolveAdsForSentOffers(offers, viewerUid: user.uid);
    } catch (e) {
      _logError('getMySentOffers', e);
      return const [];
    }
  }

  static int _offerStatusPriority(String status) {
    switch (status) {
      case 'accepted':
        return 3;
      case 'pending':
        return 2;
      case 'rejected':
        return 1;
      default:
        return 0;
    }
  }

  static Map<String, BoardOfferModel> _selectBestOffersByAdId(
    List<BoardOfferModel> offers,
  ) {
    final bestByAdId = <String, BoardOfferModel>{};
    for (final offer in offers) {
      final adId = offer.adId.trim();
      if (adId.isEmpty || offer.status == 'withdrawn') continue;
      final prev = bestByAdId[adId];
      if (prev == null ||
          _offerStatusPriority(offer.status) >
              _offerStatusPriority(prev.status) ||
          (_offerStatusPriority(offer.status) ==
                  _offerStatusPriority(prev.status) &&
              offer.createdAt.isAfter(prev.createdAt))) {
        bestByAdId[adId] = offer;
      }
    }
    return bestByAdId;
  }

  static BoardAdModel _composeSentOfferAd({
    required BoardOfferModel offer,
    required BoardAdModel parsed,
    required String viewerUid,
  }) {
    final cleanUid = viewerUid.trim();
    final matchedToAnother = parsed.status == BoardAdStatus.matched &&
        (cleanUid.isEmpty || parsed.acceptedOffererId?.trim() != cleanUid);
    final parentClosed = parsed.status == BoardAdStatus.completed ||
        parsed.status == BoardAdStatus.cancelled ||
        parsed.status == BoardAdStatus.expired ||
        matchedToAnother;
    final resolvedStatus = offer.status == 'accepted'
        // Accepted offers stay Active (matched) until the parent ad is
        // completed/cancelled, so both parties move to History together.
        ? (parentClosed ? parsed.status : BoardAdStatus.matched)
        : (offer.status == 'rejected'
            ? parsed.status
            : (parentClosed ? parsed.status : BoardAdStatus.offerSent));
    return parsed
        .copyWith(
          status: resolvedStatus,
          myOfferPrice: offer.price > 0 ? offer.price : parsed.myOfferPrice,
          myOfferStatus: offer.status,
          myOfferId: offer.id,
        )
        .applyExpiry();
  }

  Future<List<BoardAdModel>> _resolveAdsForSentOffers(
    List<BoardOfferModel> offers, {
    String? viewerUid,
  }) async {
    final cleanUid = (viewerUid ?? _currentUser?.uid ?? '').trim();
    final bestByAdId = _selectBestOffersByAdId(offers);

    final results = <BoardAdModel>[];
    for (final entry in bestByAdId.entries) {
      final offer = entry.value;
      try {
        final adSnap = await _firestore
            .collection(FirestoreCollections.boardAds)
            .doc(entry.key)
            .get();
        if (adSnap.exists && adSnap.data() != null) {
          final parsed = BoardAdModel.fromJson(
            normalizeFirestoreDocument(adSnap.data()!, fallbackId: adSnap.id),
          );
          results.add(
            _composeSentOfferAd(
              offer: offer,
              parsed: parsed,
              viewerUid: cleanUid,
            ),
          );
        }
      } catch (_) {}
    }
    return results;
  }

  @override
  Stream<List<BoardAdModel>> streamBoardAds({
    BoardAdType? type,
    String? fromCity,
    String? toCity,
  }) {
    if (!_hasFirestoreRuntime) {
      return Stream<List<BoardAdModel>>.value(const []);
    }

    return Stream<List<BoardAdModel>>.multi((subscriber) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? primarySub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? fallbackSub;

      void emit(QuerySnapshot<Map<String, dynamic>> snap) {
        final ads = snap.docs
            .map(
              (doc) => BoardAdModel.fromJson(
                normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
              ),
            )
            .where((ad) {
          if (!ad.isOpenForOffers || ad.isExpiredAt()) return false;
          if (type != null && type != BoardAdType.all && ad.type != type) {
            return false;
          }
          if (fromCity != null &&
              fromCity.trim().isNotEmpty &&
              !ad.fromCity.contains(fromCity.trim())) {
            return false;
          }
          if (toCity != null &&
              toCity.trim().isNotEmpty &&
              !ad.toCity.contains(toCity.trim())) {
            return false;
          }
          return true;
        }).toList();
        if (!subscriber.isClosed) {
          subscriber.add(List<BoardAdModel>.unmodifiable(ads));
        }
      }

      void startUnorderedFallback() {
        if (fallbackSub != null) return;
        fallbackSub = _firestore
            .collection(FirestoreCollections.boardAds)
            .where('status', isEqualTo: BoardAdStatus.active.name)
            .limit(60)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                _logError('streamBoardAds.fallback', err);
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      }

      try {
        primarySub = _firestore
            .collection(FirestoreCollections.boardAds)
            .where('status', isEqualTo: BoardAdStatus.active.name)
            .orderBy('createdAt', descending: true)
            .limit(60)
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
                _logError('streamBoardAds', err);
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

  @override
  Stream<List<BoardAdModel>> streamMyAds(String authorId) {
    final cleanUid = authorId.trim();
    if (cleanUid.isEmpty || !_hasFirestoreRuntime) {
      return Stream<List<BoardAdModel>>.value(const []);
    }

    return Stream<List<BoardAdModel>>.multi((subscriber) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? primarySub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? fallbackSub;

      void emit(QuerySnapshot<Map<String, dynamic>> snap) {
        final ads = snap.docs
            .map(
              (doc) => BoardAdModel.fromJson(
                normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
              ).applyExpiry(),
            )
            .toList();
        if (!subscriber.isClosed) {
          subscriber.add(List<BoardAdModel>.unmodifiable(ads));
        }
      }

      void startUnorderedFallback() {
        if (fallbackSub != null) return;
        fallbackSub = _firestore
            .collection(FirestoreCollections.boardAds)
            .where('authorId', isEqualTo: cleanUid)
            .limit(40)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                _logError('streamMyAds.fallback($cleanUid)', err);
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      }

      try {
        primarySub = _firestore
            .collection(FirestoreCollections.boardAds)
            .where('authorId', isEqualTo: cleanUid)
            .orderBy('createdAt', descending: true)
            .limit(40)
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
                _logError('streamMyAds($cleanUid)', err);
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

  @override
  Stream<List<BoardAdModel>> streamMySentOffers(String driverId) {
    final cleanUid = driverId.trim();
    if (cleanUid.isEmpty || !_hasFirestoreRuntime) {
      return Stream<List<BoardAdModel>>.value(const []);
    }

    return Stream<List<BoardAdModel>>.multi((subscriber) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sub;
      final parentSubs =
          <String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>{};
      var bestOffersByAdId = <String, BoardOfferModel>{};
      final parentAdsById = <String, BoardAdModel?>{};
      final resolvedParentIds = <String>{};

      void emitComposed() {
        if (subscriber.isClosed) return;
        final list = <BoardAdModel>[];
        for (final entry in bestOffersByAdId.entries) {
          final parsed = parentAdsById[entry.key];
          if (parsed == null) continue;
          list.add(
            _composeSentOfferAd(
              offer: entry.value,
              parsed: parsed,
              viewerUid: cleanUid,
            ),
          );
        }
        subscriber.add(List<BoardAdModel>.unmodifiable(list));
      }

      void syncParentListeners(Map<String, BoardOfferModel> nextBest) {
        bestOffersByAdId = nextBest;
        final activeAdIds = nextBest.keys.toSet();

        final staleIds =
            parentSubs.keys.where((id) => !activeAdIds.contains(id)).toList();
        for (final staleId in staleIds) {
          unawaited(parentSubs.remove(staleId)?.cancel());
          parentAdsById.remove(staleId);
          resolvedParentIds.remove(staleId);
        }

        if (activeAdIds.isEmpty) {
          emitComposed();
          return;
        }

        var attachedNew = false;
        for (final adId in activeAdIds) {
          if (parentSubs.containsKey(adId)) continue;
          attachedNew = true;
          parentSubs[adId] = _firestore
              .collection(FirestoreCollections.boardAds)
              .doc(adId)
              .snapshots()
              .listen(
            (docSnap) {
              resolvedParentIds.add(adId);
              if (docSnap.exists && docSnap.data() != null) {
                parentAdsById[adId] = BoardAdModel.fromJson(
                  normalizeFirestoreDocument(
                    docSnap.data()!,
                    fallbackId: docSnap.id,
                  ),
                );
              } else {
                parentAdsById[adId] = null;
              }
              emitComposed();
            },
            onError: (Object err) {
              resolvedParentIds.add(adId);
              if (kDebugMode) {
                debugPrint(
                  '[FirebaseBoardRepository] parent ad stream ($adId) error: $err',
                );
              }
            },
          );
        }

        if (!attachedNew || resolvedParentIds.isNotEmpty) {
          emitComposed();
        }
      }

      try {
        sub = _firestore
            .collectionGroup(FirestoreCollections.boardOffers)
            .where('driverId', isEqualTo: cleanUid)
            .limit(40)
            .snapshots()
            .listen(
              (snap) {
                final offers = snap.docs
                    .map(
                      (doc) => BoardOfferModel.fromJson(
                        normalizeFirestoreDocument(
                          doc.data(),
                          fallbackId: doc.id,
                        ),
                      ),
                    )
                    .where((o) =>
                        o.status != 'withdrawn' && o.adId.trim().isNotEmpty)
                    .toList()
                  ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

                syncParentListeners(_selectBestOffersByAdId(offers));
              },
              onError: (Object err, StackTrace st) {
                _logError('streamMySentOffers($cleanUid)', err);
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      } catch (err, st) {
        _logError('streamMySentOffers($cleanUid)', err);
        if (!subscriber.isClosed) subscriber.addError(err, st);
      }

      subscriber.onCancel = () async {
        await sub?.cancel();
        final subs = parentSubs.values.toList(growable: false);
        parentSubs.clear();
        for (final pSub in subs) {
          await pSub.cancel();
        }
      };
    });
  }

  @override
  Future<bool> deleteAd(String adId) async {
    _lastError = null;
    try {
      // Reject pending subcollection offers BEFORE deleting the parent doc
      // so offerers' `نشاطي` clears cleanly and authorId rule checks still pass.
      await _rejectPendingOffersForAd(adId);
      await _firestore
          .collection(FirestoreCollections.boardAds)
          .doc(adId)
          .delete();
      return true;
    } catch (e) {
      _logError('deleteAd($adId)', e);
      return false;
    }
  }
}
