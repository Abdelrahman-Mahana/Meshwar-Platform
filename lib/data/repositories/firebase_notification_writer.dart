import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../services/firebase_firestore_service.dart';

/// Unified real-time cross-account notification writer for Firestore `notifications`.
///
/// Writes schema-validated owner-scoped notification documents so counterparty
/// accounts receive live `.snapshots()` alerts across Board Offers, Chat,
/// Rides/Bookings, Parcels, and Worksite Supply without requiring Blaze Cloud Functions.
class FirebaseNotificationWriter {
  FirebaseNotificationWriter._();

  static String _clamp(String value, int maxLength) {
    final trimmed = value.trim();
    if (trimmed.length <= maxLength) return trimmed;
    return trimmed.substring(0, maxLength);
  }

  static String? _cleanOptional(String? value, int maxLength) {
    if (value == null) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    return trimmed.length <= maxLength ? trimmed : trimmed.substring(0, maxLength);
  }

  static String? _resolveCurrentUid(fb_auth.FirebaseAuth? auth) {
    try {
      if (auth != null) {
        final uid = auth.currentUser?.uid.trim();
        return (uid != null && uid.isNotEmpty) ? uid : null;
      }
      if (Firebase.apps.isEmpty) return null;
      final uid = fb_auth.FirebaseAuth.instance.currentUser?.uid.trim();
      return (uid != null && uid.isNotEmpty) ? uid : null;
    } catch (_) {
      return null;
    }
  }

  static String? _resolveCurrentDisplayName(fb_auth.FirebaseAuth? auth) {
    try {
      final user = auth != null
          ? auth.currentUser
          : (Firebase.apps.isNotEmpty
              ? fb_auth.FirebaseAuth.instance.currentUser
              : null);
      final name = user?.displayName?.trim();
      return (name != null && name.length >= 2) ? name : null;
    } catch (_) {
      return null;
    }
  }

  /// Writes a validated notification document to `notifications/{id}`.
  ///
  /// - Blocks self-notifications by default (`recipientId == senderId`), unless
  ///   [allowSelf] is explicitly `true` (e.g. for `ride_reminder`).
  /// - Clamps `body` / `bodyAr` / `bodyEn` to `<= 900` chars and guarantees
  ///   non-empty `title` & `body` (`>= 1` char).
  /// - Omits null/empty optional target IDs to stay strictly schema-compliant.
  /// - Logs failures via `debugPrint` in debug mode without crashing primary UX.
  ///
  /// Returns the created notification document ID on success, or `null` if skipped/failed.
  static Future<String?> send({
    required String recipientId,
    required String type,
    required String category,
    required String title,
    required String body,
    String? titleAr,
    String? titleEn,
    String? bodyAr,
    String? bodyEn,
    String? senderId,
    String? senderName,
    String? adId,
    String? offerId,
    String? conversationId,
    String? rideId,
    String? bookingId,
    String? parcelId,
    String? requestId,
    String? targetRoute,
    Map<String, dynamic>? data,
    bool allowSelf = false,
    FirebaseFirestore? firestore,
    fb_auth.FirebaseAuth? auth,
  }) async {
    final cleanRecipient = recipientId.trim();
    final resolvedSenderId =
        _cleanOptional(senderId, 128) ?? _resolveCurrentUid(auth) ?? '';

    if (cleanRecipient.isEmpty ||
        resolvedSenderId.isEmpty ||
        (!allowSelf && cleanRecipient == resolvedSenderId) ||
        cleanRecipient.startsWith('peer_')) {
      return null;
    }

    if (firestore == null) {
      try {
        if (Firebase.apps.isEmpty) return null;
      } catch (_) {
        return null;
      }
    }

    final db = firestore ?? FirebaseFirestore.instance;
    final cleanTitle = _clamp(title, 200);
    final rawBody = _clamp(body, 900);
    final cleanBody = rawBody.isNotEmpty
        ? rawBody
        : (_cleanOptional(bodyAr, 900) ??
            _cleanOptional(bodyEn, 900) ??
            cleanTitle);
    if (cleanTitle.isEmpty || cleanBody.isEmpty) return null;

    final cleanTitleAr = _cleanOptional(titleAr, 200) ?? cleanTitle;
    final cleanTitleEn = _cleanOptional(titleEn, 200) ?? cleanTitle;
    final cleanBodyAr = _cleanOptional(bodyAr, 900) ?? cleanBody;
    final cleanBodyEn = _cleanOptional(bodyEn, 900) ?? cleanBody;
    final cleanType = _clamp(type.isEmpty ? 'status_update' : type, 60);
    final cleanCategory = _clamp(category.isEmpty ? 'general' : category, 60);
    final cleanSenderName =
        _cleanOptional(senderName, 100) ?? _resolveCurrentDisplayName(auth);

    final cleanAdId = _cleanOptional(adId, 128);
    final cleanOfferId = _cleanOptional(offerId, 128);
    final cleanConversationId = _cleanOptional(conversationId, 128);
    final cleanRideId = _cleanOptional(rideId, 128);
    final cleanBookingId = _cleanOptional(bookingId, 128);
    final cleanParcelId = _cleanOptional(parcelId, 128);
    final cleanRequestId = _cleanOptional(requestId, 128);
    final cleanTargetRoute = _cleanOptional(targetRoute, 500);

    try {
      final docRef = db.collection(FirestoreCollections.notifications).doc();
      final payload = <String, dynamic>{
        'id': docRef.id,
        'userId': _clamp(cleanRecipient, 128),
        'senderId': resolvedSenderId,
        if (cleanSenderName != null) 'senderName': cleanSenderName,
        'type': cleanType,
        'category': cleanCategory,
        'title': cleanTitle,
        'titleAr': cleanTitleAr,
        'titleEn': cleanTitleEn,
        'body': cleanBody,
        'bodyAr': cleanBodyAr,
        'bodyEn': cleanBodyEn,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        if (cleanAdId != null) 'adId': cleanAdId,
        if (cleanOfferId != null) 'offerId': cleanOfferId,
        if (cleanConversationId != null) 'conversationId': cleanConversationId,
        if (cleanRideId != null) 'rideId': cleanRideId,
        if (cleanBookingId != null) 'bookingId': cleanBookingId,
        if (cleanParcelId != null) 'parcelId': cleanParcelId,
        if (cleanRequestId != null) 'requestId': cleanRequestId,
        if (cleanTargetRoute != null) 'targetRoute': cleanTargetRoute,
        if (data != null && data.isNotEmpty) 'data': data,
      };

      await docRef.set(payload);
      return docRef.id;
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseNotificationWriter] Failed to send $cleanType ($cleanCategory) '
          'to $cleanRecipient: $e\n$st',
        );
      }
      return null;
    }
  }
}
