import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../core/config/app_environment.dart';
import '../data/mock_data.dart';
import '../data/models/booking_model.dart';
import '../data/models/ride_model.dart';
import '../data/repositories/app_repositories.dart';
import '../data/repositories/contracts/i_rides_repository.dart';
import '../data/repositories/firebase_notification_writer.dart';
import '../data/repositories/implementations/firebase/firebase_rides_repository.dart';
import '../data/services/qatar_city_matcher.dart';

enum RideMode {
  seats, // مقاعد
  parcels, // طرود
}

enum SortOption {
  closestTime, // الأقرب وقتاً
  cheapest, // الأرخص
}

class RideRatingRecord {
  final String rideId;
  final String driverName;
  final int rating;
  final List<String> tags;
  final int tipAmount;
  final String comment;
  final bool isParcel;
  final DateTime submittedAt;

  const RideRatingRecord({
    required this.rideId,
    required this.driverName,
    required this.rating,
    this.tags = const [],
    this.tipAmount = 0,
    this.comment = '',
    this.isParcel = false,
    required this.submittedAt,
  });
}

class RidesProvider extends ChangeNotifier {
  static bool get _isLiveBackendMode =>
      AppEnvironment.isFirebaseRuntimeActive ||
      AppEnvironment.flavor != AppFlavor.development;

  static bool get _hasInitializedFirebaseApp {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  String? _boundUserId;
  RideMode _rideMode = RideMode.seats;
  String _fromCity = '';
  String _toCity = '';
  String _date = 'الجمعة 6 نوفمبر';
  int _seatsCount = 1;
  bool _isLoading = false;
  String? _lastError;

  // Search Filters
  SortOption _sortBy = SortOption.closestTime;
  String _timeSlot = 'أي وقت';
  bool _filterAcceptsParcels = false;
  bool _filterLadiesOnly = false;
  bool _filterInstantBooking = false;

  final List<RideModel> _allRides = [];
  final List<RideModel> _myPublishedRides = [];
  final List<RideModel> _bookedRides = [];
  final List<BookingModel> _driverBookings = [];
  final List<BookingModel> _passengerBookings = [];
  RideModel? _activeBooking;
  String? _activeBookingId;
  final Map<String, String> _bookingIdsByRideId = {};
  final Map<String, RideModel> _hydratedPassengerRidesById = {};
  final Set<String> _attemptedExternalRideHydrationIds = <String>{};
  final Map<String, DateTime> _pendingLocalPublishedRideIds = {};
  final Map<String, RideRatingRecord> _rideRatings = {};
  final Set<String> _inFlightBookingRideIds = <String>{};
  final Set<String> _sentDepartureReminderKeys = <String>{};

  StreamSubscription<List<RideModel>>? _publicRidesSub;
  StreamSubscription<List<RideModel>>? _myDriverRidesSub;
  StreamSubscription<List<BookingModel>>? _driverBookingsSub;
  StreamSubscription<List<BookingModel>>? _passengerBookingsSub;
  Timer? _departureReminderTimer;
  String? _activeStreamUid;

  RidesProvider({String? initialUserId})
      : _boundUserId =
            (initialUserId != null && initialUserId.trim().isNotEmpty)
                ? initialUserId.trim()
                : null {
    if (!_isLiveBackendMode) {
      _allRides.addAll(MockData.initialRides);
      _myPublishedRides.addAll([
        MockData.initialRides.first,
        if (MockData.initialRides.length > 4) MockData.initialRides[4],
      ]);
      _bookedRides.addAll([
        MockData.initialRides.first,
        if (MockData.initialRides.length > 1) MockData.initialRides[1],
        if (MockData.initialRides.last.status == 'completed')
          MockData.initialRides.last,
      ]);
      _activeBooking = MockData.initialRides.first;
    }
  }

  void _cancelLiveSubscriptions() {
    unawaited(_publicRidesSub?.cancel());
    unawaited(_myDriverRidesSub?.cancel());
    unawaited(_driverBookingsSub?.cancel());
    unawaited(_passengerBookingsSub?.cancel());
    _publicRidesSub = null;
    _myDriverRidesSub = null;
    _driverBookingsSub = null;
    _passengerBookingsSub = null;
    _activeStreamUid = null;
    _departureReminderTimer?.cancel();
    _departureReminderTimer = null;
  }

  void _bindLiveStreams(String uid) {
    if (!_isLiveBackendMode || AppEnvironment.useDevMocks) return;
    if (_activeStreamUid == uid && _publicRidesSub != null) return;
    _cancelLiveSubscriptions();
    _activeStreamUid = uid;

    final repo = AppRepositories.instance.rides;
    try {
      _publicRidesSub = repo.streamPublicRides().listen(
        (rides) {
          if (_isDisposed || _boundUserId != uid) return;
          final byId = <String, RideModel>{
            for (final r in rides)
              if (r.id.isNotEmpty) r.id: r,
          };
          for (final own in _myPublishedRides) {
            if (own.id.isNotEmpty) {
              byId.putIfAbsent(own.id, () => own);
            }
          }
          final passengerRideIds = _passengerBookings
              .map((b) => b.rideId.trim())
              .where((id) => id.isNotEmpty)
              .toSet();
          for (final id in passengerRideIds) {
            final hydrated = _hydratedPassengerRidesById[id];
            if (hydrated != null) {
              byId.putIfAbsent(id, () => hydrated);
            }
          }
          for (final booked in _bookedRides) {
            if (booked.id.isNotEmpty && passengerRideIds.contains(booked.id)) {
              byId.putIfAbsent(booked.id, () => booked);
            }
          }
          for (final existing in _allRides) {
            if (existing.id.isNotEmpty &&
                passengerRideIds.contains(existing.id)) {
              byId.putIfAbsent(existing.id, () => existing);
            }
          }
          _allRides
            ..clear()
            ..addAll(byId.values);
          _syncBookedRidesFromPassengerBookings();
          notifyListeners();
          _evaluateDepartureReminders();
        },
        onError: (Object e) {
          if (kDebugMode) {
            debugPrint('[RidesProvider] streamPublicRides error: $e');
          }
        },
      );

      _myDriverRidesSub = repo.streamMyDriverRides(uid).listen(
        (rides) {
          if (_isDisposed || _boundUserId != uid) return;
          _myPublishedRides
            ..clear()
            ..addAll(rides);
          for (final r in rides) {
            if (r.id.isEmpty) continue;
            _pendingLocalPublishedRideIds.remove(r.id);
            final idx = _allRides.indexWhere((x) => x.id == r.id);
            if (idx != -1) {
              _allRides[idx] = r;
            } else {
              _allRides.add(r);
            }
          }
          notifyListeners();
          _evaluateDepartureReminders();
        },
        onError: (Object e) {
          if (kDebugMode) {
            debugPrint('[RidesProvider] streamMyDriverRides error: $e');
          }
        },
      );

      _driverBookingsSub = repo.streamDriverBookings(uid).listen(
        (bookings) {
          if (_isDisposed || _boundUserId != uid) return;
          _driverBookings
            ..clear()
            ..addAll(bookings);
          notifyListeners();
          _evaluateDepartureReminders();
        },
        onError: (Object e) {
          if (kDebugMode) {
            debugPrint('[RidesProvider] streamDriverBookings error: $e');
          }
        },
      );

      _passengerBookingsSub = repo.streamPassengerBookings(uid).listen(
        (bookings) {
          if (_isDisposed || _boundUserId != uid) return;
          _passengerBookings
            ..clear()
            ..addAll(bookings);
          _bookingIdsByRideId.clear();
          for (final b in bookings) {
            if (b.status != BookingStatus.cancelled &&
                b.rideId.isNotEmpty &&
                b.id.isNotEmpty) {
              _bookingIdsByRideId.putIfAbsent(b.rideId, () => b.id);
            }
          }
          _syncBookedRidesFromPassengerBookings();
          notifyListeners();
          _evaluateDepartureReminders();
          unawaited(_hydrateMissingBookedRides(uid));
        },
        onError: (Object e) {
          if (kDebugMode) {
            debugPrint('[RidesProvider] streamPassengerBookings error: $e');
          }
        },
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[RidesProvider] _bindLiveStreams($uid) warning: $e');
      }
    }

    // NEVER start periodic timers in widget tests where useDevMocks or Firebase.apps.isEmpty,
    // so pumpAndSettle never hangs!
    if (_isLiveBackendMode &&
        !AppEnvironment.useDevMocks &&
        _hasInitializedFirebaseApp) {
      _departureReminderTimer = Timer.periodic(
        const Duration(seconds: 60),
        (_) => _evaluateDepartureReminders(),
      );
    }
  }

  void _syncBookedRidesFromPassengerBookings() {
    if (_passengerBookings.isEmpty) {
      if (_isLiveBackendMode) {
        _bookedRides.clear();
        _activeBooking = null;
        _activeBookingId = null;
      }
      return;
    }
    final rideIndex = <String, RideModel>{
      for (final r in _hydratedPassengerRidesById.values)
        if (r.id.isNotEmpty) r.id: r,
      for (final r in _bookedRides)
        if (r.id.isNotEmpty) r.id: r,
      for (final r in _myPublishedRides)
        if (r.id.isNotEmpty) r.id: r,
      for (final r in _allRides)
        if (r.id.isNotEmpty) r.id: r,
    };

    final updatedBooked = <RideModel>[];
    final seenRideIds = <String>{};
    for (final b in _passengerBookings) {
      if (b.status == BookingStatus.cancelled) continue;
      if (!seenRideIds.add(b.rideId)) continue;
      final matched = rideIndex[b.rideId];
      if (matched != null) {
        updatedBooked.add(matched);
      }
    }
    if (updatedBooked.isNotEmpty || _isLiveBackendMode) {
      _bookedRides
        ..clear()
        ..addAll(updatedBooked);
    }

    if (_activeBooking != null) {
      final refreshedActive = rideIndex[_activeBooking!.id];
      if (refreshedActive != null &&
          seenRideIds.contains(refreshedActive.id)) {
        _activeBooking = refreshedActive;
      } else if (!seenRideIds.contains(_activeBooking!.id)) {
        _activeBooking = null;
        _activeBookingId = null;
      }
    }
    if (_activeBooking == null) {
      for (final r in _bookedRides) {
        if (r.status != 'cancelled' && r.status != 'completed') {
          _activeBooking = r;
          _activeBookingId = _bookingIdsByRideId[r.id];
          break;
        }
      }
    }
  }

  /// Hydrates parent [RideModel] docs for ALL [_passengerBookings] (including
  /// `cancelled` and `completed`) so passenger cards in `نشاطي` never lose
  /// their parent ride metadata or status.
  Future<void> _hydrateMissingBookedRides(String uid) async {
    final livePublicIds = {
      for (final r in _allRides)
        if (r.status == 'active') r.id,
      for (final r in _myPublishedRides) r.id,
    };
    final targetIds = _passengerBookings
        .map((b) => b.rideId.trim())
        .where(
          (id) =>
              id.isNotEmpty &&
              (!livePublicIds.contains(id) ||
                  !_allRides.any((r) => r.id == id)),
        )
        .toSet();
    if (targetIds.isEmpty) return;
    final repo = AppRepositories.instance.rides;
    var updatedAny = false;
    for (final id in targetIds) {
      if (_isDisposed || _boundUserId != uid) return;
      final fetched = await repo.getRideDetails(id);
      if (fetched != null) {
        _hydratedPassengerRidesById[fetched.id] = fetched;
        final allIdx = _allRides.indexWhere((r) => r.id == fetched.id);
        if (allIdx != -1) {
          _allRides[allIdx] = fetched;
        } else {
          _allRides.add(fetched);
        }
        updatedAny = true;
      }
    }
    if (updatedAny && !_isDisposed && _boundUserId == uid) {
      _syncBookedRidesFromPassengerBookings();
      notifyListeners();
      _evaluateDepartureReminders();
    }
  }

  /// Looks up a ride by ID across live public rides, driver rides, booked
  /// rides, and hydrated passenger booking rides (including cancelled/completed).
  RideModel? rideById(String rideId) {
    final cleanId = rideId.trim();
    if (cleanId.isEmpty) return null;
    for (final r in _myPublishedRides) {
      if (r.id == cleanId) return r;
    }
    for (final r in _allRides) {
      if (r.id == cleanId) return r;
    }
    for (final r in _bookedRides) {
      if (r.id == cleanId) return r;
    }
    return _hydratedPassengerRidesById[cleanId];
  }

  /// Best-effort one-shot hydration for external ride IDs (such as `parcel.rideId`
  /// targeting a ride that is no longer publicly active).
  Future<void> hydrateRidesByIds(Iterable<String> rideIds) async {
    if (_isDisposed) return;
    final toFetch = <String>[];
    for (final raw in rideIds) {
      final id = raw.trim();
      if (id.isEmpty ||
          rideById(id) != null ||
          _attemptedExternalRideHydrationIds.contains(id)) {
        continue;
      }
      _attemptedExternalRideHydrationIds.add(id);
      toFetch.add(id);
    }
    if (toFetch.isEmpty) return;

    final repo = AppRepositories.instance.rides;
    var anyLoaded = false;
    for (final id in toFetch) {
      try {
        final fetched = await repo.getRideDetails(id);
        if (_isDisposed) return;
        if (fetched != null && fetched.id.isNotEmpty) {
          _hydratedPassengerRidesById[fetched.id] = fetched;
          anyLoaded = true;
        }
      } catch (_) {}
    }
    if (anyLoaded && !_isDisposed) {
      notifyListeners();
    }
  }

  /// Syncs active auth user identity from [AuthProvider], clearing any previous
  /// account's rides, bookings, and ratings on sign-out or user switch and
  /// re-binding live streams whenever a signed-in UID is present.
  void syncAuthSession({required String? uid}) {
    final clean = uid?.trim();
    final normalizedNext =
        (clean != null && clean.isNotEmpty) ? clean : null;
    final previousUid = _boundUserId;
    _boundUserId = normalizedNext;

    final uidChanged = previousUid != normalizedNext;
    final shouldClearOnNull = normalizedNext == null &&
        (_isLiveBackendMode || uidChanged) &&
        (_allRides.isNotEmpty ||
            _myPublishedRides.isNotEmpty ||
            _bookedRides.isNotEmpty ||
            _driverBookings.isNotEmpty ||
            _passengerBookings.isNotEmpty ||
            _activeBooking != null ||
            _rideRatings.isNotEmpty ||
            _publicRidesSub != null);

    if (uidChanged || shouldClearOnNull) {
      _cancelLiveSubscriptions();
      if (_isLiveBackendMode) {
        _allRides.clear();
      }
      _myPublishedRides.clear();
      _bookedRides.clear();
      _driverBookings.clear();
      _passengerBookings.clear();
      _activeBooking = null;
      _activeBookingId = null;
      _bookingIdsByRideId.clear();
      _hydratedPassengerRidesById.clear();
      _attemptedExternalRideHydrationIds.clear();
      _pendingLocalPublishedRideIds.clear();
      _inFlightBookingRideIds.clear();
      _sentDepartureReminderKeys.clear();
      _rideRatings.clear();
      _lastError = null;
      notifyListeners();

      if (normalizedNext != null && _isLiveBackendMode) {
        _bindLiveStreams(normalizedNext);
        unawaited(loadRides());
        unawaited(loadDriverBookings(driverId: normalizedNext));
      }
    } else if (normalizedNext != null &&
        _isLiveBackendMode &&
        _activeStreamUid != normalizedNext) {
      _bindLiveStreams(normalizedNext);
    }
  }

  bool _isDisposed = false;

  @override
  void notifyListeners() {
    if (_isDisposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _cancelLiveSubscriptions();
    super.dispose();
  }

  RideMode get rideMode => _rideMode;
  String get fromCity => _fromCity;
  String get toCity => _toCity;
  String get date => _date;
  int get seatsCount => _seatsCount;
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;
  SortOption get sortBy => _sortBy;
  String get timeSlot => _timeSlot;
  bool get filterAcceptsParcels => _filterAcceptsParcels;
  bool get filterLadiesOnly => _filterLadiesOnly;
  bool get filterInstantBooking => _filterInstantBooking;
  bool get hasCorridorQuery =>
      _fromCity.trim().isNotEmpty || _toCity.trim().isNotEmpty;
  RideModel? get activeBooking => _activeBooking;
  String? get activeBookingId => _activeBookingId;
  List<RideModel> get allRides => List.unmodifiable(_allRides);

  /// Rides visible & bookable in public catalogs: `active`, not expired and
  /// with at least one open seat.
  List<RideModel> get publicActiveRides {
    final now = DateTime.now();
    return List.unmodifiable(
      _allRides.where((r) => r.isPubliclyBookableAt(now)),
    );
  }

  /// IDs of known rides (public + my published) that are NOT publicly
  /// bookable (full, expired, in transit, completed or cancelled). Used to
  /// hide Board ads mirrored from these rides (`linkedRideId`).
  Set<String> get closedOrFullRideIds {
    final now = DateTime.now();
    final closed = <String>{};
    for (final r in [..._allRides, ..._myPublishedRides]) {
      if (r.id.isNotEmpty && !r.isPubliclyBookableAt(now)) closed.add(r.id);
    }
    return Set.unmodifiable(closed);
  }

  /// IDs of rides that are permanently closed (`completed`, `cancelled`,
  /// `in_transit`, or expired) — excluding still-active rides that are merely
  /// full and could reopen if a passenger cancels.
  Set<String> get permanentlyClosedRideIds {
    final now = DateTime.now();
    final closed = <String>{};
    for (final r in [..._allRides, ..._myPublishedRides]) {
      if (r.id.isEmpty) continue;
      if (r.status != 'active' || r.isExpiredAt(now)) {
        closed.add(r.id);
      }
    }
    return Set.unmodifiable(closed);
  }
  List<RideModel> get myPublishedRides => List.unmodifiable(_myPublishedRides);
  List<RideModel> get myDriverRides => List.unmodifiable(_myPublishedRides);
  List<RideModel> get bookedRides => List.unmodifiable(_bookedRides);
  List<BookingModel> get driverBookings => List.unmodifiable(_driverBookings);
  List<BookingModel> get passengerBookings =>
      List.unmodifiable(_passengerBookings);
  List<BookingModel> get declinedPassengerBookings {
    final declined = _passengerBookings
        .where((b) => b.status == BookingStatus.cancelled)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(declined);
  }
  Map<String, RideRatingRecord> get rideRatings =>
      Map.unmodifiable(_rideRatings);

  /// Returns the current user's latest booking for [rideId], preferring
  /// non-cancelled passenger bookings and falling back to cancelled/declined
  /// passenger bookings (or driver bookings) so UI can clearly show declined state.
  BookingModel? bookingForRide(String rideId) {
    final cleanId = rideId.trim();
    if (cleanId.isEmpty) return null;
    BookingModel? latestOf(Iterable<BookingModel> items) {
      BookingModel? latest;
      for (final b in items) {
        if (latest == null || b.createdAt.isAfter(latest.createdAt)) {
          latest = b;
        }
      }
      return latest;
    }

    final activePassenger = latestOf(
      _passengerBookings.where(
        (b) => b.rideId == cleanId && b.status != BookingStatus.cancelled,
      ),
    );
    if (activePassenger != null) return activePassenger;

    final cancelledPassenger = latestOf(
      _passengerBookings.where(
        (b) => b.rideId == cleanId && b.status == BookingStatus.cancelled,
      ),
    );
    if (cancelledPassenger != null) return cancelledPassenger;

    final activeDriver = latestOf(
      _driverBookings.where(
        (b) => b.rideId == cleanId && b.status != BookingStatus.cancelled,
      ),
    );
    if (activeDriver != null) return activeDriver;

    return latestOf(
      _driverBookings.where(
        (b) => b.rideId == cleanId && b.status == BookingStatus.cancelled,
      ),
    );
  }

  /// Returns all confirmed/active bookings for [rideId].
  List<BookingModel> confirmedBookingsForRide(String rideId) {
    final cleanId = rideId.trim();
    if (cleanId.isEmpty) return const [];
    final byId = <String, BookingModel>{};
    for (final b in [..._driverBookings, ..._passengerBookings]) {
      if (b.rideId == cleanId &&
          (b.status == BookingStatus.confirmed ||
              b.status == BookingStatus.active)) {
        byId[b.id] = b;
      }
    }
    return List<BookingModel>.unmodifiable(byId.values);
  }

  /// Returns all pending incoming booking requests for [rideId] on the driver's rides.
  List<BookingModel> pendingBookingsForRide(String rideId) {
    final cleanId = rideId.trim();
    if (cleanId.isEmpty) return const [];
    final list = _driverBookings
        .where(
          (b) => b.rideId == cleanId && b.status == BookingStatus.pending,
        )
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<BookingModel>.unmodifiable(list);
  }

  /// Returns all pending incoming booking requests across the driver's published rides.
  List<BookingModel> get allPendingDriverBookings {
    final list = _driverBookings
        .where((b) => b.status == BookingStatus.pending)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<BookingModel>.unmodifiable(list);
  }

  /// Returns all confirmed or active passenger bookings across the driver's published rides.
  List<BookingModel> get allActiveDriverBookings {
    final list = _driverBookings
        .where(
          (b) =>
              b.status == BookingStatus.confirmed ||
              b.status == BookingStatus.active,
        )
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<BookingModel>.unmodifiable(list);
  }

  RideRatingRecord? ratingForRide(String rideId) => _rideRatings[rideId];

  /// Smart parser for [RideModel.departureAt] with fallback for Arabic/English
  /// relative dates (`اليوم`/`غداً`/`Today`/`Tomorrow`/ISO) and 12h/24h times
  /// (`07:30 صباحاً`, `7:30 AM`, `5:00 م`, `18:30`).
  static DateTime? parseRideDepartureAt(
    RideModel ride, {
    DateTime? now,
  }) {
    if (ride.departureAt != null) {
      return ride.departureAt!.toLocal();
    }
    return parseDateTimeLabels(
      departureDate: ride.departureDate,
      departureTime: ride.departureTime,
      now: now,
    );
  }

  static DateTime? parseDateTimeLabels({
    required String departureDate,
    required String departureTime,
    DateTime? now,
  }) {
    final ref = (now ?? DateTime.now()).toLocal();
    String normalizeDigits(String input) {
      const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
      const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
      var out = input;
      for (var i = 0; i < 10; i++) {
        out = out.replaceAll(ar[i], '$i').replaceAll(fa[i], '$i');
      }
      return out;
    }

    final rawDate = normalizeDigits(departureDate).trim();
    final lowerDate = rawDate.toLowerCase();
    DateTime? baseDate;
    if (lowerDate.contains('اليوم') || lowerDate.contains('today')) {
      baseDate = DateTime(ref.year, ref.month, ref.day);
    } else if (lowerDate.contains('غداً') ||
        lowerDate.contains('غدا') ||
        lowerDate.contains('بكرة') ||
        lowerDate.contains('tomorrow')) {
      baseDate = DateTime(ref.year, ref.month, ref.day)
          .add(const Duration(days: 1));
    } else {
      final isoMatch = RegExp(r'(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(rawDate);
      if (isoMatch != null) {
        baseDate = DateTime(
          int.parse(isoMatch.group(1)!),
          int.parse(isoMatch.group(2)!),
          int.parse(isoMatch.group(3)!),
        );
      } else {
        final dmyMatch =
            RegExp(r'(\d{1,2})[/.-](\d{1,2})[/.-](\d{4})').firstMatch(rawDate);
        if (dmyMatch != null) {
          baseDate = DateTime(
            int.parse(dmyMatch.group(3)!),
            int.parse(dmyMatch.group(2)!),
            int.parse(dmyMatch.group(1)!),
          );
        }
      }
    }
    if (baseDate == null) return null;

    final rawTime = normalizeDigits(departureTime).trim();
    final lowerTime = rawTime.toLowerCase();
    if (rawTime.isEmpty ||
        lowerTime.contains('أي وقت') ||
        lowerTime.contains('اي وقت') ||
        lowerTime.contains('any time') ||
        lowerTime.contains('anytime')) {
      return DateTime(baseDate.year, baseDate.month, baseDate.day, 23, 59, 59);
    }

    final isPm = lowerTime.contains('pm') ||
        lowerTime.contains('p.m') ||
        lowerTime.contains('مساء') ||
        lowerTime.contains('ظهر') ||
        lowerTime.contains('عصر') ||
        RegExp(r'(?:^|\s)م(?:\s|$)').hasMatch(lowerTime);
    final isAm = lowerTime.contains('am') ||
        lowerTime.contains('a.m') ||
        lowerTime.contains('صباح') ||
        lowerTime.contains('فجر') ||
        RegExp(r'(?:^|\s)ص(?:\s|$)').hasMatch(lowerTime);

    final rangeMatch =
        RegExp(r'(\d{1,2})\s*[-–]\s*(\d{1,2})').firstMatch(rawTime);
    if (rangeMatch != null) {
      var endHour = int.tryParse(rangeMatch.group(2)!) ?? -1;
      if (endHour < 0 || endHour > 23) return null;
      if (isPm && endHour < 12) {
        endHour += 12;
      }
      if (endHour > 23) return null;
      return DateTime(baseDate.year, baseDate.month, baseDate.day, endHour, 0);
    }

    final timeMatch = RegExp(r'(\d{1,2})(?::(\d{2}))?').firstMatch(rawTime);
    if (timeMatch == null) return null;

    var hour = int.tryParse(timeMatch.group(1)!) ?? -1;
    final minute = int.tryParse(timeMatch.group(2) ?? '0') ?? 0;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;

    if (isPm && hour < 12) {
      hour += 12;
    } else if (isAm && hour == 12) {
      hour = 0;
    }
    if (hour > 23) return null;

    return DateTime(baseDate.year, baseDate.month, baseDate.day, hour, minute);
  }

  void _evaluateDepartureReminders({DateTime? now}) {
    if (_isDisposed || !_isLiveBackendMode || AppEnvironment.useDevMocks) {
      return;
    }
    final uid = _resolveCurrentAuthUid() ?? _boundUserId;
    if (uid == null || uid.trim().isEmpty) return;

    final current = (now ?? DateTime.now()).toLocal();

    void maybeSendReminder({
      required RideModel ride,
      required bool isDriver,
      String? bookingId,
    }) {
      if (ride.status != 'active') return;
      final departure = parseRideDepartureAt(ride, now: current);
      if (departure == null) return;
      final diffMinutes = departure.difference(current).inMinutes;
      if (diffMinutes <= 0 || diffMinutes > 30) return;

      final dedupKey = '${ride.id}|$uid|${ride.departureTime}';
      if (!_sentDepartureReminderKeys.add(dedupKey)) return;

      final routeAr = '${ride.fromCity} ← ${ride.toCity}';
      final routeEn = '${ride.fromCity} -> ${ride.toCity}';

      unawaited(
        FirebaseNotificationWriter.send(
          recipientId: uid,
          senderId: uid,
          allowSelf: true,
          type: 'ride_reminder',
          category: 'rides',
          title: isDriver ? 'تذكير بانطلاق رحلتك قريباً' : 'تذكير بموعد رحلتك القادم',
          titleAr: isDriver ? 'تذكير بانطلاق رحلتك قريباً' : 'تذكير بموعد رحلتك القادم',
          titleEn: isDriver ? 'Upcoming ride departure reminder' : 'Your ride departs soon',
          body: isDriver
              ? 'رحلتك ($routeAr) تنطلق خلال $diffMinutes دقيقة ولديك ركاب مؤكدون.'
              : 'رحلتك ($routeAr) تنطلق خلال $diffMinutes دقيقة الساعة ${ride.departureTime}.',
          bodyAr: isDriver
              ? 'رحلتك ($routeAr) تنطلق خلال $diffMinutes دقيقة ولديك ركاب مؤكدون.'
              : 'رحلتك ($routeAr) تنطلق خلال $diffMinutes دقيقة الساعة ${ride.departureTime}.',
          bodyEn: isDriver
              ? 'Your ride ($routeEn) departs in $diffMinutes min with confirmed passengers.'
              : 'Your ride ($routeEn) departs in $diffMinutes min at ${ride.departureTime}.',
          rideId: ride.id,
          bookingId: bookingId,
          targetRoute: '/trips/active',
        ),
      );
    }

    // Driver reminders (only when the ride has confirmed/active bookings)
    for (final ride in _myPublishedRides) {
      if (confirmedBookingsForRide(ride.id).isNotEmpty) {
        maybeSendReminder(ride: ride, isDriver: true);
      }
    }

    // Passenger reminders (only for active rides with non-cancelled confirmed booking)
    for (final ride in _bookedRides) {
      final booking = bookingForRide(ride.id);
      if (booking != null &&
          (booking.status == BookingStatus.confirmed ||
              booking.status == BookingStatus.active)) {
        maybeSendReminder(
          ride: ride,
          isDriver: false,
          bookingId: booking.id,
        );
      }
    }
  }

  static bool _matchesCityField(String query, List<String?> candidates) =>
      QatarCityMatcher.matchesCityField(query, candidates);

  /// Fetches live bookings for rides owned by [driverId].
  Future<List<BookingModel>> loadDriverBookings({String? driverId}) async {
    final resolvedUid = (driverId != null && driverId.trim().isNotEmpty)
        ? driverId.trim()
        : (_resolveCurrentAuthUid() ?? _boundUserId ?? '');
    if (resolvedUid.isEmpty) {
      _driverBookings.clear();
      notifyListeners();
      return const [];
    }
    try {
      final fetched = await AppRepositories.instance.rides
          .getBookingsForMyRides(resolvedUid);
      _driverBookings
        ..clear()
        ..addAll(fetched);
      notifyListeners();
      return driverBookings;
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[RidesProvider] loadDriverBookings($resolvedUid) failed: $e');
      }
      notifyListeners();
      return const [];
    }
  }

  Stream<List<BookingModel>> streamDriverBookings({String? driverId}) {
    final resolvedUid = (driverId != null && driverId.trim().isNotEmpty)
        ? driverId.trim()
        : (_resolveCurrentAuthUid() ?? _boundUserId ?? '');
    if (resolvedUid.isEmpty) {
      return Stream<List<BookingModel>>.value(const []);
    }
    return AppRepositories.instance.rides
        .streamBookingsForDriver(resolvedUid)
        .map((list) {
      _driverBookings
        ..clear()
        ..addAll(list);
      return list;
    });
  }

  void _restoreSeatsLocally(String rideId, int seats) {
    if (rideId.isEmpty || seats <= 0) return;
    final allIdx = _allRides.indexWhere((r) => r.id == rideId);
    if (allIdx != -1) {
      final r = _allRides[allIdx];
      _allRides[allIdx] = r.copyWith(
        remainingSeats: (r.remainingSeats + seats).clamp(0, r.totalSeats),
      );
    }
    final pubIdx = _myPublishedRides.indexWhere((r) => r.id == rideId);
    if (pubIdx != -1) {
      final r = _myPublishedRides[pubIdx];
      _myPublishedRides[pubIdx] = r.copyWith(
        remainingSeats: (r.remainingSeats + seats).clamp(0, r.totalSeats),
      );
    }
  }

  /// Accepts or declines/cancels a passenger's booking on one of the driver's rides.
  Future<bool> respondToBooking({
    required String bookingId,
    required String status,
    String? passengerId,
    String? rideTitle,
    String? reason,
  }) async {
    _lastError = null;
    final repo = AppRepositories.instance.rides;
    try {
      final ok = await repo.respondToBooking(
        bookingId: bookingId,
        status: status,
        passengerId: passengerId,
        rideTitle: rideTitle,
        reason: reason,
      );
      if (!ok) {
        _lastError = (repo is FirebaseRidesRepository && repo.lastError != null)
            ? repo.lastError
            : 'Failed to update booking status.';
        notifyListeners();
        return false;
      }
      final idx = _driverBookings.indexWhere((b) => b.id == bookingId);
      final prevDriverStatus = idx != -1 ? _driverBookings[idx].status : null;
      final parsedStatus = status == 'rejected'
          ? BookingStatus.cancelled
          : BookingStatus.values.firstWhere(
              (e) => e.name == status,
              orElse: () => idx != -1
                  ? _driverBookings[idx].status
                  : BookingStatus.pending,
            );
      String? restoredRideId;
      int restoredSeats = 0;
      if (idx != -1) {
        if (parsedStatus == BookingStatus.cancelled &&
            prevDriverStatus != BookingStatus.cancelled) {
          restoredRideId = _driverBookings[idx].rideId;
          restoredSeats = _driverBookings[idx].seats;
        }
        _driverBookings[idx] = _driverBookings[idx].copyWith(
          status: parsedStatus,
          cancellationReason: reason,
        );
      }
      final pIdx = _passengerBookings.indexWhere((b) => b.id == bookingId);
      if (pIdx != -1) {
        final prevPassStatus = _passengerBookings[pIdx].status;
        if (parsedStatus == BookingStatus.cancelled &&
            prevPassStatus != BookingStatus.cancelled &&
            restoredRideId == null) {
          restoredRideId = _passengerBookings[pIdx].rideId;
          restoredSeats = _passengerBookings[pIdx].seats;
        }
        _passengerBookings[pIdx] = _passengerBookings[pIdx].copyWith(
          status: parsedStatus,
          cancellationReason: reason,
        );
        if (parsedStatus == BookingStatus.cancelled) {
          final declinedRideId = _passengerBookings[pIdx].rideId;
          _bookingIdsByRideId.remove(declinedRideId);
          _bookedRides.removeWhere((r) => r.id == declinedRideId);
          if (_activeBooking?.id == declinedRideId) {
            _activeBooking = null;
            _activeBookingId = null;
          }
        }
      }
      if (restoredRideId != null &&
          restoredRideId.isNotEmpty &&
          restoredSeats > 0) {
        _restoreSeatsLocally(restoredRideId, restoredSeats);
      }
      notifyListeners();
      return true;
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[RidesProvider] respondToBooking($bookingId) failed: $e');
      }
      notifyListeners();
      return false;
    }
  }

  /// Fetches live rides from [AppRepositories.instance.rides].
  /// In live Firebase/production mode, never merges [MockData.initialRides].
  Future<void> loadRides() async {
    final uidAtStart = _boundUserId;
    _isLoading = true;
    _lastError = null;
    notifyListeners();
    try {
      final repo = AppRepositories.instance.rides;
      if (_isLiveBackendMode) {
        final resolvedUid =
            (_resolveCurrentAuthUid() ?? _boundUserId ?? '').trim();
        if (resolvedUid.isNotEmpty &&
            (_activeStreamUid != resolvedUid || _driverBookingsSub == null)) {
          _bindLiveStreams(resolvedUid);
        }

        final Future<List<BookingModel>?> driverBookingsFuture =
            resolvedUid.isNotEmpty
                ? repo
                    .getBookingsForMyRides(resolvedUid)
                    .then<List<BookingModel>?>((list) => list)
                    .catchError((Object e) {
                    if (kDebugMode) {
                      debugPrint(
                        '[RidesProvider] loadRides driverBookings ($resolvedUid) warning: $e',
                      );
                    }
                    return null;
                  })
                : Future<List<BookingModel>?>.value(null);

        final results = await Future.wait<List<RideModel>>([
          repo.searchRides(fromCity: '', toCity: ''),
          repo.getMyBookedRides(),
          repo.getMyDriverRides(),
        ]);
        final remoteDriverBookings = await driverBookingsFuture;
        if (_isDisposed || (uidAtStart != null && _boundUserId != uidAtStart)) {
          return;
        }
        final remotePublic = results[0];
        final remoteBooked = results[1];
        final remoteDriver = results[2];

        if (remoteDriverBookings != null) {
          _driverBookings
            ..clear()
            ..addAll(remoteDriverBookings);
        }

        final nowUtc = DateTime.now().toUtc();
        _pendingLocalPublishedRideIds.removeWhere(
          (_, ts) => nowUtc.difference(ts) > const Duration(seconds: 15),
        );

        final driverById = <String, RideModel>{
          for (final ride in remoteDriver)
            if (ride.id.isNotEmpty) ride.id: ride,
        };
        for (final local in _myPublishedRides) {
          if (local.id.isNotEmpty &&
              _pendingLocalPublishedRideIds.containsKey(local.id)) {
            driverById.putIfAbsent(local.id, () => local);
          }
        }
        _myPublishedRides
          ..clear()
          ..addAll(driverById.values);

        for (final ride in remoteBooked) {
          if (ride.id.isNotEmpty) {
            _hydratedPassengerRidesById[ride.id] = ride;
          }
        }

        final activePassengerRideIds = _passengerBookings
            .where((b) => b.status != BookingStatus.cancelled)
            .map((b) => b.rideId.trim())
            .where((id) => id.isNotEmpty)
            .toSet();
        final allPassengerRideIds = _passengerBookings
            .map((b) => b.rideId.trim())
            .where((id) => id.isNotEmpty)
            .toSet();

        final bookedById = <String, RideModel>{
          for (final ride in remoteBooked)
            if (ride.id.isNotEmpty &&
                (_passengerBookings.isEmpty ||
                    activePassengerRideIds.contains(ride.id)))
              ride.id: ride,
        };
        for (final id in activePassengerRideIds) {
          final hydrated = _hydratedPassengerRidesById[id];
          if (hydrated != null) {
            bookedById.putIfAbsent(id, () => hydrated);
          }
        }
        _bookedRides
          ..clear()
          ..addAll(bookedById.values);

        if (_activeBooking != null &&
            !_bookedRides.any((r) => r.id == _activeBooking!.id)) {
          _activeBooking = null;
          _activeBookingId = null;
        }
        if (_activeBooking == null) {
          for (final r in _bookedRides) {
            if (r.status != 'cancelled' && r.status != 'completed') {
              _activeBooking = r;
              break;
            }
          }
        }

        final publicById = <String, RideModel>{
          for (final ride in remotePublic)
            if (ride.id.isNotEmpty) ride.id: ride,
        };
        for (final own in _myPublishedRides) {
          if (own.id.isNotEmpty) {
            publicById.putIfAbsent(own.id, () => own);
          }
        }
        for (final ride in remoteBooked) {
          if (ride.id.isNotEmpty) {
            publicById.putIfAbsent(ride.id, () => ride);
          }
        }
        for (final id in allPassengerRideIds) {
          final hydrated = _hydratedPassengerRidesById[id];
          if (hydrated != null) {
            publicById.putIfAbsent(id, () => hydrated);
          } else {
            for (final existing in _allRides) {
              if (existing.id == id) {
                publicById.putIfAbsent(id, () => existing);
                break;
              }
            }
          }
        }
        _allRides
          ..clear()
          ..addAll(publicById.values);

        if (resolvedUid.isNotEmpty) {
          unawaited(_hydrateMissingBookedRides(resolvedUid));
        }
        return;
      }

      final remoteRides = await repo.searchRides(
        fromCity: '',
        toCity: '',
      );
      final mergedById = <String, RideModel>{};
      for (final ride in remoteRides) {
        if (ride.id.isNotEmpty) {
          mergedById[ride.id] = ride;
        }
      }
      for (final local in _myPublishedRides) {
        mergedById.putIfAbsent(local.id, () => local);
      }
      for (final seed in MockData.initialRides) {
        mergedById.putIfAbsent(seed.id, () => seed);
      }
      _allRides
        ..clear()
        ..addAll(mergedById.values);
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[RidesProvider] loadRides failed: $e');
      }
      if (!_isLiveBackendMode && _allRides.isEmpty) {
        _allRides.addAll(MockData.initialRides);
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Sets or clears active corridor search (`from` / `to`). Passing empty
  /// strings or omitting parameters returns to browsing all available trips.
  void searchCorridor({String? from, String? to}) {
    _fromCity = (from ?? '').trim();
    _toCity = (to ?? '').trim();
    notifyListeners();
  }

  void clearRoute() {
    _fromCity = '';
    _toCity = '';
    notifyListeners();
  }

  void setRideMode(RideMode mode) {
    _rideMode = mode;
    if (mode == RideMode.parcels) {
      _filterAcceptsParcels = true;
    }
    notifyListeners();
  }

  void setRoute({String? from, String? to}) {
    if (from != null) _fromCity = from.trim();
    if (to != null) _toCity = to.trim();
    notifyListeners();
  }

  void swapLocations() {
    final temp = _fromCity;
    _fromCity = _toCity;
    _toCity = temp;
    notifyListeners();
  }

  void setDate(String newDate) {
    _date = newDate;
    notifyListeners();
  }

  void setSeatsCount(int count) {
    _seatsCount = count.clamp(1, 10);
    notifyListeners();
  }

  void setSortOption(SortOption option) {
    _sortBy = option;
    notifyListeners();
  }

  void setTimeSlot(String slot) {
    _timeSlot = slot;
    notifyListeners();
  }

  void setFilterAcceptsParcels(bool value) {
    _filterAcceptsParcels = value;
    notifyListeners();
  }

  void toggleFilterAcceptsParcels() {
    _filterAcceptsParcels = !_filterAcceptsParcels;
    notifyListeners();
  }

  void toggleFilterLadiesOnly() {
    _filterLadiesOnly = !_filterLadiesOnly;
    notifyListeners();
  }

  void toggleFilterInstantBooking() {
    _filterInstantBooking = !_filterInstantBooking;
    notifyListeners();
  }

  void resetFilters() {
    _sortBy = SortOption.closestTime;
    _timeSlot = 'أي وقت';
    _filterAcceptsParcels = false;
    _filterLadiesOnly = false;
    _filterInstantBooking = false;
    notifyListeners();
  }

  List<RideModel> get filteredRides {
    final fromQ = _fromCity.trim();
    final toQ = _toCity.trim();

    final now = DateTime.now();
    final list = _allRides.where((r) {
      // Public catalog strictly requires active, non-expired, remainingSeats > 0.
      if (!r.isPubliclyBookableAt(now)) return false;
      if (_rideMode == RideMode.seats && r.remainingSeats < _seatsCount) {
        return false;
      }
      if ((_filterAcceptsParcels || _rideMode == RideMode.parcels) &&
          !r.acceptsParcels) {
        return false;
      }
      if (_filterLadiesOnly && !r.isLadiesOnly) return false;
      if (_filterInstantBooking && !r.isInstantBooking) return false;

      if (fromQ.isNotEmpty) {
        final matchesOrigin = _matchesCityField(
          fromQ,
          [r.fromCity, r.pickupPoint, r.stopoverCity],
        );
        if (!matchesOrigin) return false;
      }

      if (toQ.isNotEmpty) {
        final matchesDest = _matchesCityField(
          toQ,
          [r.toCity, r.dropoffPoint, r.stopoverCity],
        );
        if (!matchesDest) return false;
      }

      return true;
    }).toList();

    if (_sortBy == SortOption.cheapest) {
      list.sort((a, b) => a.pricePerSeat.compareTo(b.pricePerSeat));
    } else if (fromQ.isNotEmpty || toQ.isNotEmpty) {
      // Rank exact city-to-city matches above partial/stopover matches.
      list.sort((a, b) {
        final aExact = ((fromQ.isEmpty || a.fromCity == fromQ) &&
                (toQ.isEmpty || a.toCity == toQ))
            ? 1
            : 0;
        final bExact = ((fromQ.isEmpty || b.fromCity == fromQ) &&
                (toQ.isEmpty || b.toCity == toQ))
            ? 1
            : 0;
        return bExact.compareTo(aExact);
      });
    }
    return list;
  }

  /// Books [ride] transactionally and returns `true` on persistence success.
  /// Records [lastError] and reverts optimistic booking on failure.
  Future<bool> bookRide(RideModel ride, {int? seats}) async {
    if (_inFlightBookingRideIds.contains(ride.id)) {
      return true;
    }
    _inFlightBookingRideIds.add(ride.id);
    _lastError = null;
    final previousActive = _activeBooking;
    final wasInBooked = _bookedRides.any((r) => r.id == ride.id);
    final effectiveSeats = (seats ?? _seatsCount).clamp(1, 10);

    _activeBooking = ride;
    if (!wasInBooked) {
      _bookedRides.insert(0, ride);
    }
    notifyListeners();

    try {
      final booking = await AppRepositories.instance.rides.bookRide(
        rideId: ride.id,
        seats: effectiveSeats,
        pickupLocation: ride.pickupPoint,
        dropoffLocation: ride.dropoffPoint,
      );
      if (booking.id.isNotEmpty) {
        _bookingIdsByRideId[ride.id] = booking.id;
        _passengerBookings.removeWhere((b) => b.id == booking.id);
        _passengerBookings.insert(0, booking);
        if (_activeBooking?.id == ride.id) {
          _activeBookingId = booking.id;
        }
      }
      final idx = _allRides.indexWhere((r) => r.id == ride.id);
      if (idx != -1) {
        _allRides[idx] = _allRides[idx].copyWith(
          remainingSeats: (_allRides[idx].remainingSeats - effectiveSeats)
              .clamp(0, _allRides[idx].totalSeats),
        );
      }
      final pubIdx = _myPublishedRides.indexWhere((r) => r.id == ride.id);
      if (pubIdx != -1) {
        _myPublishedRides[pubIdx] = _myPublishedRides[pubIdx].copyWith(
          remainingSeats:
              (_myPublishedRides[pubIdx].remainingSeats - effectiveSeats)
                  .clamp(0, _myPublishedRides[pubIdx].totalSeats),
        );
      }
      notifyListeners();
      _evaluateDepartureReminders();
      return true;
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[RidesProvider] bookRide(${ride.id}) failed: $e');
      }
      _activeBooking = previousActive;
      if (!wasInBooked) {
        _bookedRides.removeWhere((r) => r.id == ride.id);
      }
      notifyListeners();
      return false;
    } finally {
      _inFlightBookingRideIds.remove(ride.id);
    }
  }

  /// Idempotent booking confirmation: if `_passengerBookings` already has a
  /// non-cancelled booking for [ride.id] (or one is already in flight), skips
  /// calling `bookRide` again to prevent duplicate bookings & seat decrements.
  Future<bool> confirmBooking(RideModel ride, {int? seats}) async {
    final existing = _passengerBookings.where(
      (b) => b.rideId == ride.id && b.status != BookingStatus.cancelled,
    );
    if (existing.isNotEmpty || _inFlightBookingRideIds.contains(ride.id)) {
      _activeBooking = ride;
      if (existing.isNotEmpty) {
        _activeBookingId = existing.first.id;
        _bookingIdsByRideId[ride.id] = existing.first.id;
      }
      if (!_bookedRides.any((r) => r.id == ride.id)) {
        _bookedRides.insert(0, ride);
      }
      notifyListeners();
      return true;
    }
    return bookRide(ride, seats: seats);
  }

  /// Starts a driver-owned ride (`active -> in_transit`), activating confirmed
  /// bookings, auto-cancelling lingering pending bookings, and notifying passengers.
  Future<bool> startRide(String rideId) async {
    _lastError = null;
    final cleanId = rideId.trim();
    if (cleanId.isEmpty) return false;

    final allIdx = _allRides.indexWhere((r) => r.id == cleanId);
    final prevAll = allIdx != -1 ? _allRides[allIdx] : null;
    if (allIdx != -1) {
      _allRides[allIdx] = _allRides[allIdx].copyWith(status: 'in_transit');
    }
    final pubIdx = _myPublishedRides.indexWhere((r) => r.id == cleanId);
    final prevPub = pubIdx != -1 ? _myPublishedRides[pubIdx] : null;
    if (pubIdx != -1) {
      _myPublishedRides[pubIdx] =
          _myPublishedRides[pubIdx].copyWith(status: 'in_transit');
    }
    final bookIdx = _bookedRides.indexWhere((r) => r.id == cleanId);
    final prevBooked = bookIdx != -1 ? _bookedRides[bookIdx] : null;
    if (bookIdx != -1) {
      _bookedRides[bookIdx] =
          _bookedRides[bookIdx].copyWith(status: 'in_transit');
    }
    final prevActive = _activeBooking;
    if (_activeBooking != null && _activeBooking!.id == cleanId) {
      _activeBooking = _activeBooking!.copyWith(status: 'in_transit');
    }
    for (var i = 0; i < _driverBookings.length; i++) {
      final b = _driverBookings[i];
      if (b.rideId != cleanId) continue;
      if (b.status == BookingStatus.confirmed) {
        _driverBookings[i] = b.copyWith(status: BookingStatus.active);
      } else if (b.status == BookingStatus.pending) {
        _driverBookings[i] = b.copyWith(
          status: BookingStatus.cancelled,
          cancellationReason: 'ride_departed',
        );
      }
    }
    notifyListeners();

    try {
      final repo = AppRepositories.instance.rides;
      final ok = await repo.startRide(cleanId);
      if (!ok) {
        if (allIdx != -1 && prevAll != null && allIdx < _allRides.length) {
          _allRides[allIdx] = prevAll;
        }
        if (pubIdx != -1 &&
            prevPub != null &&
            pubIdx < _myPublishedRides.length) {
          _myPublishedRides[pubIdx] = prevPub;
        }
        if (bookIdx != -1 &&
            prevBooked != null &&
            bookIdx < _bookedRides.length) {
          _bookedRides[bookIdx] = prevBooked;
        }
        _activeBooking = prevActive;
        _lastError = (repo is FirebaseRidesRepository && repo.lastError != null)
            ? repo.lastError
            : 'Failed to start ride.';
        notifyListeners();
      }
      return ok;
    } catch (e) {
      if (allIdx != -1 && prevAll != null && allIdx < _allRides.length) {
        _allRides[allIdx] = prevAll;
      }
      if (pubIdx != -1 &&
          prevPub != null &&
          pubIdx < _myPublishedRides.length) {
        _myPublishedRides[pubIdx] = prevPub;
      }
      if (bookIdx != -1 &&
          prevBooked != null &&
          bookIdx < _bookedRides.length) {
        _bookedRides[bookIdx] = prevBooked;
      }
      _activeBooking = prevActive;
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[RidesProvider] startRide($cleanId) failed: $e');
      }
      notifyListeners();
      return false;
    }
  }

  Future<bool> cancelBooking({String? reason, String? bookingId}) async {
    _lastError = null;
    if (_activeBooking != null || (bookingId != null && bookingId.isNotEmpty)) {
      final cancelledRideId = _activeBooking?.id ?? '';
      final realBookingId = (bookingId != null && bookingId.trim().isNotEmpty)
          ? bookingId.trim()
          : (_activeBookingId ??
              _bookingIdsByRideId.remove(cancelledRideId) ??
              cancelledRideId);
      if (cancelledRideId.isNotEmpty) {
        _bookingIdsByRideId.remove(cancelledRideId);
        _bookedRides.removeWhere((r) => r.id == cancelledRideId);
      }
      final pIdx = _passengerBookings.indexWhere(
        (b) =>
            b.id == realBookingId ||
            (cancelledRideId.isNotEmpty &&
                b.rideId == cancelledRideId &&
                b.status != BookingStatus.cancelled),
      );
      if (pIdx != -1) {
        final prevBooking = _passengerBookings[pIdx];
        _passengerBookings[pIdx] = prevBooking.copyWith(
          status: BookingStatus.cancelled,
          cancellationReason: reason,
        );
        if (prevBooking.status != BookingStatus.cancelled &&
            prevBooking.rideId.isNotEmpty &&
            prevBooking.seats > 0) {
          _restoreSeatsLocally(prevBooking.rideId, prevBooking.seats);
        }
      }
      _activeBooking = null;
      _activeBookingId = null;
      notifyListeners();
      try {
        final ok = await AppRepositories.instance.rides
            .cancelBooking(realBookingId, reason: reason);
        if (!ok) {
          final repo = AppRepositories.instance.rides;
          _lastError =
              (repo is FirebaseRidesRepository && repo.lastError != null)
                  ? repo.lastError
                  : 'Failed to cancel booking.';
          notifyListeners();
        }
        return ok;
      } catch (e) {
        _lastError = e.toString();
        if (kDebugMode) {
          debugPrint('[RidesProvider] cancelBooking($realBookingId) failed: $e');
        }
        notifyListeners();
        return false;
      }
    } else {
      _activeBooking = null;
      _activeBookingId = null;
      notifyListeners();
      return true;
    }
  }

  /// Marks a ride as completed in memory and persists via [AppRepositories.instance.rides.completeRide]
  /// (notifying booked passengers).
  RideModel? completeRide(String rideId, {RideModel? fallbackRide}) {
    RideModel? updated;

    final allIdx = _allRides.indexWhere((r) => r.id == rideId);
    if (allIdx != -1) {
      updated = _allRides[allIdx].copyWith(status: 'completed');
      _allRides[allIdx] = updated;
    }

    final pubIdx = _myPublishedRides.indexWhere((r) => r.id == rideId);
    if (pubIdx != -1) {
      updated = _myPublishedRides[pubIdx].copyWith(status: 'completed');
      _myPublishedRides[pubIdx] = updated;
    }

    final bookIdx = _bookedRides.indexWhere((r) => r.id == rideId);
    if (bookIdx != -1) {
      updated = _bookedRides[bookIdx].copyWith(status: 'completed');
      _bookedRides[bookIdx] = updated;
    } else if (fallbackRide != null) {
      updated ??= fallbackRide.copyWith(status: 'completed');
      _bookedRides.insert(0, updated);
    }

    if (_activeBooking != null && _activeBooking!.id == rideId) {
      updated ??= _activeBooking!.copyWith(status: 'completed');
      _activeBooking = updated;
    }
    if (updated != null && _hydratedPassengerRidesById.containsKey(rideId)) {
      _hydratedPassengerRidesById[rideId] = updated;
    }

    for (var i = 0; i < _driverBookings.length; i++) {
      final b = _driverBookings[i];
      if (b.rideId != rideId) continue;
      if (b.status == BookingStatus.confirmed ||
          b.status == BookingStatus.active) {
        _driverBookings[i] = b.copyWith(status: BookingStatus.completed);
      } else if (b.status == BookingStatus.pending) {
        _driverBookings[i] = b.copyWith(
          status: BookingStatus.cancelled,
          cancellationReason: 'ride_completed',
        );
      }
    }
    for (var i = 0; i < _passengerBookings.length; i++) {
      final b = _passengerBookings[i];
      if (b.rideId != rideId) continue;
      if (b.status == BookingStatus.confirmed ||
          b.status == BookingStatus.active) {
        _passengerBookings[i] = b.copyWith(status: BookingStatus.completed);
      } else if (b.status == BookingStatus.pending) {
        _passengerBookings[i] = b.copyWith(
          status: BookingStatus.cancelled,
          cancellationReason: 'ride_completed',
        );
      }
    }

    notifyListeners();

    if (updated != null) {
      final targetId = updated.id;
      unawaited(
        AppRepositories.instance.rides.completeRide(targetId).then((ok) {
          if (!ok) {
            final repo = AppRepositories.instance.rides;
            _lastError =
                (repo is FirebaseRidesRepository && repo.lastError != null)
                    ? repo.lastError
                    : 'Failed to complete ride.';
            notifyListeners();
          }
        }),
      );
    }
    return updated;
  }

  /// Cancels a driver-owned ride in memory and persists to Firestore, notifying booked passengers.
  Future<bool> cancelRide(String rideId, {String? reason}) async {
    _lastError = null;
    final cleanId = rideId.trim();
    if (cleanId.isEmpty) return false;
    final resolvedReason =
        (reason != null && reason.trim().isNotEmpty) ? reason.trim() : 'ride_cancelled';

    final allIdx = _allRides.indexWhere((r) => r.id == cleanId);
    if (allIdx != -1) {
      _allRides[allIdx] = _allRides[allIdx].copyWith(status: 'cancelled');
    }
    final pubIdx = _myPublishedRides.indexWhere((r) => r.id == cleanId);
    if (pubIdx != -1) {
      _myPublishedRides[pubIdx] =
          _myPublishedRides[pubIdx].copyWith(status: 'cancelled');
    }
    final bookIdx = _bookedRides.indexWhere((r) => r.id == cleanId);
    if (bookIdx != -1) {
      _bookedRides[bookIdx] =
          _bookedRides[bookIdx].copyWith(status: 'cancelled');
    }
    if (_hydratedPassengerRidesById.containsKey(cleanId)) {
      _hydratedPassengerRidesById[cleanId] =
          _hydratedPassengerRidesById[cleanId]!.copyWith(status: 'cancelled');
    }
    if (_activeBooking != null && _activeBooking!.id == cleanId) {
      _activeBooking = _activeBooking!.copyWith(status: 'cancelled');
    }
    for (var i = 0; i < _driverBookings.length; i++) {
      final b = _driverBookings[i];
      if (b.rideId != cleanId) continue;
      if (b.status != BookingStatus.cancelled &&
          b.status != BookingStatus.completed) {
        _driverBookings[i] = b.copyWith(
          status: BookingStatus.cancelled,
          cancellationReason: resolvedReason,
        );
      }
    }
    for (var i = 0; i < _passengerBookings.length; i++) {
      final b = _passengerBookings[i];
      if (b.rideId != cleanId) continue;
      if (b.status != BookingStatus.cancelled &&
          b.status != BookingStatus.completed) {
        _passengerBookings[i] = b.copyWith(
          status: BookingStatus.cancelled,
          cancellationReason: resolvedReason,
        );
      }
    }
    notifyListeners();

    try {
      final ok = await AppRepositories.instance.rides
          .cancelRide(cleanId, reason: reason);
      if (!ok) {
        final repo = AppRepositories.instance.rides;
        _lastError = (repo is FirebaseRidesRepository && repo.lastError != null)
            ? repo.lastError
            : 'Failed to cancel ride.';
        notifyListeners();
      }
      return ok;
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[RidesProvider] cancelRide($cleanId) failed: $e');
      }
      notifyListeners();
      return false;
    }
  }

  /// Persists a passenger/sender trip rating, updates the driver's average rating & ride status,
  /// and syncs gracefully with [AppRepositories.instance.rides].
  Future<RideModel?> submitRideRating({
    String? rideId,
    String? driverName,
    required int rating,
    List<String> tags = const [],
    int tipAmount = 0,
    String? comment,
    bool isParcel = false,
  }) async {
    final clampedRating = rating.clamp(1, 5);
    final cleanId = rideId?.trim() ?? '';
    final cleanDriver = driverName?.trim() ?? '';

    RideModel? target;
    if (cleanId.isNotEmpty) {
      for (final r in [
        ..._bookedRides,
        ..._allRides,
        ..._myPublishedRides,
        if (_activeBooking != null) _activeBooking!,
      ]) {
        if (r.id == cleanId) {
          target = r;
          break;
        }
      }
    }

    if (target == null && cleanDriver.isNotEmpty) {
      for (final r in [
        if (_activeBooking != null) _activeBooking!,
        ..._bookedRides,
        ..._allRides,
      ]) {
        if (r.driverName.trim().toLowerCase() == cleanDriver.toLowerCase()) {
          target = r;
          break;
        }
      }
    }

    target ??= _activeBooking ??
        (_bookedRides.isNotEmpty
            ? _bookedRides.first
            : (_allRides.isNotEmpty ? _allRides.first : null));

    final recordId = target?.id ??
        (cleanId.isNotEmpty
            ? cleanId
            : 'review_${DateTime.now().millisecondsSinceEpoch}');

    _rideRatings[recordId] = RideRatingRecord(
      rideId: recordId,
      driverName: target?.driverName ??
          (cleanDriver.isNotEmpty ? cleanDriver : 'RAFEEQAK Captain'),
      rating: clampedRating,
      tags: List<String>.unmodifiable(tags),
      tipAmount: tipAmount.clamp(0, 5000),
      comment: comment?.trim() ?? '',
      isParcel: isParcel,
      submittedAt: DateTime.now(),
    );

    if (target == null) {
      notifyListeners();
      return null;
    }

    final newDriverRating = double.parse(
      (((target.driverRating * 4) + clampedRating) / 5)
          .clamp(1.0, 5.0)
          .toStringAsFixed(2),
    );
    final cleanComment = comment?.trim() ?? '';
    final feedbackParts = <String>[
      if (tags.isNotEmpty) tags.join('، '),
      if (cleanComment.isNotEmpty) cleanComment,
    ];
    final updatedNotes = feedbackParts.isNotEmpty
        ? feedbackParts.join(' — ')
        : target.notes;

    final updatedRide = target.copyWith(
      driverRating: newDriverRating,
      status: 'completed',
      notes: updatedNotes,
    );

    void updateList(List<RideModel> list) {
      for (var i = 0; i < list.length; i++) {
        if (list[i].id == updatedRide.id) {
          list[i] = updatedRide;
        } else if (list[i].driverName == updatedRide.driverName) {
          list[i] = list[i].copyWith(driverRating: newDriverRating);
        }
      }
    }

    updateList(_allRides);
    updateList(_myPublishedRides);
    updateList(_bookedRides);
    if (!_bookedRides.any((r) => r.id == updatedRide.id)) {
      _bookedRides.insert(0, updatedRide);
    }
    if (_activeBooking != null && _activeBooking!.id == updatedRide.id) {
      _activeBooking = updatedRide;
    }

    notifyListeners();

    try {
      final repo = AppRepositories.instance.rides;
      if (repo is FirebaseRidesRepository) {
        await repo.updateRideRating(
          rideId: updatedRide.id,
          driverRating: newDriverRating,
        );
      } else {
        await repo.getRideDetails(updatedRide.id);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[RidesProvider] submitRideRating sync warning: $e');
      }
    }

    return updatedRide;
  }

  String? _resolveCurrentAuthUid() {
    try {
      if (Firebase.apps.isEmpty) return null;
      final uid = fb_auth.FirebaseAuth.instance.currentUser?.uid;
      return (uid != null && uid.isNotEmpty) ? uid : null;
    } catch (_) {
      return null;
    }
  }

  RideModel _buildRideModel({
    String? driverId,
    required String driverName,
    required String driverCar,
    required String driverPhone,
    required String fromCity,
    required String toCity,
    String? stopover,
    String? stopoverCity,
    String pickupPoint = '',
    String dropoffPoint = '',
    required String departureTime,
    required String departureDate,
    DateTime? departureAt,
    required int availableSeats,
    required int pricePerSeat,
    bool acceptsParcels = true,
    int parcelPrice = 20,
    String? maxParcelSize,
    String? notes,
    bool isLadiesOnly = false,
    bool isInstantBooking = false,
    bool isVerified = false,
    double driverRating = 0.0,
  }) {
    final resolvedStopover =
        (stopoverCity != null && stopoverCity.trim().isNotEmpty)
            ? stopoverCity.trim()
            : ((stopover != null && stopover.trim().isNotEmpty)
                ? stopover.trim()
                : null);
    final resolvedDriverId = (driverId != null && driverId.trim().isNotEmpty)
        ? driverId.trim()
        : (_resolveCurrentAuthUid() ??
            _boundUserId ??
            (_isLiveBackendMode ? '' : MockData.currentUser.id));
    final parsedLabelAt = parseDateTimeLabels(
      departureDate: departureDate.trim(),
      departureTime: departureTime.trim(),
    );
    final now = DateTime.now();
    // Honour an explicit [departureAt] verbatim (including past timestamps for
    // expiry tests). When synthesizing from date/time labels and the slot has
    // already passed on that selected day, keep end-of-day (23:59:59) instead
    // of nulling it out so the ride still expires after that day.
    final resolvedDepartureAt = departureAt ??
        (parsedLabelAt == null
            ? null
            : (parsedLabelAt.isAfter(now)
                ? parsedLabelAt
                : DateTime(
                    parsedLabelAt.year,
                    parsedLabelAt.month,
                    parsedLabelAt.day,
                    23,
                    59,
                    59,
                  )));

    return RideModel(
      id: 'ride_${DateTime.now().millisecondsSinceEpoch}',
      driverId: resolvedDriverId,
      driverName: driverName.trim().isNotEmpty
          ? driverName.trim()
          : (_isLiveBackendMode ? '' : MockData.currentUser.fullName),
      driverCar: driverCar.trim().isNotEmpty ? driverCar.trim() : 'Sedan',
      driverPhone: driverPhone.trim().isNotEmpty
          ? driverPhone.trim()
          : (_isLiveBackendMode ? '' : MockData.currentUser.phone),
      fromCity: fromCity.trim(),
      toCity: toCity.trim(),
      stopoverCity: resolvedStopover,
      pickupPoint:
          pickupPoint.trim().isNotEmpty ? pickupPoint.trim() : fromCity.trim(),
      dropoffPoint:
          dropoffPoint.trim().isNotEmpty ? dropoffPoint.trim() : toCity.trim(),
      departureTime: departureTime.trim(),
      departureDate: departureDate.trim(),
      departureAt: resolvedDepartureAt,
      remainingSeats: availableSeats.clamp(1, 10),
      pricePerSeat: pricePerSeat.clamp(0, 5000),
      acceptsParcels: acceptsParcels,
      parcelPrice: acceptsParcels ? parcelPrice.clamp(0, 5000) : 0,
      maxParcelSize: maxParcelSize,
      notes: (notes != null && notes.trim().isNotEmpty) ? notes.trim() : null,
      isVerified: isVerified,
      isLadiesOnly: isLadiesOnly,
      isInstantBooking: isInstantBooking,
      driverRating: driverRating.clamp(0.0, 5.0),
      status: 'active',
    );
  }

  void _rollbackOptimisticRide(String rideId, Object error) {
    _pendingLocalPublishedRideIds.remove(rideId);
    _allRides.removeWhere((r) => r.id == rideId);
    _myPublishedRides.removeWhere((r) => r.id == rideId);
    _lastError = error.toString();
    if (kDebugMode) {
      debugPrint('[RidesProvider] publishRide failed & rolled back ($rideId): $error');
    }
    notifyListeners();
  }

  RideModel publishRide({
    String? driverId,
    required String driverName,
    required String driverCar,
    required String driverPhone,
    required String fromCity,
    required String toCity,
    String? stopover,
    String? stopoverCity,
    String pickupPoint = '',
    String dropoffPoint = '',
    required String departureTime,
    required String departureDate,
    DateTime? departureAt,
    required int availableSeats,
    required int pricePerSeat,
    bool acceptsParcels = true,
    int parcelPrice = 20,
    String? maxParcelSize,
    String? notes,
    bool isLadiesOnly = false,
    bool isInstantBooking = false,
    bool isVerified = false,
    double driverRating = 0.0,
  }) {
    final newRide = _buildRideModel(
      driverId: driverId,
      driverName: driverName,
      driverCar: driverCar,
      driverPhone: driverPhone,
      fromCity: fromCity,
      toCity: toCity,
      stopover: stopover,
      stopoverCity: stopoverCity,
      pickupPoint: pickupPoint,
      dropoffPoint: dropoffPoint,
      departureTime: departureTime,
      departureDate: departureDate,
      departureAt: departureAt,
      availableSeats: availableSeats,
      pricePerSeat: pricePerSeat,
      acceptsParcels: acceptsParcels,
      parcelPrice: parcelPrice,
      maxParcelSize: maxParcelSize,
      notes: notes,
      isLadiesOnly: isLadiesOnly,
      isInstantBooking: isInstantBooking,
      isVerified: isVerified,
      driverRating: driverRating,
    );
    _lastError = null;
    _pendingLocalPublishedRideIds[newRide.id] = DateTime.now().toUtc();
    _allRides.insert(0, newRide);
    _myPublishedRides.insert(0, newRide);
    notifyListeners();
    AppRepositories.instance.rides.publishRide(newRide).catchError((Object e) {
      _rollbackOptimisticRide(newRide.id, e);
      return newRide;
    });
    return newRide;
  }

  /// Async variant of [publishRide] that awaits backend persistence, rolls back
  /// the optimistic local ride if Firestore rejects (e.g. `permission-denied`
  /// for unverified/suspended drivers), and rethrows the error to the UI.
  Future<RideModel> publishRideAsync({
    String? driverId,
    required String driverName,
    required String driverCar,
    required String driverPhone,
    required String fromCity,
    required String toCity,
    String? stopover,
    String? stopoverCity,
    String pickupPoint = '',
    String dropoffPoint = '',
    required String departureTime,
    required String departureDate,
    DateTime? departureAt,
    required int availableSeats,
    required int pricePerSeat,
    bool acceptsParcels = true,
    int parcelPrice = 20,
    String? maxParcelSize,
    String? notes,
    bool isLadiesOnly = false,
    bool isInstantBooking = false,
    bool isVerified = false,
    double driverRating = 0.0,
  }) async {
    final newRide = _buildRideModel(
      driverId: driverId,
      driverName: driverName,
      driverCar: driverCar,
      driverPhone: driverPhone,
      fromCity: fromCity,
      toCity: toCity,
      stopover: stopover,
      stopoverCity: stopoverCity,
      pickupPoint: pickupPoint,
      dropoffPoint: dropoffPoint,
      departureTime: departureTime,
      departureDate: departureDate,
      departureAt: departureAt,
      availableSeats: availableSeats,
      pricePerSeat: pricePerSeat,
      acceptsParcels: acceptsParcels,
      parcelPrice: parcelPrice,
      maxParcelSize: maxParcelSize,
      notes: notes,
      isLadiesOnly: isLadiesOnly,
      isInstantBooking: isInstantBooking,
      isVerified: isVerified,
      driverRating: driverRating,
    );
    _lastError = null;
    _pendingLocalPublishedRideIds[newRide.id] = DateTime.now().toUtc();
    _allRides.insert(0, newRide);
    _myPublishedRides.insert(0, newRide);
    notifyListeners();
    try {
      final persisted = await AppRepositories.instance.rides.publishRide(newRide);
      return persisted;
    } catch (e) {
      _rollbackOptimisticRide(newRide.id, e);
      rethrow;
    }
  }

  void rescheduleRide({
    required String rideId,
    required String newDate,
    required String newTime,
    DateTime? departureAt,
  }) {
    final resolvedDepartureAt = departureAt ??
        parseDateTimeLabels(
          departureDate: newDate.trim(),
          departureTime: newTime.trim(),
        );
    final idx = _allRides.indexWhere((r) => r.id == rideId);
    if (idx != -1) {
      _allRides[idx] = _allRides[idx].copyWith(
        departureDate: newDate,
        departureTime: newTime,
        departureAt: resolvedDepartureAt,
      );
    }
    final pubIdx = _myPublishedRides.indexWhere((r) => r.id == rideId);
    if (pubIdx != -1) {
      _myPublishedRides[pubIdx] = _myPublishedRides[pubIdx].copyWith(
        departureDate: newDate,
        departureTime: newTime,
        departureAt: resolvedDepartureAt,
      );
    }
    final bookIdx = _bookedRides.indexWhere((r) => r.id == rideId);
    if (bookIdx != -1) {
      _bookedRides[bookIdx] = _bookedRides[bookIdx].copyWith(
        departureDate: newDate,
        departureTime: newTime,
        departureAt: resolvedDepartureAt,
      );
    }
    if (_activeBooking != null && _activeBooking!.id == rideId) {
      _activeBooking = _activeBooking!.copyWith(
        departureDate: newDate,
        departureTime: newTime,
        departureAt: resolvedDepartureAt,
      );
    }
    notifyListeners();
    final repo = AppRepositories.instance.rides;
    unawaited(
      repo
          .rescheduleRide(
            rideId: rideId,
            newDate: newDate,
            newTime: newTime,
            departureAt: resolvedDepartureAt,
          )
          .then((ok) {
        if (!ok && repo is FirebaseRidesRepository) {
          _lastError = repo.lastError;
          notifyListeners();
        }
      }),
    );
  }
}
