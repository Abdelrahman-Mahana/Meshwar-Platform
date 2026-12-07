import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../../../services/firebase_firestore_service.dart';
import '../../contracts/i_admin_repository.dart';
import '../admin_repository_impl.dart';

/// Production Cloud Firestore implementation of [IAdminRepository].
/// Synchronizes platform configuration, service catalog rules, corridors, feature flags,
/// and immutable audit logs with graceful offline fallback to [AdminRepositoryImpl].
class FirebaseAdminRepository implements IAdminRepository {
  final FirebaseFirestore? _injectedFirestore;
  final AdminRepositoryImpl _localFallback = AdminRepositoryImpl();

  FirebaseAdminRepository({FirebaseFirestore? firestore})
      : _injectedFirestore = firestore;

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> get _globalSnapshotDoc =>
      _firestore.collection(FirestoreCollections.platformConfig).doc('global');

  @override
  Future<Map<String, dynamic>?> loadPlatformSnapshot() async {
    try {
      final doc = await _globalSnapshotDoc.get();
      if (doc.exists && doc.data() != null) {
        return doc.data();
      }
    } catch (_) {
      // Fallback safely if unauthenticated or offline during startup.
    }
    return _localFallback.loadPlatformSnapshot();
  }

  static String _normalizeBannerType(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'warning':
        return 'warning';
      case 'urgent':
      case 'alert':
        return 'alert';
      case 'promo':
        return 'promo';
      case 'maintenance':
        return 'maintenance';
      default:
        return 'info';
    }
  }

  static String _truncate(String value, int maxLen) {
    final trimmed = value.trim();
    if (trimmed.length <= maxLen) return trimmed;
    return trimmed.substring(0, maxLen);
  }

  /// Formats `accentHex` as a canonical `#AARRGGBB` hex string matching
  /// `firestore.rules` (`isValidServiceCatalogItem`).
  static String? formatAccentHex(dynamic raw) {
    if (raw is num) {
      final val = raw.toInt() & 0xFFFFFFFF;
      return '#${val.toRadixString(16).padLeft(8, '0').toUpperCase()}';
    }
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isNotEmpty) {
        return _truncate(trimmed, 20);
      }
    }
    return null;
  }

  @override
  Future<bool> savePlatformSnapshot(Map<String, dynamic> snapshot) async {
    await _localFallback.savePlatformSnapshot(snapshot);
    try {
      final batch = _firestore.batch();

      // 1. Write strictly whitelisted fields to `platform_config/global` (`isValidPlatformConfig`).
      final rawBanner = snapshot['broadcastBanner'];
      final bannerMap =
          rawBanner is Map ? Map<String, dynamic>.from(rawBanner) : null;
      final bannerAr = _truncate(
        (bannerMap?['messageAr'] ?? snapshot['bannerAr'] ?? '').toString(),
        500,
      );
      final bannerEn = _truncate(
        (bannerMap?['messageEn'] ?? snapshot['bannerEn'] ?? '').toString(),
        500,
      );
      final bannerActive = bannerMap?['isEnabled'] as bool? ??
          snapshot['bannerActive'] as bool? ??
          false;
      final bannerType = _normalizeBannerType(
        (bannerMap?['severity'] ?? snapshot['bannerType'] ?? 'info').toString(),
      );
      final broadcastText = bannerEn.isNotEmpty ? bannerEn : bannerAr;

      final thresholds = <String, dynamic>{};
      final rawSettings = snapshot['settings'];
      if (rawSettings is List) {
        for (final item in rawSettings.take(44)) {
          if (item is Map) {
            final key = (item['key'] ?? '').toString().trim();
            if (key.isNotEmpty) {
              thresholds[key] = item['value'];
            }
          }
        }
      }
      final rawPulse = snapshot['pulseCounters'];
      if (rawPulse is Map) {
        for (final entry in rawPulse.entries) {
          final k = entry.key.toString().trim();
          if (k.isNotEmpty && entry.value != null) {
            thresholds[k] = entry.value;
          }
        }
      }

      bool maintenanceMode = snapshot['maintenanceMode'] as bool? ?? false;
      final rawFlags = snapshot['featureFlags'];
      if (rawFlags is List) {
        for (final item in rawFlags) {
          if (item is Map && item['key'] == 'maintenance_mode') {
            maintenanceMode = item['isEnabled'] as bool? ??
                item['enabled'] as bool? ??
                maintenanceMode;
          }
        }
      }

      final currentUid = Firebase.apps.isNotEmpty
          ? fb_auth.FirebaseAuth.instance.currentUser?.uid.trim()
          : null;
      final configDoc = <String, dynamic>{
        'id': 'global',
        'key': 'global_platform_config',
        'broadcastBanner': broadcastText,
        'bannerAr': bannerAr,
        'bannerEn': bannerEn,
        'bannerActive': bannerActive,
        'bannerType': bannerType,
        'maintenanceMode': maintenanceMode,
        if (thresholds.isNotEmpty) 'thresholds': thresholds,
        if (currentUid != null && currentUid.isNotEmpty)
          'updatedBy': _truncate(currentUid, 128),
        'isActive': true,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      batch.set(_globalSnapshotDoc, configDoc, SetOptions(merge: true));

      // 2. Write `service_catalog/{id}` docs matching `isValidServiceCatalogItem`.
      final rawServices = snapshot['services'];
      if (rawServices is List) {
        for (var i = 0; i < rawServices.length; i++) {
          final item = rawServices[i];
          if (item is! Map) continue;
          final id = _truncate((item['id'] ?? '').toString(), 128);
          final nameAr = _truncate((item['nameAr'] ?? '').toString(), 100);
          final nameEn = _truncate((item['nameEn'] ?? '').toString(), 100);
          if (id.isEmpty || nameAr.isEmpty || nameEn.isEmpty) continue;

          final code = _truncate((item['code'] ?? '').toString(), 64);
          final iconName = _truncate((item['iconName'] ?? '').toString(), 64);
          final formattedAccentHex = formatAccentHex(item['accentHex']);
          final serviceDoc = <String, dynamic>{
            'id': id,
            if (code.isNotEmpty) 'code': code,
            'nameAr': nameAr,
            'nameEn': nameEn,
            'descriptionAr':
                _truncate((item['descriptionAr'] ?? '').toString(), 500),
            'descriptionEn':
                _truncate((item['descriptionEn'] ?? '').toString(), 500),
            if (iconName.isNotEmpty) 'iconName': iconName,
            if (formattedAccentHex != null) 'accentHex': formattedAccentHex,
            if (item['minFeeQar'] is num)
              'minPrice': (item['minFeeQar'] as num).clamp(0, 100000),
            if (item['maxFeeQar'] is num)
              'maxPrice': (item['maxFeeQar'] as num).clamp(0, 100000),
            if (item['maxReceiptCapQar'] is num)
              'maxReceiptCapQar':
                  (item['maxReceiptCapQar'] as num).toInt().clamp(0, 100000),
            if (item['commissionPct'] is num)
              'commissionPct': (item['commissionPct'] as num).clamp(0, 100),
            if (item['requiresEscrow'] is bool)
              'escrowRequired': item['requiresEscrow'],
            if (item['requiresReceiptPhoto'] is bool)
              'requiresReceiptPhoto': item['requiresReceiptPhoto'],
            if (item['requiresFourDigitOtp'] is bool)
              'requiresFourDigitOtp': item['requiresFourDigitOtp'],
            if (item['allowsLadiesOnly'] is bool)
              'allowsLadiesOnly': item['allowsLadiesOnly'],
            if (item['slaMinutes'] is num)
              'slaMinutes': (item['slaMinutes'] as num).toInt().clamp(1, 10080),
            if (item['isMaintenance'] is bool)
              'isMaintenance': item['isMaintenance'],
            'isActive':
                item['isEnabled'] as bool? ?? item['isActive'] as bool? ?? true,
            'sortOrder': i,
            'updatedAt': FieldValue.serverTimestamp(),
          };
          batch.set(
            _firestore.collection(FirestoreCollections.serviceCatalog).doc(id),
            serviceDoc,
            SetOptions(merge: true),
          );
        }
      }

      // 3. Write `corridors/{id}` docs matching `isValidCorridor`.
      final rawCorridors = snapshot['corridors'];
      if (rawCorridors is List) {
        for (var i = 0; i < rawCorridors.length; i++) {
          final item = rawCorridors[i];
          if (item is! Map) continue;
          final id = _truncate((item['id'] ?? '').toString(), 128);
          final fromCity = _truncate(
            (item['fromCityAr'] ?? item['fromCity'] ?? '').toString(),
            100,
          );
          final toCity = _truncate(
            (item['toCityAr'] ?? item['toCity'] ?? '').toString(),
            100,
          );
          if (id.isEmpty || fromCity.isEmpty || toCity.isEmpty) continue;

          final fromEn = _truncate((item['fromCityEn'] ?? fromCity).toString(), 100);
          final toEn = _truncate((item['toCityEn'] ?? toCity).toString(), 100);
          final gov = _truncate(
            (item['municipalityAr'] ?? item['governorate'] ?? '').toString(),
            60,
          );
          final govEn = _truncate(
            (item['municipalityEn'] ?? '').toString(),
            60,
          );
          final status = (item['status'] ?? 'active').toString();
          final corridorDoc = <String, dynamic>{
            'id': id,
            'nameAr': _truncate('$fromCity ↔ $toCity', 120),
            'nameEn': _truncate('$fromEn ↔ $toEn', 120),
            'fromCity': fromCity,
            'toCity': toCity,
            if (fromEn.isNotEmpty) 'fromCityEn': fromEn,
            if (toEn.isNotEmpty) 'toCityEn': toEn,
            if (gov.isNotEmpty) 'governorate': gov,
            if (govEn.isNotEmpty) 'municipalityEn': govEn,
            if (item['avgEtaMin'] is num)
              'estimatedMinutes': (item['avgEtaMin'] as num).toInt().clamp(0, 2000),
            if (item['incentiveMultiplier'] is num)
              'incentiveMultiplier':
                  (item['incentiveMultiplier'] as num).toDouble().clamp(0.5, 5.0),
            'isActive': status != 'paused',
            'isPopular': status == 'peak',
            'sortOrder': i,
            'updatedAt': FieldValue.serverTimestamp(),
          };
          batch.set(
            _firestore.collection(FirestoreCollections.corridors).doc(id),
            corridorDoc,
            SetOptions(merge: true),
          );
        }
      }

      // 4. Write `feature_flags/{id}` docs matching `isValidFeatureFlag`.
      if (rawFlags is List) {
        for (final item in rawFlags) {
          if (item is! Map) continue;
          final key = _truncate((item['key'] ?? '').toString(), 100);
          if (key.isEmpty) continue;
          final nameAr = _truncate((item['nameAr'] ?? key).toString(), 100);
          final nameEn = _truncate((item['nameEn'] ?? key).toString(), 100);
          final desc = _truncate(
            (item['descriptionEn'] ?? item['description'] ?? '').toString(),
            500,
          );
          final env = _truncate((item['environment'] ?? 'production').toString(), 40);
          final flagDoc = <String, dynamic>{
            'id': key,
            'key': key,
            if (nameAr.isNotEmpty) 'nameAr': nameAr,
            if (nameEn.isNotEmpty) 'nameEn': nameEn,
            'description': desc,
            'enabled':
                item['isEnabled'] as bool? ?? item['enabled'] as bool? ?? false,
            if (item['rolloutPct'] is num)
              'rolloutPercentage': (item['rolloutPct'] as num).clamp(0, 100),
            if (env.isNotEmpty) 'targetEnvironments': <String>[env],
            'updatedAt': FieldValue.serverTimestamp(),
          };
          batch.set(
            _firestore.collection(FirestoreCollections.featureFlags).doc(key),
            flagDoc,
            SetOptions(merge: true),
          );
        }
      }

      await batch.commit();
      return true;
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[FirebaseAdminRepository] savePlatformSnapshot failed: $e\n$st');
      }
      return false;
    }
  }

  @override
  Future<bool> clearPlatformSnapshot() async {
    await _localFallback.clearPlatformSnapshot();
    try {
      await _globalSnapshotDoc.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  static const Set<String> _allowedAuditRoles = {
    'superAdmin',
    'reviewAdmin',
    'supportAdmin',
    'financeAdmin',
    'devopsAdmin',
    'compliance',
    'operations',
    'admin',
  };

  static const Set<String> _allowedAuditKeys = {
    'id',
    'actorId',
    'adminUid',
    'actor',
    'adminRole',
    'action',
    'targetCollection',
    'targetEntityId',
    'target',
    'targetId',
    'beforeAfter',
    'previousState',
    'newState',
    'details',
    'metadata',
    'reason',
    'time',
    'createdAt',
    'timestamp',
    'serverTimestamp',
  };

  /// Merges non-PII live summary counters & broadcast/maintenance state onto
  /// `platform_config/global` while strictly matching `isValidPlatformConfig`.
  Future<bool> syncPublicPulse({
    required int liveRidesCount,
    required int liveWorkRequestsCount,
    required int verifiedProvidersCount,
    required int activeCorridorsCount,
    required bool maintenanceMode,
    required String bannerAr,
    required String bannerEn,
    required bool bannerActive,
    String bannerType = 'info',
    String? updatedBy,
  }) async {
    if (Firebase.apps.isEmpty) return false;
    try {
      final cleanAr = _truncate(bannerAr, 500);
      final cleanEn = _truncate(bannerEn, 500);
      final broadcastText = cleanEn.isNotEmpty ? cleanEn : cleanAr;
      final currentUid = updatedBy?.trim().isNotEmpty == true
          ? updatedBy!.trim()
          : fb_auth.FirebaseAuth.instance.currentUser?.uid.trim();
      await _globalSnapshotDoc.set(
        <String, dynamic>{
          'id': 'global',
          'key': 'global_platform_config',
          'broadcastBanner': broadcastText,
          'bannerAr': cleanAr,
          'bannerEn': cleanEn,
          'bannerActive': bannerActive,
          'bannerType': _normalizeBannerType(bannerType),
          'maintenanceMode': maintenanceMode,
          'thresholds': <String, dynamic>{
            'liveRidesCount': liveRidesCount,
            'liveWorkRequestsCount': liveWorkRequestsCount,
            'verifiedProvidersCount': verifiedProvidersCount,
            'activeCorridorsCount': activeCorridorsCount,
          },
          if (currentUid != null && currentUid.isNotEmpty)
            'updatedBy': _truncate(currentUid, 128),
          'isActive': true,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> writeAuditEvent(Map<String, dynamic> event) async {
    if (Firebase.apps.isEmpty) return false;
    try {
      final currentUid = fb_auth.FirebaseAuth.instance.currentUser?.uid.trim();
      final rawUid =
          (event['adminUid'] ?? event['actorId'] ?? currentUid ?? 'admin_staff')
              .toString()
              .trim();
      final resolvedUid = _truncate(rawUid.isEmpty ? 'admin_staff' : rawUid, 128);
      final rawRole = (event['adminRole'] ?? 'superAdmin').toString().trim();
      final resolvedRole =
          _allowedAuditRoles.contains(rawRole) ? rawRole : 'superAdmin';

      final rawAction = (event['action'] ?? 'admin_action').toString().trim();
      final resolvedAction =
          _truncate(rawAction.isEmpty ? 'admin_action' : rawAction, 150);

      final createdAt = (event['createdAt']?.toString().trim().isNotEmpty == true)
          ? event['createdAt']
          : DateTime.now().toUtc().toIso8601String();

      final docId = _truncate((event['id'] ?? '').toString(), 128);
      final payload = <String, dynamic>{};
      for (final entry in event.entries) {
        if (_allowedAuditKeys.contains(entry.key) && entry.value != null) {
          payload[entry.key] = entry.value;
        }
      }

      payload['adminUid'] = resolvedUid;
      payload['actorId'] = resolvedUid;
      payload['adminRole'] = resolvedRole;
      payload['action'] = resolvedAction;
      payload['createdAt'] = createdAt;
      payload['serverTimestamp'] = FieldValue.serverTimestamp();

      if (payload['actor'] != null) {
        final actor = _truncate(payload['actor'].toString(), 150);
        if (actor.isEmpty) {
          payload.remove('actor');
        } else {
          payload['actor'] = actor;
        }
      }
      if (payload['target'] != null) {
        final target = _truncate(payload['target'].toString(), 200);
        if (target.isEmpty) {
          payload.remove('target');
        } else {
          payload['target'] = target;
        }
      }
      if (payload['time'] != null) {
        final time = _truncate(payload['time'].toString(), 60);
        if (time.isEmpty) {
          payload.remove('time');
        } else {
          payload['time'] = time;
        }
      }
      if (payload['beforeAfter'] != null) {
        payload['beforeAfter'] =
            _truncate(payload['beforeAfter'].toString(), 1000);
      }
      if (payload['reason'] != null) {
        payload['reason'] = _truncate(payload['reason'].toString(), 500);
      }

      if (docId.isNotEmpty) {
        payload['id'] = docId;
        await _firestore
            .collection(FirestoreCollections.adminAuditLogs)
            .doc(docId)
            .set(payload);
      } else {
        await _firestore
            .collection(FirestoreCollections.adminAuditLogs)
            .add(payload);
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
