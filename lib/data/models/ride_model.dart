import '../../core/utils/ksa_city_normalizer.dart';

class RideModel {
  final String id;
  final String? driverId;
  final String driverName;
  final String driverCar;
  final String driverPhone;
  final String fromCity;
  final String toCity;
  final String? stopoverCity;
  final String pickupPoint;
  final String dropoffPoint;
  final String departureTime;
  final String departureDate;
  final DateTime? departureAt;

  /// Server-side creation time (read-only; never emitted by [toJson]).
  final DateTime? createdAt;
  final int remainingSeats;

  /// Original seat capacity published by the driver. Defaults to
  /// [remainingSeats] (a freshly published ride has no bookings yet).
  final int totalSeats;
  final int pricePerSeat;
  final bool acceptsParcels;
  final int parcelPrice;
  final String? maxParcelSize;
  final String? notes;
  final bool isVerified;
  final bool isLadiesOnly;
  final bool isInstantBooking;
  final double driverRating;

  /// How many completed trips the rating is based on. 0 means unknown, and
  /// the card shows the score alone.
  final int driverRatingCount;
  final String status;

  const RideModel({
    required this.id,
    this.driverId,
    required this.driverName,
    required this.driverCar,
    required this.driverPhone,
    required this.fromCity,
    required this.toCity,
    this.stopoverCity,
    required this.pickupPoint,
    required this.dropoffPoint,
    required this.departureTime,
    required this.departureDate,
    this.departureAt,
    this.createdAt,
    required this.remainingSeats,
    int? totalSeats,
    required this.pricePerSeat,
    this.acceptsParcels = true,
    this.parcelPrice = 40,
    this.maxParcelSize,
    this.notes,
    this.isVerified = false,
    this.isLadiesOnly = false,
    this.isInstantBooking = false,
    this.driverRating = 4.9,
    this.driverRatingCount = 0,
    this.status = 'active',
  }) : totalSeats = totalSeats ?? (remainingSeats > 0 ? remainingSeats : 1);

  bool get isActive => status == 'active';
  bool get isInTransit => status == 'in_transit';
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';

  /// True when no seat is left to book.
  bool get isFull => remainingSeats <= 0;

  static String _normalizeDigits(String raw) {
    const arabicIndic = '٠١٢٣٤٥٦٧٨٩';
    const easternArabic = '۰۱۲۳۴۵۶۷۸۹';
    final buf = StringBuffer();
    for (final rune in raw.runes) {
      final ch = String.fromCharCode(rune);
      final i1 = arabicIndic.indexOf(ch);
      if (i1 >= 0) {
        buf.write(i1);
        continue;
      }
      final i2 = easternArabic.indexOf(ch);
      if (i2 >= 0) {
        buf.write(i2);
        continue;
      }
      buf.write(ch);
    }
    return buf.toString();
  }

  static DateTime? _parseExplicitCalendarDateTime(
    String rawDate,
    String rawTime,
  ) {
    final dateStr = _normalizeDigits(rawDate).trim();
    if (dateStr.isEmpty) return null;

    int? year;
    int? month;
    int? day;
    final ymd = RegExp(r'(\d{4})[-/](\d{1,2})[-/](\d{1,2})').firstMatch(dateStr);
    if (ymd != null) {
      year = int.tryParse(ymd.group(1)!);
      month = int.tryParse(ymd.group(2)!);
      day = int.tryParse(ymd.group(3)!);
    } else {
      final dmy =
          RegExp(r'(\d{1,2})[-/](\d{1,2})[-/](\d{4})').firstMatch(dateStr);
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

    final timeStr = _normalizeDigits(rawTime).trim();
    final lowerTime = timeStr.toLowerCase();
    if (timeStr.isEmpty ||
        lowerTime.contains('أي وقت') ||
        lowerTime.contains('اي وقت') ||
        lowerTime.contains('any time') ||
        lowerTime.contains('anytime')) {
      return DateTime(year, month, day, 23, 59, 59);
    }

    final isPm = lowerTime.contains('ظهراً') ||
        lowerTime.contains('ظهرا') ||
        lowerTime.contains('مساءً') ||
        lowerTime.contains('مساء') ||
        lowerTime.contains('عصراً') ||
        lowerTime.contains('عصرا') ||
        lowerTime.contains('pm') ||
        RegExp(r'(?:^|\s)م(?:\s|$)').hasMatch(lowerTime);
    final isAm = lowerTime.contains('صباحاً') ||
        lowerTime.contains('صباحا') ||
        lowerTime.contains('فجراً') ||
        lowerTime.contains('فجرا') ||
        lowerTime.contains('am') ||
        RegExp(r'(?:^|\s)ص(?:\s|$)').hasMatch(lowerTime);

    final rangeMatch =
        RegExp(r'(\d{1,2})\s*[-–]\s*(\d{1,2})').firstMatch(timeStr);
    if (rangeMatch != null) {
      var endHour = int.tryParse(rangeMatch.group(2)!) ?? 23;
      if (isPm && endHour < 12) {
        endHour += 12;
      } else if (isAm && endHour == 12 && !lowerTime.contains('صباح')) {
        endHour = 0;
      }
      endHour = endHour.clamp(0, 23);
      return DateTime(year, month, day, endHour, 0);
    }

    final hmMatch = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(timeStr);
    if (hmMatch != null) {
      var hour = int.tryParse(hmMatch.group(1)!) ?? 23;
      final minute = (int.tryParse(hmMatch.group(2)!) ?? 0).clamp(0, 59);
      if (isPm && hour < 12) {
        hour += 12;
      } else if (isAm && hour == 12) {
        hour = 0;
      }
      hour = hour.clamp(0, 23);
      return DateTime(year, month, day, hour, minute);
    }

    final singleHour = RegExp(r'\b(\d{1,2})\b').firstMatch(timeStr);
    if (singleHour != null) {
      var hour = int.tryParse(singleHour.group(1)!) ?? 23;
      if (isPm && hour < 12) {
        hour += 12;
      } else if (isAm && hour == 12) {
        hour = 0;
      }
      hour = hour.clamp(0, 23);
      return DateTime(year, month, day, hour, 0);
    }

    return DateTime(year, month, day, 23, 59, 59);
  }

  /// Resolves the effective departure timestamp:
  /// 1. Explicit [departureAt] when present.
  /// 2. Explicit 4-digit calendar date (`yyyy-MM-dd` or `dd/MM/yyyy`) in
  ///    [departureDate] combined with [departureTime] (or `23:59:59` local).
  /// 3. ONLY when [createdAt] is present and > epoch 0 (real persisted docs),
  ///    resolves relative labels anchored to `createdAt.toLocal()` (`اليوم`/
  ///    `Today` -> end of that day, `غداً`/`Tomorrow` -> end of next day,
  ///    fallback -> `createdAt.toLocal() + 48h`).
  /// Returns `null` for relative/mock fixtures with no [departureAt] and no
  /// [createdAt].
  DateTime? get effectiveDepartureAt {
    if (departureAt != null) return departureAt;
    final explicit =
        _parseExplicitCalendarDateTime(departureDate, departureTime);
    if (explicit != null) return explicit;

    final created = createdAt;
    if (created == null || created.millisecondsSinceEpoch <= 0) {
      return null;
    }
    final base = created.toLocal();
    final label = '$departureDate $departureTime'.toLowerCase();
    if (label.contains('غداً') ||
        label.contains('غدا') ||
        label.contains('tomorrow')) {
      return DateTime(base.year, base.month, base.day + 1, 23, 59, 59);
    }
    if (label.contains('اليوم') || label.contains('today')) {
      return DateTime(base.year, base.month, base.day, 23, 59, 59);
    }
    return base.add(const Duration(hours: 48));
  }

  /// True when a ride has been abandoned in `in_transit` for >18 hours past its
  /// [effectiveDepartureAt].
  bool isStaleInTransitAt([DateTime? now]) {
    if (status != 'in_transit') return false;
    final eff = effectiveDepartureAt;
    if (eff == null) return false;
    final ref = now ?? DateTime.now();
    return ref.difference(eff) > const Duration(hours: 18);
  }

  /// A ride is expired when it is `active` with an [effectiveDepartureAt]
  /// strictly in the past, OR when it is stale in `in_transit`.
  bool isExpiredAt([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final eff = effectiveDepartureAt;
    return (status == 'active' && eff != null && eff.isBefore(ref)) ||
        isStaleInTransitAt(ref);
  }

  /// Visible & bookable in public catalogs: active, has seats, not expired.
  bool isPubliclyBookableAt([DateTime? now]) =>
      status == 'active' && remainingSeats > 0 && !isExpiredAt(now);

  RideModel copyWith({
    String? id,
    String? driverId,
    String? driverName,
    String? driverCar,
    String? driverPhone,
    String? fromCity,
    String? toCity,
    String? stopoverCity,
    String? pickupPoint,
    String? dropoffPoint,
    String? departureTime,
    String? departureDate,
    DateTime? departureAt,
    bool clearDepartureAt = false,
    DateTime? createdAt,
    int? remainingSeats,
    int? totalSeats,
    int? pricePerSeat,
    bool? acceptsParcels,
    int? parcelPrice,
    String? maxParcelSize,
    String? notes,
    bool? isVerified,
    bool? isLadiesOnly,
    bool? isInstantBooking,
    double? driverRating,
    int? driverRatingCount,
    String? status,
  }) {
    return RideModel(
      id: id ?? this.id,
      driverId: driverId ?? this.driverId,
      driverName: driverName ?? this.driverName,
      driverCar: driverCar ?? this.driverCar,
      driverPhone: driverPhone ?? this.driverPhone,
      fromCity: fromCity ?? this.fromCity,
      toCity: toCity ?? this.toCity,
      stopoverCity: stopoverCity ?? this.stopoverCity,
      pickupPoint: pickupPoint ?? this.pickupPoint,
      dropoffPoint: dropoffPoint ?? this.dropoffPoint,
      departureTime: departureTime ?? this.departureTime,
      departureDate: departureDate ?? this.departureDate,
      departureAt: clearDepartureAt ? null : (departureAt ?? this.departureAt),
      createdAt: createdAt ?? this.createdAt,
      remainingSeats: remainingSeats ?? this.remainingSeats,
      totalSeats: totalSeats ?? this.totalSeats,
      pricePerSeat: pricePerSeat ?? this.pricePerSeat,
      acceptsParcels: acceptsParcels ?? this.acceptsParcels,
      parcelPrice: parcelPrice ?? this.parcelPrice,
      maxParcelSize: maxParcelSize ?? this.maxParcelSize,
      notes: notes ?? this.notes,
      isVerified: isVerified ?? this.isVerified,
      isLadiesOnly: isLadiesOnly ?? this.isLadiesOnly,
      isInstantBooking: isInstantBooking ?? this.isInstantBooking,
      driverRating: driverRating ?? this.driverRating,
      driverRatingCount: driverRatingCount ?? this.driverRatingCount,
      status: status ?? this.status,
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
    return '55123456';
  }

  /// Strictly emits only fields whitelisted by `isValidRide` in `firestore.rules`.
  Map<String, dynamic> toJson() {
    final resolvedDriverId = (driverId != null && driverId!.trim().isNotEmpty)
        ? driverId!.trim()
        : 'usr_driver_01';
    final resolvedName =
        driverName.trim().length >= 2 ? driverName.trim() : 'MASHWAR Traveler';
    final resolvedCar =
        driverCar.trim().length >= 2 ? driverCar.trim() : 'Sedan';
    final validStatus =
        const {'active', 'in_transit', 'completed', 'cancelled'}.contains(status)
            ? status
            : 'active';

    return {
      'id': id,
      'driverId': resolvedDriverId,
      'driverName': resolvedName,
      'driverCar': resolvedCar,
      'driverPhone': _normalizePhone(driverPhone),
      'fromCity': fromCity.trim().isNotEmpty ? fromCity.trim() : 'Riyadh',
      'toCity': toCity.trim().isNotEmpty ? toCity.trim() : 'Jeddah',
      'pickupPoint': pickupPoint.trim().isNotEmpty
          ? pickupPoint.trim()
          : (fromCity.trim().isNotEmpty ? fromCity.trim() : 'Main Hub'),
      'dropoffPoint': dropoffPoint.trim().isNotEmpty
          ? dropoffPoint.trim()
          : (toCity.trim().isNotEmpty ? toCity.trim() : 'Central Dropoff'),
      'departureTime':
          departureTime.trim().isNotEmpty ? departureTime.trim() : '08:00 AM',
      'departureDate':
          departureDate.trim().isNotEmpty ? departureDate.trim() : 'Today',
      if (departureAt != null)
        'departureAt': departureAt!.toUtc().toIso8601String(),
      'remainingSeats': remainingSeats.clamp(0, 10),
      'totalSeats': (totalSeats < remainingSeats ? remainingSeats : totalSeats)
          .clamp(1, 10),
      'pricePerSeat': pricePerSeat.clamp(0, 5000),
      'acceptsParcels': acceptsParcels,
      'parcelPrice': parcelPrice.clamp(0, 5000),
      'isVerified': isVerified,
      'isLadiesOnly': isLadiesOnly,
      'isInstantBooking': isInstantBooking,
      'driverRating': driverRating.clamp(0.0, 5.0),
      'driverRatingCount': driverRatingCount < 0 ? 0 : driverRatingCount,
      'status': validStatus,
    };
  }

  factory RideModel.fromJson(Map<String, dynamic> json) {
    final remaining = (json['remainingSeats'] as num?)?.toInt() ?? 1;
    final rawTotal = (json['totalSeats'] as num?)?.toInt();
    final total = (rawTotal == null || rawTotal < remaining)
        ? (remaining > 0 ? remaining : 1)
        : rawTotal;
    return RideModel(
      id: (json['id'] ?? '').toString(),
      driverId: json['driverId']?.toString(),
      driverName: (json['driverName'] ?? '').toString(),
      driverCar: (json['driverCar'] ?? '').toString(),
      driverPhone: (json['driverPhone'] ?? '').toString(),
      fromCity: KsaCityNormalizer.normalizeCity((json['fromCity'] ?? '').toString()),
      toCity: KsaCityNormalizer.normalizeCity((json['toCity'] ?? '').toString()),
      stopoverCity: KsaCityNormalizer.normalizeNullableCity(json['stopoverCity']?.toString()),
      pickupPoint: KsaCityNormalizer.normalizeCity((json['pickupPoint'] ?? '').toString()),
      dropoffPoint: KsaCityNormalizer.normalizeCity((json['dropoffPoint'] ?? '').toString()),
      departureTime: (json['departureTime'] ?? '').toString(),
      departureDate: (json['departureDate'] ?? '').toString(),
      departureAt: _parseNullableDateTime(json['departureAt']),
      createdAt: _parseNullableDateTime(json['createdAt']),
      remainingSeats: remaining,
      totalSeats: total,
      pricePerSeat: (json['pricePerSeat'] as num?)?.toInt() ?? 35,
      acceptsParcels: json['acceptsParcels'] as bool? ?? true,
      parcelPrice: (json['parcelPrice'] as num?)?.toInt() ?? 20,
      maxParcelSize: json['maxParcelSize']?.toString(),
      notes: json['notes']?.toString(),
      isVerified: json['isVerified'] as bool? ?? false,
      isLadiesOnly: json['isLadiesOnly'] as bool? ?? false,
      isInstantBooking: json['isInstantBooking'] as bool? ?? false,
      driverRating: (json['driverRating'] as num?)?.toDouble() ?? 4.9,
      driverRatingCount: (json['driverRatingCount'] as num?)?.toInt() ?? 0,
      status: (json['status'] ?? 'active').toString(),
    );
  }
}
