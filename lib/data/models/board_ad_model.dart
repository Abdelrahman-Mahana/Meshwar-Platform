import '../../core/utils/ksa_city_normalizer.dart';

enum BoardAdType {
  all,
  rideOffer,     // عرض مقاعد ورحلة مشتركة
  rideRequest,   // طلب مقعد على مسار
  localTrip,     // مشاوير يومية ومحلية
  errandService, // مهام واستلام مستندات
  goodsDelivery, // توريد مستلزمات ومواقع
  parcelRequest, // شحن طرد أو أمانة على الطريق
}

enum BoardAdStatus {
  active,
  offerSent,

  /// An offer was accepted: both author & offerer keep the deal in "Active"
  /// until [completed] (or cancelled). Never listed in public feeds.
  matched,
  completed,
  expired,
  cancelled,
}

class BoardAdModel {
  final String id;
  final String? authorId;
  final BoardAdType type;
  final String authorName;
  final bool isVerified;
  final int tripCount;
  final String postedAgo;
  final String fromCity;
  final String toCity;
  final String? stopoverCity;
  final String timeText;
  final String description;
  final int priceOrBudget;
  final String? notes;
  final bool isLadiesOnly;
  final BoardAdStatus status;
  final int? myOfferPrice;
  final String? myOfferStatus;
  final String? myOfferId;
  final String? serviceSubTagAr;
  final String? serviceSubTagEn;
  final bool hasEscrowProtection;
  final bool requiresReceiptProof;
  final int? estimatedItemCost;
  final bool isProviderOffer;
  final String? maxParcelSize;
  final int? seatsNeeded;

  /// Explicit expiry. `null` => falls back to explicit calendar date or
  /// [createdAt] TTL on persisted docs; mock fixtures without either never expire.
  final DateTime? expiresAt;

  /// Server-side creation time (read-only; never emitted by [toJson]).
  final DateTime? createdAt;
  final String? linkedRideId;
  final String? linkedParcelId;
  final String? acceptedOfferId;
  final String? acceptedOffererId;
  final String? acceptedOffererName;

  const BoardAdModel({
    required this.id,
    this.authorId,
    required this.type,
    required this.authorName,
    this.isVerified = false,
    this.tripCount = 6,
    required this.postedAgo,
    required this.fromCity,
    required this.toCity,
    this.stopoverCity,
    required this.timeText,
    required this.description,
    required this.priceOrBudget,
    this.notes,
    this.isLadiesOnly = false,
    this.status = BoardAdStatus.active,
    this.myOfferPrice,
    this.myOfferStatus,
    this.myOfferId,
    this.serviceSubTagAr,
    this.serviceSubTagEn,
    this.hasEscrowProtection = true,
    this.requiresReceiptProof = false,
    this.estimatedItemCost,
    this.isProviderOffer = false,
    this.maxParcelSize,
    this.seatsNeeded,
    this.expiresAt,
    this.createdAt,
    this.linkedRideId,
    this.linkedParcelId,
    this.acceptedOfferId,
    this.acceptedOffererId,
    this.acceptedOffererName,
  });

  String get timeAgo => postedAgo;
  double get authorRating => 4.9;
  String get route => '$fromCity ← $toCity';
  int get suggestedPrice => priceOrBudget;
  bool get isOfferCard => isProviderOffer || type == BoardAdType.rideOffer;

  /// Publicly listable states (`active` / `offerSent`).
  bool get isOpenForOffers =>
      status == BoardAdStatus.active || status == BoardAdStatus.offerSent;

  static DateTime? _parseExplicitCalendarEndOfDay(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return null;
    int? year;
    int? month;
    int? day;
    final ymd = RegExp(r'(\d{4})[-/](\d{1,2})[-/](\d{1,2})').firstMatch(cleaned);
    if (ymd != null) {
      year = int.tryParse(ymd.group(1)!);
      month = int.tryParse(ymd.group(2)!);
      day = int.tryParse(ymd.group(3)!);
    } else {
      final dmy =
          RegExp(r'(\d{1,2})[-/](\d{1,2})[-/](\d{4})').firstMatch(cleaned);
      if (dmy != null) {
        day = int.tryParse(dmy.group(1)!);
        month = int.tryParse(dmy.group(2)!);
        year = int.tryParse(dmy.group(3)!);
      }
    }
    if (year == null ||
        month == null ||
        day == null ||
        month < 1 ||
        month > 12 ||
        day < 1 ||
        day > 31) {
      return null;
    }
    return DateTime(year, month, day, 23, 59, 59);
  }

  /// Resolves the effective expiry timestamp:
  /// 1. Explicit [expiresAt] if present.
  /// 2. Explicit 4-digit calendar date in [timeText] -> end of that day local.
  /// 3. ONLY when [createdAt] is present and > epoch 0 (real persisted docs),
  ///    anchors relative labels (`اليوم`, `غداً`) or +48h fallback to
  ///    `createdAt.toLocal()`.
  DateTime? get effectiveExpiresAt {
    if (expiresAt != null) return expiresAt;
    final explicit = _parseExplicitCalendarEndOfDay(timeText);
    if (explicit != null) return explicit;

    final created = createdAt;
    if (created == null || created.millisecondsSinceEpoch <= 0) {
      return null;
    }
    final base = created.toLocal();
    final lower = timeText.toLowerCase();
    if (lower.contains('غداً') ||
        lower.contains('غدا') ||
        lower.contains('tomorrow')) {
      return DateTime(base.year, base.month, base.day + 1, 23, 59, 59);
    }
    if (lower.contains('اليوم') || lower.contains('today')) {
      return DateTime(base.year, base.month, base.day, 23, 59, 59);
    }
    return base.add(const Duration(hours: 48));
  }

  /// Expired when open (`active` / `offerSent`) and [effectiveExpiresAt] is
  /// strictly in the past.
  bool isExpiredAt([DateTime? now]) {
    if (status != BoardAdStatus.active && status != BoardAdStatus.offerSent) {
      return false;
    }
    final eff = effectiveExpiresAt;
    return eff != null && eff.isBefore(now ?? DateTime.now());
  }

  /// Returns this ad flagged as [BoardAdStatus.expired] when [isExpiredAt],
  /// otherwise `this` (used for author/offerer history lists).
  BoardAdModel applyExpiry([DateTime? now]) =>
      isExpiredAt(now) ? copyWith(status: BoardAdStatus.expired) : this;

  /// Returns `true` strictly when [uid] matches this ad's persisted `authorId`.
  bool isOwnedBy(String? uid) {
    final cleanUid = uid?.trim();
    final cleanAuthor = authorId?.trim();
    return cleanUid != null &&
        cleanUid.isNotEmpty &&
        cleanAuthor != null &&
        cleanAuthor.isNotEmpty &&
        cleanAuthor == cleanUid;
  }

  String displaySubTag(bool isAr) {
    final tag = isAr ? serviceSubTagAr : serviceSubTagEn;
    if (tag != null && tag.trim().isNotEmpty) return tag;
    return typeTitle(isAr);
  }

  String typeTitle(bool isAr) {
    switch (type) {
      case BoardAdType.rideOffer:
        return isAr ? 'مقاعد ورحلة مشتركة' : 'Shared Seats';
      case BoardAdType.rideRequest:
        return isAr ? 'طلب مقعد على مسار' : 'Seat Request';
      case BoardAdType.localTrip:
        return isAr ? 'مشاوير يومية ومحلية' : 'Daily Commutes';
      case BoardAdType.errandService:
        return isAr ? 'مهام ومستندات' : 'Errands & Docs';
      case BoardAdType.goodsDelivery:
        return isAr ? 'توريد ذكي ومستلزمات' : 'Smart Supply';
      case BoardAdType.parcelRequest:
        return isAr ? 'طرود على الطريق' : 'Route Parcels';
      case BoardAdType.all:
        return isAr ? 'كافة المسارات والطلبات' : 'All Requests';
    }
  }

  String priceTagLabel(bool isAr) {
    switch (type) {
      case BoardAdType.rideOffer:
        return isAr ? 'للمقعد' : 'Per Seat';
      case BoardAdType.rideRequest:
        return isAr ? 'الميزانية' : 'Budget';
      case BoardAdType.localTrip:
        return isAr ? 'أتعاب المشوار' : 'Trip Fare';
      case BoardAdType.errandService:
        return isAr ? 'أتعاب المهمة' : 'Service Fee';
      case BoardAdType.goodsDelivery:
        return isAr ? 'أتعاب التوريد' : 'Supply Fee';
      case BoardAdType.parcelRequest:
        return isAr ? 'رسوم التوصيل' : 'Delivery Fee';
      case BoardAdType.all:
        return isAr ? 'السعر' : 'Price';
    }
  }

  BoardAdModel copyWith({
    String? id,
    String? authorId,
    BoardAdType? type,
    String? authorName,
    bool? isVerified,
    int? tripCount,
    String? postedAgo,
    String? fromCity,
    String? toCity,
    String? stopoverCity,
    String? timeText,
    String? description,
    int? priceOrBudget,
    String? notes,
    bool? isLadiesOnly,
    BoardAdStatus? status,
    int? myOfferPrice,
    bool clearMyOfferPrice = false,
    String? myOfferStatus,
    bool clearMyOfferStatus = false,
    String? myOfferId,
    bool clearMyOfferId = false,
    String? serviceSubTagAr,
    String? serviceSubTagEn,
    bool? hasEscrowProtection,
    bool? requiresReceiptProof,
    int? estimatedItemCost,
    bool? isProviderOffer,
    String? maxParcelSize,
    int? seatsNeeded,
    DateTime? expiresAt,
    DateTime? createdAt,
    String? linkedRideId,
    String? linkedParcelId,
    String? acceptedOfferId,
    String? acceptedOffererId,
    String? acceptedOffererName,
  }) {
    return BoardAdModel(
      id: id ?? this.id,
      authorId: authorId ?? this.authorId,
      type: type ?? this.type,
      authorName: authorName ?? this.authorName,
      isVerified: isVerified ?? this.isVerified,
      tripCount: tripCount ?? this.tripCount,
      postedAgo: postedAgo ?? this.postedAgo,
      fromCity: fromCity ?? this.fromCity,
      toCity: toCity ?? this.toCity,
      stopoverCity: stopoverCity ?? this.stopoverCity,
      timeText: timeText ?? this.timeText,
      description: description ?? this.description,
      priceOrBudget: priceOrBudget ?? this.priceOrBudget,
      notes: notes ?? this.notes,
      isLadiesOnly: isLadiesOnly ?? this.isLadiesOnly,
      status: status ?? this.status,
      myOfferPrice:
          clearMyOfferPrice ? null : (myOfferPrice ?? this.myOfferPrice),
      myOfferStatus:
          clearMyOfferStatus ? null : (myOfferStatus ?? this.myOfferStatus),
      myOfferId: clearMyOfferId ? null : (myOfferId ?? this.myOfferId),
      serviceSubTagAr: serviceSubTagAr ?? this.serviceSubTagAr,
      serviceSubTagEn: serviceSubTagEn ?? this.serviceSubTagEn,
      hasEscrowProtection: hasEscrowProtection ?? this.hasEscrowProtection,
      requiresReceiptProof: requiresReceiptProof ?? this.requiresReceiptProof,
      estimatedItemCost: estimatedItemCost ?? this.estimatedItemCost,
      isProviderOffer: isProviderOffer ?? this.isProviderOffer,
      maxParcelSize: maxParcelSize ?? this.maxParcelSize,
      seatsNeeded: seatsNeeded ?? this.seatsNeeded,
      expiresAt: expiresAt ?? this.expiresAt,
      createdAt: createdAt ?? this.createdAt,
      linkedRideId: linkedRideId ?? this.linkedRideId,
      linkedParcelId: linkedParcelId ?? this.linkedParcelId,
      acceptedOfferId: acceptedOfferId ?? this.acceptedOfferId,
      acceptedOffererId: acceptedOffererId ?? this.acceptedOffererId,
      acceptedOffererName: acceptedOffererName ?? this.acceptedOffererName,
    );
  }

  /// Strictly emits only fields whitelisted by `isValidBoardAd` in `firestore.rules`.
  Map<String, dynamic> toJson() {
    final resolvedAuthorId = (authorId != null && authorId!.trim().isNotEmpty)
        ? authorId!.trim()
        : 'usr_author_01';
    final resolvedAuthorName =
        authorName.trim().length >= 2 ? authorName.trim() : 'RAFEEQAK Member';
    final cleanPostedAgo = postedAgo.trim().isNotEmpty
        ? (postedAgo.trim().length > 100
            ? postedAgo.trim().substring(0, 100)
            : postedAgo.trim())
        : 'Now';
    final cleanNotes = (notes != null && notes!.trim().isNotEmpty)
        ? (notes!.trim().length > 500
            ? notes!.trim().substring(0, 500)
            : notes!.trim())
        : null;
    final cleanDesc = description.trim().isNotEmpty
        ? (description.trim().length > 1000
            ? description.trim().substring(0, 1000)
            : description.trim())
        : '$fromCity -> $toCity';

    return {
      'id': id,
      'authorId': resolvedAuthorId,
      'type': type.name,
      'authorName': resolvedAuthorName,
      'isVerified': isVerified,
      'tripCount': tripCount < 0 ? 0 : tripCount,
      'postedAgo': cleanPostedAgo,
      'fromCity': fromCity.trim().isNotEmpty ? fromCity.trim() : 'Riyadh',
      'toCity': toCity.trim().isNotEmpty ? toCity.trim() : 'Jeddah',
      'timeText': timeText.trim().isNotEmpty ? timeText.trim() : 'Flexible',
      'description': cleanDesc,
      'priceOrBudget': priceOrBudget.clamp(0, 50000),
      if (cleanNotes != null) 'notes': cleanNotes,
      'isLadiesOnly': isLadiesOnly,
      'status': status.name,
      if (myOfferPrice != null && myOfferPrice! >= 0)
        'myOfferPrice': myOfferPrice,
      if (expiresAt != null) 'expiresAt': expiresAt!.toUtc().toIso8601String(),
      if (linkedRideId != null && linkedRideId!.trim().isNotEmpty)
        'linkedRideId': linkedRideId!.trim(),
      if (linkedParcelId != null && linkedParcelId!.trim().isNotEmpty)
        'linkedParcelId': linkedParcelId!.trim(),
      if (acceptedOfferId != null && acceptedOfferId!.trim().isNotEmpty)
        'acceptedOfferId': acceptedOfferId!.trim(),
      if (acceptedOffererId != null && acceptedOffererId!.trim().isNotEmpty)
        'acceptedOffererId': acceptedOffererId!.trim(),
      if (acceptedOffererName != null &&
          acceptedOffererName!.trim().isNotEmpty)
        'acceptedOffererName': acceptedOffererName!.trim(),
    };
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

  static String? _nonEmpty(dynamic raw) {
    final s = raw?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  factory BoardAdModel.fromJson(Map<String, dynamic> json) {
    return BoardAdModel(
      id: (json['id'] ?? '').toString(),
      authorId: json['authorId']?.toString(),
      type: BoardAdType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => BoardAdType.rideRequest,
      ),
      authorName: (json['authorName'] ?? '').toString(),
      isVerified: json['isVerified'] as bool? ?? false,
      tripCount: (json['tripCount'] as num?)?.toInt() ?? 1,
      postedAgo: (json['postedAgo'] ?? 'الآن').toString(),
      fromCity: KsaCityNormalizer.normalizeCity((json['fromCity'] ?? '').toString()),
      toCity: KsaCityNormalizer.normalizeCity((json['toCity'] ?? '').toString()),
      stopoverCity: KsaCityNormalizer.normalizeNullableCity(json['stopoverCity']?.toString()),
      timeText: (json['timeText'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      priceOrBudget: (json['priceOrBudget'] as num?)?.toInt() ?? 35,
      notes: json['notes'] as String?,
      isLadiesOnly: json['isLadiesOnly'] as bool? ?? false,
      status: BoardAdStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => BoardAdStatus.active,
      ),
      myOfferPrice: (json['myOfferPrice'] as num?)?.toInt(),
      myOfferStatus: json['myOfferStatus']?.toString(),
      myOfferId: json['myOfferId']?.toString(),
      serviceSubTagAr: json['serviceSubTagAr'] as String?,
      serviceSubTagEn: json['serviceSubTagEn'] as String?,
      hasEscrowProtection: json['hasEscrowProtection'] as bool? ?? true,
      requiresReceiptProof: json['requiresReceiptProof'] as bool? ?? false,
      estimatedItemCost: (json['estimatedItemCost'] as num?)?.toInt(),
      isProviderOffer: json['isProviderOffer'] as bool? ?? false,
      maxParcelSize: json['maxParcelSize']?.toString(),
      seatsNeeded: (json['seatsNeeded'] as num?)?.toInt(),
      expiresAt: _parseNullableDateTime(json['expiresAt']),
      createdAt: _parseNullableDateTime(json['createdAt']),
      linkedRideId: _nonEmpty(json['linkedRideId']),
      linkedParcelId: _nonEmpty(json['linkedParcelId']),
      acceptedOfferId: _nonEmpty(json['acceptedOfferId']),
      acceptedOffererId: _nonEmpty(json['acceptedOffererId']),
      acceptedOffererName: _nonEmpty(json['acceptedOffererName']),
    );
  }
}

/// Real offer document stored under `board_ads/{adId}/offers/{offerId}`.
class BoardOfferModel {
  final String id;
  final String adId;
  final String driverId;
  final String driverName;
  final String? driverPhone;
  final double driverRating;
  final int price;
  final String? note;
  final String timeText;
  final String status; // pending, accepted, rejected, withdrawn
  final DateTime createdAt;
  final DateTime? respondedAt;

  const BoardOfferModel({
    required this.id,
    required this.adId,
    required this.driverId,
    required this.driverName,
    this.driverPhone,
    this.driverRating = 4.9,
    required this.price,
    this.note,
    this.timeText = 'Flexible',
    this.status = 'pending',
    required this.createdAt,
    this.respondedAt,
  });

  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isRejected => status == 'rejected';
  bool get isWithdrawn => status == 'withdrawn';

  BoardOfferModel copyWith({
    String? id,
    String? adId,
    String? driverId,
    String? driverName,
    String? driverPhone,
    double? driverRating,
    int? price,
    String? note,
    String? timeText,
    String? status,
    DateTime? createdAt,
    DateTime? respondedAt,
  }) {
    return BoardOfferModel(
      id: id ?? this.id,
      adId: adId ?? this.adId,
      driverId: driverId ?? this.driverId,
      driverName: driverName ?? this.driverName,
      driverPhone: driverPhone ?? this.driverPhone,
      driverRating: driverRating ?? this.driverRating,
      price: price ?? this.price,
      note: note ?? this.note,
      timeText: timeText ?? this.timeText,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      respondedAt: respondedAt ?? this.respondedAt,
    );
  }

  Map<String, dynamic> toJson() {
    final cleanNote = note?.trim();
    final cleanPhone = driverPhone?.trim();
    return {
      'id': id,
      'adId': adId,
      'driverId': driverId,
      'driverName': driverName.trim().length >= 2 ? driverName.trim() : 'مسافر رفيقك',
      if (cleanPhone != null && cleanPhone.isNotEmpty) 'driverPhone': cleanPhone,
      'offerPrice': price.clamp(1, 50000),
      'timeText': timeText.trim().isNotEmpty ? timeText.trim() : 'Flexible',
      'status': status,
      if (cleanNote != null && cleanNote.isNotEmpty)
        'notes': cleanNote.length > 500 ? cleanNote.substring(0, 500) : cleanNote,
      'createdAt': createdAt.toUtc().toIso8601String(),
      if (respondedAt != null)
        'respondedAt': respondedAt!.toUtc().toIso8601String(),
    };
  }

  static DateTime _parseDateTime(dynamic raw) {
    if (raw is DateTime) return raw.toUtc();
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim())?.toUtc() ?? DateTime.now().toUtc();
    }
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
    }
    return DateTime.now().toUtc();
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

  factory BoardOfferModel.fromJson(Map<String, dynamic> json) {
    final rawNote = (json['note'] ?? json['notes'])?.toString().trim();
    final rawPhone = json['driverPhone']?.toString().trim();
    return BoardOfferModel(
      id: (json['id'] ?? '').toString(),
      adId: (json['adId'] ?? '').toString(),
      driverId: (json['driverId'] ?? '').toString(),
      driverName: (json['driverName'] ?? 'مسافر رفيقك').toString(),
      driverPhone: (rawPhone != null && rawPhone.isNotEmpty) ? rawPhone : null,
      driverRating: (json['driverRating'] as num?)?.toDouble() ?? 4.9,
      price: ((json['offerPrice'] ?? json['price']) as num?)?.toInt() ?? 0,
      note: (rawNote != null && rawNote.isNotEmpty) ? rawNote : null,
      timeText: (json['timeText'] ?? 'Flexible').toString(),
      status: (json['status'] ?? 'pending').toString(),
      createdAt: _parseDateTime(json['createdAt']),
      respondedAt: _parseNullableDateTime(json['respondedAt']),
    );
  }
}
