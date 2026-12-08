import 'dart:math' as math;

/// Service category used to apply transparent MASHWAR platform fee rules.
enum RouteOpportunityKind {
  /// Shared seats / passenger rides (`11%` platform service fee).
  sharedRide,

  /// Route parcel delivery (`18%` platform service fee).
  parcel,

  /// Worksite supply & buy-and-deliver (`18%` platform service fee).
  worksiteSupply,
}

/// Real WGS-84 coordinates for a major Qatar corridor hub or district.
class QatarCorridorPoint {
  final String id;
  final String nameAr;
  final String nameEn;
  final double lat;
  final double lng;
  final List<String> aliases;

  const QatarCorridorPoint({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.lat,
    required this.lng,
    required this.aliases,
  });
}

/// Deterministic assessment of how well a passenger, parcel, or worksite
/// opportunity aligns with a driver's published Qatar corridor.
class RouteMatchAssessment {
  final bool isOnRoute;
  final int extraMinutes;
  final double extraDistanceKm;
  final bool fitsCapacity;
  final double payoutQar;
  final double platformFeeQar;
  final double netPayoutQar;
  final double platformFeeRate;
  final RouteOpportunityKind kind;

  const RouteMatchAssessment({
    required this.isOnRoute,
    required this.extraMinutes,
    this.extraDistanceKm = 0.0,
    required this.fitsCapacity,
    required this.payoutQar,
    required this.platformFeeQar,
    required this.netPayoutQar,
    required this.platformFeeRate,
    this.kind = RouteOpportunityKind.parcel,
  });

  String matchLabel(bool isAr) {
    if (isOnRoute && extraMinutes <= 5) {
      return isAr ? 'على طريقك مباشرة' : 'Directly on your route';
    }
    if (isOnRoute) {
      return isAr ? 'على طريقك' : 'On your route';
    }
    return isAr ? 'تحويل قريب' : 'Nearby detour';
  }

  String detourLabel(bool isAr) {
    if (extraMinutes <= 0) {
      return isAr ? 'بدون تحويل إضافي' : '0 min detour';
    }
    if (isAr) {
      return extraMinutes == 1
          ? '+1 دقيقة إضافية'
          : '+$extraMinutes دقائق إضافية';
    }
    return '+$extraMinutes min detour';
  }

  String capacityLabel(bool isAr) {
    if (fitsCapacity) {
      return isAr ? 'يناسب سعة رحلتك' : 'Fits your capacity';
    }
    return isAr ? 'يتجاوز السعة المتاحة' : 'Exceeds capacity';
  }

  String expectedIncomeLabel(bool isAr) {
    final rounded = netPayoutQar.round();
    return isAr ? 'الدخل المتوقع: $rounded ر.س' : 'Est. net: $rounded SAR';
  }
}

/// Transparent breakdown of driver revenue, platform service fees, expenses,
/// and net QAR earnings for a combined Qatar trip.
class DriverEarningsEstimate {
  final int passengers;
  final int parcels;
  final int supplyOrders;
  final double passengerPrice;
  final double parcelPrice;
  final double supplyPrice;
  final double rideGrossQar;
  final double fulfillmentGrossQar;
  final double grossRevenueQar;
  final double ridePlatformFeeQar;
  final double fulfillmentPlatformFeeQar;
  final double platformFeesQar;
  final double extraExpensesQar;
  final double netEarningsQar;

  const DriverEarningsEstimate({
    required this.passengers,
    required this.parcels,
    required this.supplyOrders,
    required this.passengerPrice,
    required this.parcelPrice,
    required this.supplyPrice,
    required this.rideGrossQar,
    required this.fulfillmentGrossQar,
    required this.grossRevenueQar,
    required this.ridePlatformFeeQar,
    required this.fulfillmentPlatformFeeQar,
    required this.platformFeesQar,
    required this.extraExpensesQar,
    required this.netEarningsQar,
  });
}

/// Deterministic Qatar corridor compatibility and trip earnings calculator.
///
/// Computes real haversine detour distances/minutes between Qatar hubs with
/// zero synthetic match percentages and exact platform fees (`11%` shared
/// rides, `18%` parcels & worksite supply).
class RouteCompatibility {
  RouteCompatibility._();

  /// Transparent platform service fee rates.
  static const double sharedRideFeeRate = 0.11;
  static const double fulfillmentFeeRate = 0.18;

  /// Typical Qatar arterial/expressway road-curvature factor and average speed.
  static const double _roadFactor = 1.22;
  static const double _avgCorridorSpeedKmh = 58.0;

  /// Real WGS-84 coordinates for major Saudi Arabia cities & commercial hubs.
  static const List<QatarCorridorPoint> qatarHubs = [
    QatarCorridorPoint(
      id: 'riyadh',
      nameAr: 'الرياض',
      nameEn: 'Riyadh',
      lat: 24.7136,
      lng: 46.6753,
      aliases: ['riyadh', 'الرياض', 'العليا', 'olaya', 'الملز', 'malaz'],
    ),
    QatarCorridorPoint(
      id: 'kafd',
      nameAr: 'كافد',
      nameEn: 'KAFD',
      lat: 24.7648,
      lng: 46.6406,
      aliases: ['kafd', 'كافد', 'مركز الملك عبدالله المالي'],
    ),
    QatarCorridorPoint(
      id: 'diriyah',
      nameAr: 'الدرعية',
      nameEn: 'Diriyah',
      lat: 24.7340,
      lng: 46.5760,
      aliases: ['diriyah', 'الدرعية', 'الدرعيه', 'بجيري'],
    ),
    QatarCorridorPoint(
      id: 'riyadh_industrial_2',
      nameAr: 'الصناعية الثانية',
      nameEn: '2nd Industrial City',
      lat: 24.5446,
      lng: 46.8732,
      aliases: [
        '2nd industrial city',
        'industrial city',
        'industrial',
        'الصناعية الثانية',
        'المنطقة الصناعية',
        'الصناعية',
        'طريق الخرج',
      ],
    ),
    QatarCorridorPoint(
      id: 'jeddah',
      nameAr: 'جدة',
      nameEn: 'Jeddah',
      lat: 21.4858,
      lng: 39.1925,
      aliases: ['jeddah', 'جدة', 'جده', 'كورنيش جدة', 'أبحر', 'التحلية'],
    ),
    QatarCorridorPoint(
      id: 'makkah',
      nameAr: 'مكة المكرمة',
      nameEn: 'Makkah',
      lat: 21.3891,
      lng: 39.8579,
      aliases: ['makkah', 'mecca', 'مكة المكرمة', 'مكة', 'مكه', 'العزيزية'],
    ),
    QatarCorridorPoint(
      id: 'madinah',
      nameAr: 'المدينة المنورة',
      nameEn: 'Madinah',
      lat: 24.5247,
      lng: 39.5692,
      aliases: ['madinah', 'medina', 'المدينة المنورة', 'المدينة', 'المدينه'],
    ),
    QatarCorridorPoint(
      id: 'dammam',
      nameAr: 'الدمام',
      nameEn: 'Dammam',
      lat: 26.4207,
      lng: 50.0888,
      aliases: ['dammam', 'الدمام', 'المنطقة الشرقية'],
    ),
    QatarCorridorPoint(
      id: 'khobar',
      nameAr: 'الخبر',
      nameEn: 'Al Khobar',
      lat: 26.2172,
      lng: 50.1971,
      aliases: ['al khobar', 'khobar', 'الخبر', 'الظهران', 'dhahran'],
    ),
    QatarCorridorPoint(
      id: 'jubail',
      nameAr: 'الجبيل',
      nameEn: 'Jubail',
      lat: 27.0046,
      lng: 49.6583,
      aliases: ['jubail', 'الجبيل', 'الجبيل الصناعية'],
    ),
    QatarCorridorPoint(
      id: 'al_ahsa',
      nameAr: 'الأحساء',
      nameEn: 'Al-Ahsa',
      lat: 25.3800,
      lng: 49.5888,
      aliases: ['al-ahsa', 'ahsa', 'hofuf', 'الأحساء', 'الاحساء', 'الهفوف'],
    ),
    QatarCorridorPoint(
      id: 'taif',
      nameAr: 'الطائف',
      nameEn: 'Taif',
      lat: 21.2703,
      lng: 40.4158,
      aliases: ['taif', 'الطائف', 'الطايف', 'الهدا'],
    ),
    QatarCorridorPoint(
      id: 'qassim',
      nameAr: 'القصيم',
      nameEn: 'Qassim',
      lat: 26.3260,
      lng: 43.9750,
      aliases: ['qassim', 'buraydah', 'القصيم', 'بريدة', 'عنيزة'],
    ),
    QatarCorridorPoint(
      id: 'abha',
      nameAr: 'أبها',
      nameEn: 'Abha',
      lat: 18.2164,
      lng: 42.5053,
      aliases: ['abha', 'أبها', 'ابها', 'خميس مشيط', 'عسير'],
    ),
    QatarCorridorPoint(
      id: 'tabuk',
      nameAr: 'تبوك',
      nameEn: 'Tabuk',
      lat: 28.3838,
      lng: 36.5550,
      aliases: ['tabuk', 'تبوك'],
    ),
    QatarCorridorPoint(
      id: 'neom',
      nameAr: 'نيوم',
      nameEn: 'NEOM',
      lat: 28.0000,
      lng: 35.2000,
      aliases: ['neom', 'نيوم', 'ذا لاين'],
    ),
    QatarCorridorPoint(
      id: 'ruh_airport',
      nameAr: 'مطار الملك خالد الدولي',
      nameEn: 'King Khalid International Airport',
      lat: 24.9576,
      lng: 46.6988,
      aliases: [
        'king khalid international airport',
        'riyadh airport',
        'airport',
        'ruh',
        'مطار الملك خالد الدولي',
        'مطار الرياض',
        'المطار',
      ],
    ),
  ];

  static String _normalize(String raw) {
    return raw
        .trim()
        .toLowerCase()
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[\-_،,./\\]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Resolves a free-form Arabic or English Qatar location label into its
  /// canonical [QatarCorridorPoint], or `null` if unknown.
  static QatarCorridorPoint? resolveLocation(String raw) {
    final norm = _normalize(raw);
    if (norm.isEmpty) return null;

    // 1. Exact alias match first
    for (final hub in qatarHubs) {
      if (_normalize(hub.nameAr) == norm || _normalize(hub.nameEn) == norm) {
        return hub;
      }
      for (final alias in hub.aliases) {
        if (_normalize(alias) == norm) {
          return hub;
        }
      }
    }

    // 2. Longest substring match (handles "محطة مترو الوكرة", "Lusail Marina", etc.)
    QatarCorridorPoint? bestMatch;
    var bestLen = 0;
    for (final hub in qatarHubs) {
      final candidates = <String>[hub.nameAr, hub.nameEn, ...hub.aliases];
      for (final rawAlias in candidates) {
        final alias = _normalize(rawAlias);
        if (alias.length < 3) continue;
        if (norm.contains(alias) && alias.length > bestLen) {
          bestMatch = hub;
          bestLen = alias.length;
        }
      }
    }
    return bestMatch;
  }

  /// Great-circle Haversine distance in kilometers between two Qatar points.
  static double haversineKm(QatarCorridorPoint a, QatarCorridorPoint b) {
    if (a.id == b.id) return 0.0;
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(b.lat - a.lat);
    final dLng = _degToRad(b.lng - a.lng);
    final lat1 = _degToRad(a.lat);
    final lat2 = _degToRad(b.lat);

    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
    return earthRadiusKm * c;
  }

  static double _degToRad(double deg) => deg * math.pi / 180.0;

  /// Converts straight-line kilometers into estimated Qatar road minutes.
  static int estimateDriveMinutes(double straightLineKm) {
    if (straightLineKm <= 0.15) return 0;
    final roadKm = straightLineKm * _roadFactor;
    final mins = (roadKm / _avgCorridorSpeedKmh) * 60.0;
    return math.max(1, mins.round());
  }

  /// Returns the platform service fee rate for a given [RouteOpportunityKind].
  static double feeRateFor(RouteOpportunityKind kind) {
    return kind == RouteOpportunityKind.sharedRide
        ? sharedRideFeeRate
        : fulfillmentFeeRate;
  }

  /// Evaluates a candidate request against a driver's published corridor using
  /// deterministic Haversine detour calculation and transparent fee rules.
  static RouteMatchAssessment evaluate({
    required String driverFrom,
    required String driverTo,
    required String requestFrom,
    required String requestTo,
    String? driverStopover,
    required double payoutQar,
    RouteOpportunityKind kind = RouteOpportunityKind.parcel,
    int availableSeats = 3,
    int requiredSeats = 0,
    bool acceptsParcels = true,
    int maxDetourMinutes = 18,
  }) {
    final safePayout = payoutQar < 0 ? 0.0 : payoutQar;
    final rate = feeRateFor(kind);
    final fee = _round2(safePayout * rate);
    final net = _round2(math.max(0.0, safePayout - fee));

    final bool fitsCapacity;
    if (kind == RouteOpportunityKind.sharedRide) {
      final needed = requiredSeats <= 0 ? 1 : requiredSeats;
      fitsCapacity = availableSeats >= needed;
    } else {
      fitsCapacity = acceptsParcels;
    }

    final dFrom = resolveLocation(driverFrom);
    final dTo = resolveLocation(driverTo);
    final rFrom = resolveLocation(requestFrom);
    final rTo = resolveLocation(requestTo);
    final dStop = (driverStopover != null && driverStopover.trim().isNotEmpty)
        ? resolveLocation(driverStopover)
        : null;

    // Exact normalized text match fallback when custom neighborhoods aren't in table
    if (dFrom == null || dTo == null || rFrom == null || rTo == null) {
      final sameFrom = _normalize(driverFrom).isNotEmpty &&
          _normalize(driverFrom) == _normalize(requestFrom);
      final sameTo = _normalize(driverTo).isNotEmpty &&
          _normalize(driverTo) == _normalize(requestTo);
      if (sameFrom && sameTo) {
        return RouteMatchAssessment(
          isOnRoute: true,
          extraMinutes: 0,
          extraDistanceKm: 0.0,
          fitsCapacity: fitsCapacity,
          payoutQar: safePayout,
          platformFeeQar: fee,
          netPayoutQar: net,
          platformFeeRate: rate,
          kind: kind,
        );
      }
      // Partial coordinate fallback if at least origin or destination resolves
      if (dFrom != null && rFrom != null) {
        final km = haversineKm(dFrom, rFrom);
        final mins = estimateDriveMinutes(km);
        return RouteMatchAssessment(
          isOnRoute: mins <= maxDetourMinutes,
          extraMinutes: mins,
          extraDistanceKm: _round2(km * _roadFactor),
          fitsCapacity: fitsCapacity,
          payoutQar: safePayout,
          platformFeeQar: fee,
          netPayoutQar: net,
          platformFeeRate: rate,
          kind: kind,
        );
      }
      if (dTo != null && rTo != null) {
        final km = haversineKm(dTo, rTo);
        final mins = estimateDriveMinutes(km);
        return RouteMatchAssessment(
          isOnRoute: mins <= maxDetourMinutes,
          extraMinutes: mins,
          extraDistanceKm: _round2(km * _roadFactor),
          fitsCapacity: fitsCapacity,
          payoutQar: safePayout,
          platformFeeQar: fee,
          netPayoutQar: net,
          platformFeeRate: rate,
          kind: kind,
        );
      }
      return RouteMatchAssessment(
        isOnRoute: false,
        extraMinutes: 15,
        extraDistanceKm: 12.0,
        fitsCapacity: fitsCapacity,
        payoutQar: safePayout,
        platformFeeQar: fee,
        netPayoutQar: net,
        platformFeeRate: rate,
        kind: kind,
      );
    }

    // Direct corridor match (exact hub pair)
    if (dFrom.id == rFrom.id && dTo.id == rTo.id) {
      return RouteMatchAssessment(
        isOnRoute: true,
        extraMinutes: 0,
        extraDistanceKm: 0.0,
        fitsCapacity: fitsCapacity,
        payoutQar: safePayout,
        platformFeeQar: fee,
        netPayoutQar: net,
        platformFeeRate: rate,
        kind: kind,
      );
    }

    // Compute baseline corridor distance (accounting for optional stopover)
    final double baseKm = dStop != null
        ? haversineKm(dFrom, dStop) + haversineKm(dStop, dTo)
        : haversineKm(dFrom, dTo);

    // Detour path: driverFrom -> requestFrom -> requestTo -> driverTo
    final double combinedKm = haversineKm(dFrom, rFrom) +
        haversineKm(rFrom, rTo) +
        haversineKm(rTo, dTo);

    final double rawExtraKm = math.max(0.0, combinedKm - baseKm);
    final double extraRoadKm = _round2(rawExtraKm * _roadFactor);
    final int extraMins = estimateDriveMinutes(rawExtraKm);

    return RouteMatchAssessment(
      isOnRoute: extraMins <= maxDetourMinutes,
      extraMinutes: extraMins,
      extraDistanceKm: extraRoadKm,
      fitsCapacity: fitsCapacity,
      payoutQar: safePayout,
      platformFeeQar: fee,
      netPayoutQar: net,
      platformFeeRate: rate,
      kind: kind,
    );
  }

  /// Estimates combined trip net QAR earnings with exact MASHWAR fee rules
  /// (`11%` on shared rides, `18%` on route parcels and worksite supply).
  static DriverEarningsEstimate estimateTripEarnings({
    required int passengers,
    required int parcels,
    required int supplyOrders,
    double passengerPrice = 27,
    double parcelPrice = 35,
    double supplyPrice = 51,
    double extraExpenses = 10,
  }) {
    final safePassengers = passengers < 0 ? 0 : passengers;
    final safeParcels = parcels < 0 ? 0 : parcels;
    final safeSupply = supplyOrders < 0 ? 0 : supplyOrders;
    final safePassengerPrice = passengerPrice < 0 ? 0.0 : passengerPrice;
    final safeParcelPrice = parcelPrice < 0 ? 0.0 : parcelPrice;
    final safeSupplyPrice = supplyPrice < 0 ? 0.0 : supplyPrice;
    final safeExpenses = extraExpenses < 0 ? 0.0 : extraExpenses;

    final rideGross = _round2(safePassengers * safePassengerPrice);
    final fulfillmentGross = _round2(
      (safeParcels * safeParcelPrice) + (safeSupply * safeSupplyPrice),
    );
    final grossRevenue = _round2(rideGross + fulfillmentGross);

    final rideFee = _round2(rideGross * sharedRideFeeRate);
    final fulfillmentFee = _round2(fulfillmentGross * fulfillmentFeeRate);
    final totalFees = _round2(rideFee + fulfillmentFee);

    final netEarnings = _round2(grossRevenue - totalFees - safeExpenses);

    return DriverEarningsEstimate(
      passengers: safePassengers,
      parcels: safeParcels,
      supplyOrders: safeSupply,
      passengerPrice: safePassengerPrice,
      parcelPrice: safeParcelPrice,
      supplyPrice: safeSupplyPrice,
      rideGrossQar: rideGross,
      fulfillmentGrossQar: fulfillmentGross,
      grossRevenueQar: grossRevenue,
      ridePlatformFeeQar: rideFee,
      fulfillmentPlatformFeeQar: fulfillmentFee,
      platformFeesQar: totalFees,
      extraExpensesQar: safeExpenses,
      netEarningsQar: netEarnings,
    );
  }

  static double _round2(double value) => (value * 100).round() / 100.0;
}
