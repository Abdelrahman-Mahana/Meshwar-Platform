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
