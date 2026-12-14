import 'dart:async';

import '../../models/parcel_model.dart';
import '../../mock_data.dart';
import '../contracts/i_parcels_repository.dart';
import 'firebase/firebase_parcels_repository.dart';

class ParcelsRepositoryImpl
    implements
        IParcelsRepository,
        IParcelsLiveRepository,
        IParcelsRideLinkRepository,
        IParcelsReleaseRepository {
  final List<ParcelModel> _parcels;
  final Map<String, Map<String, dynamic>> _publicTrackingDocs = {};
  final StreamController<void> _changeController =
      StreamController<void>.broadcast();

  ParcelsRepositoryImpl({bool seedSampleData = true})
      : _parcels =
            seedSampleData ? [MockData.activeParcel] : <ParcelModel>[] {
    for (final parcel in _parcels) {
      if (parcel.trackingToken != null &&
          parcel.trackingToken!.trim().isNotEmpty) {
        _upsertPublicTracking(parcel);
      }
    }
  }

  Map<String, Map<String, dynamic>> get publicTrackingDocs =>
      Map.unmodifiable(_publicTrackingDocs);

  void _upsertPublicTracking(ParcelModel parcel) {
    final token = parcel.trackingToken?.trim() ?? '';
    if (token.length < 16 || token.length > 64) return;
    final existing = _publicTrackingDocs[token];
    final nowIso = DateTime.now().toUtc().toIso8601String();
    _publicTrackingDocs[token] =
        FirebaseParcelsRepository.buildSanitizedPublicTrackingPayload(
      trackingToken: token,
      parcelId: parcel.id,
      senderId: parcel.senderId ?? '',
      driverId: parcel.driverId,
      fromCity: parcel.fromCity,
      toCity: parcel.toCity,
      route: parcel.route,
      status: parcel.effectiveStatus,
      sizeLabel: parcel.size.name,
      description: parcel.description,
      driverName: parcel.driverName,
      driverVerified: false,
      isCancelled: parcel.isCancelled,
      isDisputed: parcel.isDisputed,
      createdAtValue: existing?['createdAt'] ??
          parcel.createdAt?.toUtc().toIso8601String() ??
          nowIso,
      updatedAtValue: nowIso,
    );
  }

  Future<String> ensureParcelTrackingToken(String parcelId) async {
    final cleanId = parcelId.trim();
    if (cleanId.isEmpty) return '';
    final index = _parcels.indexWhere((p) => p.id == cleanId);
    if (index == -1) {
      return ParcelModel.generateTrackingToken();
    }
    final current = _parcels[index];
    final existing = current.trackingToken?.trim() ?? '';
    final token = (existing.length >= 16 && existing.length <= 64)
        ? existing
        : ParcelModel.generateTrackingToken();
    final updated = token == existing
        ? current
        : current.copyWith(trackingToken: token);
    _parcels[index] = updated;
    _upsertPublicTracking(updated);
    _emitChanged();
    return token;
  }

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
    final existingToken = parcel.trackingToken?.trim() ?? '';
    final resolvedToken =
        (existingToken.length >= 16 && existingToken.length <= 64)
            ? existingToken
            : ParcelModel.generateTrackingToken();
    final resolved = parcel.copyWith(trackingToken: resolvedToken);
    _parcels.insert(0, resolved);
    _upsertPublicTracking(resolved);
    _emitChanged();
    return resolved;
  }

  @override
  Future<bool> verifyPickupOtp(String parcelId, String otp) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final index = _parcels.indexWhere((p) => p.id == parcelId);
    if (index != -1 && _parcels[index].pickupOtp == otp) {
      _parcels[index] = _parcels[index].copyWith(status: ParcelStatusStep.handedOver);
      _upsertPublicTracking(_parcels[index]);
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
      _upsertPublicTracking(_parcels[index]);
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
      _upsertPublicTracking(_parcels[index]);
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
    _upsertPublicTracking(_parcels[index]);
    _emitChanged();
    return true;
  }

  @override
  Future<bool> requestTravelerForParcel({
    required String parcelId,
    required String driverId,
    String? driverName,
    String? route,
    int? fee,
    String? rideId,
    DateTime? expiresAt,
  }) async {
    final index = _parcels.indexWhere((p) => p.id == parcelId);
    if (index == -1) return false;
    final cleanRideId = rideId?.trim();
    _parcels[index] = _parcels[index].copyWith(
      driverId: driverId.trim().isNotEmpty ? driverId.trim() : null,
      driverName: (driverName != null && driverName.trim().isNotEmpty)
          ? driverName.trim()
          : _parcels[index].driverName,
      route: (route != null && route.trim().isNotEmpty)
          ? route.trim()
          : _parcels[index].route,
      fee: fee ?? _parcels[index].fee,
      rideId: (cleanRideId != null && cleanRideId.isNotEmpty)
          ? cleanRideId
          : _parcels[index].rideId,
      expiresAt: expiresAt ?? _parcels[index].expiresAt,
      status: ParcelStatusStep.requested,
      rawStatus: ParcelStatusStep.requested.name,
    );
    _upsertPublicTracking(_parcels[index]);
    _emitChanged();
    return true;
  }

  @override
  Future<bool> declineParcelRequest({
    required String parcelId,
    String? reason,
  }) async {
    final cleanId = parcelId.trim();
    if (cleanId.isEmpty) return false;
    final index = _parcels.indexWhere((p) => p.id == cleanId);
    if (index == -1) return true;
    final parcel = _parcels[index];
    final assignedDriver = parcel.driverId?.trim() ?? '';
    if (assignedDriver.isEmpty) {
      // Open unassigned pool parcel: carrier passes without cancelling for other carriers.
      return true;
    }
    final cleanReason = reason?.trim();
    _parcels[index] = parcel.copyWith(
      isCancelled: true,
      declinedByCarrier: true,
      declineReason:
          (cleanReason != null && cleanReason.isNotEmpty) ? cleanReason : null,
      rawStatus: 'cancelled',
    );
    _upsertPublicTracking(_parcels[index]);
    _emitChanged();
    return true;
  }

  @override
  Future<bool> releaseParcelForCancelledRide({
    required String parcelId,
    String? reason,
  }) async {
    final index = _parcels.indexWhere((p) => p.id == parcelId.trim());
    if (index == -1) return false;
    _parcels[index] = _parcels[index].releasedToPool();
    _upsertPublicTracking(_parcels[index]);
    _emitChanged();
    return true;
  }

  Future<bool> cancelParcel(String parcelId) async {
    final index = _parcels.indexWhere((p) => p.id == parcelId.trim());
    if (index == -1) return false;
    _parcels[index] = _parcels[index].copyWith(
      isCancelled: true,
      rawStatus: 'cancelled',
    );
    _upsertPublicTracking(_parcels[index]);
    _emitChanged();
    return true;
  }

  Future<bool> markParcelDisputed(String parcelId) async {
    final index = _parcels.indexWhere((p) => p.id == parcelId.trim());
    if (index == -1) return false;
    _parcels[index] = _parcels[index].copyWith(
      isDisputed: true,
      rawStatus: 'disputed',
    );
    _upsertPublicTracking(_parcels[index]);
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
                    !p.isExpiredAt() &&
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
