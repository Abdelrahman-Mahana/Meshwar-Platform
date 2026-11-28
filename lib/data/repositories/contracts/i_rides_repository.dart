import '../../models/booking_model.dart';
import '../../models/ride_model.dart';

abstract class IRidesRepository {
  Future<List<RideModel>> searchRides({
    required String fromCity,
    required String toCity,
    String? date,
    int? seats,
    bool? isLadiesOnly,
  });

  Future<RideModel?> getRideDetails(String rideId);
  Future<RideModel> publishRide(RideModel ride);
  Future<BookingModel> bookRide({
    required String rideId,
    required int seats,
    required String pickupLocation,
    required String dropoffLocation,
  });
  Future<List<RideModel>> getMyBookedRides();
  Future<List<RideModel>> getMyDriverRides();
  Future<List<BookingModel>> getBookingsForMyRides(String driverId);
  Stream<List<BookingModel>> streamBookingsForDriver(String driverId);
  Future<bool> respondToBooking({
    required String bookingId,
    required String status,
    String? passengerId,
    String? rideTitle,
    String? reason,
  });
  Future<bool> cancelBooking(String bookingId, {String? reason});
  Future<bool> completeRide(String rideId);
  Future<bool> cancelRide(String rideId, {String? reason});
}

/// Optional real-time lifecycle & live snapshot contract implemented by
/// [FirebaseRidesRepository] and [RidesRepositoryImpl] without breaking existing
/// `implements IRidesRepository` test fakes.
abstract interface class IRidesLiveRepository {
  Future<bool> startRide(String rideId);
  Future<bool> rescheduleRide({
    required String rideId,
    required String newDate,
    required String newTime,
    DateTime? departureAt,
  });
  Stream<List<RideModel>> streamPublicRides();
  Stream<List<RideModel>> streamMyDriverRides(String driverId);
  Stream<List<BookingModel>> streamDriverBookings(String driverId);
  Stream<List<BookingModel>> streamPassengerBookings(String passengerId);
}

extension RidesRepositoryLiveExtension on IRidesRepository {
  Future<bool> startRide(String rideId) {
    final self = this;
    if (self is IRidesLiveRepository) {
      return (self as IRidesLiveRepository).startRide(rideId);
    }
    return Future<bool>.value(false);
  }

  Future<bool> rescheduleRide({
    required String rideId,
    required String newDate,
    required String newTime,
    DateTime? departureAt,
  }) {
    final self = this;
    if (self is IRidesLiveRepository) {
      return (self as IRidesLiveRepository).rescheduleRide(
        rideId: rideId,
        newDate: newDate,
        newTime: newTime,
        departureAt: departureAt,
      );
    }
    return Future<bool>.value(false);
  }

  Stream<List<RideModel>> streamPublicRides() {
    final self = this;
    if (self is IRidesLiveRepository) {
      return (self as IRidesLiveRepository).streamPublicRides();
    }
    return const Stream<List<RideModel>>.empty();
  }

  Stream<List<RideModel>> streamMyDriverRides(String driverId) {
    final self = this;
    if (self is IRidesLiveRepository) {
      return (self as IRidesLiveRepository).streamMyDriverRides(driverId);
    }
    return const Stream<List<RideModel>>.empty();
  }

  Stream<List<BookingModel>> streamDriverBookings(String driverId) {
    final self = this;
    if (self is IRidesLiveRepository) {
      return (self as IRidesLiveRepository).streamDriverBookings(driverId);
    }
    return streamBookingsForDriver(driverId);
  }

  Stream<List<BookingModel>> streamPassengerBookings(String passengerId) {
    final self = this;
    if (self is IRidesLiveRepository) {
      return (self as IRidesLiveRepository)
          .streamPassengerBookings(passengerId);
    }
    return const Stream<List<BookingModel>>.empty();
  }
}
