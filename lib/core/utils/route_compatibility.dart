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
    return isAr ? 'الدخل المتوقع: $rounded ر.ق' : 'Est. net: $rounded QAR';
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

  /// Real WGS-84 coordinates for major Qatar municipalities & commercial hubs.
  static const List<QatarCorridorPoint> qatarHubs = [
    QatarCorridorPoint(
      id: 'doha',
      nameAr: 'الدوحة',
      nameEn: 'Doha',
      lat: 25.2854,
      lng: 51.5310,
      aliases: ['doha', 'الدوحة', 'الدوحه', 'مشيرب', 'msheireb', 'كورنيش', 'corniche'],
    ),
    QatarCorridorPoint(
      id: 'lusail',
      nameAr: 'لوسيل',
      nameEn: 'Lusail',
      lat: 25.4195,
      lng: 51.4900,
      aliases: ['lusail', 'لوسيل', 'مدينة لوسيل', 'lusail city', 'مارينا لوسيل', 'بوليڤارد'],
    ),
    QatarCorridorPoint(
      id: 'al_khor',
      nameAr: 'الخور',
      nameEn: 'Al Khor',
      lat: 25.6804,
      lng: 51.4969,
      aliases: ['al khor', 'alkhor', 'al-khor', 'الخور', 'الذخيرة', 'al thakhira'],
    ),
    QatarCorridorPoint(
      id: 'al_wakrah',
      nameAr: 'الوكرة',
      nameEn: 'Al Wakrah',
      lat: 25.1715,
      lng: 51.6034,
      aliases: ['al wakrah', 'al wakra', 'wakrah', 'wakra', 'الوكرة', 'الوكره', 'الوكير', 'al wukair'],
    ),
    QatarCorridorPoint(
      id: 'al_rayyan',
      nameAr: 'الريان',
      nameEn: 'Al Rayyan',
      lat: 25.2919,
      lng: 51.4244,
      aliases: ['al rayyan', 'rayyan', 'الريان', 'معيذر', 'muaither', 'أسباير', 'aspire'],
    ),
    QatarCorridorPoint(
      id: 'industrial_area',
      nameAr: 'المنطقة الصناعية',
      nameEn: 'Industrial Area',
      lat: 25.1973,
      lng: 51.4347,
      aliases: [
        'industrial area',
        'industrial',
        'المنطقة الصناعية',
        'المنطقه الصناعيه',
        'الصناعية',
        'الصناعيه',
        'شارع سلوى',
        'salwa',
      ],
    ),
    QatarCorridorPoint(
      id: 'education_city',
      nameAr: 'المدينة التعليمية',
      nameEn: 'Education City',
      lat: 25.3145,
      lng: 51.4397,
      aliases: [
        'education city',
        'المدينة التعليمية',
        'المدينه التعليميه',
        'مؤسسة قطر',
        'qatar foundation',
        'جامعة قطر',
      ],
    ),
    QatarCorridorPoint(
      id: 'west_bay',
      nameAr: 'الخليج الغربي',
      nameEn: 'West Bay',
      lat: 25.3248,
      lng: 51.5310,
      aliases: ['west bay', 'westbay', 'الخليج الغربي', 'الدفنة', 'الدفنه', 'dafna', 'al dafna'],
    ),
    QatarCorridorPoint(
      id: 'the_pearl',
      nameAr: 'اللؤلؤة',
      nameEn: 'The Pearl',
      lat: 25.3712,
      lng: 51.5515,
      aliases: ['the pearl', 'pearl', 'pearl qatar', 'اللؤلؤة', 'اللؤلؤه', 'جزيرة اللؤلؤة'],
    ),
    QatarCorridorPoint(
      id: 'katara',
      nameAr: 'كتارا',
      nameEn: 'Katara',
      lat: 25.3596,
      lng: 51.5262,
      aliases: ['katara', 'كتارا', 'الحي الثقافي'],
    ),
    QatarCorridorPoint(
      id: 'mesaieed',
      nameAr: 'مسيعيد',
      nameEn: 'Mesaieed',
      lat: 24.9923,
      lng: 51.5508,
      aliases: ['mesaieed', 'um said', 'umm said', 'مسيعيد', 'أم سعيد', 'ام سعيد'],
    ),
    QatarCorridorPoint(
      id: 'dukhan',
      nameAr: 'دخان',
      nameEn: 'Dukhan',
      lat: 25.4258,
      lng: 50.7834,
      aliases: ['dukhan', 'دخان', 'الشيحانية', 'al shahaniya', 'shahaniya'],
    ),
    QatarCorridorPoint(
      id: 'al_shamal',
      nameAr: 'الشمال',
      nameEn: 'Al Shamal',
      lat: 26.1293,
      lng: 51.2009,
      aliases: ['al shamal', 'shamal', 'madinat ash shamal', 'الشمال', 'مدينة الشمال', 'الرويس', 'ruwais'],
    ),
    QatarCorridorPoint(
      id: 'hamad_airport',
      nameAr: 'مطار حمد الدولي',
      nameEn: 'Hamad International Airport',
      lat: 25.2731,
      lng: 51.6081,
      aliases: [
        'hamad international airport',
        'hamad airport',
        'airport',
        'hia',
        'مطار حمد الدولي',
        'مطار حمد',
        'المطار',
      ],
    ),
    QatarCorridorPoint(
      id: 'al_sadd',
      nameAr: 'السد',
      nameEn: 'Al Sadd',
      lat: 25.2836,
      lng: 51.5037,
      aliases: ['al sadd', 'sadd', 'السد', 'بن محمود', 'bin mahmoud'],
    ),
    QatarCorridorPoint(
      id: 'al_gharrafa',
      nameAr: 'الغرافة',
      nameEn: 'Al Gharrafa',
      lat: 25.3292,
      lng: 51.4648,
      aliases: ['al gharrafa', 'gharrafa', 'الغرافة', 'الغرافه', 'الخريطيات', 'al kheesa'],
    ),
    QatarCorridorPoint(
      id: 'umm_salal',
      nameAr: 'أم صلال',
      nameEn: 'Umm Salal',
      lat: 25.4167,
      lng: 51.4044,
      aliases: ['umm salal', 'um salal', 'أم صلال', 'ام صلال', 'أم صلال محمد', 'أم صلال علي'],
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
