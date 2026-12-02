import 'dart:math' as math;

import '../../data/models/booking_model.dart';
import '../../data/models/parcel_model.dart';
import '../../data/models/ride_model.dart';

/// Immutable GPS coordinate for a Qatar corridor or logistics hub.
class QatarCorridorCoord {
  final String code;
  final String nameAr;
  final String nameEn;
  final double lat;
  final double lng;
  final List<String> aliases;

  const QatarCorridorCoord({
    required this.code,
    required this.nameAr,
    required this.nameEn,
    required this.lat,
    required this.lng,
    required this.aliases,
  });
}

/// Deterministic compatibility & haversine detour assessment for a passenger
/// seat booking or route parcel against a driver's published [RideModel].
class TripDetourAssessment {
  final bool isOnRoute;
  final int extraMinutes;
  final bool fitsCapacity;
  final double payoutQar;
  final double platformFeeQar;
  final double netPayoutQar;
  final bool isParcel;

  const TripDetourAssessment({
    required this.isOnRoute,
    required this.extraMinutes,
    required this.fitsCapacity,
    required this.payoutQar,
    required this.platformFeeQar,
    required this.netPayoutQar,
    required this.isParcel,
  });

  /// Bilingual route compatibility chip (`على طريقك` / `On your route`).
  String routeChip({required bool isAr}) {
    if (isOnRoute) {
      return isAr ? 'على طريقك' : 'On your route';
    }
    return isAr ? 'انحراف خارج المسار' : 'Off main route';
  }

  /// Bilingual detour duration chip (`+X دقائق إضافية` / `+X extra min`).
  String detourChip({required bool isAr}) {
    return isAr ? '+$extraMinutes دقائق إضافية' : '+$extraMinutes extra min';
  }

  /// Bilingual vehicle capacity chip (`مناسب للمساحة المتاحة` / `Fits capacity`).
  String capacityChip({required bool isAr}) {
    if (fitsCapacity) {
      return isAr ? 'مناسب للمساحة المتاحة' : 'Fits capacity';
    }
    return isAr ? 'يتجاوز السعة المتاحة' : 'Exceeds capacity';
  }

  /// Deterministic plain-language compatibility chips (never fake KYC badges).
  List<String> compatibilityChips({required bool isAr}) => <String>[
        routeChip(isAr: isAr),
        detourChip(isAr: isAr),
        capacityChip(isAr: isAr),
      ];

  List<String> get chipsAr => compatibilityChips(isAr: true);
  List<String> get chipsEn => compatibilityChips(isAr: false);
}

/// A single ordered stop along a driver's combined passenger + parcel journey.
class PlannedTripStop {
  final int order;
  final String title;
  final String subtitle;
  final String city;
  final bool isParcel;
  final bool isPickup;
  final String statusLabel;
  final double payoutQar;
  final bool isTerminal;
  final int seatsCount;

  const PlannedTripStop({
    required this.order,
    required this.title,
    required this.subtitle,
    required this.city,
    required this.isParcel,
    required this.isPickup,
    required this.statusLabel,
    required this.payoutQar,
    this.isTerminal = false,
    this.seatsCount = 0,
  });
}

/// Complete multi-stop manifest & real earnings summary for a driver's trip.
class CombinedJourneyPlan {
  final List<PlannedTripStop> stops;
  final int acceptedPassengersSeats;
  final int totalSeats;
  final int acceptedParcelsCount;
  final int totalExtraMinutes;
  final double grossEarningsQar;
  final double platformFeeQar;
  final double netEarningsQar;

  const CombinedJourneyPlan({
    required this.stops,
    required this.acceptedPassengersSeats,
    required this.totalSeats,
    required this.acceptedParcelsCount,
    required this.totalExtraMinutes,
    required this.grossEarningsQar,
    required this.platformFeeQar,
    required this.netEarningsQar,
  });

  bool get hasAcceptedItems =>
      acceptedPassengersSeats > 0 || acceptedParcelsCount > 0;
}

/// Potential earnings preview for `PublishRideScreen` before publishing.
class CombinedEarningsPreview {
  final double seatsGrossQar;
  final double parcelGrossQar;
  final double grossEarningsQar;
  final double platformFeeQar;
  final double netEarningsQar;

  const CombinedEarningsPreview({
    required this.seatsGrossQar,
    required this.parcelGrossQar,
    required this.grossEarningsQar,
    required this.platformFeeQar,
    required this.netEarningsQar,
  });
}

/// Self-contained Qatar corridor stop planner, haversine detour calculator,
/// and combined passenger + parcel earnings engine.
class TripStopPlanner {
  TripStopPlanner._();

  /// Official platform commission rates (11% shared seats, 18% route parcels).
  static const double ridePlatformFeeRate = 0.11;
  static const double parcelPlatformFeeRate = 0.18;

  static const double _earthRadiusKm = 6371.0;
  static const double _roadTortuosityFactor = 1.22;
  static const double _avgCorridorKmPerMin = 1.0833; // ~65 km/h expressway/urban mix

  /// Real GPS coordinates for Qatar municipalities, expressway corridors, and hubs.
  static const List<QatarCorridorCoord> qatarCorridors = <QatarCorridorCoord>[
    QatarCorridorCoord(
      code: 'doha',
      nameAr: 'الدوحة',
      nameEn: 'Doha',
      lat: 25.2854,
      lng: 51.5310,
      aliases: <String>[
        'doha',
        'الدوحة',
        'الدوحه',
        'مشيرب',
        'msheireb',
        'سوق واقف',
        'souq waqif',
        'الكورنيش',
        'corniche',
        'بلدية الدوحة',
      ],
    ),
    QatarCorridorCoord(
      code: 'lusail',
      nameAr: 'لوسيل',
      nameEn: 'Lusail',
      lat: 25.4195,
      lng: 51.5030,
      aliases: <String>[
        'lusail',
        'لوسيل',
        'مارينا لوسيل',
        'lusail marina',
        'جبل ثعيلب',
        'fox hills',
        'درب لوسيل',
      ],
    ),
    QatarCorridorCoord(
      code: 'al_khor',
      nameAr: 'الخور',
      nameEn: 'Al Khor',
      lat: 25.6804,
      lng: 51.4969,
      aliases: <String>[
        'al khor',
        'alkhor',
        'الخور',
        'الذخيرة',
        'الذخيره',
        'al thakhira',
        'رأس لفان',
        'راس لفان',
        'ras laffan',
        'بلدية الخور',
      ],
    ),
    QatarCorridorCoord(
      code: 'al_wakrah',
      nameAr: 'الوكرة',
      nameEn: 'Al Wakrah',
      lat: 25.1715,
      lng: 51.6034,
      aliases: <String>[
        'al wakrah',
        'wakrah',
        'الوكرة',
        'الوكره',
        'الوكير',
        'al wukair',
        'بلدية الوكرة',
      ],
    ),
    QatarCorridorCoord(
      code: 'al_rayyan',
      nameAr: 'الريان',
      nameEn: 'Al Rayyan',
      lat: 25.2919,
      lng: 51.4244,
      aliases: <String>[
        'al rayyan',
        'rayyan',
        'الريان',
        'معيذر',
        'muaither',
        'الوعب',
        'al waab',
        'العزيزية',
        'بلدية الريان',
      ],
    ),
    QatarCorridorCoord(
      code: 'industrial_area',
      nameAr: 'المنطقة الصناعية',
      nameEn: 'Industrial Area',
      lat: 25.1850,
      lng: 51.4390,
      aliases: <String>[
        'industrial area',
        'industrial',
        'المنطقة الصناعية',
        'المنطقه الصناعيه',
        'الصناعية',
        'الصناعيه',
        'بركة العوامر',
      ],
    ),
    QatarCorridorCoord(
      code: 'education_city',
      nameAr: 'المدينة التعليمية',
      nameEn: 'Education City',
      lat: 25.3138,
      lng: 51.4393,
      aliases: <String>[
        'education city',
        'المدينة التعليمية',
        'المدينه التعليميه',
        'مؤسسة قطر',
        'qatar foundation',
      ],
    ),
    QatarCorridorCoord(
      code: 'west_bay',
      nameAr: 'الدفنة',
      nameEn: 'West Bay',
      lat: 25.3245,
      lng: 51.5305,
      aliases: <String>[
        'west bay',
        'al dafna',
        'dafna',
        'الدفنة',
        'الدفنه',
        'الخليج الغربي',
        'برج الدفنة',
      ],
    ),
    QatarCorridorCoord(
      code: 'the_pearl',
      nameAr: 'اللؤلؤة',
      nameEn: 'The Pearl',
      lat: 25.3685,
      lng: 51.5514,
      aliases: <String>[
        'the pearl',
        'pearl qatar',
        'pearl',
        'اللؤلؤة',
        'اللؤلؤه',
        'اللولوه',
        'بورتو أرابيا',
      ],
    ),
    QatarCorridorCoord(
      code: 'katara',
      nameAr: 'كتارا',
      nameEn: 'Katara',
      lat: 25.3582,
      lng: 51.5263,
      aliases: <String>[
        'katara',
        'كتارا',
        'الحي الثقافي',
      ],
    ),
    QatarCorridorCoord(
      code: 'mesaieed',
      nameAr: 'مسيعيد',
      nameEn: 'Mesaieed',
      lat: 24.9949,
      lng: 51.5489,
      aliases: <String>[
        'mesaieed',
        'مسيعيد',
        'ام سعيد',
        'أم سعيد',
      ],
    ),
    QatarCorridorCoord(
      code: 'dukhan',
      nameAr: 'دخان',
      nameEn: 'Dukhan',
      lat: 25.4249,
      lng: 50.7823,
      aliases: <String>[
        'dukhan',
        'دخان',
        'الشيحانية',
        'الشيحانيه',
        'al shahaniya',
        'أبو سمرة',
        'ابو سمره',
        'abu samra',
      ],
    ),
    QatarCorridorCoord(
      code: 'al_shamal',
      nameAr: 'الشمال',
      nameEn: 'Al Shamal',
      lat: 26.1182,
      lng: 51.2157,
      aliases: <String>[
        'al shamal',
        'shamal',
        'الشمال',
        'مدينة الشمال',
        'بلدية الشمال',
        'الرويس',
        'al ruwais',
      ],
    ),
    QatarCorridorCoord(
      code: 'hamad_airport',
      nameAr: 'مطار حمد الدولي',
      nameEn: 'Hamad Airport',
      lat: 25.2731,
      lng: 51.6081,
      aliases: <String>[
        'hamad airport',
        'hamad int',
        'مطار حمد الدولي',
        'مطار حمد',
        'المطار',
        'airport',
        'hia',
      ],
    ),
    QatarCorridorCoord(
      code: 'al_sadd',
      nameAr: 'السد',
      nameEn: 'Al Sadd',
      lat: 25.2804,
      lng: 51.4988,
      aliases: <String>[
        'al sadd',
        'sadd',
        'السد',
        'بن محمود',
        'bin mahmoud',
      ],
    ),
    QatarCorridorCoord(
      code: 'al_gharrafa',
      nameAr: 'الغرافة',
      nameEn: 'Al Gharrafa',
      lat: 25.3396,
      lng: 51.4547,
      aliases: <String>[
        'al gharrafa',
        'al gharafa',
        'gharrafa',
        'gharafa',
        'الغرافة',
        'الغرافه',
        'دحيل',
        'duhail',
      ],
    ),
    QatarCorridorCoord(
      code: 'umm_salal',
      nameAr: 'أم صلال',
      nameEn: 'Umm Salal',
      lat: 25.4169,
      lng: 51.4046,
      aliases: <String>[
        'umm salal',
        'أم صلال',
        'ام صلال',
        'الضعاين',
        'al daayen',
        'الخريطيات',
        'بلدية أم صلال',
        'بلدية الضعاين',
      ],
    ),
  ];

  static String _normalizePlaceText(String input) {
    return input
        .trim()
        .toLowerCase()
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و');
  }

  /// Resolves any Arabic or English Qatar city/district/landmark label to its
  /// real corridor GPS coordinate (falling back deterministically to Doha).
  static QatarCorridorCoord resolveCorridor(String rawPlace) {
    final norm = _normalizePlaceText(rawPlace);
    if (norm.isEmpty) return qatarCorridors.first;

    // 1. Exact alias match
    for (final hub in qatarCorridors) {
      for (final alias in hub.aliases) {
        if (_normalizePlaceText(alias) == norm) {
          return hub;
        }
      }
    }

    // 2. Longest-alias substring match (e.g. "محطة مترو الوكرة" -> Al Wakrah)
    QatarCorridorCoord? bestHub;
    int bestLen = 0;
    for (final hub in qatarCorridors) {
      for (final alias in hub.aliases) {
        final normAlias = _normalizePlaceText(alias);
        if (normAlias.isNotEmpty &&
            norm.contains(normAlias) &&
            normAlias.length > bestLen) {
          bestHub = hub;
          bestLen = normAlias.length;
        }
      }
    }
    return bestHub ?? qatarCorridors.first;
  }

  /// Great-circle Haversine distance in kilometers between two coordinates.
  static double haversineKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final dLat = _degToRad(lat2 - lat1);
    final dLng = _degToRad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return _earthRadiusKm * c;
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);

  static double _hubDistKm(QatarCorridorCoord a, QatarCorridorCoord b) {
    if (a.code == b.code) return 0.0;
    return haversineKm(a.lat, a.lng, b.lat, b.lng);
  }

  /// Parses driver's configured Maximum Detour Tolerance (`+5 د`..`+20 د`) from
  /// [RideModel.notes] when present, defaulting to `15` minutes.
  static int parseMaxDetourMinutes(String? notes) {
    if (notes == null || notes.trim().isEmpty) return 15;
    final norm = _normalizeDigits(notes);
    final match = RegExp(
      r'(?:أقصى انحراف|اقصى انحراف|max detour)[^0-9]*\+?\s*(\d{1,2})',
      caseSensitive: false,
    ).firstMatch(norm);
    if (match != null) {
      final parsed = int.tryParse(match.group(1)!);
      if (parsed != null && parsed >= 5 && parsed <= 60) return parsed;
    }
    return 15;
  }

  /// Parses driver's configured Cargo Weight Capacity (`15`/`30`/`40` kg) from
  /// [RideModel.notes] when present, defaulting to `30` kg.
  static int parseCargoCapacityKg(String? notes) {
    if (notes == null || notes.trim().isEmpty) return 30;
    final norm = _normalizeDigits(notes);
    final match = RegExp(
      r'(?:سعة الأمتعة|سعه الامتعه|cargo capacity)[^0-9]*(\d{1,3})',
      caseSensitive: false,
    ).firstMatch(norm);
    if (match != null) {
      final parsed = int.tryParse(match.group(1)!);
      if (parsed != null && parsed >= 5 && parsed <= 200) return parsed;
    }
    return 30;
  }

  static String _normalizeDigits(String raw) {
    const ar = '٠١٢٣٤٥٦٧٨٩';
    var out = raw;
    for (int i = 0; i < 10; i++) {
      out = out.replaceAll(ar[i], '$i');
    }
    return out;
  }

  static int _parcelSizeRank(String? code) {
    switch ((code ?? '').trim().toLowerCase()) {
      case 'envelope':
        return 1;
      case 'small':
        return 2;
      case 'medium':
        return 3;
      case 'large':
        return 4;
      default:
        return 3;
    }
  }

  static int _computeSingleItemExtraMinutes({
    required QatarCorridorCoord origin,
    required QatarCorridorCoord dest,
    required QatarCorridorCoord? stopover,
    required QatarCorridorCoord itemFrom,
    required QatarCorridorCoord itemTo,
  }) {
    final double baseKm = stopover == null
        ? _hubDistKm(origin, dest)
        : _hubDistKm(origin, stopover) + _hubDistKm(stopover, dest);

    double withItemKm;
    if (stopover == null) {
      withItemKm = _hubDistKm(origin, itemFrom) +
          _hubDistKm(itemFrom, itemTo) +
          _hubDistKm(itemTo, dest);
    } else {
      final opt1 = _hubDistKm(origin, stopover) +
          _hubDistKm(stopover, itemFrom) +
          _hubDistKm(itemFrom, itemTo) +
          _hubDistKm(itemTo, dest);
      final opt2 = _hubDistKm(origin, itemFrom) +
          _hubDistKm(itemFrom, stopover) +
          _hubDistKm(stopover, itemTo) +
          _hubDistKm(itemTo, dest);
      final opt3 = _hubDistKm(origin, itemFrom) +
          _hubDistKm(itemFrom, itemTo) +
          _hubDistKm(itemTo, stopover) +
          _hubDistKm(stopover, dest);
      withItemKm = math.min(opt1, math.min(opt2, opt3));
    }

    final extraRoadKm =
        math.max(0.0, withItemKm - baseKm) * _roadTortuosityFactor;
    final driveDetourMin = (extraRoadKm / _avgCorridorKmPerMin).round();

    final sameStart = itemFrom.code == origin.code;
    final sameEnd = itemTo.code == dest.code;
    final handoverBufferMin = (sameStart && sameEnd) ? 2 : 3;
    return driveDetourMin + handoverBufferMin;
  }

  /// Evaluates route compatibility, deterministic Haversine detour time,
  /// capacity fit, and bilingual plain-language chips for a ride/parcel request.
  static TripDetourAssessment assessItemForRide({
    required RideModel ride,
    required String itemFrom,
    required String itemTo,
    required double payoutQar,
    required bool isParcel,
    int requestedSeats = 1,
    double itemWeightKg = 2.0,
    String? parcelSizeCode,
    int? maxDetourMinutesOverride,
  }) {
    final origin = resolveCorridor(ride.fromCity);
    final dest = resolveCorridor(ride.toCity);
    final stopover =
        (ride.stopoverCity != null && ride.stopoverCity!.trim().isNotEmpty)
            ? resolveCorridor(ride.stopoverCity!)
            : null;
    final pFrom =
        resolveCorridor(itemFrom.trim().isNotEmpty ? itemFrom : ride.fromCity);
    final pTo =
        resolveCorridor(itemTo.trim().isNotEmpty ? itemTo : ride.toCity);

    final extraMinutes = _computeSingleItemExtraMinutes(
      origin: origin,
      dest: dest,
      stopover: stopover,
      itemFrom: pFrom,
      itemTo: pTo,
    );

    final maxDetour =
        maxDetourMinutesOverride ?? parseMaxDetourMinutes(ride.notes);
    final isOnRoute = extraMinutes <= maxDetour;

    final bool fitsCapacity;
    if (isParcel) {
      final maxCargoKg = parseCargoCapacityKg(ride.notes).toDouble();
      final sizeFits = ride.maxParcelSize == null ||
          parcelSizeCode == null ||
          _parcelSizeRank(parcelSizeCode) <=
              _parcelSizeRank(ride.maxParcelSize);
      fitsCapacity =
          ride.acceptsParcels && itemWeightKg <= maxCargoKg && sizeFits;
    } else {
      final needed = requestedSeats < 1 ? 1 : requestedSeats;
      fitsCapacity = ride.remainingSeats >= needed;
    }

    final feeRate = isParcel ? parcelPlatformFeeRate : ridePlatformFeeRate;
    final safePayout = payoutQar < 0 ? 0.0 : payoutQar;
    final fee = double.parse((safePayout * feeRate).toStringAsFixed(2));
    final net = double.parse((safePayout - fee).toStringAsFixed(2));

    return TripDetourAssessment(
      isOnRoute: isOnRoute,
      extraMinutes: extraMinutes,
      fitsCapacity: fitsCapacity,
      payoutQar: safePayout,
      platformFeeQar: fee,
      netPayoutQar: net,
      isParcel: isParcel,
    );
  }

  /// Computes live gross & net earnings preview for `PublishRideScreen`.
  static CombinedEarningsPreview estimatePotentialEarnings({
    required int seatsCount,
    required double pricePerSeatQar,
    required bool acceptsParcels,
    required double parcelFeeQar,
  }) {
    final cleanSeats = seatsCount < 0 ? 0 : seatsCount;
    final cleanSeatPrice = pricePerSeatQar < 0 ? 0.0 : pricePerSeatQar;
    final cleanParcelFee =
        (acceptsParcels && parcelFeeQar > 0) ? parcelFeeQar : 0.0;

    final seatsGross = cleanSeats * cleanSeatPrice;
    final parcelGross = cleanParcelFee;
    final gross = seatsGross + parcelGross;
    final fee = double.parse(
      ((seatsGross * ridePlatformFeeRate) +
              (parcelGross * parcelPlatformFeeRate))
          .toStringAsFixed(2),
    );
    final net = double.parse((gross - fee).toStringAsFixed(2));

    return CombinedEarningsPreview(
      seatsGrossQar: seatsGross,
      parcelGrossQar: parcelGross,
      grossEarningsQar: gross,
      platformFeeQar: fee,
      netEarningsQar: net,
    );
  }

  /// Builds the ordered Combined Journey & Multi-Stop Plan:
  /// `Origin departure -> Passenger/Parcel pickups -> Drop-offs -> Final destination`
  /// and computes combined Gross, Platform Fee (`11%` seats + `18%` parcels), and Net QAR.
  static CombinedJourneyPlan buildCombinedJourneyPlan({
    required RideModel ride,
    required List<BookingModel> acceptedBookings,
    required List<ParcelModel> acceptedParcels,
    required bool isAr,
  }) {
    final originCoord = resolveCorridor(ride.fromCity);
    final destCoord = resolveCorridor(ride.toCity);
    final stopoverCoord =
        (ride.stopoverCity != null && ride.stopoverCity!.trim().isNotEmpty)
            ? resolveCorridor(ride.stopoverCity!)
            : null;

    final rawPickups = <_SortableStopCandidate>[];
    final rawDropoffs = <_SortableStopCandidate>[];

    double seatsGross = 0.0;
    int seatsBooked = 0;

    for (final b in acceptedBookings) {
      final seats = b.seats < 1 ? 1 : b.seats;
      seatsBooked += seats;
      final bookingPayout = b.totalPrice > 0
          ? b.totalPrice.toDouble()
          : (seats * ride.pricePerSeat).toDouble();
      seatsGross += bookingPayout;

      final pName = b.passengerName.trim().isNotEmpty
          ? b.passengerName.trim()
          : (isAr ? 'راكب مشوار' : 'MASHWAR Passenger');
      final pickupCity = b.pickupLocation.trim().isNotEmpty
          ? b.pickupLocation.trim()
          : ride.fromCity;
      final dropoffCity = b.dropoffLocation.trim().isNotEmpty
          ? b.dropoffLocation.trim()
          : ride.toCity;

      final pickupCoord = resolveCorridor(pickupCity);
      final dropoffCoord = resolveCorridor(dropoffCity);

      rawPickups.add(
        _SortableStopCandidate(
          coord: pickupCoord,
          distFromOriginKm: _hubDistKm(originCoord, pickupCoord),
          tieKey: '0_${b.id}',
          title: isAr
              ? 'صعود: $pName ($seats مقاعد)'
              : 'Pickup: $pName ($seats seat${seats > 1 ? 's' : ''})',
          subtitle: pickupCity,
          city: pickupCity,
          isParcel: false,
          isPickup: true,
          statusLabel: b.status == BookingStatus.active
              ? (isAr ? 'على متن الرحلة' : 'On board')
              : (isAr ? 'صعود مؤكد' : 'Confirmed'),
          payoutQar: bookingPayout,
          seatsCount: seats,
        ),
      );

      rawDropoffs.add(
        _SortableStopCandidate(
          coord: dropoffCoord,
          distFromOriginKm: _hubDistKm(originCoord, dropoffCoord),
          tieKey: '0_${b.id}',
          title: isAr ? 'نزول: $pName' : 'Drop-off: $pName',
          subtitle: dropoffCity,
          city: dropoffCity,
          isParcel: false,
          isPickup: false,
          statusLabel: b.status == BookingStatus.completed
              ? (isAr ? 'وصل بالسلامة' : 'Completed')
              : (isAr ? 'محطة نزول' : 'Drop-off'),
          payoutQar: 0.0,
          seatsCount: seats,
        ),
      );
    }

    double parcelsGross = 0.0;
    for (final p in acceptedParcels) {
      final fee = p.fee < 0 ? 0.0 : p.fee.toDouble();
      parcelsGross += fee;

      final pFrom = (p.fromCity != null && p.fromCity!.trim().isNotEmpty)
          ? p.fromCity!.trim()
          : ride.fromCity;
      final pTo = (p.toCity != null && p.toCity!.trim().isNotEmpty)
          ? p.toCity!.trim()
          : ride.toCity;
      final desc = p.description.trim().isNotEmpty
          ? p.description.trim()
          : (isAr ? 'طرد موثق' : 'Route Parcel');
      final receiver = p.receiverName.trim().isNotEmpty
          ? p.receiverName.trim()
          : (isAr ? 'المستلم' : 'Recipient');

      final pickupCoord = resolveCorridor(pFrom);
      final dropoffCoord = resolveCorridor(pTo);

      final pickedUp = p.status.index >= ParcelStatusStep.handedOver.index;
      final delivered = p.status == ParcelStatusStep.delivered;

      rawPickups.add(
        _SortableStopCandidate(
          coord: pickupCoord,
          distFromOriginKm: _hubDistKm(originCoord, pickupCoord),
          tieKey: '1_${p.id}',
          title: isAr ? 'استلام طرد: $desc' : 'Parcel Pickup: $desc',
          subtitle: isAr
              ? '$pFrom · ${p.sizeLabel(true)}'
              : '$pFrom · ${p.sizeLabel(false)}',
          city: pFrom,
          isParcel: true,
          isPickup: true,
          statusLabel: pickedUp
              ? (isAr ? 'في عهدتك' : 'Picked up')
              : (isAr ? 'كود الاستلام' : 'Pickup OTP'),
          payoutQar: fee,
        ),
      );

      rawDropoffs.add(
        _SortableStopCandidate(
          coord: dropoffCoord,
          distFromOriginKm: _hubDistKm(originCoord, dropoffCoord),
          tieKey: '1_${p.id}',
          title: isAr ? 'تسليم طرد: $receiver' : 'Parcel Drop-off: $receiver',
          subtitle: isAr ? '$pTo · $desc' : '$pTo · $desc',
          city: pTo,
          isParcel: true,
          isPickup: false,
          statusLabel: delivered
              ? (isAr ? 'تم التسليم' : 'Delivered')
              : (isAr ? 'كود التسليم' : 'Delivery OTP'),
          payoutQar: 0.0,
        ),
      );
    }

    int compareCandidates(_SortableStopCandidate a, _SortableStopCandidate b) {
      final cmpDist = a.distFromOriginKm.compareTo(b.distFromOriginKm);
      if (cmpDist != 0) return cmpDist;
      return a.tieKey.compareTo(b.tieKey);
    }

    rawPickups.sort(compareCandidates);
    rawDropoffs.sort(compareCandidates);

    final orderedStops = <PlannedTripStop>[];
    int nextOrder = 1;

    // 1. Origin departure
    final cleanOriginCity =
        ride.fromCity.trim().isNotEmpty ? ride.fromCity.trim() : 'الدوحة';
    orderedStops.add(
      PlannedTripStop(
        order: nextOrder++,
        title: isAr
            ? 'نقطة الانطلاق: $cleanOriginCity'
            : 'Origin Departure: $cleanOriginCity',
        subtitle: ride.pickupPoint.trim().isNotEmpty
            ? '${ride.pickupPoint.trim()} · ${ride.departureTime}'
            : ride.departureTime,
        city: cleanOriginCity,
        isParcel: false,
        isPickup: true,
        statusLabel: ride.isInTransit
            ? (isAr ? 'انطلقت' : 'Departed')
            : (isAr ? 'البداية' : 'Start'),
        payoutQar: 0.0,
        isTerminal: true,
      ),
    );

    // 2. Passenger & Parcel Pickups
    for (final c in rawPickups) {
      orderedStops.add(c.toPlannedStop(nextOrder++));
    }

    // 3. Passenger & Parcel Drop-offs
    for (final c in rawDropoffs) {
      orderedStops.add(c.toPlannedStop(nextOrder++));
    }

    // 4. Final destination
    final cleanDestCity =
        ride.toCity.trim().isNotEmpty ? ride.toCity.trim() : 'الخور';
    orderedStops.add(
      PlannedTripStop(
        order: nextOrder++,
        title: isAr
            ? 'الوجهة النهائية: $cleanDestCity'
            : 'Final Destination: $cleanDestCity',
        subtitle: ride.dropoffPoint.trim().isNotEmpty
            ? ride.dropoffPoint.trim()
            : cleanDestCity,
        city: cleanDestCity,
        isParcel: false,
        isPickup: false,
        statusLabel: ride.isCompleted
            ? (isAr ? 'مكتملة' : 'Arrived')
            : (isAr ? 'الوصول' : 'Finish'),
        payoutQar: 0.0,
        isTerminal: true,
      ),
    );

    // Compute total Haversine detour across the ordered corridor sequence
    final double baseKm = stopoverCoord == null
        ? _hubDistKm(originCoord, destCoord)
        : _hubDistKm(originCoord, stopoverCoord) +
            _hubDistKm(stopoverCoord, destCoord);

    final sequenceCoords = <QatarCorridorCoord>[
      originCoord,
      for (final c in rawPickups) c.coord,
      for (final c in rawDropoffs) c.coord,
      destCoord,
    ];
    double sequenceKm = 0.0;
    for (int i = 0; i < sequenceCoords.length - 1; i++) {
      sequenceKm += _hubDistKm(sequenceCoords[i], sequenceCoords[i + 1]);
    }

    final hasItems = acceptedBookings.isNotEmpty || acceptedParcels.isNotEmpty;
    int totalExtraMin = 0;
    if (hasItems) {
      final extraRoadKm =
          math.max(0.0, sequenceKm - baseKm) * _roadTortuosityFactor;
      final driveExtra = (extraRoadKm / _avgCorridorKmPerMin).round();
      final stopHandoverBuffer =
          (acceptedBookings.length + acceptedParcels.length) * 2;
      totalExtraMin = driveExtra + stopHandoverBuffer;
    }

    final resolvedTotalSeats = math.max(
      ride.totalSeats,
      math.max(seatsBooked, ride.remainingSeats),
    );
    final gross = seatsGross + parcelsGross;
    final platformFee = double.parse(
      ((seatsGross * ridePlatformFeeRate) +
              (parcelsGross * parcelPlatformFeeRate))
          .toStringAsFixed(2),
    );
    final net = double.parse((gross - platformFee).toStringAsFixed(2));

    return CombinedJourneyPlan(
      stops: orderedStops,
      acceptedPassengersSeats: seatsBooked,
      totalSeats: resolvedTotalSeats < 1 ? 1 : resolvedTotalSeats,
      acceptedParcelsCount: acceptedParcels.length,
      totalExtraMinutes: totalExtraMin,
      grossEarningsQar: gross,
      platformFeeQar: platformFee,
      netEarningsQar: net,
    );
  }
}

class _SortableStopCandidate {
  final QatarCorridorCoord coord;
  final double distFromOriginKm;
  final String tieKey;
  final String title;
  final String subtitle;
  final String city;
  final bool isParcel;
  final bool isPickup;
  final String statusLabel;
  final double payoutQar;
  final int seatsCount;

  const _SortableStopCandidate({
    required this.coord,
    required this.distFromOriginKm,
    required this.tieKey,
    required this.title,
    required this.subtitle,
    required this.city,
    required this.isParcel,
    required this.isPickup,
    required this.statusLabel,
    required this.payoutQar,
    this.seatsCount = 0,
  });

  PlannedTripStop toPlannedStop(int order) => PlannedTripStop(
        order: order,
        title: title,
        subtitle: subtitle,
        city: city,
        isParcel: isParcel,
        isPickup: isPickup,
        statusLabel: statusLabel,
        payoutQar: payoutQar,
        seatsCount: seatsCount,
      );
}

/// Top-level convenience forwarders matching Section 9/10 blueprint signatures.
TripDetourAssessment assessItemForRide({
  required RideModel ride,
  required String itemFrom,
  required String itemTo,
  required double payoutQar,
  required bool isParcel,
  int requestedSeats = 1,
  double itemWeightKg = 2.0,
  String? parcelSizeCode,
}) =>
    TripStopPlanner.assessItemForRide(
      ride: ride,
      itemFrom: itemFrom,
      itemTo: itemTo,
      payoutQar: payoutQar,
      isParcel: isParcel,
      requestedSeats: requestedSeats,
      itemWeightKg: itemWeightKg,
      parcelSizeCode: parcelSizeCode,
    );

CombinedJourneyPlan buildCombinedJourneyPlan({
  required RideModel ride,
  required List<BookingModel> acceptedBookings,
  required List<ParcelModel> acceptedParcels,
  required bool isAr,
}) =>
    TripStopPlanner.buildCombinedJourneyPlan(
      ride: ride,
      acceptedBookings: acceptedBookings,
      acceptedParcels: acceptedParcels,
      isAr: isAr,
    );
