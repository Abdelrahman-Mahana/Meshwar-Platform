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
}
