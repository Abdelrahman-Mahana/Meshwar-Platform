import 'dart:async';

import '../../models/parcel_model.dart';
import '../../mock_data.dart';
import '../contracts/i_parcels_repository.dart';

class ParcelsRepositoryImpl implements IParcelsRepository, IParcelsLiveRepository {
  final List<ParcelModel> _parcels;
  final StreamController<void> _changeController =
      StreamController<void>.broadcast();

  ParcelsRepositoryImpl({bool seedSampleData = true})
      : _parcels =
            seedSampleData ? [MockData.activeParcel] : <ParcelModel>[];

  void _emitChanged() {
    if (!_changeController.isClosed) {
      _changeController.add(null);
    }
  }

  @override
  Future<List<ParcelModel>> getParcels() async {
    await Future.delayed(const Duration(milliseconds: 200));
    return _parcels;
  }

  @override
  Future<ParcelModel?> getParcelDetails(String parcelId) async {
    try {
      return _parcels.firstWhere((p) => p.id == parcelId);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<ParcelModel> createParcel(ParcelModel parcel) async {
    await Future.delayed(const Duration(milliseconds: 350));
    _parcels.insert(0, parcel);
    _emitChanged();
    return parcel;
  }

  @override
  Future<bool> verifyPickupOtp(String parcelId, String otp) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final index = _parcels.indexWhere((p) => p.id == parcelId);
    if (index != -1 && _parcels[index].pickupOtp == otp) {
      _parcels[index] = _parcels[index].copyWith(status: ParcelStatusStep.handedOver);
      _emitChanged();
      return true;
    }
    return false;
  }

  @override
  Future<bool> verifyDeliveryOtp(String parcelId, String otp) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final index = _parcels.indexWhere((p) => p.id == parcelId);
    if (index != -1) {
      _parcels[index] = _parcels[index].copyWith(status: ParcelStatusStep.delivered);
      _emitChanged();
      return true;
    }
    return false;
  }

  @override
  Future<bool> updateParcelStatus(String parcelId, ParcelStatusStep status) async {
    final index = _parcels.indexWhere((p) => p.id == parcelId);
    if (index != -1) {
      _parcels[index] = _parcels[index].copyWith(status: status);
      _emitChanged();
      return true;
    }
    return false;
  }

  @override
  Future<bool> assignDriver({
    required String parcelId,
    required String driverId,
    String? driverName,
    String? route,
    int? fee,
  }) async {
    final index = _parcels.indexWhere((p) => p.id == parcelId);
    if (index == -1) return false;
    _parcels[index] = _parcels[index].copyWith(
      driverId: driverId.trim().isNotEmpty ? driverId.trim() : null,
      driverName: (driverName != null && driverName.trim().isNotEmpty)
          ? driverName.trim()
          : _parcels[index].driverName,
      route: (route != null && route.trim().isNotEmpty)
          ? route.trim()
          : _parcels[index].route,
      fee: fee ?? _parcels[index].fee,
      status: ParcelStatusStep.accepted,
    );
    _emitChanged();
    return true;
  }

  @override
  Stream<List<ParcelModel>> streamParcelsForUser(String uid) {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) return Stream<List<ParcelModel>>.value(const []);
    List<ParcelModel> snapshot() => List<ParcelModel>.unmodifiable(
          _parcels.where(
            (p) =>
                p.senderId == cleanUid ||
                p.driverId == cleanUid ||
                (p.status == ParcelStatusStep.requested &&
                    !p.isCancelled &&
                    !p.isDisputed &&
                    (p.driverId == null || p.driverId!.trim().isEmpty)),
          ),
        );
    return Stream<List<ParcelModel>>.multi((subscriber) {
      subscriber.add(snapshot());
      final sub = _changeController.stream.listen((_) {
        if (!subscriber.isClosed) subscriber.add(snapshot());
      });
      subscriber.onCancel = sub.cancel;
    });
  }
}
