import 'dart:math';

import '../../core/utils/ksa_city_normalizer.dart';

enum ParcelSize {
  envelope, // ظرف
  small,    // صغير
  medium,   // متوسط
  large,    // كبير
}

enum ParcelStatusStep {
  requested,  // تم إرسال الطلب
  accepted,   // وافق المسافر
  handedOver, // استلام الطرد بكود الاستلام
  inTransit,  // في الطريق
  delivered,  // تم التسليم بكود التسليم
}

class ParcelModel {
  final String id;
  final String? senderId;
  final String? senderName;
  final String? senderPhone;
  final String? driverId;
  final String driverName;
  final String? receiverId;
  final String route;
  final String? fromCity;
  final String? toCity;
  final String? stopoverCity;
  final String description;
  final ParcelSize size;
  final double weightKg;
  final int estimatedValue;
  final String receiverName;
  final String receiverPhone;
  final int fee;
  final String pickupOtp;
  final String? deliveryOtp;
  final ParcelStatusStep status;
  final bool isCancelled;
  final bool isDisputed;
  final String rawStatus;
  final bool declinedByCarrier;
  final String? declineReason;

  /// Server-side creation time (read-only; never emitted by [toJson]).
  final DateTime? createdAt;

  /// Explicit expiry for unassigned `requested` parcels. `null` => never
  /// auto-expires (relative/legacy fixtures).
  final DateTime? expiresAt;

  /// Optional ride this parcel was requested against.
  final String? rideId;

  /// Privacy-safe public tracking token used for guest web tracking (`/track/?t=...`).
  final String? trackingToken;

  static const String _tokenAlphabet =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

  /// Generates a cryptographically random URL-safe alphanumeric tracking token
  /// (24 chars by default, matching `trackingToken.size() >= 16 && <= 64`).
  static String generateTrackingToken({int length = 24}) {
    final rng = Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write(_tokenAlphabet[rng.nextInt(_tokenAlphabet.length)]);
    }
    return buffer.toString();
  }

  const ParcelModel({
    required this.id,
    this.senderId,
    this.senderName,
    this.senderPhone,
    this.driverId,
    this.driverName = '',
    this.receiverId,
    required this.route,
    this.fromCity,
    this.toCity,
    this.stopoverCity,
    required this.description,
    required this.size,
    required this.weightKg,
    required this.estimatedValue,
    required this.receiverName,
    required this.receiverPhone,
    required this.fee,
    required this.pickupOtp,
    this.deliveryOtp,
    this.status = ParcelStatusStep.requested,
    this.isCancelled = false,
    this.isDisputed = false,
    this.rawStatus = '',
    this.declinedByCarrier = false,
    this.declineReason,
    this.createdAt,
    this.expiresAt,
    this.rideId,
    this.trackingToken,
  });

  /// Expired only while still an unassigned, un-cancelled, non-disputed
  /// `requested` parcel whose [expiresAt] (or `createdAt + 72h` fallback on
  /// persisted docs) is strictly in the past.
  bool isExpiredAt([DateTime? now]) {
    if (status != ParcelStatusStep.requested ||
        isCancelled ||
        isDisputed ||
        declinedByCarrier) {
      return false;
    }
    final ref = now ?? DateTime.now();
    if (expiresAt != null) {
      return expiresAt!.isBefore(ref);
    }
    if (createdAt != null && createdAt!.millisecondsSinceEpoch > 0) {
      return createdAt!.add(const Duration(hours: 72)).isBefore(ref);
    }
    return false;
  }

  bool get hasAssignedTraveler =>
      driverName.trim().isNotEmpty &&
      status.index >= ParcelStatusStep.accepted.index &&
      !isCancelled;

  bool get hasRequestedTraveler =>
      (driverId != null && driverId!.trim().isNotEmpty) ||
      driverName.trim().isNotEmpty;

  String get effectiveStatus {
    if (isCancelled) return 'cancelled';
    if (isDisputed) return 'disputed';
    final clean = rawStatus.trim();
    if (clean.isNotEmpty) return clean;
    return status.name;
  }

  String get sizeName => sizeLabel(true);

  String sizeLabel(bool isAr) {
    switch (size) {
      case ParcelSize.envelope:
        return isAr ? 'ظرف' : 'Envelope';
      case ParcelSize.small:
        return isAr ? 'صغير' : 'Small';
      case ParcelSize.medium:
        return isAr ? 'متوسط' : 'Medium';
      case ParcelSize.large:
        return isAr ? 'كبير' : 'Large';
    }
  }

  /// The same parcel back in the open pool: no carrier, no trip, waiting to be
  /// matched again. Used when the trip it was booked on is cancelled.
  ParcelModel releasedToPool() => ParcelModel(
        id: id,
        senderId: senderId,
        senderName: senderName,
        senderPhone: senderPhone,
        driverId: null,
        driverName: '',
        receiverId: receiverId,
        route: route,
        fromCity: fromCity,
        toCity: toCity,
        stopoverCity: stopoverCity,
        description: description,
        size: size,
        weightKg: weightKg,
        estimatedValue: estimatedValue,
        receiverName: receiverName,
        receiverPhone: receiverPhone,
        fee: fee,
        pickupOtp: pickupOtp,
        deliveryOtp: deliveryOtp,
        status: ParcelStatusStep.requested,
        isCancelled: false,
        isDisputed: isDisputed,
        rawStatus: 'open',
        declinedByCarrier: false,
        createdAt: createdAt,
        expiresAt: null,
        rideId: null,
        trackingToken: trackingToken,
      );

  ParcelModel copyWith({
    String? id,
    String? senderId,
    String? senderName,
    String? senderPhone,
    String? driverId,
    String? driverName,
    String? receiverId,
    String? route,
    String? fromCity,
    String? toCity,
    String? stopoverCity,
    String? description,
    ParcelSize? size,
    double? weightKg,
    int? estimatedValue,
    String? receiverName,
    String? receiverPhone,
    int? fee,
    String? pickupOtp,
    String? deliveryOtp,
    ParcelStatusStep? status,
    bool? isCancelled,
    bool? isDisputed,
    String? rawStatus,
    bool? declinedByCarrier,
    String? declineReason,
    DateTime? createdAt,
    DateTime? expiresAt,
    String? rideId,
    String? trackingToken,
  }) {
    final resolvedCancelled = isCancelled ?? this.isCancelled;
    final resolvedDisputed = isDisputed ?? this.isDisputed;
    final resolvedStatus = status ?? this.status;
    final resolvedRawStatus = rawStatus ??
        (isCancelled == true
            ? 'cancelled'
            : (isDisputed == true
                ? 'disputed'
                : (status != null ? status.name : this.rawStatus)));
    return ParcelModel(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      senderPhone: senderPhone ?? this.senderPhone,
      driverId: driverId ?? this.driverId,
      driverName: driverName ?? this.driverName,
      receiverId: receiverId ?? this.receiverId,
      route: route ?? this.route,
      fromCity: fromCity ?? this.fromCity,
      toCity: toCity ?? this.toCity,
      stopoverCity: stopoverCity ?? this.stopoverCity,
      description: description ?? this.description,
      size: size ?? this.size,
      weightKg: weightKg ?? this.weightKg,
      estimatedValue: estimatedValue ?? this.estimatedValue,
      receiverName: receiverName ?? this.receiverName,
      receiverPhone: receiverPhone ?? this.receiverPhone,
      fee: fee ?? this.fee,
      pickupOtp: pickupOtp ?? this.pickupOtp,
      deliveryOtp: deliveryOtp ?? this.deliveryOtp,
      status: resolvedStatus,
      isCancelled: resolvedCancelled,
      isDisputed: resolvedDisputed,
      rawStatus: resolvedRawStatus,
      declinedByCarrier: declinedByCarrier ?? this.declinedByCarrier,
      declineReason: declineReason ?? this.declineReason,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      rideId: rideId ?? this.rideId,
      trackingToken: trackingToken ?? this.trackingToken,
    );
  }

  static DateTime? _parseNullableDateTime(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw.toUtc();
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim())?.toUtc();
    }
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
    }
    try {
      final dynamic converted = (raw as dynamic).toDate();
      if (converted is DateTime) return converted.toUtc();
    } catch (_) {}
    return null;
  }

  static String _normalizePhone(String raw) {
    final compact = raw.replaceAll(' ', '').trim();
    if (RegExp(r'^(?:(?:\+?966|0)?5[0-9]{8}|(?:\+?974)?[3567][0-9]{7})$').hasMatch(compact)) {
      return compact;
    }
    final trimmed = raw.trim();
    if (trimmed.length >= 10 && trimmed.length <= 20) {
      return trimmed;
    }
    if (compact.length >= 10 && compact.length <= 20) {
      return compact;
    }
    return '55112233';
  }

  static String _normalizeOtp(String raw, {String fallback = '4821'}) {
    final trimmed = raw.trim();
    if (trimmed.length >= 4 && trimmed.length <= 8) return trimmed;
    final compact = trimmed.replaceAll(' ', '');
    if (compact.length >= 4 && compact.length <= 8) return compact;
    return fallback;
  }

  /// Strictly emits only fields whitelisted by `isValidParcel` in `firestore.rules`.
  Map<String, dynamic> toJson() {
    final resolvedSenderId = (senderId != null && senderId!.trim().isNotEmpty)
        ? senderId!.trim()
        : 'usr_sender_01';
    final cleanDriverName = driverName.trim();
    final cleanDriverId = driverId?.trim();
    final cleanSenderName = senderName?.trim();
    final cleanSenderPhone = senderPhone?.trim();
    final cleanReceiverId = receiverId?.trim();
    final cleanFrom = fromCity?.trim();
    final cleanTo = toCity?.trim();
    final cleanDeliveryOtp = deliveryOtp?.trim();
    final cleanDeclineReason = declineReason?.trim();
    final cleanRideId = rideId?.trim();
    final cleanTrackingToken = trackingToken?.trim();

    return {
      'id': id,
      'senderId': resolvedSenderId,
      if (cleanSenderName != null && cleanSenderName.length >= 2)
        'senderName': cleanSenderName,
      if (cleanSenderPhone != null && cleanSenderPhone.isNotEmpty)
        'senderPhone': _normalizePhone(cleanSenderPhone),
      if (cleanDriverId != null && cleanDriverId.isNotEmpty)
        'driverId': cleanDriverId,
      if (cleanDriverName.length >= 2) 'driverName': cleanDriverName,
      if (cleanReceiverId != null && cleanReceiverId.isNotEmpty)
        'receiverId': cleanReceiverId,
      'receiverName': receiverName.trim().length >= 2
          ? receiverName.trim()
          : 'Recipient',
      'receiverPhone': _normalizePhone(receiverPhone),
      'route': route.trim().isNotEmpty ? route.trim() : 'Route Parcel',
      if (cleanFrom != null && cleanFrom.isNotEmpty) 'fromCity': cleanFrom,
      if (cleanTo != null && cleanTo.isNotEmpty) 'toCity': cleanTo,
      'description': description.trim().isNotEmpty
          ? description.trim()
          : 'Sealed parcel',
      'size': size.name,
      'weightKg': weightKg.clamp(0.1, 50.0),
      'estimatedValue': estimatedValue.clamp(0, 100000),
      'fee': fee.clamp(0, 10000),
      'pickupOtp': _normalizeOtp(pickupOtp),
      if (cleanDeliveryOtp != null &&
          cleanDeliveryOtp.length >= 4 &&
          cleanDeliveryOtp.length <= 8)
        'deliveryOtp': cleanDeliveryOtp,
      if (expiresAt != null) 'expiresAt': expiresAt!.toUtc().toIso8601String(),
      if (cleanRideId != null && cleanRideId.isNotEmpty) 'rideId': cleanRideId,
      if (cleanTrackingToken != null && cleanTrackingToken.isNotEmpty)
        'trackingToken': cleanTrackingToken,
      if (declinedByCarrier) 'declinedByCarrier': true,
      if (cleanDeclineReason != null && cleanDeclineReason.isNotEmpty)
        'declineReason': cleanDeclineReason.length > 500
            ? cleanDeclineReason.substring(0, 500)
            : cleanDeclineReason,
      'status': isCancelled
          ? 'cancelled'
          : (isDisputed
              ? 'disputed'
              : (const {
                  'requested',
                  'pending',
                  'accepted',
                  'handedOver',
                  'inTransit',
                  'delivered',
                  'cancelled',
                  'disputed',
                }.contains(rawStatus.trim())
                  ? rawStatus.trim()
                  : status.name)),
    };
  }

  factory ParcelModel.fromJson(Map<String, dynamic> json) {
    final rawStatusStr = (json['status'] ?? 'requested').toString().trim();
    final isCancelled = rawStatusStr == 'cancelled';
    final isDisputed = rawStatusStr == 'disputed';
    return ParcelModel(
      id: (json['id'] ?? '').toString(),
      senderId: json['senderId']?.toString(),
      senderName: json['senderName']?.toString(),
      senderPhone: json['senderPhone']?.toString(),
      driverId: json['driverId']?.toString(),
      driverName: (json['driverName'] ?? '').toString(),
      receiverId: json['receiverId']?.toString(),
      route: KsaCityNormalizer.normalizeRoute((json['route'] ?? '').toString()),
      fromCity: KsaCityNormalizer.normalizeNullableCity(json['fromCity']?.toString()),
      toCity: KsaCityNormalizer.normalizeNullableCity(json['toCity']?.toString()),
      stopoverCity: KsaCityNormalizer.normalizeNullableCity(json['stopoverCity']?.toString()),
      description: (json['description'] ?? '').toString(),
      size: ParcelSize.values.firstWhere(
        (e) => e.name == json['size'],
        orElse: () => ParcelSize.medium,
      ),
      weightKg: (json['weightKg'] as num?)?.toDouble() ?? 1.0,
      estimatedValue: (json['estimatedValue'] as num?)?.toInt() ?? 100,
      receiverName: (json['receiverName'] ?? '').toString(),
      receiverPhone: (json['receiverPhone'] ?? '').toString(),
      fee: (json['fee'] as num?)?.toInt() ?? 25,
      pickupOtp: (json['pickupOtp'] ?? '4821').toString(),
      deliveryOtp: json['deliveryOtp']?.toString(),
      status: ParcelStatusStep.values.firstWhere(
        (e) => e.name == rawStatusStr,
        orElse: () => ParcelStatusStep.requested,
      ),
      isCancelled: isCancelled,
      isDisputed: isDisputed,
      rawStatus: rawStatusStr,
      declinedByCarrier: json['declinedByCarrier'] == true,
      declineReason: json['declineReason']?.toString(),
      createdAt: _parseNullableDateTime(json['createdAt']),
      expiresAt: _parseNullableDateTime(json['expiresAt']),
      rideId: (json['rideId']?.toString().trim().isNotEmpty ?? false)
          ? json['rideId'].toString().trim()
          : null,
      trackingToken:
          (json['trackingToken']?.toString().trim().isNotEmpty ?? false)
              ? json['trackingToken'].toString().trim()
              : null,
    );
  }
}
