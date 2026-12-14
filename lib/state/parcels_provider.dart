import 'dart:async';
import 'dart:math';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../core/config/app_environment.dart';
import '../data/mock_data.dart';
import '../data/models/parcel_model.dart';
import '../data/models/ride_model.dart';
import '../data/repositories/app_repositories.dart';
import '../data/repositories/contracts/i_parcels_repository.dart';
import '../data/repositories/implementations/firebase/firebase_parcels_repository.dart';
import '../data/repositories/implementations/parcels_repository_impl.dart';

class ParcelDisputeRecord {
  final String id;
  final String parcelId;
  final String reason;
  final String? customReason;
  final String details;
  final bool hasPhotoEvidence;
  final String status;
  final DateTime createdAt;

  const ParcelDisputeRecord({
    required this.id,
    required this.parcelId,
    required this.reason,
    this.customReason,
    required this.details,
    this.hasPhotoEvidence = false,
    this.status = 'under_review',
    required this.createdAt,
  });
}

class ParcelsProvider extends ChangeNotifier {
  static bool get _isLiveBackendMode =>
      AppEnvironment.isFirebaseRuntimeActive ||
      AppEnvironment.flavor != AppFlavor.development;

  String? _boundUserId;
  final List<ParcelModel> _parcels = [];
  final List<ParcelModel> _openRouteParcels = [];
  final Map<String, DateTime> _pendingLocalParcelIds = {};
  final Map<String, ParcelDisputeRecord> _disputes = {};
  bool _isLoading = false;
  String? _lastError;
  StreamSubscription<List<ParcelModel>>? _parcelsSub;
  String? _activeStreamUid;

  ParcelsProvider({String? initialUserId})
      : _boundUserId =
            (initialUserId != null && initialUserId.trim().isNotEmpty)
                ? initialUserId.trim()
                : null {
    if (!_isLiveBackendMode) {
      _parcels.addAll(MockData.initialParcels);
    }
  }

  void _cancelLiveSubscription() {
    unawaited(_parcelsSub?.cancel());
    _parcelsSub = null;
    _activeStreamUid = null;
  }

  void _partitionLiveParcels(Iterable<ParcelModel> incoming, String uid) {
    final owned = <String, ParcelModel>{};
    final openPool = <String, ParcelModel>{};
    for (final p in incoming) {
      if (p.id.isEmpty) continue;
      final isOwned = p.senderId == uid || p.driverId == uid;
      if (isOwned) {
        owned[p.id] = p;
      } else if (p.status == ParcelStatusStep.requested &&
          !p.isCancelled &&
          !p.isDisputed &&
          (p.driverId == null || p.driverId!.trim().isEmpty)) {
        openPool[p.id] = p;
      }
    }
    _parcels
      ..clear()
      ..addAll(owned.values);
    _openRouteParcels
      ..clear()
      ..addAll(openPool.values);
  }

  void _bindLiveStream(String uid) {
    if (!_isLiveBackendMode || AppEnvironment.useDevMocks) return;
    if (_activeStreamUid == uid && _parcelsSub != null) return;
    _cancelLiveSubscription();
    _activeStreamUid = uid;

    final repo = AppRepositories.instance.parcels;
    try {
      _parcelsSub = repo.streamParcelsForUser(uid).listen(
        (remote) {
          if (_isDisposed || _boundUserId != uid) return;
          _partitionLiveParcels(remote, uid);
          notifyListeners();
        },
        onError: (Object e) {
          if (kDebugMode) {
            debugPrint('[ParcelsProvider] streamParcelsForUser error: $e');
          }
        },
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[ParcelsProvider] _bindLiveStream($uid) warning: $e');
      }
    }
  }

  /// Syncs active auth user identity from [AuthProvider], clearing any previous
  /// account's parcels and disputes on sign-out or user switch and re-binding live stream.
  void syncAuthSession({required String? uid}) {
    final clean = uid?.trim();
    final normalizedNext =
        (clean != null && clean.isNotEmpty) ? clean : null;
    final previousUid = _boundUserId;
    _boundUserId = normalizedNext;

    final uidChanged = previousUid != normalizedNext;
    final shouldClearOnNull = normalizedNext == null &&
        (_isLiveBackendMode || uidChanged) &&
        (_parcels.isNotEmpty ||
            _openRouteParcels.isNotEmpty ||
            _disputes.isNotEmpty ||
            _parcelsSub != null);

    if (uidChanged || shouldClearOnNull) {
      _cancelLiveSubscription();
      _parcels.clear();
      _openRouteParcels.clear();
      _pendingLocalParcelIds.clear();
      _disputes.clear();
      _lastError = null;
      notifyListeners();

      if (normalizedNext != null && _isLiveBackendMode) {
        _bindLiveStream(normalizedNext);
        unawaited(loadParcels());
      }
    } else if (normalizedNext != null &&
        _isLiveBackendMode &&
        _activeStreamUid != normalizedNext) {
      _bindLiveStream(normalizedNext);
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
    _cancelLiveSubscription();
    super.dispose();
  }

  List<ParcelModel> get parcels => List.unmodifiable(_parcels);
  /// Open, unassigned (or assigned-to-me) route parcel requests that a carrier
  /// can still accept: never cancelled / disputed / declined / expired, and
  /// never the signed-in user's own request.
  List<ParcelModel> get openParcels {
    final byId = <String, ParcelModel>{};
    final now = DateTime.now();
    final uid = _boundUserId;
    for (final p in [..._openRouteParcels, ..._parcels]) {
      if (p.id.isNotEmpty &&
          p.status == ParcelStatusStep.requested &&
          !p.isCancelled &&
          !p.isDisputed &&
          !p.declinedByCarrier &&
          !p.isExpiredAt(now) &&
          (uid == null || p.senderId != uid) &&
          (p.driverId == null ||
              p.driverId!.trim().isEmpty ||
              p.driverId == uid)) {
        byId.putIfAbsent(p.id, () => p);
      }
    }
    return List.unmodifiable(byId.values);
  }

  /// IDs of known parcels that are NOT open (`requested`, un-cancelled,
  /// non-expired, unassigned). Used to hide Board ads mirrored from parcels
  /// (`linkedParcelId`) once matched / closed.
  Set<String> get closedOrMatchedParcelIds {
    final now = DateTime.now();
    final closed = <String>{};
    for (final p in [..._openRouteParcels, ..._parcels]) {
      if (p.id.isEmpty) continue;
      final isOpen = p.status == ParcelStatusStep.requested &&
          !p.isCancelled &&
          !p.isDisputed &&
          !p.declinedByCarrier &&
          !p.isExpiredAt(now) &&
          (p.driverId == null || p.driverId!.trim().isEmpty);
      if (!isOpen) closed.add(p.id);
    }
    return Set.unmodifiable(closed);
  }
  List<ParcelModel> get mySentParcels => List.unmodifiable(
        _parcels.where(
          (p) => _boundUserId != null && p.senderId == _boundUserId,
        ),
      );
  List<ParcelModel> get myCarrierParcels => List.unmodifiable(
        _parcels.where(
          (p) => _boundUserId != null && p.driverId == _boundUserId,
        ),
      );
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;
  ParcelModel? get currentTrackingParcel {
    if (_parcels.isNotEmpty) return _parcels.first;
    if ((AppEnvironment.isFirebaseRuntimeActive && !AppEnvironment.useDevMocks) ||
        _isLiveBackendMode) {
      return null;
    }
    return MockData.activeParcel;
  }
  ParcelModel? get activeTrackingParcel =>
      _parcels.isNotEmpty ? _parcels.first : null;
  Map<String, ParcelDisputeRecord> get disputes =>
      Map.unmodifiable(_disputes);

  ParcelDisputeRecord? disputeForParcel(String id) {
    final clean = id.trim();
    return _disputes[clean] ?? _disputes[clean.replaceAll('#', '')];
  }

  bool isParcelDisputed(String id) => disputeForParcel(id) != null;

  static String _generate4DigitOtp() {
    final rng = Random.secure();
    return '${1000 + rng.nextInt(9000)}';
  }

  fb_auth.User? _resolveCurrentAuthUser() {
    try {
      if (Firebase.apps.isEmpty) return null;
      return fb_auth.FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  /// Loads parcels from [AppRepositories.instance.parcels].
  /// In live Firebase/production mode, never merges [MockData.initialParcels]
  /// and strictly isolates user-owned parcels per [_boundUserId].
  Future<void> loadParcels() async {
    final uidAtStart = _boundUserId;
    _isLoading = true;
    notifyListeners();
    try {
      final remote = await AppRepositories.instance.parcels.getParcels();
      if (_isDisposed || (_isLiveBackendMode && _boundUserId != uidAtStart)) {
        return;
      }
      final nowUtc = DateTime.now().toUtc();
      _pendingLocalParcelIds.removeWhere(
        (_, ts) => nowUtc.difference(ts) > const Duration(seconds: 15),
      );
      final mergedById = <String, ParcelModel>{};
      for (final p in remote) {
        if (p.id.isNotEmpty) {
          _pendingLocalParcelIds.remove(p.id);
          mergedById[p.id] = p;
        }
      }
      for (final local in _parcels) {
        if (local.id.isNotEmpty &&
            (!_isLiveBackendMode ||
                _pendingLocalParcelIds.containsKey(local.id))) {
          mergedById.putIfAbsent(local.id, () => local);
        }
      }
      if (!_isLiveBackendMode) {
        for (final seed in MockData.initialParcels) {
          mergedById.putIfAbsent(seed.id, () => seed);
        }
        _parcels
          ..clear()
          ..addAll(mergedById.values);
      } else if (uidAtStart == null || uidAtStart.isEmpty) {
        _parcels.clear();
        _openRouteParcels.clear();
      } else {
        _partitionLiveParcels(mergedById.values, uidAtStart);
      }
    } catch (_) {
      if (!_isLiveBackendMode && _parcels.isEmpty) {
        _parcels.addAll(MockData.initialParcels);
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Creates either:
  /// 1. A traveler-matched parcel shipment (via [ride] or [driverName]/[driverId]), OR
  /// 2. A standalone on-route parcel request (when no specific traveler is chosen yet),
  /// minting fresh 4-digit pickup & delivery OTPs and syncing with `parcels` repository.
  ParcelModel sendParcel({
    String driverName = '',
    String? driverId,
    RideModel? ride,
    String? route,
    String? fromCity,
    String? toCity,
    String? stopoverCity,
    required String description,
    ParcelSize size = ParcelSize.small,
    double weightKg = 1.0,
    int estimatedValue = 100,
    required String receiverName,
    required String receiverPhone,
    String? senderId,
    String? senderName,
    String? senderPhone,
    int? fee,
    DateTime? expiresAt,
    String? rideId,
  }) {
    final authUser = _resolveCurrentAuthUser();
    final resolvedSenderId = (senderId != null && senderId.trim().isNotEmpty)
        ? senderId.trim()
        : ((authUser != null && authUser.uid.isNotEmpty)
            ? authUser.uid
            : (_boundUserId ??
                (_isLiveBackendMode ? '' : MockData.currentUser.id)));
    final resolvedSenderName =
        (senderName != null && senderName.trim().length >= 2)
            ? senderName.trim()
            : ((authUser?.displayName != null &&
                    authUser!.displayName!.trim().length >= 2)
                ? authUser.displayName!.trim()
                : (_isLiveBackendMode ? '' : MockData.currentUser.fullName));
    final resolvedSenderPhone =
        (senderPhone != null && senderPhone.trim().isNotEmpty)
            ? senderPhone.trim()
            : (authUser?.phoneNumber?.trim().isNotEmpty == true
                ? authUser!.phoneNumber!.trim()
                : (_isLiveBackendMode ? '' : MockData.currentUser.phone));

    final resolvedDriverName = driverName.trim().isNotEmpty
        ? driverName.trim()
        : (ride?.driverName.trim() ?? '');
    final resolvedDriverId = (driverId != null && driverId.trim().isNotEmpty)
        ? driverId.trim()
        : ride?.driverId;
    final resolvedFrom = (fromCity != null && fromCity.trim().isNotEmpty)
        ? fromCity.trim()
        : ride?.fromCity;
    final resolvedTo = (toCity != null && toCity.trim().isNotEmpty)
        ? toCity.trim()
        : ride?.toCity;
    final resolvedStopover =
        (stopoverCity != null && stopoverCity.trim().isNotEmpty)
            ? stopoverCity.trim()
            : ride?.stopoverCity;

    final resolvedRoute = (route != null && route.trim().isNotEmpty)
        ? route.trim()
        : ((resolvedFrom != null && resolvedTo != null)
            ? '$resolvedFrom ← $resolvedTo${ride != null ? " · ${ride.departureTime}" : ""}'
            : 'Route Parcel');

    final resolvedFee = fee ?? ride?.parcelPrice ?? 25;
    final pickupOtp = _generate4DigitOtp();
    var deliveryOtp = _generate4DigitOtp();
    if (deliveryOtp == pickupOtp) {
      deliveryOtp = _generate4DigitOtp();
    }

    const initialStatus = ParcelStatusStep.requested;

    final newParcel = ParcelModel(
      id: 'parcel_${DateTime.now().millisecondsSinceEpoch}',
      senderId: resolvedSenderId,
      senderName: resolvedSenderName,
      senderPhone: resolvedSenderPhone,
      driverId: resolvedDriverId,
      driverName: resolvedDriverName,
      fromCity: resolvedFrom,
      toCity: resolvedTo,
      stopoverCity: resolvedStopover,
      route: resolvedRoute,
      description: description.trim(),
      size: size,
      weightKg: weightKg.clamp(0.1, 50.0),
      estimatedValue: estimatedValue.clamp(0, 100000),
      receiverName: receiverName.trim(),
      receiverPhone: receiverPhone.trim(),
      fee: resolvedFee.clamp(0, 10000),
      pickupOtp: pickupOtp,
      deliveryOtp: deliveryOtp,
      status: initialStatus,
      rawStatus: initialStatus.name,
      expiresAt: expiresAt ?? DateTime.now().toUtc().add(const Duration(hours: 72)),
      rideId: (rideId != null && rideId.trim().isNotEmpty)
          ? rideId.trim()
          : ride?.id,
      trackingToken: ParcelModel.generateTrackingToken(),
    );
    _lastError = null;
    final uidAtSend = _boundUserId;
    _pendingLocalParcelIds[newParcel.id] = DateTime.now().toUtc();
    _parcels.insert(0, newParcel);
    notifyListeners();
    unawaited(
      AppRepositories.instance.parcels.createParcel(newParcel).then(
        (persisted) {
          if (_isDisposed ||
              (_isLiveBackendMode && _boundUserId != uidAtSend)) {
            return;
          }
          final idx = _parcels.indexWhere((p) => p.id == persisted.id);
          if (idx != -1) {
            _parcels[idx] = persisted;
            notifyListeners();
          }
        },
        onError: (Object e) {
          if (_isDisposed ||
              (_isLiveBackendMode && _boundUserId != uidAtSend)) {
            return;
          }
          _lastError = e.toString();
          if (kDebugMode) {
            debugPrint('[ParcelsProvider] sendParcel(${newParcel.id}) failed: $e');
          }
          notifyListeners();
        },
      ),
    );
    return newParcel;
  }

  /// Awaited variant of [sendParcel] that persists to Firestore, records
  /// [lastError] on failure, and returns the persisted [ParcelModel] (or `null` on error).
  Future<ParcelModel?> sendParcelAsync({
    String driverName = '',
    String? driverId,
    RideModel? ride,
    String? route,
    String? fromCity,
    String? toCity,
    String? stopoverCity,
    required String description,
    ParcelSize size = ParcelSize.small,
    double weightKg = 1.0,
    int estimatedValue = 100,
    required String receiverName,
    required String receiverPhone,
    String? senderId,
    String? senderName,
    String? senderPhone,
    int? fee,
    DateTime? expiresAt,
    String? rideId,
  }) async {
    _lastError = null;
    final authUser = _resolveCurrentAuthUser();
    final resolvedSenderId = (senderId != null && senderId.trim().isNotEmpty)
        ? senderId.trim()
        : ((authUser != null && authUser.uid.isNotEmpty)
            ? authUser.uid
            : (_boundUserId ??
                (_isLiveBackendMode ? '' : MockData.currentUser.id)));
    final resolvedSenderName =
        (senderName != null && senderName.trim().length >= 2)
            ? senderName.trim()
            : ((authUser?.displayName != null &&
                    authUser!.displayName!.trim().length >= 2)
                ? authUser.displayName!.trim()
                : (_isLiveBackendMode ? '' : MockData.currentUser.fullName));
    final resolvedSenderPhone =
        (senderPhone != null && senderPhone.trim().isNotEmpty)
            ? senderPhone.trim()
            : (authUser?.phoneNumber?.trim().isNotEmpty == true
                ? authUser!.phoneNumber!.trim()
                : (_isLiveBackendMode ? '' : MockData.currentUser.phone));

    final resolvedDriverName = driverName.trim().isNotEmpty
        ? driverName.trim()
        : (ride?.driverName.trim() ?? '');
    final resolvedDriverId = (driverId != null && driverId.trim().isNotEmpty)
        ? driverId.trim()
        : ride?.driverId;
    final resolvedFrom = (fromCity != null && fromCity.trim().isNotEmpty)
        ? fromCity.trim()
        : ride?.fromCity;
    final resolvedTo = (toCity != null && toCity.trim().isNotEmpty)
        ? toCity.trim()
        : ride?.toCity;
    final resolvedStopover =
        (stopoverCity != null && stopoverCity.trim().isNotEmpty)
            ? stopoverCity.trim()
            : ride?.stopoverCity;
    final resolvedRoute = (route != null && route.trim().isNotEmpty)
        ? route.trim()
        : ((resolvedFrom != null && resolvedTo != null)
            ? '$resolvedFrom ← $resolvedTo${ride != null ? " · ${ride.departureTime}" : ""}'
            : 'Route Parcel');
    final resolvedFee = fee ?? ride?.parcelPrice ?? 25;
    final pickupOtp = _generate4DigitOtp();
    var deliveryOtp = _generate4DigitOtp();
    if (deliveryOtp == pickupOtp) {
      deliveryOtp = _generate4DigitOtp();
    }
    const initialStatus = ParcelStatusStep.requested;

    final newParcel = ParcelModel(
      id: 'parcel_${DateTime.now().millisecondsSinceEpoch}',
      senderId: resolvedSenderId,
      senderName: resolvedSenderName,
      senderPhone: resolvedSenderPhone,
      driverId: resolvedDriverId,
      driverName: resolvedDriverName,
      fromCity: resolvedFrom,
      toCity: resolvedTo,
      stopoverCity: resolvedStopover,
      route: resolvedRoute,
      description: description.trim(),
      size: size,
      weightKg: weightKg.clamp(0.1, 50.0),
      estimatedValue: estimatedValue.clamp(0, 100000),
      receiverName: receiverName.trim(),
      receiverPhone: receiverPhone.trim(),
      fee: resolvedFee.clamp(0, 10000),
      pickupOtp: pickupOtp,
      deliveryOtp: deliveryOtp,
      status: initialStatus,
      rawStatus: initialStatus.name,
      expiresAt: expiresAt ?? DateTime.now().toUtc().add(const Duration(hours: 72)),
      rideId: (rideId != null && rideId.trim().isNotEmpty)
          ? rideId.trim()
          : ride?.id,
      trackingToken: ParcelModel.generateTrackingToken(),
    );

    _pendingLocalParcelIds[newParcel.id] = DateTime.now().toUtc();
    _parcels.insert(0, newParcel);
    notifyListeners();
    try {
      final persisted =
          await AppRepositories.instance.parcels.createParcel(newParcel);
      final idx = _parcels.indexWhere((p) => p.id == persisted.id);
      if (idx != -1) {
        _parcels[idx] = persisted;
        notifyListeners();
      }
      return persisted;
    } catch (e) {
      _parcels.removeWhere((p) => p.id == newParcel.id);
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[ParcelsProvider] sendParcelAsync(${newParcel.id}) failed: $e');
      }
      notifyListeners();
      return null;
    }
  }

  /// Accepts an open/requested parcel as the currently signed-in carrier,
  /// persisting `assignDriver` to Firestore and surfacing [lastError] on failure.
  Future<bool> acceptParcelRequest(
    String parcelId, {
    String? driverName,
    String? driverId,
  }) async {
    _lastError = null;
    final cleanId = parcelId.trim();
    if (cleanId.isEmpty) {
      _lastError = 'Invalid parcelId';
      notifyListeners();
      return false;
    }

    final authUser = _resolveCurrentAuthUser();
    final resolvedDriverId = (driverId != null && driverId.trim().isNotEmpty)
        ? driverId.trim()
        : ((authUser != null && authUser.uid.isNotEmpty)
            ? authUser.uid
            : (_boundUserId ?? ''));
    if (resolvedDriverId.isEmpty && _isLiveBackendMode) {
      _lastError = 'Authentication required to accept a parcel.';
      notifyListeners();
      return false;
    }
    final resolvedDriverName =
        (driverName != null && driverName.trim().length >= 2)
            ? driverName.trim()
            : ((authUser?.displayName != null &&
                    authUser!.displayName!.trim().length >= 2)
                ? authUser.displayName!.trim()
                : (_isLiveBackendMode
                    ? 'مسافر مشوار'
                    : MockData.currentUser.fullName));

    final index = _parcels.indexWhere((p) => p.id == cleanId);
    final openIndex =
        index == -1 ? _openRouteParcels.indexWhere((p) => p.id == cleanId) : -1;
    final previous = index != -1
        ? _parcels[index]
        : (openIndex != -1 ? _openRouteParcels[openIndex] : null);
    final promotedFromOpen = index == -1 && openIndex != -1;
    if (previous != null) {
      final accepted = previous.copyWith(
        driverId: resolvedDriverId.isNotEmpty ? resolvedDriverId : previous.driverId,
        driverName: resolvedDriverName,
        status: ParcelStatusStep.accepted,
      );
      if (index != -1) {
        _parcels[index] = accepted;
      } else {
        _openRouteParcels.removeAt(openIndex);
        _parcels.insert(0, accepted);
      }
      notifyListeners();
    }

    final repo = AppRepositories.instance.parcels;
    try {
      final ok = await repo.assignDriver(
        parcelId: cleanId,
        driverId: resolvedDriverId,
        driverName: resolvedDriverName,
      );
      if (!ok) {
        if (promotedFromOpen && previous != null) {
          _parcels.removeWhere((p) => p.id == cleanId);
          _openRouteParcels.insert(0, previous);
        } else if (index != -1 && previous != null && index < _parcels.length) {
          _parcels[index] = previous;
        }
        _lastError = (repo is FirebaseParcelsRepository && repo.lastError != null)
            ? repo.lastError
            : 'Failed to accept parcel request.';
        notifyListeners();
        return false;
      }
      return true;
    } catch (e) {
      if (promotedFromOpen && previous != null) {
        _parcels.removeWhere((p) => p.id == cleanId);
        _openRouteParcels.insert(0, previous);
      } else if (index != -1 && previous != null && index < _parcels.length) {
        _parcels[index] = previous;
      }
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[ParcelsProvider] acceptParcelRequest($cleanId) failed: $e');
      }
      notifyListeners();
      return false;
    }
  }

  /// Declines a pending parcel request as a carrier:
  /// - For pre-selected parcels, persists `cancelled` + `declinedByCarrier: true`
  ///   and sends a bilingual `parcel_declined` notification to the sender.
  /// - For open unassigned pool parcels, dismisses locally without cancelling for others.
  Future<bool> declineParcelRequest({
    required String parcelId,
    String? reason,
  }) async {
    _lastError = null;
    final cleanId = parcelId.trim();
    if (cleanId.isEmpty) {
      _lastError = 'Invalid parcelId';
      notifyListeners();
      return false;
    }

    final cleanReason = reason?.trim();
    final repo = AppRepositories.instance.parcels;
    try {
      final ok = await repo.declineParcelRequest(
        parcelId: cleanId,
        reason: cleanReason,
      );
      if (!ok) {
        _lastError =
            (repo is FirebaseParcelsRepository && repo.lastError != null)
                ? repo.lastError
                : 'Failed to decline parcel request.';
        notifyListeners();
        return false;
      }

      _openRouteParcels.removeWhere((p) => p.id == cleanId);
      final idx = _parcels.indexWhere((p) => p.id == cleanId);
      if (idx != -1) {
        _parcels[idx] = _parcels[idx].copyWith(
          isCancelled: true,
          declinedByCarrier: true,
          declineReason:
              (cleanReason != null && cleanReason.isNotEmpty) ? cleanReason : null,
          rawStatus: 'cancelled',
        );
      }
      notifyListeners();
      return true;
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[ParcelsProvider] declineParcelRequest($cleanId) failed: $e');
      }
      notifyListeners();
      return false;
    }
  }

  /// Requests a specific traveler's [RideModel] to carry a standalone route parcel
  /// while keeping status strictly `requested` (NEVER auto-accepting!) and notifying
  /// the requested traveler for explicit approval.
  void assignTravelerToParcel({
    required String parcelId,
    required RideModel ride,
  }) {
    final index = _parcels.indexWhere((p) => p.id == parcelId);
    if (index == -1) return;
    final current = _parcels[index];
    final resolvedRoute = '${ride.fromCity} ← ${ride.toCity} · ${ride.departureTime}';
    final resolvedFee = ride.parcelPrice > 0 ? ride.parcelPrice : current.fee;
    final resolvedDriverId = (ride.driverId != null && ride.driverId!.trim().isNotEmpty)
        ? ride.driverId!.trim()
        : '';
    final resolvedExpiresAt = ride.departureAt ?? current.expiresAt;
    _parcels[index] = current.copyWith(
      driverId: resolvedDriverId.isNotEmpty ? resolvedDriverId : ride.driverId,
      driverName: ride.driverName,
      fromCity: current.fromCity ?? ride.fromCity,
      toCity: current.toCity ?? ride.toCity,
      route: resolvedRoute,
      fee: resolvedFee,
      rideId: ride.id,
      expiresAt: resolvedExpiresAt,
      status: ParcelStatusStep.requested,
      rawStatus: ParcelStatusStep.requested.name,
    );
    notifyListeners();
    final repo = AppRepositories.instance.parcels;
    if (resolvedDriverId.isNotEmpty) {
      unawaited(
        repo
            .requestTravelerForParcel(
              parcelId: parcelId,
              driverId: resolvedDriverId,
              driverName: ride.driverName,
              route: resolvedRoute,
              fee: resolvedFee,
              rideId: ride.id,
              expiresAt: ride.departureAt,
            )
            .then((ok) {
          if (!ok) {
            _lastError =
                (repo is FirebaseParcelsRepository && repo.lastError != null)
                    ? repo.lastError
                    : 'Failed to request traveler for parcel.';
            notifyListeners();
          }
        }),
      );
    }
  }

  Future<bool> verifyPickupOtp(String parcelId, String otp) async {
    _lastError = null;
    final index = _parcels.indexWhere((p) => p.id == parcelId);
    if (index == -1) return false;
    final cleanInput = otp.replaceAll(' ', '').trim();
    final cleanStored = _parcels[index].pickupOtp.replaceAll(' ', '').trim();
    if (cleanInput.isEmpty || cleanInput != cleanStored) return false;

    final previous = _parcels[index];
    _parcels[index] = previous.copyWith(status: ParcelStatusStep.handedOver);
    notifyListeners();
    final ok = await AppRepositories.instance.parcels.verifyPickupOtp(parcelId, otp);
    if (!ok && _isLiveBackendMode) {
      if (index < _parcels.length) _parcels[index] = previous;
      final repo = AppRepositories.instance.parcels;
      _lastError = (repo is FirebaseParcelsRepository && repo.lastError != null)
          ? repo.lastError
          : 'Failed to verify pickup OTP.';
      notifyListeners();
      return false;
    }
    return true;
  }

  Future<bool> verifyDeliveryOtp(String parcelId, String otp) async {
    _lastError = null;
    final index = _parcels.indexWhere((p) => p.id == parcelId);
    if (index == -1) return false;
    final cleanInput = otp.replaceAll(' ', '').trim();
    final storedDelivery =
        _parcels[index].deliveryOtp?.replaceAll(' ', '').trim() ?? '';
    // Fail closed when deliveryOtp is absent/empty or mismatched.
    if (cleanInput.isEmpty ||
        storedDelivery.isEmpty ||
        cleanInput != storedDelivery) {
      return false;
    }

    final previous = _parcels[index];
    _parcels[index] = previous.copyWith(status: ParcelStatusStep.delivered);
    notifyListeners();
    final ok =
        await AppRepositories.instance.parcels.verifyDeliveryOtp(parcelId, otp);
    if (!ok && _isLiveBackendMode) {
      if (index < _parcels.length) _parcels[index] = previous;
      final repo = AppRepositories.instance.parcels;
      _lastError = (repo is FirebaseParcelsRepository && repo.lastError != null)
          ? repo.lastError
          : 'Failed to verify delivery OTP.';
      notifyListeners();
      return false;
    }
    return true;
  }

  void updateParcelStatus(String id, ParcelStatusStep newStatus) {
    final index = _parcels.indexWhere((p) => p.id == id);
    if (index != -1) {
      _parcels[index] = _parcels[index].copyWith(status: newStatus);
      notifyListeners();
      unawaited(
        AppRepositories.instance.parcels.updateParcelStatus(id, newStatus).then(
          (ok) {
            if (!ok) {
              final repo = AppRepositories.instance.parcels;
              _lastError =
                  (repo is FirebaseParcelsRepository && repo.lastError != null)
                      ? repo.lastError
                      : 'Failed to update parcel status.';
              notifyListeners();
            }
          },
        ),
      );
    }
  }

  /// Submits a parcel dispute report, updating the parcel's dispute note/status
  /// in memory and syncing safely via [AppRepositories.instance.parcels].
  Future<ParcelModel?> submitParcelDispute({
    String? parcelId,
    required String reason,
    String? customReason,
    required String details,
    bool hasPhotoEvidence = false,
  }) async {
    final rawId = parcelId?.trim() ?? '';
    final normalizedId = rawId.replaceAll('#', '').trim();
    final effectiveReason =
        (customReason != null && customReason.trim().isNotEmpty)
            ? customReason.trim()
            : reason.trim();
    final cleanDetails = details.trim();

    int targetIdx = -1;
    if (rawId.isNotEmpty) {
      targetIdx = _parcels.indexWhere(
        (p) => p.id == rawId || p.id == normalizedId,
      );
    }
    if (targetIdx == -1 && _parcels.isNotEmpty) {
      targetIdx = 0;
    }

    final resolvedParcelId =
        targetIdx != -1 ? _parcels[targetIdx].id : (rawId.isNotEmpty ? rawId : 'parcel_dispute');
    final disputeId = rawId.isNotEmpty ? rawId : '#4821';

    final record = ParcelDisputeRecord(
      id: disputeId,
      parcelId: resolvedParcelId,
      reason: effectiveReason,
      customReason: customReason?.trim(),
      details: cleanDetails,
      hasPhotoEvidence: hasPhotoEvidence,
      status: 'under_review',
      createdAt: DateTime.now(),
    );

    _disputes[disputeId] = record;
    if (normalizedId.isNotEmpty) {
      _disputes[normalizedId] = record;
    }
    _disputes[resolvedParcelId] = record;

    ParcelModel? updatedParcel;
    if (targetIdx != -1) {
      final current = _parcels[targetIdx];
      final baseDesc = current.description.split(' [بلاغ:').first.trim();
      final taggedDesc =
          '$baseDesc [بلاغ: $effectiveReason${cleanDetails.isNotEmpty ? " — $cleanDetails" : ""}]';
      final boundedDesc = taggedDesc.length > 240
          ? '${taggedDesc.substring(0, 237)}...'
          : taggedDesc;
      updatedParcel = current.copyWith(
        description: boundedDesc,
        isDisputed: true,
        rawStatus: 'disputed',
      );
      _parcels[targetIdx] = updatedParcel;
    }

    notifyListeners();

    final repo = AppRepositories.instance.parcels;
    if (repo is FirebaseParcelsRepository) {
      try {
        final authUser = _resolveCurrentAuthUser();
        await repo.submitDispute(
          disputeId: 'dsp_${DateTime.now().millisecondsSinceEpoch}',
          parcelId: resolvedParcelId,
          category: effectiveReason,
          description: cleanDetails.isNotEmpty ? cleanDetails : effectiveReason,
          complainantId: authUser?.uid ?? _boundUserId,
          complainantName:
              updatedParcel?.senderName ?? authUser?.displayName,
          respondentId: updatedParcel?.driverId,
          againstName: updatedParcel?.driverName,
          parcelDetails: updatedParcel != null
              ? '${updatedParcel.route} · ${updatedParcel.description}'
              : null,
        );
      } catch (_) {
        // Keep optimistic local dispute record when offline or unauthenticated.
      }
    } else if (updatedParcel != null) {
      try {
        if (repo is ParcelsRepositoryImpl) {
          await repo.markParcelDisputed(updatedParcel.id);
        } else {
          await repo.updateParcelStatus(updatedParcel.id, updatedParcel.status);
        }
      } catch (_) {
        // Keep optimistic local dispute record when offline or unauthenticated.
      }
    }

    return updatedParcel;
  }

  /// Ensures the given [parcelId] has a privacy-safe public `trackingToken`,
  /// backfilling legacy parcels on `parcels/{parcelId}` and upserting
  /// `parcel_tracking_public/{trackingToken}` when needed.
  Future<String> ensureParcelTrackingToken(String parcelId) async {
    final cleanId = parcelId.trim();
    if (cleanId.isEmpty) return '';

    final repo = AppRepositories.instance.parcels;
    String token = '';
    if (repo is FirebaseParcelsRepository) {
      token = await repo.ensureParcelTrackingToken(cleanId);
    } else if (repo is ParcelsRepositoryImpl) {
      token = await repo.ensureParcelTrackingToken(cleanId);
    }

    if (token.trim().isEmpty) {
      final localIdx = _parcels.indexWhere((p) => p.id == cleanId);
      final existing = localIdx != -1
          ? (_parcels[localIdx].trackingToken?.trim() ?? '')
          : '';
      token = (existing.length >= 16 && existing.length <= 64)
          ? existing
          : ParcelModel.generateTrackingToken();
    }

    final idx = _parcels.indexWhere((p) => p.id == cleanId);
    if (idx != -1 && _parcels[idx].trackingToken != token) {
      _parcels[idx] = _parcels[idx].copyWith(trackingToken: token);
      notifyListeners();
    }
    return token;
  }

  /// Parcels a cancelled trip has to release: still attached to [rideId], not
  /// yet handed to a carrier, not finished and not already cancelled.
  static List<ParcelModel> parcelsToReleaseForRide(
    Iterable<ParcelModel> parcels,
    String rideId,
  ) {
    final cleanRide = rideId.trim();
    if (cleanRide.isEmpty) return const <ParcelModel>[];
    return parcels
        .where(
          (p) =>
              (p.rideId ?? '').trim() == cleanRide &&
              !p.isCancelled &&
              p.status.index < ParcelStatusStep.handedOver.index,
        )
        .toList(growable: false);
  }

  /// Returns every parcel attached to a cancelled trip to the open pool so
  /// another traveller can carry it. Returns how many moved.
  Future<int> releaseParcelsForRide(String rideId, {String? reason}) async {
    final toRelease = parcelsToReleaseForRide(_parcels, rideId);
    if (toRelease.isEmpty) return 0;
    for (final parcel in toRelease) {
      final index = _parcels.indexWhere((p) => p.id == parcel.id);
      if (index == -1) continue;
      _parcels[index] = _parcels[index].releasedToPool();
    }
    notifyListeners();
    final repo = AppRepositories.instance.parcels;
    if (repo is IParcelsReleaseRepository) {
      final releaser = repo as IParcelsReleaseRepository;
      for (final parcel in toRelease) {
        final ok = await releaser.releaseParcelForCancelledRide(
          parcelId: parcel.id,
          reason: reason,
        );
        if (!ok) {
          _lastError = (repo is FirebaseParcelsRepository &&
                  repo.lastError != null)
              ? repo.lastError
              : 'Failed to return a parcel to the pool.';
        }
      }
      notifyListeners();
    }
    return toRelease.length;
  }

  Future<bool> cancelParcel(String id) async {
    _lastError = null;
    // Keep the parcel (flagged cancelled) so it moves to Past/History for the
    // sender instead of silently vanishing.
    final removedIndex = _parcels.indexWhere((p) => p.id == id);
    final removed = removedIndex != -1 ? _parcels[removedIndex] : null;
    if (removed != null) {
      _parcels[removedIndex] = removed.copyWith(isCancelled: true);
    }
    notifyListeners();
    final repo = AppRepositories.instance.parcels;
    if (repo is FirebaseParcelsRepository) {
      final ok = await repo.cancelParcel(id);
      if (!ok) {
        if (removed != null) {
          final idx = _parcels.indexWhere((p) => p.id == id);
          if (idx != -1) {
            _parcels[idx] = removed;
          } else {
            _parcels.insert(
              removedIndex.clamp(0, _parcels.length),
              removed,
            );
          }
        }
        _lastError = repo.lastError ?? 'Failed to cancel parcel.';
        notifyListeners();
      }
      return ok;
    }
    if (repo is ParcelsRepositoryImpl) {
      await repo.cancelParcel(id);
    }
    return true;
  }
}
