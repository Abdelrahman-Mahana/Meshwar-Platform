import 'dart:async';

import '../../mock_data.dart';
import '../../models/booking_model.dart';
import '../../models/ride_model.dart';
import '../contracts/i_rides_repository.dart';

class RidesRepositoryImpl implements IRidesRepository, IRidesLiveRepository {
  final List<RideModel> _rides;
  final List<RideModel> _bookedRides = [];
  final List<BookingModel> _bookings = [];
  final StreamController<void> _bookingsChangeController =
      StreamController<void>.broadcast();
  final StreamController<void> _ridesChangeController =
      StreamController<void>.broadcast();

  RidesRepositoryImpl({bool seedSampleData = true})
      : _rides = seedSampleData
            ? List<RideModel>.from(MockData.initialRides)
            : <RideModel>[];

  void _emitRidesChanged() {
    if (!_ridesChangeController.isClosed) {
      _ridesChangeController.add(null);
    }
  }

  void _emitBookingsChanged() {
    if (!_bookingsChangeController.isClosed) {
      _bookingsChangeController.add(null);
    }
  }

  @override
  Future<List<RideModel>> searchRides({
    required String fromCity,
    required String toCity,
    String? date,
    int? seats,
    bool? isLadiesOnly,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return _rides.where((r) {
      if (r.status != 'active' || r.remainingSeats <= 0 || r.isExpiredAt()) {
        return false;
      }
      final matchFrom = fromCity.isEmpty || r.fromCity.contains(fromCity);
      final matchTo = toCity.isEmpty || r.toCity.contains(toCity);
      final matchSeats = seats == null || r.remainingSeats >= seats;
      final matchLadies =
          isLadiesOnly == null || !isLadiesOnly || r.isLadiesOnly;
      return matchFrom && matchTo && matchSeats && matchLadies;
    }).toList();
  }

  @override
  Future<RideModel?> getRideDetails(String rideId) async {
    try {
      return _rides.firstWhere((r) => r.id == rideId);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<RideModel> publishRide(RideModel ride) async {
    await Future.delayed(const Duration(milliseconds: 400));
    _rides.insert(0, ride);
    return ride;
  }

  @override
  Future<BookingModel> bookRide({
    required String rideId,
    required int seats,
    required String pickupLocation,
    required String dropoffLocation,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));
    final rideIndex = _rides.indexWhere((r) => r.id == rideId);
    if (rideIndex != -1) {
      final currentRide = _rides[rideIndex];
      final newRemaining = (currentRide.remainingSeats - seats).clamp(0, 10);
      _rides[rideIndex] = currentRide.copyWith(remainingSeats: newRemaining);
      _bookedRides.add(currentRide);

      final booking = BookingModel(
        id: 'bk_${DateTime.now().millisecondsSinceEpoch}',
        rideId: rideId,
        driverId: currentRide.driverId,
        passengerId: 'usr_me_01',
        passengerName: 'عبدالرحمن المهنا',
        passengerPhone: '55123456',
        seats: seats,
        totalPrice: currentRide.pricePerSeat * seats,
        pickupLocation: pickupLocation,
        dropoffLocation: dropoffLocation,
        status: BookingStatus.pending,
        otpCode: '5912',
        createdAt: DateTime.now(),
      );
      _bookings.insert(0, booking);
      if (!_bookingsChangeController.isClosed) {
        _bookingsChangeController.add(null);
      }
      return booking;
    }
    throw Exception('Ride not found');
  }

  @override
  Future<List<RideModel>> getMyBookedRides() async {
    return _bookedRides;
  }

  @override
  Future<List<RideModel>> getMyDriverRides() async {
    return _rides.where((r) => r.driverName == 'عبدالرحمن المهنا').toList();
  }

  List<BookingModel> _bookingsFor(String driverId) {
    final clean = driverId.trim();
    if (clean.isEmpty) return const [];
    final list = _bookings.where((b) => b.driverId == clean).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<BookingModel>.unmodifiable(list);
  }

  @override
  Future<List<BookingModel>> getBookingsForMyRides(String driverId) async {
    return _bookingsFor(driverId);
  }

  @override
  Stream<List<BookingModel>> streamBookingsForDriver(String driverId) {
    final clean = driverId.trim();
    if (clean.isEmpty) return Stream<List<BookingModel>>.value(const []);
    return Stream<List<BookingModel>>.multi((subscriber) {
      subscriber.add(_bookingsFor(clean));
      final sub = _bookingsChangeController.stream.listen((_) {
        if (!subscriber.isClosed) subscriber.add(_bookingsFor(clean));
      });
      subscriber.onCancel = sub.cancel;
    });
  }

  @override
  Future<bool> respondToBooking({
    required String bookingId,
    required String status,
    String? passengerId,
    String? rideTitle,
    String? reason,
  }) async {
    final idx = _bookings.indexWhere((b) => b.id == bookingId);
    if (idx == -1) return false;
    final parsed = BookingStatus.values.firstWhere(
      (e) => e.name == status,
      orElse: () => status == 'rejected'
          ? BookingStatus.cancelled
          : BookingStatus.confirmed,
    );
    _bookings[idx] = _bookings[idx].copyWith(
      status: parsed,
      cancellationReason: reason,
    );
    if (parsed == BookingStatus.cancelled) {
      final rideIdx = _rides.indexWhere((r) => r.id == _bookings[idx].rideId);
      if (rideIdx != -1) {
        _rides[rideIdx] = _rides[rideIdx].copyWith(
          remainingSeats: (_rides[rideIdx].remainingSeats + _bookings[idx].seats)
              .clamp(0, _rides[rideIdx].totalSeats),
        );
      }
    }
    if (!_bookingsChangeController.isClosed) {
      _bookingsChangeController.add(null);
    }
    return true;
  }

  @override
  Future<bool> cancelBooking(String bookingId, {String? reason}) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final idx = _bookings.indexWhere((b) => b.id == bookingId);
    if (idx != -1) {
      final booking = _bookings[idx];
      _bookings[idx] = booking.copyWith(
        status: BookingStatus.cancelled,
        cancellationReason: reason,
      );
      final rideIdx = _rides.indexWhere((r) => r.id == booking.rideId);
      if (rideIdx != -1) {
        _rides[rideIdx] = _rides[rideIdx].copyWith(
          remainingSeats: (_rides[rideIdx].remainingSeats + booking.seats)
              .clamp(0, _rides[rideIdx].totalSeats),
        );
      }
      if (!_bookingsChangeController.isClosed) {
        _bookingsChangeController.add(null);
      }
    }
    return true;
  }

  @override
  Future<bool> startRide(String rideId) async {
    final idx = _rides.indexWhere((r) => r.id == rideId);
    if (idx != -1) {
      _rides[idx] = _rides[idx].copyWith(status: 'in_transit');
    }
    for (var i = 0; i < _bookings.length; i++) {
      final b = _bookings[i];
      if (b.rideId != rideId) continue;
      if (b.status == BookingStatus.confirmed) {
        _bookings[i] = b.copyWith(status: BookingStatus.active);
      } else if (b.status == BookingStatus.pending) {
        _bookings[i] = b.copyWith(
          status: BookingStatus.cancelled,
          cancellationReason: 'ride_departed',
        );
        if (idx != -1) {
          _rides[idx] = _rides[idx].copyWith(
            remainingSeats: (_rides[idx].remainingSeats + b.seats)
                .clamp(0, _rides[idx].totalSeats),
          );
        }
      }
    }
    _emitRidesChanged();
    _emitBookingsChanged();
    return true;
  }

  @override
  Future<bool> completeRide(String rideId) async {
    final idx = _rides.indexWhere((r) => r.id == rideId);
    if (idx != -1) {
      _rides[idx] = _rides[idx].copyWith(status: 'completed');
    }
    for (var i = 0; i < _bookings.length; i++) {
      final b = _bookings[i];
      if (b.rideId != rideId) continue;
      if (b.status == BookingStatus.confirmed ||
          b.status == BookingStatus.active) {
        _bookings[i] = b.copyWith(status: BookingStatus.completed);
      } else if (b.status == BookingStatus.pending) {
        // Lingering pending requests never confirmed -> auto-cancel.
        _bookings[i] = b.copyWith(
          status: BookingStatus.cancelled,
          cancellationReason: 'ride_completed',
        );
      }
    }
    _emitRidesChanged();
    _emitBookingsChanged();
    return true;
  }

  @override
  Future<bool> cancelRide(String rideId, {String? reason}) async {
    final idx = _rides.indexWhere((r) => r.id == rideId);
    if (idx != -1) {
      _rides[idx] = _rides[idx].copyWith(status: 'cancelled');
    }
    final resolvedReason = (reason != null && reason.trim().isNotEmpty)
        ? reason.trim()
        : 'ride_cancelled';
    for (var i = 0; i < _bookings.length; i++) {
      final b = _bookings[i];
      if (b.rideId != rideId) continue;
      if (b.status != BookingStatus.cancelled &&
          b.status != BookingStatus.completed) {
        _bookings[i] = b.copyWith(
          status: BookingStatus.cancelled,
          cancellationReason: resolvedReason,
        );
      }
    }
    _emitRidesChanged();
    _emitBookingsChanged();
    return true;
  }

  @override
  Future<bool> rescheduleRide({
    required String rideId,
    required String newDate,
    required String newTime,
    DateTime? departureAt,
  }) async {
    final idx = _rides.indexWhere((r) => r.id == rideId);
    if (idx != -1) {
      _rides[idx] = _rides[idx].copyWith(
        departureDate: newDate,
        departureTime: newTime,
        departureAt: departureAt,
      );
      _emitRidesChanged();
      return true;
    }
    return false;
  }

  @override
  Stream<List<RideModel>> streamPublicRides() {
    return Stream<List<RideModel>>.multi((subscriber) {
      subscriber.add(List<RideModel>.unmodifiable(_rides));
      final sub = _ridesChangeController.stream.listen((_) {
        if (!subscriber.isClosed) {
          subscriber.add(List<RideModel>.unmodifiable(_rides));
        }
      });
      subscriber.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<RideModel>> streamMyDriverRides(String driverId) {
    final clean = driverId.trim();
    if (clean.isEmpty) return Stream<List<RideModel>>.value(const []);
    List<RideModel> filter() => List<RideModel>.unmodifiable(
          _rides.where((r) => r.driverId == clean),
        );
    return Stream<List<RideModel>>.multi((subscriber) {
      subscriber.add(filter());
      final sub = _ridesChangeController.stream.listen((_) {
        if (!subscriber.isClosed) subscriber.add(filter());
      });
      subscriber.onCancel = sub.cancel;
    });
  }

  @override
  Stream<List<BookingModel>> streamDriverBookings(String driverId) =>
      streamBookingsForDriver(driverId);

  @override
  Stream<List<BookingModel>> streamPassengerBookings(String passengerId) {
    final clean = passengerId.trim();
    if (clean.isEmpty) return Stream<List<BookingModel>>.value(const []);
    List<BookingModel> filter() {
      final list = _bookings.where((b) => b.passengerId == clean).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return List<BookingModel>.unmodifiable(list);
    }

    return Stream<List<BookingModel>>.multi((subscriber) {
      subscriber.add(filter());
      final sub = _bookingsChangeController.stream.listen((_) {
        if (!subscriber.isClosed) subscriber.add(filter());
      });
      subscriber.onCancel = sub.cancel;
    });
  }
}
