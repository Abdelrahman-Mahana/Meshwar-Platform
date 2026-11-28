import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../core/config/app_environment.dart';
import '../data/mock_data.dart';
import '../data/models/booking_model.dart';
import '../data/models/ride_model.dart';
import '../data/repositories/app_repositories.dart';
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
  RideModel? _activeBooking;
  String? _activeBookingId;
  final Map<String, String> _bookingIdsByRideId = {};
  final Map<String, RideRatingRecord> _rideRatings = {};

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

  /// Syncs active auth user identity from [AuthProvider], clearing any previous
  /// account's rides, bookings, and ratings on sign-out or user switch and
  /// reloading fresh live data whenever a signed-in UID is present.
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
            _activeBooking != null ||
            _rideRatings.isNotEmpty);

    if (uidChanged || shouldClearOnNull) {
      if (_isLiveBackendMode) {
        _allRides.clear();
      }
      _myPublishedRides.clear();
      _bookedRides.clear();
      _driverBookings.clear();
      _activeBooking = null;
      _activeBookingId = null;
      _bookingIdsByRideId.clear();
      _rideRatings.clear();
      _lastError = null;
      notifyListeners();

      if (normalizedNext != null && _isLiveBackendMode) {
        unawaited(loadRides());
        unawaited(loadDriverBookings(driverId: normalizedNext));
      }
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
  List<RideModel> get myPublishedRides => List.unmodifiable(_myPublishedRides);
  List<RideModel> get bookedRides => List.unmodifiable(_bookedRides);
  List<BookingModel> get driverBookings => List.unmodifiable(_driverBookings);
  Map<String, RideRatingRecord> get rideRatings =>
      Map.unmodifiable(_rideRatings);

  RideRatingRecord? ratingForRide(String rideId) => _rideRatings[rideId];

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
      if (idx != -1) {
        final parsedStatus = status == 'rejected'
            ? BookingStatus.cancelled
            : BookingStatus.values.firstWhere(
                (e) => e.name == status,
                orElse: () => _driverBookings[idx].status,
              );
        _driverBookings[idx] = _driverBookings[idx].copyWith(
          status: parsedStatus,
          cancellationReason: reason,
        );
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
    _isLoading = true;
    _lastError = null;
    notifyListeners();
    try {
      final repo = AppRepositories.instance.rides;
      if (_isLiveBackendMode) {
        final results = await Future.wait<List<RideModel>>([
          repo.searchRides(fromCity: '', toCity: ''),
          repo.getMyBookedRides(),
          repo.getMyDriverRides(),
        ]);
        final remotePublic = results[0];
        final remoteBooked = results[1];
        final remoteDriver = results[2];

        final driverById = <String, RideModel>{
          for (final ride in remoteDriver)
            if (ride.id.isNotEmpty) ride.id: ride,
        };
        for (final local in _myPublishedRides) {
          if (local.id.isNotEmpty) {
            driverById.putIfAbsent(local.id, () => local);
          }
        }
        _myPublishedRides
          ..clear()
          ..addAll(driverById.values);

        final bookedById = <String, RideModel>{
          for (final ride in remoteBooked)
            if (ride.id.isNotEmpty) ride.id: ride,
        };
        for (final local in _bookedRides) {
          if (local.id.isNotEmpty) {
            bookedById.putIfAbsent(local.id, () => local);
          }
        }
        _bookedRides
          ..clear()
          ..addAll(bookedById.values);

        if (_activeBooking != null &&
            !_bookedRides.any((r) => r.id == _activeBooking!.id)) {
          _activeBooking = null;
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
        _allRides
          ..clear()
          ..addAll(publicById.values);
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

    final list = _allRides.where((r) {
      if (r.status == 'cancelled' || r.status == 'completed') return false;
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
        if (_activeBooking?.id == ride.id) {
          _activeBookingId = booking.id;
        }
      }
      final idx = _allRides.indexWhere((r) => r.id == ride.id);
      if (idx != -1) {
        _allRides[idx] = _allRides[idx].copyWith(
          remainingSeats:
              (_allRides[idx].remainingSeats - effectiveSeats).clamp(0, 10),
        );
      }
      notifyListeners();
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
    }
  }

  Future<bool> confirmBooking(RideModel ride, {int? seats}) {
    return bookRide(ride, seats: seats);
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

    final allIdx = _allRides.indexWhere((r) => r.id == cleanId);
    if (allIdx != -1) {
      _allRides[allIdx] = _allRides[allIdx].copyWith(status: 'cancelled');
    }
    final pubIdx = _myPublishedRides.indexWhere((r) => r.id == cleanId);
    if (pubIdx != -1) {
      _myPublishedRides[pubIdx] =
          _myPublishedRides[pubIdx].copyWith(status: 'cancelled');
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
          (cleanDriver.isNotEmpty ? cleanDriver : 'MASHWAR Captain'),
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
          status: 'completed',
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
    required int availableSeats,
    required int pricePerSeat,
    bool acceptsParcels = true,
    int parcelPrice = 20,
    String? maxParcelSize,
    String? notes,
    bool isLadiesOnly = false,
    bool isInstantBooking = true,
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

    final newRide = RideModel(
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
    _allRides.insert(0, newRide);
    _myPublishedRides.insert(0, newRide);
    notifyListeners();
    AppRepositories.instance.rides.publishRide(newRide).catchError((Object e) {
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[RidesProvider] publishRide failed: $e');
      }
      notifyListeners();
      return newRide;
    });
    return newRide;
  }

  void rescheduleRide({
    required String rideId,
    required String newDate,
    required String newTime,
  }) {
    final idx = _allRides.indexWhere((r) => r.id == rideId);
    if (idx != -1) {
      _allRides[idx] = _allRides[idx].copyWith(
        departureDate: newDate,
        departureTime: newTime,
      );
    }
    final pubIdx = _myPublishedRides.indexWhere((r) => r.id == rideId);
    if (pubIdx != -1) {
      _myPublishedRides[pubIdx] = _myPublishedRides[pubIdx].copyWith(
        departureDate: newDate,
        departureTime: newTime,
      );
    }
    final bookIdx = _bookedRides.indexWhere((r) => r.id == rideId);
    if (bookIdx != -1) {
      _bookedRides[bookIdx] = _bookedRides[bookIdx].copyWith(
        departureDate: newDate,
        departureTime: newTime,
      );
    }
    if (_activeBooking != null && _activeBooking!.id == rideId) {
      _activeBooking = _activeBooking!.copyWith(
        departureDate: newDate,
        departureTime: newTime,
      );
    }
    notifyListeners();
    final repo = AppRepositories.instance.rides;
    if (repo is FirebaseRidesRepository) {
      unawaited(
        repo
            .rescheduleRide(
              rideId: rideId,
              newDate: newDate,
              newTime: newTime,
            )
            .then((ok) {
          if (!ok) {
            _lastError = repo.lastError;
            notifyListeners();
          }
        }),
      );
    }
  }
}
