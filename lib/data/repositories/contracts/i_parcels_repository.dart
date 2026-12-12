import '../../models/parcel_model.dart';

abstract class IParcelsRepository {
  Future<List<ParcelModel>> getParcels();
  Future<ParcelModel?> getParcelDetails(String parcelId);
  Future<ParcelModel> createParcel(ParcelModel parcel);
  Future<bool> verifyPickupOtp(String parcelId, String otp);
  Future<bool> verifyDeliveryOtp(String parcelId, String otp);
  Future<bool> updateParcelStatus(String parcelId, ParcelStatusStep status);
}

/// Optional live snapshot & assignment contract implemented by
/// [FirebaseParcelsRepository] and [ParcelsRepositoryImpl] without breaking
/// existing `implements IParcelsRepository` fakes.
abstract interface class IParcelsLiveRepository {
  Stream<List<ParcelModel>> streamParcelsForUser(String uid);
  Future<bool> assignDriver({
    required String parcelId,
    required String driverId,
    String? driverName,
    String? route,
    int? fee,
  });
  Future<bool> requestTravelerForParcel({
    required String parcelId,
    required String driverId,
    String? driverName,
    String? route,
    int? fee,
  });
  Future<bool> declineParcelRequest({
    required String parcelId,
    String? reason,
  });
}

/// Optional extension interface for repositories that persist `rideId` and
/// `expiresAt` when attaching a traveler ride to an open parcel.
abstract interface class IParcelsRideLinkRepository {
  Future<bool> requestTravelerForParcel({
    required String parcelId,
    required String driverId,
    String? driverName,
    String? route,
    int? fee,
    String? rideId,
    DateTime? expiresAt,
  });
}

extension ParcelsRepositoryLiveExtension on IParcelsRepository {
  Stream<List<ParcelModel>> streamParcelsForUser(String uid) {
    final self = this;
    if (self is IParcelsLiveRepository) {
      return (self as IParcelsLiveRepository).streamParcelsForUser(uid);
    }
    return const Stream<List<ParcelModel>>.empty();
  }

  Future<bool> assignDriver({
    required String parcelId,
    required String driverId,
    String? driverName,
    String? route,
    int? fee,
  }) {
    final self = this;
    if (self is IParcelsLiveRepository) {
      return (self as IParcelsLiveRepository).assignDriver(
        parcelId: parcelId,
        driverId: driverId,
        driverName: driverName,
        route: route,
        fee: fee,
      );
    }
    return updateParcelStatus(parcelId, ParcelStatusStep.accepted);
  }

  Future<bool> requestTravelerForParcel({
    required String parcelId,
    required String driverId,
    String? driverName,
    String? route,
    int? fee,
    String? rideId,
    DateTime? expiresAt,
  }) {
    final self = this;
    if (self is IParcelsRideLinkRepository) {
      return (self as IParcelsRideLinkRepository).requestTravelerForParcel(
        parcelId: parcelId,
        driverId: driverId,
        driverName: driverName,
        route: route,
        fee: fee,
        rideId: rideId,
        expiresAt: expiresAt,
      );
    }
    if (self is IParcelsLiveRepository) {
      return (self as IParcelsLiveRepository).requestTravelerForParcel(
        parcelId: parcelId,
        driverId: driverId,
        driverName: driverName,
        route: route,
        fee: fee,
      );
    }
    return Future<bool>.value(true);
  }

  Future<bool> declineParcelRequest({
    required String parcelId,
    String? reason,
  }) {
    final self = this;
    if (self is IParcelsLiveRepository) {
      return (self as IParcelsLiveRepository).declineParcelRequest(
        parcelId: parcelId,
        reason: reason,
      );
    }
    return Future<bool>.value(true);
  }
}

/// Optional contract for returning a parcel to the open pool when the trip it
/// was booked on is cancelled. Kept separate so existing fakes that implement
/// [IParcelsLiveRepository] keep compiling.
abstract interface class IParcelsReleaseRepository {
  Future<bool> releaseParcelForCancelledRide({
    required String parcelId,
    String? reason,
  });
}
