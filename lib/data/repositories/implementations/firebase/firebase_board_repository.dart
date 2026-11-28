import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../models/board_ad_model.dart';
import '../../../services/firebase_firestore_service.dart';
import '../../contracts/i_board_repository.dart';
import '../../firebase_notification_writer.dart';

class FirebaseBoardRepository implements IBoardRepository {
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
    final cleanNote = (note != null && note.trim().isNotEmpty)
        ? (note.trim().length > 500 ? note.trim().substring(0, 500) : note.trim())
        : null;
    final clampedPrice = offerPrice.clamp(1, 50000);
    final cleanTimeText =
        timeText.trim().isNotEmpty ? timeText.trim() : 'Flexible';

    final offerRef = _firestore
        .collection(FirestoreCollections.boardAds)
        .doc(cleanAdId)
        .collection(FirestoreCollections.boardOffers)
        .doc();

    final offerData = <String, dynamic>{
      'id': offerRef.id,
      'adId': cleanAdId,
      'driverId': resolvedDriverId,
      'driverName': resolvedDriverName,
      'offerPrice': clampedPrice,
      'timeText': cleanTimeText,
      'status': 'pending',
      if (cleanNote != null) 'notes': cleanNote,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      await offerRef.set(offerData);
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
          body: 'قدّم $resolvedDriverName عرضاً بقيمة $clampedPrice ر.ق$noteSuffixAr',
          bodyAr: 'قدّم $resolvedDriverName عرضاً بقيمة $clampedPrice ر.ق$noteSuffixAr',
          bodyEn: '$resolvedDriverName offered $clampedPrice QAR$noteSuffixEn',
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
    if (cleanAdId.isEmpty) {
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
    int? offerPrice;
    try {
      final offerSnap = await offerRef.get();
      final offerData = offerSnap.data();
      if (offerData != null) {
        if (resolvedOffererId.isEmpty) {
          resolvedOffererId = offerData['driverId']?.toString().trim() ?? '';
        }
        offerPrice = (offerData['offerPrice'] as num?)?.toInt();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseBoardRepository] Offer prefetch warning ($cleanOfferId): $e',
        );
      }
    }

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
        await _firestore
            .collection(FirestoreCollections.boardAds)
            .doc(cleanAdId)
            .update({
          'status': BoardAdStatus.completed.name,
          if (offerPrice != null && offerPrice >= 0) 'myOfferPrice': offerPrice,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      _logError('respondToOffer($cleanAdId/$cleanOfferId -> $cleanStatus)', e);
      return false;
    }

    if (resolvedOffererId.isNotEmpty) {
      final user = _currentUser;
      final actorName = (responderName != null && responderName.trim().length >= 2)
          ? responderName.trim()
          : (user?.displayName?.trim().isNotEmpty == true
              ? user!.displayName!.trim()
              : 'صاحب الإعلان');
      final titleContext = (adTitle != null && adTitle.trim().isNotEmpty)
          ? adTitle.trim()
          : cleanAdId;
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
            ),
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

      final results = <BoardAdModel>[];
      final seenAdIds = <String>{};
      for (final offerDoc in offersSnap.docs) {
        final offerData = offerDoc.data();
        final offerStatus = offerData['status']?.toString() ?? '';
        if (offerStatus == 'withdrawn') continue;
        final adId = offerData['adId']?.toString().trim() ?? '';
        if (adId.isEmpty || !seenAdIds.add(adId)) continue;

        final adSnap = await _firestore
            .collection(FirestoreCollections.boardAds)
            .doc(adId)
            .get();
        if (adSnap.exists && adSnap.data() != null) {
          final parsed = BoardAdModel.fromJson(
            normalizeFirestoreDocument(adSnap.data()!, fallbackId: adSnap.id),
          );
          final offerPrice = (offerData['offerPrice'] as num?)?.toInt();
          results.add(
            parsed.copyWith(
              status: offerStatus == 'accepted'
                  ? BoardAdStatus.completed
                  : BoardAdStatus.offerSent,
              myOfferPrice: offerPrice ?? parsed.myOfferPrice,
            ),
          );
        }
      }
      return results;
    } catch (e) {
      _logError('getMySentOffers', e);
      return const [];
    }
  }

  @override
  Future<bool> deleteAd(String adId) async {
    _lastError = null;
    try {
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
