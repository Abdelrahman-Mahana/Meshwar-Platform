import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../core/config/app_environment.dart';
import '../data/api/mashwar_api_client.dart';
import '../data/demo/demo_cases_catalog.dart';
import '../data/mock_data.dart';
import '../data/models/admin_platform_models.dart';
import '../data/models/board_ad_model.dart';
import '../data/models/worksite_models.dart';
import '../data/repositories/app_repositories.dart';
import '../data/repositories/firebase_notification_writer.dart';
import '../data/repositories/implementations/firebase/firebase_admin_repository.dart';
import '../data/services/firebase_firestore_service.dart';

enum AdminRole {
  superAdmin,   // مشرف أول: كامل الصلاحيات والإعدادات والـ DevOps
  reviewAdmin,  // مشرف مراجعة: توثيق السائقين فقط
  supportAdmin, // مشرف دعم: المستخدمون والرحلات والبلاغات
  financeAdmin, // مشرف مالية وضمان: الضمان المالي وبوابات الدفع والحسابات
  devopsAdmin,  // مهندس DevOps: البنية التحتية، Feature Flags، المحاور والخدمات
}

class AdminStaffMember {
  final String id;
  final String name;
  final String email;
  final AdminRole role;
  final bool isActive;

  const AdminStaffMember({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.isActive = true,
  });

  AdminStaffMember copyWith({
    String? name,
    String? email,
    AdminRole? role,
    bool? isActive,
  }) {
    return AdminStaffMember(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
    );
  }

  String get roleTitleAr {
    switch (role) {
      case AdminRole.superAdmin:
        return 'مشرف أول';
      case AdminRole.reviewAdmin:
        return 'مشرف مراجعة';
      case AdminRole.supportAdmin:
        return 'مشرف دعم';
      case AdminRole.financeAdmin:
        return 'مشرف مالية وضمان';
      case AdminRole.devopsAdmin:
        return 'مهندس DevOps';
    }
  }

  String get roleTitleEn {
    switch (role) {
      case AdminRole.superAdmin:
        return 'Super Admin';
      case AdminRole.reviewAdmin:
        return 'Review Admin';
      case AdminRole.supportAdmin:
        return 'Support Admin';
      case AdminRole.financeAdmin:
        return 'Finance & Settlement';
      case AdminRole.devopsAdmin:
        return 'DevOps & SRE';
    }
  }
}

class AdminDriverVerificationRequest {
  final String id;
  final String? driverId;
  final String driverName;
  final String governorate;
  final String submittedAt;
  final String durationText;
  final String carModel;
  final String carPlate;
  final String licenseExpiryDate;
  final String qidMasked;
  final String? nationalId;
  final String? idFrontImage;
  final String? idBackImage;
  final String? selfieImage;
  final String? licenseFrontImage;
  final String? licenseBackImage;
  final String? carFrontImage;
  String status; // 'قيد المراجعة', 'مقبولة', 'مرفوضة'
  String? rejectionReason;
  String? rejectionNote;

  AdminDriverVerificationRequest({
    required this.id,
    this.driverId,
    required this.driverName,
    required this.governorate,
    required this.submittedAt,
    required this.durationText,
    required this.carModel,
    required this.carPlate,
    required this.licenseExpiryDate,
    this.qidMasked = '109••••746',
    this.nationalId,
    this.idFrontImage,
    this.idBackImage,
    this.selfieImage,
    this.licenseFrontImage,
    this.licenseBackImage,
    this.carFrontImage,
    this.status = 'قيد المراجعة',
    this.rejectionReason,
    this.rejectionNote,
  });
}

class AdminUserItem {
  static const Map<String, bool> defaultCapabilities = {
    'book_rides': true,
    'publish_rides': true,
    'send_parcels': true,
    'request_supply': true,
    'post_ads': true,
    'voice_calls': true,
  };

  final String id;
  final String fullName;
  final String maskedPhone;
  final String rawPhone;
  String role; // 'راكب وسائق', 'راكب', 'سائق'
  String status; // 'نشط', 'موقوف', 'محظور'
  final String registeredDate;
  final int rideCount;
  final int strikesCount;
  final String? currentStrikeReason;
  final String? internalNotes;
  double walletBalanceQar;
  String qidStatus;
  final String? idFrontImage;
  final String? idBackImage;
  final String? selfieImage;
  final String email;
  final String city;
  final String? avatarUrl;
  final String? lastActiveAt;
  Map<String, bool> capabilities;
  final int parcelsCount;
  final int workRequestsCount;
  final int boardAdsCount;

  AdminUserItem({
    required this.id,
    required this.fullName,
    required this.maskedPhone,
    required this.rawPhone,
    required this.role,
    this.status = 'نشط',
    required this.registeredDate,
    this.rideCount = 4,
    this.strikesCount = 0,
    this.currentStrikeReason,
    this.internalNotes,
    this.walletBalanceQar = 450.0,
    this.qidStatus = 'هوية وطنية موثقة',
    this.idFrontImage,
    this.idBackImage,
    this.selfieImage,
    this.email = '',
    this.city = 'الرياض',
    this.avatarUrl,
    this.lastActiveAt,
    Map<String, bool>? capabilities,
    this.parcelsCount = 0,
    this.workRequestsCount = 0,
    this.boardAdsCount = 0,
  }) : capabilities = capabilities != null
            ? (Map<String, bool>.from(defaultCapabilities)
              ..addAll(capabilities))
            : Map<String, bool>.from(defaultCapabilities);

  AdminUserItem copyWith({
    String? fullName,
    String? maskedPhone,
    String? rawPhone,
    String? role,
    String? status,
    String? registeredDate,
    int? rideCount,
    int? strikesCount,
    String? currentStrikeReason,
    String? internalNotes,
    double? walletBalanceQar,
    String? qidStatus,
    String? idFrontImage,
    String? idBackImage,
    String? selfieImage,
    String? email,
    String? city,
    String? avatarUrl,
    String? lastActiveAt,
    Map<String, bool>? capabilities,
    int? parcelsCount,
    int? workRequestsCount,
    int? boardAdsCount,
  }) {
    return AdminUserItem(
      id: id,
      fullName: fullName ?? this.fullName,
      maskedPhone: maskedPhone ?? this.maskedPhone,
      rawPhone: rawPhone ?? this.rawPhone,
      role: role ?? this.role,
      status: status ?? this.status,
      registeredDate: registeredDate ?? this.registeredDate,
      rideCount: rideCount ?? this.rideCount,
      strikesCount: strikesCount ?? this.strikesCount,
      currentStrikeReason: currentStrikeReason ?? this.currentStrikeReason,
      internalNotes: internalNotes ?? this.internalNotes,
      walletBalanceQar: walletBalanceQar ?? this.walletBalanceQar,
      qidStatus: qidStatus ?? this.qidStatus,
      idFrontImage: idFrontImage ?? this.idFrontImage,
      idBackImage: idBackImage ?? this.idBackImage,
      selfieImage: selfieImage ?? this.selfieImage,
      email: email ?? this.email,
      city: city ?? this.city,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
      capabilities: capabilities ?? Map<String, bool>.from(this.capabilities),
      parcelsCount: parcelsCount ?? this.parcelsCount,
      workRequestsCount: workRequestsCount ?? this.workRequestsCount,
      boardAdsCount: boardAdsCount ?? this.boardAdsCount,
    );
  }
}

class AdminDisputeItem {
  final String id;
  final String type; // 'طرد', 'مستخدم', 'رحلة', 'ضمان'
  final String category; // 'وصل تالف', 'قيادة متهورة', 'احتيال'
  final String complainantName;
  final String againstName;
  final String parcelOrRideDetails;
  String status; // 'مفتوح', 'قيد المراجعة', 'محلول'
  String? assignedTo;
  final List<String> timeline;
  String? resolutionDecision;
  String? internalNote;
  final bool isSosPriority;
  final String? linkedEscrowId;

  AdminDisputeItem({
    required this.id,
    required this.type,
    required this.category,
    required this.complainantName,
    required this.againstName,
    required this.parcelOrRideDetails,
    this.status = 'مفتوح',
    this.assignedTo,
    required this.timeline,
    this.resolutionDecision,
    this.internalNote,
    this.isSosPriority = false,
    this.linkedEscrowId,
  });
}

class AdminRideItem {
  final String id;
  final String driver;
  final String route;
  final String time;
  final String seats;
  String status; // 'منشورة', 'مكتملة الحجز', 'ملغاة', 'جارية'
  final String governorate;
  String? statusOverrideReason;

  AdminRideItem({
    required this.id,
    required this.driver,
    required this.route,
    required this.time,
    required this.seats,
    required this.status,
    required this.governorate,
    this.statusOverrideReason,
  });
}

class AdminBookingItem {
  final String id;
  final String passenger;
  final String driver;
  final String route;
  final String time;
  final int seats;
  final double fare;
  String status; // 'مؤكد', 'قيد الانتظار', 'ملغى', 'مكتمل'
  final String governorate;

  AdminBookingItem({
    required this.id,
    required this.passenger,
    required this.driver,
    required this.route,
    required this.time,
    required this.seats,
    required this.fare,
    required this.status,
    required this.governorate,
  });
}

class AdminParcelItem {
  final String id;
  final String sender;
  final String receiver;
  final String driver;
  final String route;
  final String item;
  final double fee;
  final String pin;
  String status; // 'في الطريق', 'تم التسليم', 'متنازع عليه', 'قيد الانتظار'
  final String governorate;

  AdminParcelItem({
    required this.id,
    required this.sender,
    required this.receiver,
    required this.driver,
    required this.route,
    required this.item,
    required this.fee,
    required this.pin,
    required this.status,
    required this.governorate,
  });
}

class AdminAuditLogEntry {
  final String time;
  final String actor;
  final String action;
  final String target;
  final String beforeAfter;

  const AdminAuditLogEntry({
    required this.time,
    required this.actor,
    required this.action,
    required this.target,
    required this.beforeAfter,
  });

  Map<String, dynamic> toJson() => {
        'time': time,
        'actor': actor,
        'action': action,
        'target': target,
        'beforeAfter': beforeAfter,
      };
}

class AdminNotificationItem {
  final String id;
  final String titleAr;
  final String titleEn;
  final String bodyAr;
  final String bodyEn;
  final String category; // 'orders', 'kyc', 'disputes', 'finance', 'inquiries', 'system'
  final String priority; // 'high', 'medium', 'low'
  final bool isRead;
  final DateTime createdAt;
  final int targetModuleIndex;
  final String? targetRecordId;
  final String? sourceEventKey;
  final bool isFromFirestore;

  const AdminNotificationItem({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.bodyAr,
    required this.bodyEn,
    required this.category,
    required this.priority,
    this.isRead = false,
    required this.createdAt,
    required this.targetModuleIndex,
    this.targetRecordId,
    this.sourceEventKey,
    this.isFromFirestore = false,
  });

  AdminNotificationItem copyWith({
    bool? isRead,
  }) {
    return AdminNotificationItem(
      id: id,
      titleAr: titleAr,
      titleEn: titleEn,
      bodyAr: bodyAr,
      bodyEn: bodyEn,
      category: category,
      priority: priority,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
      targetModuleIndex: targetModuleIndex,
      targetRecordId: targetRecordId,
      sourceEventKey: sourceEventKey,
      isFromFirestore: isFromFirestore,
    );
  }
}

class AdminSystemSetting {
  final String key;
  final String nameAr;
  final String nameEn;
  String value;
  final String unitAr;
  final String unitEn;
  final String descriptionAr;
  final String descriptionEn;
  final String category;

  AdminSystemSetting({
    required this.key,
    required this.nameAr,
    required this.nameEn,
    required this.value,
    required this.unitAr,
    required this.unitEn,
    required this.descriptionAr,
    required this.descriptionEn,
    this.category = 'operations',
  });

  Map<String, dynamic> toJson() => {
        'key': key,
        'nameAr': nameAr,
        'nameEn': nameEn,
        'value': value,
        'unitAr': unitAr,
        'unitEn': unitEn,
        'descriptionAr': descriptionAr,
        'descriptionEn': descriptionEn,
        'category': category,
      };
}

class AdminAuthSessionResult {
  final String uid;
  final String? email;
  final String? displayName;
  final String? idToken;

  const AdminAuthSessionResult({
    required this.uid,
    this.email,
    this.displayName,
    this.idToken,
  });
}

class AdminWorksiteProviderRecord {
  final ProviderProfile profile;
  final String? vehicleLicenseUrl;
  final String? reviewedBy;
  final DateTime? reviewedAtUtc;
  final bool hasVerificationRecord;

  const AdminWorksiteProviderRecord({
    required this.profile,
    this.vehicleLicenseUrl,
    this.reviewedBy,
    this.reviewedAtUtc,
    this.hasVerificationRecord = true,
  });

  AdminWorksiteProviderRecord copyWith({
    ProviderProfile? profile,
    String? vehicleLicenseUrl,
    String? reviewedBy,
    DateTime? reviewedAtUtc,
    bool? hasVerificationRecord,
  }) {
    return AdminWorksiteProviderRecord(
      profile: profile ?? this.profile,
      vehicleLicenseUrl: vehicleLicenseUrl ?? this.vehicleLicenseUrl,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedAtUtc: reviewedAtUtc ?? this.reviewedAtUtc,
      hasVerificationRecord:
          hasVerificationRecord ?? this.hasVerificationRecord,
    );
  }
}

abstract interface class AdminBackendGateway {
  Future<AdminAuthSessionResult> signInWithEmailAndPassword(
    String email,
    String password,
  );
  Future<void> signOut();
  AdminAuthSessionResult? currentSession();
  Future<Map<String, dynamic>?> fetchAdminStaffRecord(String uid);
  Future<void> writeAuditLog(Map<String, dynamic> payload);
  Future<List<Map<String, dynamic>>> fetchAuditLogs({int limit = 100});
  Future<List<Map<String, dynamic>>> fetchProviderProfiles({int limit = 100});
  Future<List<Map<String, dynamic>>> fetchProviderVerifications({
    int limit = 100,
  });
  Future<List<Map<String, dynamic>>> fetchWorkRequests({int limit = 100});
  Future<Map<String, dynamic>> callAdminReviewProvider({
    required String providerId,
    required String decision,
    required String reviewerId,
    String? reason,
  });
  Future<Map<String, dynamic>> callAdminModerateWorkRequest({
    required String requestId,
    required String action,
    required String adminUid,
    String? targetStatus,
    String? reason,
  });
}

class _NoOpAdminBackendGateway implements AdminBackendGateway {
  @override
  Future<AdminAuthSessionResult> signInWithEmailAndPassword(
    String email,
    String password,
  ) async {
    throw StateError('No Firebase Auth backend configured in test fixture.');
  }

  @override
  Future<void> signOut() async {}

  @override
  AdminAuthSessionResult? currentSession() => null;

  @override
  Future<Map<String, dynamic>?> fetchAdminStaffRecord(String uid) async => null;

  @override
  Future<void> writeAuditLog(Map<String, dynamic> payload) async {}

  @override
  Future<List<Map<String, dynamic>>> fetchAuditLogs({int limit = 100}) async =>
      const [];

  @override
  Future<List<Map<String, dynamic>>> fetchProviderProfiles({
    int limit = 100,
  }) async =>
      const [];

  @override
  Future<List<Map<String, dynamic>>> fetchProviderVerifications({
    int limit = 100,
  }) async =>
      const [];

  @override
  Future<List<Map<String, dynamic>>> fetchWorkRequests({
    int limit = 100,
  }) async =>
      const [];

  @override
  Future<Map<String, dynamic>> callAdminReviewProvider({
    required String providerId,
    required String decision,
    required String reviewerId,
    String? reason,
  }) async {
    return {
      'providerId': providerId,
      'approvalStatus': decision,
    };
  }

  @override
  Future<Map<String, dynamic>> callAdminModerateWorkRequest({
    required String requestId,
    required String action,
    required String adminUid,
    String? targetStatus,
    String? reason,
  }) async {
    return {
      'requestId': requestId,
      'action': action,
      if (targetStatus != null) 'status': targetStatus,
    };
  }
}

class _FirebaseAdminBackendGateway implements AdminBackendGateway {
  static const String _providerProfilesCol = 'provider_profiles';
  static const String _providerVerificationsCol = 'provider_verifications';
  static const String _workRequestsCol = 'work_requests';

  final FirebaseFunctionsCallableClient _callableClient;

  _FirebaseAdminBackendGateway({
    http.Client? httpClient,
    FirebaseFunctionsCallableClient? callableClient,
  }) : _callableClient = callableClient ??
            FirebaseFunctionsCallableClient(
              httpClient: httpClient,
              timeout: const Duration(seconds: 20),
            );

  dynamic _normalizeValue(dynamic value) {
    if (value is Timestamp) {
      return value.toDate().toUtc().toIso8601String();
    }
    if (value is DateTime) {
      return value.toUtc().toIso8601String();
    }
    if (value is Map) {
      return value.map(
        (k, v) => MapEntry(k.toString(), _normalizeValue(v)),
      );
    }
    if (value is Iterable) {
      return value.map(_normalizeValue).toList();
    }
    return value;
  }

  Map<String, dynamic> _normalizeDoc(String id, Map<String, dynamic> raw) {
    final normalized = <String, dynamic>{};
    for (final entry in raw.entries) {
      normalized[entry.key] = _normalizeValue(entry.value);
    }
    normalized['id'] = (normalized['id'] ?? id).toString().isEmpty
        ? id
        : normalized['id'].toString();
    return normalized;
  }

  Future<Map<String, dynamic>?> _invokeCallable(
    String functionName,
    Map<String, dynamic> payload,
  ) async {
    if (Firebase.apps.isEmpty) {
      throw StateError('Firebase is not initialized.');
    }
    final user = fb_auth.FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Authenticated Firebase staff session required.');
    }
    try {
      return await _callableClient.call(functionName, payload);
    } on WorksiteRepositoryException catch (e) {
      if (e.code == 'not-found' || e.code == 'unavailable') {
        return null;
      }
      throw StateError(e.messageEn);
    }
  }

  @override
  Future<AdminAuthSessionResult> signInWithEmailAndPassword(
    String email,
    String password,
  ) async {
    if (Firebase.apps.isEmpty) {
      throw StateError('Firebase is not initialized.');
    }
    final cred = await fb_auth.FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = cred.user;
    if (user == null) {
      throw StateError('FirebaseAuth returned no user.');
    }
    final token = await user.getIdToken();
    return AdminAuthSessionResult(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      idToken: token,
    );
  }

  @override
  Future<void> signOut() async {
    if (Firebase.apps.isEmpty) return;
    await fb_auth.FirebaseAuth.instance.signOut();
  }

  @override
  AdminAuthSessionResult? currentSession() {
    if (Firebase.apps.isEmpty) return null;
    final user = fb_auth.FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return AdminAuthSessionResult(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
    );
  }

  @override
  Future<Map<String, dynamic>?> fetchAdminStaffRecord(String uid) async {
    if (Firebase.apps.isEmpty) return null;
    final db = FirebaseFirestore.instance;
    final direct =
        await db.collection(FirestoreCollections.adminStaff).doc(uid).get();
    if (direct.exists && direct.data() != null) {
      return _normalizeDoc(direct.id, direct.data()!);
    }
    try {
      final query = await db
          .collection(FirestoreCollections.adminStaff)
          .where('uid', isEqualTo: uid)
          .limit(1)
          .get();
      if (query.docs.isEmpty) return null;
      final first = query.docs.first;
      return _normalizeDoc(first.id, first.data());
    } catch (_) {
      return null;
    }
  }

  static const Set<String> _allowedAuditLogKeys = {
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

  static String _clampAuditString(String value, int maxLen) {
    final trimmed = value.trim();
    if (trimmed.length <= maxLen) return trimmed;
    return trimmed.substring(0, maxLen);
  }

  @override
  Future<void> writeAuditLog(Map<String, dynamic> payload) async {
    if (Firebase.apps.isEmpty) return;
    final db = FirebaseFirestore.instance;
    final currentUid = fb_auth.FirebaseAuth.instance.currentUser?.uid.trim();
    final rawUid =
        (payload['adminUid'] ?? payload['actorId'] ?? currentUid ?? 'admin_staff')
            .toString()
            .trim();
    final resolvedUid =
        _clampAuditString(rawUid.isEmpty ? 'admin_staff' : rawUid, 128);
    final rawRole = (payload['adminRole'] ?? 'superAdmin').toString().trim();
    final resolvedRole =
        _allowedAuditRoles.contains(rawRole) ? rawRole : 'superAdmin';
    final rawAction = (payload['action'] ?? 'admin_action').toString().trim();
    final resolvedAction =
        _clampAuditString(rawAction.isEmpty ? 'admin_action' : rawAction, 150);
    final docId = _clampAuditString((payload['id'] ?? '').toString(), 128);
    final createdAt =
        (payload['createdAt']?.toString().trim().isNotEmpty == true)
            ? payload['createdAt']
            : DateTime.now().toUtc().toIso8601String();
    final data = <String, dynamic>{
      for (final entry in payload.entries)
        if (_allowedAuditLogKeys.contains(entry.key) && entry.value != null)
          entry.key: entry.value,
      'adminUid': resolvedUid,
      'actorId': resolvedUid,
      'adminRole': resolvedRole,
      'action': resolvedAction,
      'createdAt': createdAt,
      'serverTimestamp': FieldValue.serverTimestamp(),
    };
    if (data['actor'] != null) {
      final v = _clampAuditString(data['actor'].toString(), 150);
      if (v.isEmpty) {
        data.remove('actor');
      } else {
        data['actor'] = v;
      }
    }
    if (data['targetCollection'] != null) {
      final v = _clampAuditString(data['targetCollection'].toString(), 100);
      if (v.isEmpty) {
        data.remove('targetCollection');
      } else {
        data['targetCollection'] = v;
      }
    }
    if (data['targetEntityId'] != null) {
      final v = _clampAuditString(data['targetEntityId'].toString(), 128);
      if (v.isEmpty) {
        data.remove('targetEntityId');
      } else {
        data['targetEntityId'] = v;
      }
    }
    if (data['target'] != null) {
      final v = _clampAuditString(data['target'].toString(), 200);
      if (v.isEmpty) {
        data.remove('target');
      } else {
        data['target'] = v;
      }
    }
    if (data['targetId'] != null) {
      final v = _clampAuditString(data['targetId'].toString(), 128);
      if (v.isEmpty) {
        data.remove('targetId');
      } else {
        data['targetId'] = v;
      }
    }
    if (data['beforeAfter'] != null) {
      data['beforeAfter'] = _clampAuditString(data['beforeAfter'].toString(), 1000);
    }
    if (data['reason'] != null) {
      data['reason'] = _clampAuditString(data['reason'].toString(), 500);
    }
    if (data['time'] != null) {
      final v = _clampAuditString(data['time'].toString(), 60);
      if (v.isEmpty) {
        data.remove('time');
      } else {
        data['time'] = v;
      }
    }
    if (docId.isNotEmpty) {
      data['id'] = docId;
      await db
          .collection(FirestoreCollections.adminAuditLogs)
          .doc(docId)
          .set(data);
    } else {
      await db.collection(FirestoreCollections.adminAuditLogs).add(data);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchAuditLogs({int limit = 100}) async {
    if (Firebase.apps.isEmpty) return const [];
    final col =
        FirebaseFirestore.instance.collection(FirestoreCollections.adminAuditLogs);
    try {
      final snap = await col
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();
      return snap.docs.map((d) => _normalizeDoc(d.id, d.data())).toList();
    } catch (_) {
      final snap = await col.limit(limit).get();
      return snap.docs.map((d) => _normalizeDoc(d.id, d.data())).toList();
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchProviderProfiles({
    int limit = 100,
  }) async {
    if (Firebase.apps.isEmpty) return const [];
    final snap = await FirebaseFirestore.instance
        .collection(_providerProfilesCol)
        .limit(limit)
        .get();
    return snap.docs.map((d) => _normalizeDoc(d.id, d.data())).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> fetchProviderVerifications({
    int limit = 100,
  }) async {
    if (Firebase.apps.isEmpty) return const [];
    final snap = await FirebaseFirestore.instance
        .collection(_providerVerificationsCol)
        .limit(limit)
        .get();
    return snap.docs.map((d) => _normalizeDoc(d.id, d.data())).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> fetchWorkRequests({
    int limit = 100,
  }) async {
    if (Firebase.apps.isEmpty) return const [];
    final snap = await FirebaseFirestore.instance
        .collection(_workRequestsCol)
        .limit(limit)
        .get();
    return snap.docs.map((d) => _normalizeDoc(d.id, d.data())).toList();
  }

  @override
  Future<Map<String, dynamic>> callAdminReviewProvider({
    required String providerId,
    required String decision,
    required String reviewerId,
    String? reason,
  }) async {
    try {
      final callableRes = await _invokeCallable('adminReviewProvider', {
        'providerId': providerId,
        'decision': decision,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      });
      if (callableRes != null) {
        return <String, dynamic>{
          ...callableRes,
          '_auditLoggedByServer': true,
        };
      }
    } on http.ClientException {
      // Fallback to direct Firestore admin writes if callable endpoint is unreachable/not yet deployed.
    }

    if (Firebase.apps.isEmpty) {
      throw StateError('Firebase is not initialized.');
    }

    final db = FirebaseFirestore.instance;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final batch = db.batch();

    final profileRef = db.collection(_providerProfilesCol).doc(providerId);
    final profileSnap = await profileRef.get();
    if (profileSnap.exists) {
      batch.update(profileRef, {
        'approvalStatus': decision,
        'reviewedBy': reviewerId,
        'reviewedAtUtc': nowIso,
        'rejectionReason':
            decision == 'rejected' || decision == 'suspended' ? reason : null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    final verificationRef =
        db.collection(_providerVerificationsCol).doc(providerId);
    final verificationSnap = await verificationRef.get();
    if (verificationSnap.exists) {
      // firestore.rules provider_verifications allows pending|underReview|approved|rejected.
      final verStatus = decision == 'suspended' ? 'rejected' : decision;
      batch.update(verificationRef, {
        'status': verStatus,
        'reviewedBy': reviewerId,
        'reviewedAtUtc': nowIso,
        'rejectionReason':
            decision == 'rejected' || decision == 'suspended' ? reason : null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    final userRef = db.collection(FirestoreCollections.users).doc(providerId);
    final userSnap = await userRef.get();
    if (userSnap.exists) {
      final isApproved = decision == 'approved';
      final cleanReason = reason?.trim() ?? '';
      batch.update(userRef, {
        'isVerified': isApproved,
        'idVerificationStatus': isApproved ? 'verified' : 'rejected',
        if (!isApproved && cleanReason.isNotEmpty)
          'idRejectionReason': cleanReason.length > 500
              ? cleanReason.substring(0, 500)
              : cleanReason
        else
          'idRejectionReason': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();

    final isApproved = decision == 'approved';
    final cleanReason = reason?.trim() ?? '';
    await FirebaseNotificationWriter.send(
      recipientId: providerId,
      senderId: reviewerId,
      senderName: 'RAFEEQAK Ops',
      type: 'provider_kyc',
      category: 'provider_kyc',
      title: isApproved
          ? 'تم اعتماد حسابك كمزود توريد! / Provider KYC Approved!'
          : 'تحديث بخصوص طلب اعتماد المزوّد / Provider KYC Update',
      titleAr: isApproved
          ? 'تم اعتماد حسابك كمزود توريد في رفيقك!'
          : 'تحديث بخصوص طلب اعتماد المزوّد',
      titleEn: isApproved
          ? 'Your RAFEEQAK Provider KYC is approved!'
          : 'Provider KYC Review Update',
      body: isApproved
          ? 'يمكنك الآن تقديم عروضك وتنفيذ طلبات التوريد الميداني عبر السعودية.'
          : (cleanReason.isNotEmpty
              ? 'السبب: $cleanReason'
              : 'يرجى مراجعة بيانات الهوية الوطنية / الإقامة وإعادة التقديم.'),
      bodyAr: isApproved
          ? 'يمكنك الآن تقديم عروضك وتنفيذ طلبات التوريد الميداني عبر السعودية.'
          : (cleanReason.isNotEmpty
              ? 'السبب: $cleanReason'
              : 'يرجى مراجعة بيانات الهوية الوطنية / الإقامة وإعادة التقديم.'),
      bodyEn: isApproved
          ? 'You can now submit offers and fulfill worksite supply orders across Saudi Arabia.'
          : (cleanReason.isNotEmpty
              ? 'Reason: $cleanReason'
              : 'Please review your National ID / Iqama documents and resubmit.'),
      targetRoute: '/worksite/provider/register',
    );

    return {
      'providerId': providerId,
      'approvalStatus': decision,
    };
  }

  @override
  Future<Map<String, dynamic>> callAdminModerateWorkRequest({
    required String requestId,
    required String action,
    required String adminUid,
    String? targetStatus,
    String? reason,
  }) async {
    try {
      final callableRes = await _invokeCallable('adminModerateWorkRequest', {
        'requestId': requestId,
        'action': action,
        if (targetStatus != null) 'targetStatus': targetStatus,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      });
      if (callableRes != null) {
        return <String, dynamic>{
          ...callableRes,
          '_auditLoggedByServer': true,
        };
      }
    } on http.ClientException {
      // Fallback to direct Firestore admin write if callable endpoint is unreachable/not yet deployed.
    }

    if (Firebase.apps.isEmpty) {
      throw StateError('Firebase is not initialized.');
    }

    final db = FirebaseFirestore.instance;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final cleanReason = reason?.trim() ?? '';
    final boundedReason = cleanReason.length > 500
        ? cleanReason.substring(0, 500)
        : cleanReason;
    final patch = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
      if (cleanReason.isNotEmpty)
        'moderationNotes': cleanReason.length > 1000
            ? cleanReason.substring(0, 1000)
            : cleanReason,
    };
    if (action == 'verify_payment_settled') {
      patch['paymentStatus'] = 'verified_settled';
      patch['paymentVerifiedBy'] = adminUid;
      patch['paymentVerifiedAtUtc'] = nowIso;
      final parsedRef = cleanReason.startsWith('Ref:')
          ? cleanReason.substring(4).trim()
          : cleanReason;
      if (parsedRef.isNotEmpty) {
        patch['paymentReference'] =
            parsedRef.length > 128 ? parsedRef.substring(0, 128) : parsedRef;
      }
    } else if (action == 'flag_dispute') {
      patch['status'] = 'disputed';
      if (boundedReason.isNotEmpty) patch['disputeReason'] = boundedReason;
    } else if (action == 'cancel') {
      patch['status'] = 'cancelled';
      if (boundedReason.isNotEmpty) patch['cancellationReason'] = boundedReason;
    } else if (action == 'resolve_dispute' && targetStatus != null) {
      patch['status'] = targetStatus;
      if (targetStatus == 'cancelled' && boundedReason.isNotEmpty) {
        patch['cancellationReason'] = boundedReason;
      }
    }

    await db.collection(_workRequestsCol).doc(requestId).update(patch);

    try {
      final eventId =
          'evt_adm_${DateTime.now().toUtc().microsecondsSinceEpoch}';
      await db.collection(FirestoreCollections.requestEvents).doc(eventId).set({
        'id': eventId,
        'requestId': requestId,
        'actorId': adminUid,
        'actorRole': 'admin',
        'type': 'admin_$action',
        if (patch['status'] is String) 'toStatus': patch['status'],
        'title': 'Admin moderation ($action)',
        if (cleanReason.isNotEmpty) 'note': cleanReason,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Non-blocking audit event append.
    }

    return {
      'requestId': requestId,
      'action': action,
      if (targetStatus != null) 'status': targetStatus,
    };
  }
}

class AdminProvider extends ChangeNotifier {
  static final RegExp qatarQidRegex = RegExp(r'^[0-9]{10,11}$');

  final AdminBackendGateway _backendGateway;
  final bool _requestedDevMock;
  final bool _isTestingFixture;

  bool _isLoggedIn = false;
  String? _staffUid;
  String? _staffEmail;
  String? _staffName;
  String? _authError;
  bool _isSigningIn = false;
  String _currentPeriod = '7 أيام'; // 'اليوم', '7 أيام', '30 يوم'
  AdminRole _activeRole = AdminRole.superAdmin;
  bool _isDarkMode = false;
  bool _isSidebarCollapsed = false;
  String _activeEnvironment = 'production'; // 'production', 'staging', 'development'
  String? _selectedCorridorId = 'cor_1';
  AdminBroadcastBanner _broadcastBanner = const AdminBroadcastBanner();

  late List<AdminWorksiteProviderRecord> _worksiteProviders;
  late List<WorkRequest> _worksiteRequests;
  bool _isSyncingWorksiteOps = false;
  String? _worksiteSyncStatus;
  String? _worksiteActionError;

  final List<StreamSubscription<dynamic>> _adminStreamSubs = [];
  final List<StreamSubscription<dynamic>> _consumerConfigSubs = [];
  StreamSubscription<fb_auth.User?>? _consumerAuthSub;
  bool _isRealtimeAdminStreamsActive = false;
  bool _isConsumerConfigStreamActive = false;
  bool _maintenanceModeFromConfig = false;
  Timer? _pulseDebounceTimer;
  String? _lastPulseSignature;

  // Live metadata caches for Firestore-synced documents
  final Map<String, DateTime> _userCreatedAtById = {};
  final Map<String, Map<String, dynamic>> _userMetaById = {};
  final Map<String, DateTime> _rideCreatedAtById = {};
  final Map<String, Map<String, dynamic>> _rideMetaById = {};
  final Map<String, DateTime> _bookingCreatedAtById = {};
  final Map<String, Map<String, dynamic>> _bookingMetaById = {};
  final Map<String, DateTime> _parcelCreatedAtById = {};
  final Map<String, Map<String, dynamic>> _parcelMetaById = {};
  final Map<String, DateTime> _boardAdCreatedAtById = {};
  final Map<String, Map<String, dynamic>> _disputeMetaById = {};
  final Map<String, Map<String, dynamic>> _escrowMetaById = {};
  List<Map<String, dynamic>> _rawDriverVerifications = const [];
  List<Map<String, dynamic>> _rawProviderProfiles = const [];
  List<Map<String, dynamic>> _rawProviderVerifications = const [];
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _consumerGlobalConfigSub;
  String? _lastError;
  String? _lastStreamError;

  AdminProvider({
    bool? useDevMockAuth,
    AdminBackendGateway? backendGateway,
  })  : _backendGateway = backendGateway ?? _FirebaseAdminBackendGateway(),
        _requestedDevMock = useDevMockAuth ?? AppEnvironment.useDevMocks,
        _isTestingFixture = false,
        _isLoggedIn = false,
        _activeRole = AdminRole.superAdmin {
    final allowDevQueue = _requestedDevMock &&
        AppEnvironment.isDevMocksAllowed(
          flavor: AppEnvironment.flavor,
          useFirebase: AppEnvironment.isFirebaseRuntimeActive,
        );
    _worksiteProviders =
        allowDevQueue ? _buildDevWorksiteProviders() : <AdminWorksiteProviderRecord>[];
    _worksiteRequests =
        allowDevQueue ? _buildDevWorksiteRequests() : <WorkRequest>[];
    if (AppEnvironment.isFirebaseRuntimeActive && !allowDevQueue) {
      _inquiries = <AdminInvestorInquiry>[];
      _driverRequests.clear();
      _users.clear();
      _rides.clear();
      _bookings.clear();
      _parcels.clear();
      _boardAds.clear();
      _b2bAccounts.clear();
      _disputes.clear();
      _escrowItems.clear();
      _staff.clear();
      _auditLogs.clear();
    }
  }

  @visibleForTesting
  AdminProvider.forTesting({
    bool loggedIn = true,
    AdminRole role = AdminRole.superAdmin,
    bool isDarkMode = false,
    bool useDevMock = true,
    AdminBackendGateway? backendGateway,
    List<AdminWorksiteProviderRecord>? worksiteProviders,
    List<WorkRequest>? worksiteRequests,
  })  : _backendGateway = backendGateway ?? _NoOpAdminBackendGateway(),
        _requestedDevMock = useDevMock,
        _isTestingFixture = true,
        _isLoggedIn = loggedIn,
        _activeRole = role,
        _isDarkMode = isDarkMode,
        _staffUid = loggedIn ? 'test_admin_uid' : null,
        _staffEmail = loggedIn ? 'test.admin@mashwar.sa' : null,
        _staffName = loggedIn ? 'Test Admin Staff' : null {
    _worksiteProviders = worksiteProviders != null
        ? List<AdminWorksiteProviderRecord>.from(worksiteProviders)
        : _buildDevWorksiteProviders();
    _worksiteRequests = worksiteRequests != null
        ? List<WorkRequest>.from(worksiteRequests)
        : _buildDevWorksiteRequests();
  }

  bool get isDevMockMode =>
      _requestedDevMock &&
      AppEnvironment.isDevMocksAllowed(
        flavor: AppEnvironment.flavor,
        useFirebase: AppEnvironment.isFirebaseRuntimeActive,
      );

  bool get canSwitchRoleLocally => _isTestingFixture || isDevMockMode;
  bool get isLoggedIn => _isLoggedIn;
  String? get staffUid => _staffUid;
  String? get staffEmail => _staffEmail;
  String? get staffName => _staffName;
  String? get authError => _authError;
  bool get isSigningIn => _isSigningIn;
  String get currentPeriod => _currentPeriod;
  AdminRole get activeRole => _activeRole;
  bool get isDarkMode => _isDarkMode;
  bool get isSidebarCollapsed => _isSidebarCollapsed;
  String get activeEnvironment => _activeEnvironment;
  String? get selectedCorridorId => _selectedCorridorId;
  AdminBroadcastBanner get broadcastBanner => _broadcastBanner;

  List<AdminWorksiteProviderRecord> get worksiteProviders =>
      List.unmodifiable(_worksiteProviders);
  List<WorkRequest> get worksiteRequests =>
      List.unmodifiable(_worksiteRequests);
  bool _isRefreshingAll = false;
  bool get isLoading =>
      _isRefreshingAll || _isSyncingWorksiteOps || _isSyncingInquiries;
  bool get isSyncingWorksiteOps => _isSyncingWorksiteOps;
  String? get worksiteSyncStatus => _worksiteSyncStatus;
  String? get worksiteActionError => _worksiteActionError;
  String? get lastError => _lastError;
  String? get lastStreamError => _lastStreamError;

  @visibleForTesting
  void setErrorsForTesting({
    String? lastError,
    String? lastStreamError,
  }) {
    _lastError = lastError;
    _lastStreamError = lastStreamError;
    notifyListeners();
  }

  /// Maps Arabic Admin UI ride status labels to canonical Firestore `rides.status` values.
  static String mapRideUiStatusToFirestore(String uiStatus) {
    switch (uiStatus.trim()) {
      case 'جارية':
        return 'in_transit';
      case 'ملغاة':
        return 'cancelled';
      case 'مكتملة الحجز':
        return 'completed';
      default:
        return 'active';
    }
  }

  /// Maps Arabic Admin UI parcel status labels to canonical Firestore `parcels.status` values.
  static String mapParcelUiStatusToFirestore(String uiStatus) {
    switch (uiStatus.trim()) {
      case 'في الطريق':
        return 'inTransit';
      case 'تم التسليم':
        return 'delivered';
      case 'متنازع عليه':
        return 'disputed';
      case 'ملغى':
      case 'ملغاة':
        return 'cancelled';
      default:
        return 'pending';
    }
  }

  void clearLastError() {
    if (_lastError != null || _lastStreamError != null) {
      _lastError = null;
      _lastStreamError = null;
      notifyListeners();
    }
  }

  int get pendingVerificationsCount => _worksiteProviders
      .where((p) => p.profile.approvalStatus == ProviderApprovalStatus.pending)
      .length;

  int get pendingPaymentProofsCount => _worksiteRequests
      .where(
        (r) =>
            r.paymentSettlementStatus ==
            PaymentSettlementStatus.transferProofSubmitted,
      )
      .length;

  int get disputedWorksiteRequestsCount => _worksiteRequests
      .where((r) => r.status == WorkRequestStatus.disputed)
      .length;

  final Set<String> _dismissedAlertIds = <String>{};

  Set<String> get dismissedAlertIds => Set<String>.unmodifiable(_dismissedAlertIds);

  List<String> get activeAdminAlertIds {
    final ids = <String>[];
    for (final req in _driverRequests) {
      if (req.status == 'قيد المراجعة') {
        ids.add('driver_req:${req.id}');
      }
    }
    for (final dispute in _disputes) {
      if (dispute.status == 'مفتوح') {
        ids.add('dispute:${dispute.id}');
      }
    }
    for (final provider in _worksiteProviders) {
      if (provider.profile.approvalStatus == ProviderApprovalStatus.pending) {
        ids.add('worksite_provider:${provider.profile.id}');
      }
    }
    for (final inq in _inquiries) {
      if (inq.status == 'new') {
        ids.add('inquiry:${inq.id}');
      }
    }
    for (final req in _worksiteRequests) {
      if (req.paymentSettlementStatus ==
          PaymentSettlementStatus.transferProofSubmitted) {
        ids.add('payment_proof:${req.id}');
      }
    }
    return ids;
  }

  int get unreadAdminAlertsCount => activeAdminAlertIds
      .where((id) => !_dismissedAlertIds.contains(id))
      .length;

  void dismissAdminAlert(String alertId) {
    final cleanId = alertId.trim();
    if (cleanId.isEmpty) return;
    if (_dismissedAlertIds.add(cleanId)) {
      notifyListeners();
    }
  }

  void markAllAdminAlertsRead() {
    final activeIds = activeAdminAlertIds;
    if (activeIds.isEmpty) return;
    final prevLen = _dismissedAlertIds.length;
    _dismissedAlertIds.addAll(activeIds);
    if (_dismissedAlertIds.length != prevLen) {
      notifyListeners();
    }
  }

  void resetDismissedAdminAlerts() {
    if (_dismissedAlertIds.isNotEmpty) {
      _dismissedAlertIds.clear();
      notifyListeners();
    }
  }

  // ============================================================================
  // Real-Time Firestore Admin Notifications + Persisted Operational Event State
  // ============================================================================
  static const String _adminNotificationsCollection = 'admin_notifications';
  static const String _adminNotificationReadsCollection =
      'admin_notification_reads';

  final DateTime _notificationFallbackEpoch = DateTime.now().toUtc();
  final List<AdminNotificationItem> _firestoreAdminNotifications = [];
  final Set<String> _persistedReadNotificationKeys = <String>{};
  final Set<String> _persistedDismissedNotificationKeys = <String>{};
  bool _isNotificationsLoading = false;
  String? _notificationsError;

  bool get isNotificationsLoading => _isNotificationsLoading;
  String? get notificationsError => _notificationsError;

  bool get _canPersistAdminNotifications =>
      !_isTestingFixture &&
      !isDevMockMode &&
      Firebase.apps.isNotEmpty &&
      _isLoggedIn;

  String? get _activeNotificationAdminUid {
    final uid = _staffUid?.trim();
    if (uid != null && uid.isNotEmpty) return uid;
    if (Firebase.apps.isEmpty) return null;
    final authUid = fb_auth.FirebaseAuth.instance.currentUser?.uid.trim();
    return (authUid != null && authUid.isNotEmpty) ? authUid : null;
  }

  static String _normalizeNotificationCategory(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'orders':
      case 'kyc':
      case 'disputes':
      case 'finance':
      case 'inquiries':
      case 'system':
        return (raw ?? '').trim().toLowerCase();
      default:
        return 'system';
    }
  }

  static String _normalizeNotificationPriority(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'high':
      case 'medium':
      case 'low':
        return (raw ?? '').trim().toLowerCase();
      default:
        return 'medium';
    }
  }

  static int _notificationPriorityRank(String priority) {
    switch (priority) {
      case 'high':
        return 0;
      case 'medium':
        return 1;
      default:
        return 2;
    }
  }

  static int _defaultModuleIndexForNotificationCategory(String category) {
    switch (category) {
      case 'kyc':
        return 1;
      case 'orders':
        return 3;
      case 'disputes':
        return 4;
      case 'finance':
        return 10;
      case 'inquiries':
        return 12;
      default:
        return 0;
    }
  }

  AdminNotificationItem? _parseFirestoreAdminNotification(
    String docId,
    Map<String, dynamic> rawData,
  ) {
    final data = _normalizeSnapshotDoc(docId, rawData);
    if (data['isDismissed'] == true || data['archived'] == true) {
      return null;
    }
    final category = _normalizeNotificationCategory(data['category']?.toString());
    final priority = _normalizeNotificationPriority(data['priority']?.toString());
    final rawSourceKey = (data['sourceEventKey'] ?? '').toString().trim();
    final sourceEventKey = rawSourceKey.isNotEmpty ? rawSourceKey : null;
    final rawTargetRecordId = (data['targetRecordId'] ?? '').toString().trim();
    final targetRecordId =
        rawTargetRecordId.isNotEmpty ? rawTargetRecordId : null;
    final titleFallback = (data['title'] ?? '').toString().trim();
    final bodyFallback = (data['body'] ?? '').toString().trim();
    final titleAr = (data['titleAr'] ?? '').toString().trim();
    final titleEn = (data['titleEn'] ?? '').toString().trim();
    final bodyAr = (data['bodyAr'] ?? '').toString().trim();
    final bodyEn = (data['bodyEn'] ?? '').toString().trim();
    final createdAt = _parseAnyDate(data['createdAt'] ?? data['timestamp']) ??
        _notificationFallbackEpoch;
    final targetModuleIndex = (data['targetModuleIndex'] as num?)?.toInt() ??
        _defaultModuleIndexForNotificationCategory(category);

    return AdminNotificationItem(
      id: docId,
      titleAr: titleAr.isNotEmpty
          ? titleAr
          : (titleFallback.isNotEmpty ? titleFallback : 'إشعار إداري'),
      titleEn: titleEn.isNotEmpty
          ? titleEn
          : (titleFallback.isNotEmpty ? titleFallback : 'Admin Notification'),
      bodyAr: bodyAr.isNotEmpty ? bodyAr : bodyFallback,
      bodyEn: bodyEn.isNotEmpty ? bodyEn : bodyFallback,
      category: category,
      priority: priority,
      isRead: data['isRead'] == true,
      createdAt: createdAt,
      targetModuleIndex: targetModuleIndex,
      targetRecordId: targetRecordId,
      sourceEventKey: sourceEventKey,
      isFromFirestore: true,
    );
  }

  List<AdminNotificationItem> _buildSynthesizedOperationalNotifications() {
    final items = <AdminNotificationItem>[];

    // 1. Pending driver KYC requests
    for (final req in _driverRequests) {
      if (req.status != 'قيد المراجعة') continue;
      final key = 'driver_req:${req.id}';
      DateTime? createdAt = _parseAnyDate(req.submittedAt);
      if (createdAt == null) {
        for (final raw in _rawDriverVerifications) {
          if ((raw['id'] ?? '').toString() == req.id) {
            createdAt = _parseAnyDate(raw['submittedAt'] ?? raw['createdAt']);
            break;
          }
        }
      }
      items.add(
        AdminNotificationItem(
          id: key,
          titleAr: 'طلب توثيق سائق جديد',
          titleEn: 'New Driver KYC Request',
          bodyAr:
              '${req.driverName} (${req.carModel} - ${req.governorate}) بانتظار المراجعة',
          bodyEn:
              '${req.driverName} (${req.carModel} - ${req.governorate}) awaiting KYC review',
          category: 'kyc',
          priority: 'high',
          isRead: _persistedReadNotificationKeys.contains(key),
          createdAt: createdAt ?? _notificationFallbackEpoch,
          targetModuleIndex: 1,
          targetRecordId: req.id,
          sourceEventKey: key,
          isFromFirestore: false,
        ),
      );
    }

    // 2. Open disputes & SOS alerts
    for (final dispute in _disputes) {
      if (dispute.status != 'مفتوح') continue;
      final key = 'dispute:${dispute.id}';
      final createdAt = _parseAnyDate(_disputeMetaById[dispute.id]?['createdAt']);
      items.add(
        AdminNotificationItem(
          id: key,
          titleAr:
              dispute.isSosPriority ? 'بلاغ طوارئ SOS عاجل' : 'نزاع مفتوح جديد',
          titleEn: dispute.isSosPriority
              ? 'Urgent SOS Emergency Alert'
              : 'New Open Dispute',
          bodyAr:
              '${dispute.category} — ${dispute.complainantName} ضد ${dispute.againstName}',
          bodyEn:
              '${dispute.category} — ${dispute.complainantName} vs ${dispute.againstName}',
          category: 'disputes',
          priority: 'high',
          isRead: _persistedReadNotificationKeys.contains(key),
          createdAt: createdAt ?? _notificationFallbackEpoch,
          targetModuleIndex: 4,
          targetRecordId: dispute.id,
          sourceEventKey: key,
          isFromFirestore: false,
        ),
      );
    }

    // 3. Pending worksite provider KYC
    for (final provider in _worksiteProviders) {
      if (provider.profile.approvalStatus != ProviderApprovalStatus.pending) {
        continue;
      }
      final key = 'worksite_provider:${provider.profile.id}';
      items.add(
        AdminNotificationItem(
          id: key,
          titleAr: 'طلب توثيق مزوّد توريد مواقع',
          titleEn: 'Worksite Provider KYC Pending',
          bodyAr: '${provider.profile.fullName} بانتظار اعتماد الهوية والمركبة',
          bodyEn:
              '${provider.profile.fullName} awaiting ID & vehicle approval',
          category: 'kyc',
          priority: 'high',
          isRead: _persistedReadNotificationKeys.contains(key),
          createdAt: provider.profile.createdAt.toUtc(),
          targetModuleIndex: 13,
          targetRecordId: provider.profile.id,
          sourceEventKey: key,
          isFromFirestore: false,
        ),
      );
    }

    // 4. Pending worksite bank transfer proofs
    for (final req in _worksiteRequests) {
      if (req.paymentSettlementStatus !=
          PaymentSettlementStatus.transferProofSubmitted) {
        continue;
      }
      final key = 'payment_proof:${req.id}';
      items.add(
        AdminNotificationItem(
          id: key,
          titleAr: 'إيصال تحويل بنكي بانتظار التحقق',
          titleEn: 'Transfer Proof Pending Verification',
          bodyAr:
              'طلب ${req.title} (${req.requesterName}) بانتظار مطابقة التحويل',
          bodyEn:
              'Request ${req.title} (${req.requesterName}) awaiting transfer verification',
          category: 'finance',
          priority: 'high',
          isRead: _persistedReadNotificationKeys.contains(key),
          createdAt: req.updatedAt.toUtc(),
          targetModuleIndex: 13,
          targetRecordId: req.id,
          sourceEventKey: key,
          isFromFirestore: false,
        ),
      );
    }

    // 5. New investor & partner inquiries
    for (final inq in _inquiries) {
      if (inq.status != 'new') continue;
      final key = 'inquiry:${inq.id}';
      items.add(
        AdminNotificationItem(
          id: key,
          titleAr: 'استفسار مستثمر / شريك جديد',
          titleEn: 'New Investor / Partner Inquiry',
          bodyAr: '${inq.fullName} — ${inq.organization}',
          bodyEn: '${inq.fullName} — ${inq.organization}',
          category: 'inquiries',
          priority: 'medium',
          isRead: _persistedReadNotificationKeys.contains(key),
          createdAt:
              _parseAnyDate(inq.createdAtIso) ?? _notificationFallbackEpoch,
          targetModuleIndex: 12,
          targetRecordId: inq.id,
          sourceEventKey: key,
          isFromFirestore: false,
        ),
      );
    }

    // 6. Held or frozen escrow ledger items
    for (final escrow in _escrowItems) {
      if (escrow.status != 'held' && escrow.status != 'frozen') continue;
      final key = 'escrow:${escrow.id}';
      final isFrozen = escrow.status == 'frozen';
      final createdAt = _parseAnyDate(_escrowMetaById[escrow.id]?['createdAt']) ??
          _parseAnyDate(escrow.createdAt);
      items.add(
        AdminNotificationItem(
          id: key,
          titleAr: isFrozen
              ? 'ضمان مالي مجمّد يحتاج مراجعة'
              : 'مبلغ ضمان محجوز قيد المتابعة',
          titleEn: isFrozen
              ? 'Frozen Escrow Hold Requires Review'
              : 'Escrow Hold Pending Settlement',
          bodyAr: '${escrow.serviceTitleAr} (${escrow.id}) — ${escrow.requesterName}',
          bodyEn: '${escrow.serviceTitleEn} (${escrow.id}) — ${escrow.requesterName}',
          category: 'finance',
          priority: isFrozen ? 'high' : 'medium',
          isRead: _persistedReadNotificationKeys.contains(key),
          createdAt: createdAt ?? _notificationFallbackEpoch,
          targetModuleIndex: 10,
          targetRecordId: escrow.id,
          sourceEventKey: key,
          isFromFirestore: false,
        ),
      );
    }

    return items;
  }

  List<AdminNotificationItem> get adminNotifications {
    final mergedByKey = <String, AdminNotificationItem>{};

    // 1. Add real Firestore notifications first so they take precedence on deduplication
    for (final item in _firestoreAdminNotifications) {
      final dedupKey = item.sourceEventKey ?? item.id;
      if (_persistedDismissedNotificationKeys.contains(item.id) ||
          _persistedDismissedNotificationKeys.contains(dedupKey) ||
          _dismissedAlertIds.contains(dedupKey)) {
        continue;
      }
      final effectiveIsRead = item.isRead ||
          _persistedReadNotificationKeys.contains(item.id) ||
          _persistedReadNotificationKeys.contains(dedupKey);
      mergedByKey[dedupKey] = effectiveIsRead == item.isRead
          ? item
          : item.copyWith(isRead: effectiveIsRead);
    }

    // 2. Merge deduplicated synthesized operational events
    for (final item in _buildSynthesizedOperationalNotifications()) {
      final dedupKey = item.sourceEventKey ?? item.id;
      if (mergedByKey.containsKey(dedupKey)) continue;
      if (_persistedDismissedNotificationKeys.contains(dedupKey) ||
          _dismissedAlertIds.contains(dedupKey)) {
        continue;
      }
      mergedByKey[dedupKey] = item;
    }

    final result = mergedByKey.values.toList()
      ..sort((a, b) {
        if (a.isRead != b.isRead) {
          return a.isRead ? 1 : -1;
        }
        if (!a.isRead) {
          final priCmp = _notificationPriorityRank(a.priority)
              .compareTo(_notificationPriorityRank(b.priority));
          if (priCmp != 0) return priCmp;
        }
        final dateCmp = b.createdAt.compareTo(a.createdAt);
        if (dateCmp != 0) return dateCmp;
        return a.id.compareTo(b.id);
      });
    return List<AdminNotificationItem>.unmodifiable(result);
  }

  int get unreadAdminNotificationsCount =>
      adminNotifications.where((n) => !n.isRead).length;

  Future<void> markAdminNotificationRead(
    String id, {
    bool isRead = true,
  }) async {
    final cleanId = id.trim();
    if (cleanId.isEmpty) return;

    AdminNotificationItem? target;
    for (final item in adminNotifications) {
      if (item.id == cleanId || item.sourceEventKey == cleanId) {
        target = item;
        break;
      }
    }

    final fsIdx = _firestoreAdminNotifications.indexWhere(
      (n) => n.id == cleanId || n.sourceEventKey == cleanId,
    );
    final bool isFirestoreDoc =
        (target?.isFromFirestore ?? false) || fsIdx != -1;

    if (isFirestoreDoc) {
      final docId = fsIdx != -1 ? _firestoreAdminNotifications[fsIdx].id : target!.id;
      final sourceKey = fsIdx != -1
          ? _firestoreAdminNotifications[fsIdx].sourceEventKey
          : target?.sourceEventKey;
      if (fsIdx != -1) {
        _firestoreAdminNotifications[fsIdx] =
            _firestoreAdminNotifications[fsIdx].copyWith(isRead: isRead);
      }
      if (isRead) {
        _persistedReadNotificationKeys.add(docId);
        if (sourceKey != null) _persistedReadNotificationKeys.add(sourceKey);
      } else {
        _persistedReadNotificationKeys.remove(docId);
        if (sourceKey != null) _persistedReadNotificationKeys.remove(sourceKey);
      }
      _notificationsError = null;
      notifyListeners();

      if (_canPersistAdminNotifications) {
        try {
          await FirebaseFirestore.instance
              .collection(_adminNotificationsCollection)
              .doc(docId)
              .update({
            'isRead': isRead,
            'readAt': isRead ? FieldValue.serverTimestamp() : null,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } catch (e) {
          _notificationsError = e.toString();
          notifyListeners();
        }
      }
      return;
    }

    final key = target?.sourceEventKey ?? cleanId;
    if (isRead) {
      _persistedReadNotificationKeys.add(key);
    } else {
      _persistedReadNotificationKeys.remove(key);
    }
    _notificationsError = null;
    notifyListeners();

    final adminUid = _activeNotificationAdminUid;
    if (_canPersistAdminNotifications && adminUid != null) {
      try {
        await FirebaseFirestore.instance
            .collection(_adminNotificationReadsCollection)
            .doc(adminUid)
            .set({
          'readKeys': isRead
              ? FieldValue.arrayUnion([key])
              : FieldValue.arrayRemove([key]),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e) {
        _notificationsError = e.toString();
        notifyListeners();
      }
    }
  }

  Future<void> markAllAdminNotificationsRead() async {
    final unread = adminNotifications.where((n) => !n.isRead).toList();
    if (unread.isEmpty) return;

    final firestoreDocIds = <String>[];
    final synthesizedKeys = <String>[];

    for (final item in unread) {
      if (item.isFromFirestore) {
        firestoreDocIds.add(item.id);
        _persistedReadNotificationKeys.add(item.id);
        if (item.sourceEventKey != null) {
          _persistedReadNotificationKeys.add(item.sourceEventKey!);
        }
      } else {
        final key = item.sourceEventKey ?? item.id;
        synthesizedKeys.add(key);
        _persistedReadNotificationKeys.add(key);
      }
    }

    for (var i = 0; i < _firestoreAdminNotifications.length; i++) {
      if (!_firestoreAdminNotifications[i].isRead) {
        _firestoreAdminNotifications[i] =
            _firestoreAdminNotifications[i].copyWith(isRead: true);
      }
    }
    _notificationsError = null;
    notifyListeners();

    if (!_canPersistAdminNotifications) return;

    final adminUid = _activeNotificationAdminUid;
    try {
      final db = FirebaseFirestore.instance;
      final batch = db.batch();
      var hasWrites = false;

      for (final docId in firestoreDocIds) {
        batch.update(
          db.collection(_adminNotificationsCollection).doc(docId),
          {
            'isRead': true,
            'readAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          },
        );
        hasWrites = true;
      }

      if (synthesizedKeys.isNotEmpty && adminUid != null) {
        batch.set(
          db.collection(_adminNotificationReadsCollection).doc(adminUid),
          {
            'readKeys': FieldValue.arrayUnion(synthesizedKeys),
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
        hasWrites = true;
      }

      if (hasWrites) {
        await batch.commit();
      }
    } catch (e) {
      _notificationsError = e.toString();
      notifyListeners();
    }
  }

  Future<void> dismissAdminNotification(String id) async {
    final cleanId = id.trim();
    if (cleanId.isEmpty) return;

    AdminNotificationItem? target;
    for (final item in adminNotifications) {
      if (item.id == cleanId || item.sourceEventKey == cleanId) {
        target = item;
        break;
      }
    }

    final fsIdx = _firestoreAdminNotifications.indexWhere(
      (n) => n.id == cleanId || n.sourceEventKey == cleanId,
    );
    final bool isFirestoreDoc =
        (target?.isFromFirestore ?? false) || fsIdx != -1;
    final String? firestoreDocId = isFirestoreDoc
        ? (fsIdx != -1 ? _firestoreAdminNotifications[fsIdx].id : target?.id)
        : null;
    final String? sourceKey = fsIdx != -1
        ? _firestoreAdminNotifications[fsIdx].sourceEventKey
        : target?.sourceEventKey;
    final String dismissKey = sourceKey ?? cleanId;

    if (fsIdx != -1) {
      _firestoreAdminNotifications.removeAt(fsIdx);
    }
    _persistedDismissedNotificationKeys.add(dismissKey);
    _persistedDismissedNotificationKeys.add(cleanId);
    _dismissedAlertIds.add(dismissKey);
    _notificationsError = null;
    notifyListeners();

    if (!_canPersistAdminNotifications) return;

    final adminUid = _activeNotificationAdminUid;
    try {
      final db = FirebaseFirestore.instance;
      if (isFirestoreDoc && firestoreDocId != null) {
        await db
            .collection(_adminNotificationsCollection)
            .doc(firestoreDocId)
            .delete();
        if (sourceKey != null && adminUid != null) {
          await db
              .collection(_adminNotificationReadsCollection)
              .doc(adminUid)
              .set({
            'dismissedKeys': FieldValue.arrayUnion([sourceKey]),
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      } else if (adminUid != null) {
        await db
            .collection(_adminNotificationReadsCollection)
            .doc(adminUid)
            .set({
          'dismissedKeys': FieldValue.arrayUnion([dismissKey]),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      _notificationsError = e.toString();
      notifyListeners();
    }
  }

  static AdminRole? parseAdminRole(String? raw) {
    if (raw == null) return null;
    switch (raw.trim().toLowerCase()) {
      case 'superadmin':
      case 'admin':
        return AdminRole.superAdmin;
      case 'reviewadmin':
        return AdminRole.reviewAdmin;
      case 'supportadmin':
      case 'operations':
        return AdminRole.supportAdmin;
      case 'financeadmin':
      case 'compliance':
        return AdminRole.financeAdmin;
      case 'devopsadmin':
        return AdminRole.devopsAdmin;
      default:
        return null;
    }
  }

  static String serverRoleName(AdminRole role) {
    switch (role) {
      case AdminRole.superAdmin:
        return 'superAdmin';
      case AdminRole.reviewAdmin:
        return 'reviewAdmin';
      case AdminRole.supportAdmin:
        return 'supportAdmin';
      case AdminRole.financeAdmin:
        return 'financeAdmin';
      case AdminRole.devopsAdmin:
        return 'devopsAdmin';
    }
  }

  static const List<AdminModuleSpec> modulesCatalog = [
    AdminModuleSpec(
      index: 0,
      groupAr: 'القيادة والتحليلات',
      groupEn: 'Command & Analytics',
      titleAr: 'لوحة الأرقام',
      titleEn: 'Metrics Dashboard',
      shortAr: 'الأرقام',
      shortEn: 'Metrics',
    ),
    AdminModuleSpec(
      index: 12,
      groupAr: 'القيادة والتحليلات',
      groupEn: 'Command & Analytics',
      titleAr: 'طلبات المستثمرين',
      titleEn: 'Investor Inquiries',
      shortAr: 'المستثمرون',
      shortEn: 'Inquiries',
    ),
    AdminModuleSpec(
      index: 13,
      groupAr: 'التشغيل والسوق',
      groupEn: 'Marketplace Ops',
      titleAr: 'طلبات ومزودو التوريد',
      titleEn: 'Worksite Supply Ops',
      shortAr: 'التوريد',
      shortEn: 'Supply Ops',
    ),
    AdminModuleSpec(
      index: 8,
      groupAr: 'التشغيل والسوق',
      groupEn: 'Marketplace Ops',
      titleAr: 'الخدمات والتسعير',
      titleEn: 'Services & Pricing',
      shortAr: 'الخدمات',
      shortEn: 'Services',
    ),
    AdminModuleSpec(
      index: 9,
      groupAr: 'التشغيل والسوق',
      groupEn: 'Marketplace Ops',
      titleAr: 'البلديات والمحاور',
      titleEn: 'Corridors & Geo',
      shortAr: 'المحاور',
      shortEn: 'Corridors',
    ),
    AdminModuleSpec(
      index: 3,
      groupAr: 'التشغيل والسوق',
      groupEn: 'Marketplace Ops',
      titleAr: 'الرحلات والطرود',
      titleEn: 'Rides & Parcels',
      shortAr: 'التشغيل',
      shortEn: 'Orders',
    ),
    AdminModuleSpec(
      index: 10,
      groupAr: 'التسوية والمالية والأمان',
      groupEn: 'Settlement & Trust',
      titleAr: 'التسوية المباشرة والمالية',
      titleEn: 'Direct Settlement & Finance',
      shortAr: 'التسوية',
      shortEn: 'Finance',
    ),
    AdminModuleSpec(
      index: 1,
      groupAr: 'التسوية والمالية والأمان',
      groupEn: 'Settlement & Trust',
      titleAr: 'توثيق السائقين',
      titleEn: 'Driver Verifications',
      shortAr: 'التوثيق',
      shortEn: 'KYC',
    ),
    AdminModuleSpec(
      index: 2,
      groupAr: 'التسوية والمالية والأمان',
      groupEn: 'Settlement & Trust',
      titleAr: 'المستخدمون',
      titleEn: 'Users',
      shortAr: 'المستخدمون',
      shortEn: 'Users',
    ),
    AdminModuleSpec(
      index: 4,
      groupAr: 'التسوية والمالية والأمان',
      groupEn: 'Settlement & Trust',
      titleAr: 'البلاغات والنزاعات',
      titleEn: 'Disputes & SOS',
      shortAr: 'النزاعات',
      shortEn: 'Disputes',
    ),
    AdminModuleSpec(
      index: 11,
      groupAr: 'DevOps والحوكمة',
      groupEn: 'DevOps & Governance',
      titleAr: 'مركز DevOps والأنظمة',
      titleEn: 'DevOps & SRE Center',
      shortAr: 'DevOps',
      shortEn: 'DevOps',
    ),
    AdminModuleSpec(
      index: 5,
      groupAr: 'DevOps والحوكمة',
      groupEn: 'DevOps & Governance',
      titleAr: 'الإعدادات',
      titleEn: 'Settings',
      shortAr: 'الإعدادات',
      shortEn: 'Settings',
    ),
    AdminModuleSpec(
      index: 6,
      groupAr: 'DevOps والحوكمة',
      groupEn: 'DevOps & Governance',
      titleAr: 'الموظفون',
      titleEn: 'Staff & Roles',
      shortAr: 'الموظفون',
      shortEn: 'Staff',
    ),
    AdminModuleSpec(
      index: 7,
      groupAr: 'DevOps والحوكمة',
      groupEn: 'DevOps & Governance',
      titleAr: 'سجل التدقيق',
      titleEn: 'Audit Log',
      shortAr: 'التدقيق',
      shortEn: 'Audit',
    ),
  ];

  /// Authenticates staff via FirebaseAuth AND verifies an active `admin_staff/{uid}`
  /// record (`isActive == true`), deriving [_activeRole] strictly from the server record.
  Future<bool> signInStaffWithFirebase(String email, String password) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || password.isEmpty) {
      _authError = 'يرجى إدخال البريد الإلكتروني وكلمة المرور';
      notifyListeners();
      return false;
    }

    _isSigningIn = true;
    _authError = null;
    notifyListeners();

    try {
      final session = await _backendGateway.signInWithEmailAndPassword(
        trimmedEmail,
        password,
      );
      final staffRecord =
          await _backendGateway.fetchAdminStaffRecord(session.uid);
      final isActive = staffRecord?['isActive'] == true;
      final serverRole = parseAdminRole(staffRecord?['role']?.toString());

      if (staffRecord == null || !isActive || serverRole == null) {
        await _backendGateway.signOut();
        _isLoggedIn = false;
        _staffUid = null;
        _staffEmail = null;
        _staffName = null;
        _authError =
            'الحساب غير مصرح له أو موقوف في سجل الموظفين / Unauthorized or inactive admin_staff account';
        return false;
      }

      _activeRole = serverRole;
      _staffUid = session.uid;
      _staffEmail =
          (staffRecord['email'] ?? session.email ?? trimmedEmail).toString();
      _staffName =
          (staffRecord['name'] ?? session.displayName ?? _staffEmail!)
              .toString();
      _isLoggedIn = true;
      _authError = null;

      await _writeStructuredAudit(
        action: 'admin_login',
        targetCollection: FirestoreCollections.adminStaff,
        targetEntityId: session.uid,
        targetLabel: 'admin_staff/${session.uid} ($_staffEmail)',
        previousState: const {'isLoggedIn': false},
        newState: {
          'isLoggedIn': true,
          'role': serverRoleName(serverRole),
        },
        beforeAfter: 'unauthenticated ← ${serverRoleName(serverRole)}',
      );
      try {
        await syncWorksiteOpsFromBackend();
      } catch (_) {}
      startRealtimeAdminStreams();
      return true;
    } catch (e) {
      try {
        await _backendGateway.signOut();
      } catch (_) {}
      _isLoggedIn = false;
      _staffUid = null;
      _staffEmail = null;
      _staffName = null;
      _authError =
          'تعذر تسجيل الدخول عبر Firebase Staff Auth: ${e.toString()}';
      return false;
    } finally {
      _isSigningIn = false;
      notifyListeners();
    }
  }

  /// Restores an existing Firebase staff session only if `admin_staff/{uid}` is active.
  Future<bool> restoreStaffSession() async {
    final session = _backendGateway.currentSession();
    if (session == null) {
      _isLoggedIn = false;
      notifyListeners();
      return false;
    }
    try {
      final staffRecord =
          await _backendGateway.fetchAdminStaffRecord(session.uid);
      final isActive = staffRecord?['isActive'] == true;
      final serverRole = parseAdminRole(staffRecord?['role']?.toString());
      if (staffRecord == null || !isActive || serverRole == null) {
        await _backendGateway.signOut();
        _isLoggedIn = false;
        _staffUid = null;
        _staffEmail = null;
        _staffName = null;
        notifyListeners();
        return false;
      }
      _activeRole = serverRole;
      _staffUid = session.uid;
      _staffEmail = (staffRecord['email'] ?? session.email ?? '').toString();
      _staffName = (staffRecord['name'] ?? session.displayName ?? '').toString();
      _isLoggedIn = true;
      _authError = null;
      try {
        await syncWorksiteOpsFromBackend();
      } catch (_) {}
      startRealtimeAdminStreams();
      notifyListeners();
      return true;
    } catch (_) {
      try {
        await _backendGateway.signOut();
      } catch (_) {}
      _isLoggedIn = false;
      _staffUid = null;
      _staffEmail = null;
      _staffName = null;
      notifyListeners();
      return false;
    }
  }

  /// Dev-mock-only login shortcut. Strictly disabled unless [isDevMockMode] is true.
  bool login(String email, String password) {
    if (!isDevMockMode) {
      _isLoggedIn = false;
      _authError =
          'Dev mock login is disabled outside development USE_DEV_MOCKS mode.';
      notifyListeners();
      return false;
    }
    final trimmed = email.trim();
    if (trimmed.isEmpty || password.trim().length < 6) {
      _authError = 'أدخل بريداً إلكترونياً وكلمة مرور (6+ أحرف) لوضع التطوير';
      notifyListeners();
      return false;
    }
    _isLoggedIn = true;
    _staffUid = 'dev_mock_staff';
    _staffEmail = trimmed;
    _staffName = 'Dev Mock Staff';
    _authError = null;
    _recordAudit(
      action: 'admin_login_dev_mock',
      target: 'admin_staff/$trimmed',
      beforeAfter: 'unauthenticated ← ${serverRoleName(_activeRole)}',
    );
    notifyListeners();
    return true;
  }

  Future<void> logout() async {
    final wasLoggedIn = _isLoggedIn;
    final uid = _staffUid;
    final role = _activeRole;
    final actorLabel = _currentActorLabel();
    final nowIso = DateTime.now().toUtc().toIso8601String();

    Map<String, dynamic>? logoutAuditPayload;
    if (wasLoggedIn) {
      final entry = AdminAuditLogEntry(
        time: 'الآن',
        actor: actorLabel,
        action: 'admin_logout',
        target: 'admin_staff/${uid ?? 'session'}',
        beforeAfter: '${serverRoleName(role)} ← logged_out',
      );
      _auditLogs.insert(0, entry);
      logoutAuditPayload = {
        'id': 'aud_${DateTime.now().toUtc().microsecondsSinceEpoch}',
        'adminUid': uid ?? 'session',
        'adminRole': serverRoleName(role),
        'actor': actorLabel,
        'action': 'admin_logout',
        'targetCollection': FirestoreCollections.adminStaff,
        'targetEntityId': uid ?? 'session',
        'target': entry.target,
        'previousState': {
          'isLoggedIn': true,
          'role': serverRoleName(role),
        },
        'newState': const {'isLoggedIn': false},
        'beforeAfter': entry.beforeAfter,
        'reason': null,
        'createdAt': nowIso,
      };
    }

    stopRealtimeAdminStreams();

    _firestoreAdminNotifications.clear();
    _persistedReadNotificationKeys.clear();
    _persistedDismissedNotificationKeys.clear();
    _isNotificationsLoading = false;
    _notificationsError = null;

    _isLoggedIn = false;
    _staffUid = null;
    _staffEmail = null;
    _staffName = null;
    _authError = null;
    notifyListeners();

    if (logoutAuditPayload != null) {
      try {
        await _backendGateway.writeAuditLog(logoutAuditPayload);
      } catch (_) {
        // Best-effort audit persistence during sign-out.
      }
      try {
        await _backendGateway.signOut();
      } catch (_) {
        // Ignore signOut errors in offline/unit test environments.
      }
    }
  }

  @override
  void dispose() {
    _pulseDebounceTimer?.cancel();
    stopRealtimeAdminStreams();
    stopConsumerConfigStream();
    super.dispose();
  }

  void setPeriod(String period) {
    _currentPeriod = period;
    notifyListeners();
  }

  void setActiveRole(AdminRole role) {
    if (!canSwitchRoleLocally) {
      return;
    }
    _activeRole = role;
    notifyListeners();
  }

  void toggleDarkMode() {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
  }

  void setDarkMode(bool value) {
    _isDarkMode = value;
    notifyListeners();
  }

  void toggleSidebarCollapsed() {
    _isSidebarCollapsed = !_isSidebarCollapsed;
    notifyListeners();
  }

  void setEnvironment(String env) {
    final prev = _activeEnvironment;
    _activeEnvironment = env;
    _recordAudit(
      action: 'تبديل بيئة التشغيل',
      target: 'env',
      beforeAfter: '$prev ← $env',
    );
    notifyListeners();
  }

  void selectCorridor(String corridorId) {
    _selectedCorridorId = corridorId;
    notifyListeners();
  }

  /// Canonical 14-module RBAC matrix (indices 0..13) shared across sidebar,
  /// route guards, and the Admin Staff permissions matrix.
  static bool roleHasMenuAccess(AdminRole role, int index) {
    if (index < 0 || index > 13) return false;
    // Preserve exact compatibility for indices 0..7 in admin_web_test.dart:
    // 0: Dashboard, 1: Drivers, 2: Users, 3: Rides/Parcels, 4: Disputes,
    // 5: Settings, 6: Staff, 7: Audit Log, 8: Services, 9: Corridors,
    // 10: Escrow, 11: DevOps, 12: Investor Inquiries, 13: Worksite Supply Ops
    switch (role) {
      case AdminRole.superAdmin:
        return true;
      case AdminRole.reviewAdmin:
        return index == 0 || index == 1 || index == 13;
      case AdminRole.supportAdmin:
        return index == 0 ||
            index == 2 ||
            index == 3 ||
            index == 4 ||
            index == 12 ||
            index == 13;
      case AdminRole.financeAdmin:
        return index == 0 ||
            index == 3 ||
            index == 7 ||
            index == 8 ||
            index == 10 ||
            index == 13;
      case AdminRole.devopsAdmin:
        return index == 0 ||
            index == 5 ||
            index == 7 ||
            index == 8 ||
            index == 9 ||
            index == 11;
    }
  }

  bool canAccessMenu(int index) => roleHasMenuAccess(_activeRole, index);

  bool get _isLiveProductionMetrics =>
      AppEnvironment.isFirebaseRuntimeActive &&
      !isDevMockMode &&
      !_isTestingFixture;

  bool get isMaintenanceMode =>
      _maintenanceModeFromConfig ||
      _featureFlags.any((f) => f.key == 'maintenance_mode' && f.isEnabled);

  /// Localized period label so English Admin mode never leaks Arabic period text.
  String periodLabelFor(bool isAr) {
    if (_currentPeriod == 'اليوم' || _currentPeriod == 'Today') {
      return isAr ? 'اليوم' : 'Today';
    }
    if (_currentPeriod.contains('30')) {
      return isAr ? '30 يوم' : '30 Days';
    }
    return isAr ? '7 أيام' : '7 Days';
  }

  List<T> _filterBySelectedPeriod<T>(
    List<T> items,
    DateTime? Function(T item) dateSelector,
  ) {
    if (!_isLiveProductionMetrics) return items;
    final now = DateTime.now().toUtc();
    final Duration window;
    if (_currentPeriod == 'اليوم' || _currentPeriod == 'Today') {
      window = const Duration(hours: 24);
    } else if (_currentPeriod.contains('30')) {
      window = const Duration(days: 30);
    } else {
      window = const Duration(days: 7);
    }
    final cutoff = now.subtract(window);
    return items.where((item) {
      final dt = dateSelector(item);
      if (dt == null) return true;
      return !dt.toUtc().isBefore(cutoff);
    }).toList();
  }

  // Dynamic KPI Stats by Period (Preserve exact numbers verified in tests;
  // derive live counts from synced Firestore data in live Firebase mode).
  int get kpiNewUsers {
    if (_isLiveProductionMetrics) {
      return _filterBySelectedPeriod(
        _users,
        (u) => _userCreatedAtById[u.id],
      ).length;
    }
    if (_currentPeriod == 'اليوم' || _currentPeriod == 'Today') return 18;
    if (_currentPeriod.contains('30')) return 540;
    return 128;
  }

  String kpiNewUsersSubtextFor(bool isAr) {
    if (_isLiveProductionMetrics) {
      final verified = _users
          .where((u) =>
              u.qidStatus == 'هوية وطنية موثقة' ||
              (_userMetaById[u.id]?['isVerified'] == true))
          .length;
      return isAr ? '$verified موثّق بالهوية الوطنية' : '$verified National ID verified';
    }
    if (_currentPeriod == 'اليوم' || _currentPeriod == 'Today') {
      return isAr ? '+4 عن الأمس' : '+4 vs yesterday';
    }
    if (_currentPeriod.contains('30')) {
      return isAr ? '+28% عن الشهر السابق' : '+28% vs last month';
    }
    return isAr ? '+12% عن الفترة السابقة' : '+12% vs prior period';
  }

  String get kpiNewUsersSubtext => kpiNewUsersSubtextFor(true);

  int get kpiPublishedRides {
    if (_isLiveProductionMetrics) {
      return _filterBySelectedPeriod(
        _rides,
        (r) => _rideCreatedAtById[r.id],
      ).length;
    }
    if (_currentPeriod == 'اليوم' || _currentPeriod == 'Today') return 45;
    if (_currentPeriod.contains('30')) return 1420;
    return 342;
  }

  String kpiPublishedRidesSubtextFor(bool isAr) {
    if (_isLiveProductionMetrics) {
      final activeCount = _rides
          .where((r) => r.status == 'منشورة' || r.status == 'جارية')
          .length;
      return isAr ? '$activeCount رحلة نشطة' : '$activeCount active rides';
    }
    if (_currentPeriod == 'اليوم' || _currentPeriod == 'Today') {
      return isAr ? '+15% اليوم' : '+15% today';
    }
    if (_currentPeriod.contains('30')) {
      return isAr ? '+18% شهرياً' : '+18% monthly';
    }
    return '+8%';
  }

  String get kpiPublishedRidesSubtext => kpiPublishedRidesSubtextFor(true);

  int get kpiConfirmedBookings {
    if (_isLiveProductionMetrics) {
      return _filterBySelectedPeriod(
        _bookings,
        (b) => _bookingCreatedAtById[b.id],
      ).where((b) => b.status == 'مؤكد' || b.status == 'مكتمل').length;
    }
    if (_currentPeriod == 'اليوم' || _currentPeriod == 'Today') return 32;
    if (_currentPeriod.contains('30')) return 890;
    return 215;
  }

  String kpiConversionRateFor(bool isAr) {
    if (_isLiveProductionMetrics) {
      final periodBookings = _filterBySelectedPeriod(
        _bookings,
        (b) => _bookingCreatedAtById[b.id],
      );
      if (periodBookings.isEmpty) {
        return isAr ? 'نسبة التحويل 0%' : 'Conversion 0%';
      }
      final pct =
          ((kpiConfirmedBookings / periodBookings.length) * 100).round();
      return isAr ? 'نسبة التحويل $pct%' : 'Conversion $pct%';
    }
    if (_currentPeriod == 'اليوم' || _currentPeriod == 'Today') {
      return isAr ? 'نسبة التحويل 44%' : 'Conversion 44%';
    }
    if (_currentPeriod.contains('30')) {
      return isAr ? 'نسبة التحويل 39%' : 'Conversion 39%';
    }
    return isAr ? 'نسبة التحويل 41%' : 'Conversion 41%';
  }

  String get kpiConversionRate => kpiConversionRateFor(true);

  int get kpiDeliveredParcels {
    if (_isLiveProductionMetrics) {
      return _filterBySelectedPeriod(
        _parcels,
        (p) => _parcelCreatedAtById[p.id],
      ).where((p) => p.status == 'تم التسليم').length;
    }
    if (_currentPeriod == 'اليوم' || _currentPeriod == 'Today') return 14;
    if (_currentPeriod.contains('30')) return 340;
    return 87;
  }

  String kpiParcelSuccessRateFor(bool isAr) {
    if (_isLiveProductionMetrics) {
      final periodParcels = _filterBySelectedPeriod(
        _parcels,
        (p) => _parcelCreatedAtById[p.id],
      );
      if (periodParcels.isEmpty) {
        return isAr ? 'نجاح 0%' : 'Success 0%';
      }
      final pct =
          ((kpiDeliveredParcels / periodParcels.length) * 100).round();
      return isAr ? 'نجاح $pct%' : 'Success $pct%';
    }
    if (_currentPeriod == 'اليوم' || _currentPeriod == 'Today') {
      return isAr ? 'نجاح 98%' : 'Success 98%';
    }
    if (_currentPeriod.contains('30')) {
      return isAr ? 'نجاح 94%' : 'Success 94%';
    }
    return isAr ? 'نجاح 95%' : 'Success 95%';
  }

  String get kpiParcelSuccessRate => kpiParcelSuccessRateFor(true);

  List<double> get weeklyPrimaryVolumeSeries {
    if (!_isLiveProductionMetrics) {
      return const [1850, 2240, 2680, 2510, 3190, 3840, 4420];
    }
    final series = List<double>.filled(7, 0.0);
    final nowLocal = DateTime.now();
    final todayStart = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);

    int bucketFor(DateTime? dt) {
      if (dt == null) return 6;
      final local = dt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      final diff = todayStart.difference(day).inDays;
      if (diff < 0 || diff > 6) return -1;
      return 6 - diff;
    }

    for (final r in _worksiteRequests) {
      final idx = bucketFor(r.createdAt);
      if (idx >= 0) {
        series[idx] += r.effectiveTotalMinor.minorUnits / 100.0;
      }
    }
    for (final b in _bookings) {
      final idx = bucketFor(_bookingCreatedAtById[b.id]);
      if (idx >= 0) {
        series[idx] += b.fare;
      }
    }
    for (final p in _parcels) {
      final idx = bucketFor(_parcelCreatedAtById[p.id]);
      if (idx >= 0) {
        series[idx] += p.fee;
      }
    }
    return series;
  }

  List<double> get weeklySecondaryVolumeSeries {
    if (!_isLiveProductionMetrics) {
      return const [1200, 1480, 1790, 1720, 2140, 2610, 3050];
    }
    final series = List<double>.filled(7, 0.0);
    final nowLocal = DateTime.now();
    final todayStart = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);

    int bucketFor(DateTime? dt) {
      if (dt == null) return 6;
      final local = dt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      final diff = todayStart.difference(day).inDays;
      if (diff < 0 || diff > 6) return -1;
      return 6 - diff;
    }

    for (final r in _worksiteRequests) {
      if (r.status == WorkRequestStatus.completed ||
          r.paymentSettlementStatus == PaymentSettlementStatus.verifiedSettled) {
        final idx = bucketFor(r.updatedAt);
        if (idx >= 0) {
          series[idx] += r.effectiveTotalMinor.minorUnits / 100.0;
        }
      }
    }
    for (final b in _bookings) {
      if (b.status == 'مؤكد' || b.status == 'مكتمل') {
        final idx = bucketFor(_bookingCreatedAtById[b.id]);
        if (idx >= 0) {
          series[idx] += b.fare;
        }
      }
    }
    for (final p in _parcels) {
      if (p.status == 'تم التسليم') {
        final idx = bucketFor(_parcelCreatedAtById[p.id]);
        if (idx >= 0) {
          series[idx] += p.fee;
        }
      }
    }
    return series;
  }

  List<String> weeklyChartLabels(bool isAr) {
    if (!_isLiveProductionMetrics) {
      return isAr
          ? const ['السبت', 'الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'اليوم']
          : const ['Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Today'];
    }
    const arDays = [
      'الإثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    const enDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final now = DateTime.now();
    return List<String>.generate(7, (i) {
      if (i == 6) return isAr ? 'اليوم' : 'Today';
      final day = now.subtract(Duration(days: 6 - i));
      final wd = (day.weekday - 1).clamp(0, 6);
      return isAr ? arDays[wd] : enDays[wd];
    });
  }

  // Financial & Escrow Live KPIs
  double get kpiActiveEscrowHoldQar {
    return _escrowItems
        .where((e) =>
            e.status == 'held' ||
            e.status == 'receipt_pending' ||
            e.status == 'in_transit' ||
            e.status == 'frozen')
        .fold(0.0, (acc, e) => acc + e.totalProtectedQar);
  }

  double get kpiReleasedTodayQar {
    return _escrowItems
        .where((e) => e.status == 'released')
        .fold(0.0, (acc, e) => acc + e.totalProtectedQar);
  }

  double get kpiFrozenEscrowQar {
    return _escrowItems
        .where((e) => e.status == 'frozen')
        .fold(0.0, (acc, e) => acc + e.totalProtectedQar);
  }

  double get kpiNetPlatformCommissionQar {
    return _escrowItems.fold(0.0, (acc, e) => acc + e.platformCommissionQar);
  }

  // Driver Verifications
  final List<AdminDriverVerificationRequest> _driverRequests = [
    AdminDriverVerificationRequest(
      id: 'req_1',
      driverName: 'مريم العطية',
      governorate: 'منطقة الرياض',
      submittedAt: 'أمس 3:10 م',
      durationText: '27 ساعة',
      carModel: 'لكزس RX · أسود',
      carPlate: 'أ ب ج 4829',
      licenseExpiryDate: '15 يوليو 2027',
      qidMasked: '291•••••408',
      status: 'قيد المراجعة',
    ),
    AdminDriverVerificationRequest(
      id: 'req_2',
      driverName: 'حمد الكواري',
      governorate: 'منطقة المدينة المنورة',
      submittedAt: 'اليوم 9:40 ص',
      durationText: '4 ساعات',
      carModel: 'تويوتا كامري · أبيض لؤلؤي',
      carPlate: 'السعودية 615304',
      licenseExpiryDate: '12 مارس 2028',
      qidMasked: '288•••••119',
      status: 'قيد المراجعة',
    ),
    AdminDriverVerificationRequest(
      id: 'req_3',
      driverName: 'جاسم المري',
      governorate: 'المنطقة الشرقية',
      submittedAt: 'اليوم 11:05 ص',
      durationText: '3 ساعات',
      carModel: 'نيسان باترول · رمادي',
      carPlate: 'ك ل م 2098',
      licenseExpiryDate: '20 نوفمبر 2027',
      qidMasked: '293•••••772',
      status: 'قيد المراجعة',
    ),
    AdminDriverVerificationRequest(
      id: 'req_4',
      driverName: 'راشد النعيمي',
      governorate: 'منطقة مكة المكرمة',
      submittedAt: '3 نوفمبر 2:00 م',
      durationText: 'معتمد',
      carModel: 'تويوتا لاندكروزر · فضي',
      carPlate: 'السعودية 774120',
      licenseExpiryDate: '10 أغسطس 2027',
      qidMasked: '285•••••304',
      status: 'مقبولة',
    ),
    AdminDriverVerificationRequest(
      id: 'req_5',
      driverName: 'فيصل الدوسري',
      governorate: 'منطقة عسير',
      submittedAt: '2 نوفمبر 5:15 م',
      durationText: 'مرفوض',
      carModel: 'ميتسوبيشي أوتلاندر · أزرق',
      carPlate: 'السعودية 339105',
      licenseExpiryDate: '5 يناير 2026',
      qidMasked: '297•••••615',
      status: 'مرفوضة',
      rejectionReason: 'صورة غير واضحة',
      rejectionNote: 'صورة رخصة القيادة السعودية غير واضحة، يرجى إعادة التصوير في إضاءة جيدة.',
    ),
  ];

  List<AdminDriverVerificationRequest> get driverRequests => _driverRequests;

  void acceptDriver(String reqId) {
    final req = _driverRequests.firstWhere((r) => r.id == reqId);
    req.status = 'مقبولة';
    _recordAudit(
      action: 'قبول سائق',
      target: 'سائق: ${req.driverName}',
      beforeAfter: 'قيد المراجعة ← مقبولة',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(_persistDriverVerificationDecision(req: req, approved: true));
    }
    notifyListeners();
  }

  void rejectDriver(String reqId, String reason, String note) {
    final req = _driverRequests.firstWhere((r) => r.id == reqId);
    req.status = 'مرفوضة';
    req.rejectionReason = reason;
    req.rejectionNote = note;
    _recordAudit(
      action: 'رفض توثيق سائق',
      target: 'سائق: ${req.driverName}',
      beforeAfter: 'قيد المراجعة ← مرفوضة ($reason)',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(
        _persistDriverVerificationDecision(
          req: req,
          approved: false,
          reason: reason,
          note: note,
        ),
      );
    }
    notifyListeners();
  }

  // Users List
  final List<AdminUserItem> _users = [
    AdminUserItem(
      id: 'user_1',
      fullName: 'عبدالرحمن المهنا',
      maskedPhone: '5512 ****',
      rawPhone: '55123456',
      role: 'راكب وسائق',
      status: 'نشط',
      registeredDate: '1 نوفمبر',
      rideCount: 12,
      strikesCount: 0,
      walletBalanceQar: 640.0,
      qidStatus: 'هوية وطنية موثقة',
      email: 'abdulrahman.almuhanna@mashwar.sa',
      city: 'الرياض',
      lastActiveAt: 'اليوم 10:15 ص',
      parcelsCount: 5,
      workRequestsCount: 2,
      boardAdsCount: 3,
    ),
    AdminUserItem(
      id: 'user_2',
      fullName: 'نورة السليطي',
      maskedPhone: '3345 ****',
      rawPhone: '33456789',
      role: 'راكب',
      status: 'نشط',
      registeredDate: '28 أكتوبر',
      rideCount: 6,
      strikesCount: 0,
      walletBalanceQar: 290.0,
      qidStatus: 'هوية وطنية موثقة',
      email: 'noura.alsulaiti@mashwar.sa',
      city: 'جدة',
      lastActiveAt: 'اليوم 09:40 ص',
      parcelsCount: 2,
      workRequestsCount: 0,
      boardAdsCount: 1,
    ),
    AdminUserItem(
      id: 'user_3',
      fullName: 'طلال المناعي',
      maskedPhone: '6678 ****',
      rawPhone: '66789012',
      role: 'راكب',
      status: 'موقوف',
      registeredDate: '20 أكتوبر',
      rideCount: 4,
      strikesCount: 3,
      currentStrikeReason: '3 بلاغات من مستخدمين مختلفين',
      internalNotes: 'تمت مراجعة البلاغات، بانتظار القرار الإداري النهائي.',
      walletBalanceQar: 115.0,
      qidStatus: 'قيد المراجعة',
      email: 'talal.almannai@mashwar.sa',
      city: 'الدمام',
      lastActiveAt: 'أمس 06:20 م',
      capabilities: const {
        'book_rides': true,
        'publish_rides': false,
        'send_parcels': true,
        'request_supply': false,
        'post_ads': false,
        'voice_calls': true,
      },
      parcelsCount: 1,
      workRequestsCount: 0,
      boardAdsCount: 0,
    ),
    AdminUserItem(
      id: 'user_4',
      fullName: 'م. فهد المري',
      maskedPhone: '5590 ****',
      rawPhone: '55901122',
      role: 'راكب وسائق',
      status: 'نشط',
      registeredDate: '15 أكتوبر',
      rideCount: 16,
      strikesCount: 0,
      walletBalanceQar: 1420.0,
      qidStatus: 'هوية وطنية + حساب أعمال',
      email: 'fahad.almarri@mashwar.sa',
      city: 'الخبر',
      lastActiveAt: 'اليوم 11:05 ص',
      parcelsCount: 9,
      workRequestsCount: 7,
      boardAdsCount: 4,
    ),
  ];

  List<AdminUserItem> get users => _users;

  void suspendUser(String userId, String reason) {
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx == -1) return;
    final user = _users[idx];
    final prev = user.status;
    user.status = 'موقوف';
    _recordAudit(
      action: 'إيقاف مستخدم مؤقتاً',
      target: 'مستخدم: ${user.fullName}',
      beforeAfter: '$prev ← موقوف ($reason)',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(
        _persistUserAccountStatus(
          userId: userId,
          targetStatus: 'suspended',
          reason: reason,
        ),
      );
    }
    notifyListeners();
  }

  void banUser(String userId, String reason) {
    final user = _users.firstWhere((u) => u.id == userId);
    final prev = user.status;
    user.status = 'محظور';
    user.qidStatus = 'غير موثق';
    user.role = 'راكب';
    _recordAudit(
      action: 'حظر مستخدم نهائياً',
      target: 'مستخدم: ${user.fullName}',
      beforeAfter: '$prev ← محظور ($reason)',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(
        _persistUserAccountStatus(
          userId: userId,
          targetStatus: 'banned',
          reason: reason,
        ),
      );
    }
    notifyListeners();
  }

  void unbanUser(String userId) {
    final user = _users.firstWhere((u) => u.id == userId);
    final prev = user.status;
    user.status = 'نشط';
    _recordAudit(
      action: 'رفع الإيقاف / فك الحظر',
      target: 'مستخدم: ${user.fullName}',
      beforeAfter: '$prev ← نشط',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(
        _persistUserAccountStatus(
          userId: userId,
          targetStatus: 'active',
        ),
      );
    }
    notifyListeners();
  }

  /// Batch-synchronizes `isVerified` across a user's active `rides` and
  /// `board_ads`, and optionally suspends `provider_profiles/{uid}` on
  /// revocation so revoked users cannot submit worksite offers (`QA-INT-05`).
  Future<void> _syncUserVerificationAcrossListings(
    String uid, {
    required bool isVerified,
    bool suspendProviderProfile = false,
  }) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty || Firebase.apps.isEmpty) return;
    try {
      final db = FirebaseFirestore.instance;
      final refsToUpdate = <DocumentReference<Map<String, dynamic>>>[];

      try {
        final ridesSnap = await db
            .collection(FirestoreCollections.rides)
            .where('driverId', isEqualTo: cleanUid)
            .where('status', isEqualTo: 'active')
            .get();
        for (final doc in ridesSnap.docs) {
          refsToUpdate.add(doc.reference);
        }
      } catch (_) {
        final fallbackRides = await db
            .collection(FirestoreCollections.rides)
            .where('driverId', isEqualTo: cleanUid)
            .get();
        for (final doc in fallbackRides.docs) {
          if ((doc.data()['status']?.toString() ?? '') == 'active') {
            refsToUpdate.add(doc.reference);
          }
        }
      }

      try {
        final adsSnap = await db
            .collection(FirestoreCollections.boardAds)
            .where('authorId', isEqualTo: cleanUid)
            .where('status', isEqualTo: 'active')
            .get();
        for (final doc in adsSnap.docs) {
          refsToUpdate.add(doc.reference);
        }
      } catch (_) {
        final fallbackAds = await db
            .collection(FirestoreCollections.boardAds)
            .where('authorId', isEqualTo: cleanUid)
            .get();
        for (final doc in fallbackAds.docs) {
          if ((doc.data()['status']?.toString() ?? '') == 'active') {
            refsToUpdate.add(doc.reference);
          }
        }
      }

      DocumentReference<Map<String, dynamic>>? providerProfileRef;
      if (suspendProviderProfile) {
        final candidateRef = db.collection('provider_profiles').doc(cleanUid);
        final profileSnap = await candidateRef.get();
        if (profileSnap.exists) {
          providerProfileRef = candidateRef;
        }
      }

      if (refsToUpdate.isEmpty && providerProfileRef == null) return;

      const chunkSize = 400;
      for (var i = 0; i < refsToUpdate.length; i += chunkSize) {
        final chunk = refsToUpdate.skip(i).take(chunkSize).toList();
        final batch = db.batch();
        for (final ref in chunk) {
          batch.update(ref, {
            'isVerified': isVerified,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        if (providerProfileRef != null && i + chunkSize >= refsToUpdate.length) {
          batch.update(providerProfileRef, {
            'approvalStatus': 'suspended',
            'updatedAt': FieldValue.serverTimestamp(),
          });
          providerProfileRef = null;
        }
        await batch.commit();
      }

      if (providerProfileRef != null) {
        final batch = db.batch();
        batch.update(providerProfileRef, {
          'approvalStatus': 'suspended',
          'updatedAt': FieldValue.serverTimestamp(),
        });
        await batch.commit();
      }
    } catch (e) {
      debugPrint(
        '[AdminProvider] _syncUserVerificationAcrossListings($cleanUid) warning: $e',
      );
    }
  }

  /// Directly marks a user as QID-verified (`isVerified: true`,
  /// `idVerificationStatus: 'verified'`), clears any rejection reason,
  /// notifies the user bilingually, and records an audit log.
  Future<bool> verifyUser(String uid, {String? reason}) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) return false;
    final cleanReason = _clampText(reason ?? '', 500);
    final idx = _users.indexWhere((u) => u.id == cleanUid);
    final userName = idx != -1 ? _users[idx].fullName : cleanUid;
    final prevQid = idx != -1 ? _users[idx].qidStatus : 'غير موثق';
    final prevRole = idx != -1 ? _users[idx].role : 'راكب';

    if (idx != -1) {
      _users[idx].qidStatus = 'هوية وطنية موثقة';
      _users[idx].role = 'راكب وسائق';
      notifyListeners();
    }

    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.users)
            .doc(cleanUid)
            .update({
          'isVerified': true,
          'idVerificationStatus': 'verified',
          'idRejectionReason': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        await _syncUserVerificationAcrossListings(
          cleanUid,
          isVerified: true,
        );

        await FirebaseNotificationWriter.send(
          recipientId: cleanUid,
          senderId: _resolveAuditUid(),
          senderName: _staffName ?? 'RAFEEQAK Trust & Safety',
          type: 'admin_verification_approved',
          category: 'verification',
          title: 'تم توثيق حسابك بنجاح في رفيقك!',
          titleAr: 'تم توثيق حسابك بنجاح في رفيقك!',
          titleEn: 'Your RAFEEQAK account is now verified!',
          body: cleanReason.isNotEmpty
              ? 'تم اعتماد توثيق هويتك الوطنية ($cleanReason).'
              : 'حسابك موثّق الآن بالهوية الوطنية / الإقامة ويمكنك استخدام جميع الخدمات.',
          bodyAr: cleanReason.isNotEmpty
              ? 'تم اعتماد توثيق هويتك الوطنية ($cleanReason).'
              : 'حسابك موثّق الآن بالهوية الوطنية / الإقامة ويمكنك استخدام جميع الخدمات.',
          bodyEn: cleanReason.isNotEmpty
              ? 'Your National ID / Iqama verification has been approved ($cleanReason).'
              : 'Your account is now National ID / Iqama verified with full platform access.',
          targetRoute: '/account',
        );
      } catch (e) {
        if (idx != -1) {
          _users[idx].qidStatus = prevQid;
          _users[idx].role = prevRole;
        }
        _lastError = 'verifyUser($cleanUid): $e';
        notifyListeners();
        return false;
      }
    }

    _recordAudit(
      action: 'توثيق مستخدم إدارياً',
      target: 'مستخدم: $userName',
      beforeAfter:
          '$prevQid ← هوية وطنية موثقة${cleanReason.isNotEmpty ? ' ($cleanReason)' : ''}',
    );
    notifyListeners();
    return true;
  }

  /// Revokes a user's QID verification (`isVerified: false`,
  /// `idVerificationStatus: 'unverified'`), notifies the user bilingually,
  /// and records an audit log.
  Future<bool> revokeUserVerification(String uid, {String? reason}) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) return false;
    final cleanReason = _clampText(reason ?? '', 500);
    final idx = _users.indexWhere((u) => u.id == cleanUid);
    final userName = idx != -1 ? _users[idx].fullName : cleanUid;
    final prevQid = idx != -1 ? _users[idx].qidStatus : 'هوية وطنية موثقة';
    final prevRole = idx != -1 ? _users[idx].role : 'راكب وسائق';

    if (idx != -1) {
      _users[idx].qidStatus = 'غير موثق';
      _users[idx].role = 'راكب';
      notifyListeners();
    }

    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.users)
            .doc(cleanUid)
            .update({
          'isVerified': false,
          'idVerificationStatus': 'unverified',
          if (cleanReason.isNotEmpty)
            'idRejectionReason': cleanReason
          else
            'idRejectionReason': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        await _syncUserVerificationAcrossListings(
          cleanUid,
          isVerified: false,
          suspendProviderProfile: true,
        );

        await FirebaseNotificationWriter.send(
          recipientId: cleanUid,
          senderId: _resolveAuditUid(),
          senderName: _staffName ?? 'RAFEEQAK Trust & Safety',
          type: 'admin_verification_revoked',
          category: 'verification',
          title: 'تنبيه: تم إلغاء توثيق الهوية',
          titleAr: 'تنبيه: تم إلغاء توثيق الهوية',
          titleEn: 'Verification Status Revoked',
          body: cleanReason.isNotEmpty
              ? 'تم إلغاء توثيق حسابك. السبب: $cleanReason'
              : 'تم إلغاء توثيق حسابك من قِبل فريق الثقة والأمان. يرجى إعادة التوثيق.',
          bodyAr: cleanReason.isNotEmpty
              ? 'تم إلغاء توثيق حسابك. السبب: $cleanReason'
              : 'تم إلغاء توثيق حسابك من قِبل فريق الثقة والأمان. يرجى إعادة التوثيق.',
          bodyEn: cleanReason.isNotEmpty
              ? 'Your account verification was revoked. Reason: $cleanReason'
              : 'Your account verification was revoked by Trust & Safety. Please re-verify.',
          targetRoute: '/account',
        );
      } catch (e) {
        if (idx != -1) {
          _users[idx].qidStatus = prevQid;
          _users[idx].role = prevRole;
        }
        _lastError = 'revokeUserVerification($cleanUid): $e';
        notifyListeners();
        return false;
      }
    }

    _recordAudit(
      action: 'إلغاء توثيق مستخدم',
      target: 'مستخدم: $userName',
      beforeAfter:
          '$prevQid ← غير موثق${cleanReason.isNotEmpty ? ' ($cleanReason)' : ''}',
    );
    notifyListeners();
    return true;
  }

  /// Writes a strictly schema-validated notification document matching `isValidNotification` in `firestore.rules`.
  Future<void> _writeValidatedAdminNotification({
    required String userId,
    required String senderId,
    required String senderName,
    required String titleAr,
    required String titleEn,
    required String bodyAr,
    required String bodyEn,
    required String type,
    required String category,
    String targetRoute = '/notifications',
    String? conversationId,
  }) async {
    final db = FirebaseFirestore.instance;
    final docRef = db.collection(FirestoreCollections.notifications).doc();
    final resolvedTitleAr = _clampText(
      titleAr.isNotEmpty ? titleAr : titleEn,
      200,
    );
    final resolvedTitleEn = _clampText(
      titleEn.isNotEmpty ? titleEn : titleAr,
      200,
    );
    final resolvedBodyAr = _clampText(
      bodyAr.isNotEmpty ? bodyAr : bodyEn,
      1000,
    );
    final resolvedBodyEn = _clampText(
      bodyEn.isNotEmpty ? bodyEn : bodyAr,
      1000,
    );
    final resolvedSenderId = _clampText(
      senderId.isNotEmpty ? senderId : 'mashwar_admin',
      128,
    );
    final resolvedSenderName = _clampText(
      senderName.isNotEmpty ? senderName : 'إدارة رفيقك',
      120,
    );
    final resolvedType = _clampText(type.isNotEmpty ? type : 'admin_notice', 60);
    final resolvedCategory =
        _clampText(category.isNotEmpty ? category : 'admin', 60);
    final resolvedTargetRoute = _clampText(targetRoute, 500);
    final cleanConversationId =
        conversationId != null ? _clampText(conversationId, 128) : '';

    final payload = <String, dynamic>{
      'id': docRef.id,
      'userId': _clampText(userId, 128),
      'senderId': resolvedSenderId,
      'senderName': resolvedSenderName,
      'title': resolvedTitleAr,
      'titleAr': resolvedTitleAr,
      'titleEn': resolvedTitleEn,
      'body': resolvedBodyAr,
      'bodyAr': resolvedBodyAr,
      'bodyEn': resolvedBodyEn,
      'type': resolvedType,
      'category': resolvedCategory,
      if (resolvedTargetRoute.isNotEmpty) 'targetRoute': resolvedTargetRoute,
      if (cleanConversationId.isNotEmpty) 'conversationId': cleanConversationId,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await docRef.set(payload).timeout(const Duration(seconds: 8));
  }

  /// Sends a direct bilingual admin notification to a specific user and logs an audit entry.
  Future<bool> sendDirectUserNotification({
    required String userId,
    required String titleAr,
    required String titleEn,
    required String bodyAr,
    required String bodyEn,
  }) async {
    final cleanUid = userId.trim();
    final cleanTitleAr = _clampText(titleAr, 200);
    final cleanTitleEn = _clampText(titleEn, 200);
    final cleanBodyAr = _clampText(bodyAr, 1000);
    final cleanBodyEn = _clampText(bodyEn, 1000);
    if (cleanUid.isEmpty ||
        (cleanTitleAr.isEmpty && cleanTitleEn.isEmpty) ||
        (cleanBodyAr.isEmpty && cleanBodyEn.isEmpty)) {
      _lastError = 'sendDirectUserNotification: missing recipient, title, or body.';
      notifyListeners();
      return false;
    }

    final idx = _users.indexWhere((u) => u.id == cleanUid);
    final userName = idx != -1 ? _users[idx].fullName : cleanUid;

    if (Firebase.apps.isNotEmpty) {
      try {
        await _writeValidatedAdminNotification(
          userId: cleanUid,
          senderId: _resolveAuditUid(),
          senderName: _staffName ?? 'RAFEEQAK Ops',
          titleAr: cleanTitleAr,
          titleEn: cleanTitleEn,
          bodyAr: cleanBodyAr,
          bodyEn: cleanBodyEn,
          type: 'admin_direct_notice',
          category: 'admin_direct',
          targetRoute: '/notifications',
        );
        _lastError = null;
      } catch (e) {
        _lastError = 'sendDirectUserNotification($cleanUid): $e';
        notifyListeners();
        return false;
      }
    }

    _recordAudit(
      action: 'إرسال إشعار مباشر لمستخدم',
      target: 'مستخدم: $userName',
      beforeAfter:
          '${cleanTitleAr.isNotEmpty ? cleanTitleAr : cleanTitleEn} — ${cleanBodyAr.isNotEmpty ? cleanBodyAr : cleanBodyEn}',
    );
    notifyListeners();
    return true;
  }

  /// Updates per-user feature capability toggles locally and in Firestore `users/{userId}`.
  Future<bool> updateUserCapabilities(
    String userId,
    Map<String, bool> nextCapabilities,
  ) async {
    final cleanUid = userId.trim();
    if (cleanUid.isEmpty) return false;

    final sanitized = <String, bool>{
      ...AdminUserItem.defaultCapabilities,
      ...nextCapabilities,
    };

    final idx = _users.indexWhere((u) => u.id == cleanUid);
    final userName = idx != -1 ? _users[idx].fullName : cleanUid;
    final prevEnabledCount = idx != -1
        ? _users[idx].capabilities.values.where((v) => v).length
        : 0;

    if (idx != -1) {
      _users[idx].capabilities = Map<String, bool>.from(sanitized);
    }

    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.users)
            .doc(cleanUid)
            .set({
          'capabilities': sanitized,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)).timeout(const Duration(seconds: 8));
      } catch (e) {
        _lastError = 'updateUserCapabilities($cleanUid): $e';
      }
    }

    final nextEnabledCount = sanitized.values.where((v) => v).length;
    _recordAudit(
      action: 'تحديث صلاحيات وقدرات مستخدم',
      target: 'مستخدم: $userName',
      beforeAfter:
          'الصلاحيات المفعّلة: $prevEnabledCount ← $nextEnabledCount/${sanitized.length}',
    );
    notifyListeners();
    return true;
  }

  /// Updates editable user profile metadata from the Admin Panel and persists to Firestore.
  Future<bool> updateUserProfileAdmin({
    required String userId,
    String? fullName,
    String? rawPhone,
    String? email,
    String? city,
    String? role,
    String? internalNotes,
  }) async {
    final cleanUid = userId.trim();
    if (cleanUid.isEmpty) return false;

    final idx = _users.indexWhere((u) => u.id == cleanUid);
    final prevUser = idx != -1 ? _users[idx] : null;
    final changedFields = <String>[];
    final firestorePatch = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
    };

    String? cleanFullName;
    if (fullName != null) {
      cleanFullName = _clampText(fullName, 120);
      if (cleanFullName.isNotEmpty) {
        firestorePatch['fullName'] = cleanFullName;
        changedFields.add('الاسم');
      } else {
        cleanFullName = null;
      }
    }

    String? cleanPhone;
    if (rawPhone != null) {
      cleanPhone = _clampText(rawPhone, 30);
      firestorePatch['phone'] = cleanPhone;
      changedFields.add('الجوال');
    }

    String? cleanEmail;
    if (email != null) {
      cleanEmail = _clampText(email, 160);
      firestorePatch['email'] = cleanEmail;
      changedFields.add('البريد');
    }

    String? cleanCity;
    if (city != null) {
      cleanCity = _clampText(city, 80);
      if (cleanCity.isNotEmpty) {
        firestorePatch['city'] = cleanCity;
        firestorePatch['region'] = cleanCity;
        changedFields.add('المدينة');
      } else {
        cleanCity = null;
      }
    }

    String? cleanRole;
    if (role != null) {
      cleanRole = _clampText(role, 40);
      if (cleanRole.isNotEmpty) {
        firestorePatch['role'] = cleanRole;
        changedFields.add('الدور');
      } else {
        cleanRole = null;
      }
    }

    String? cleanNotes;
    if (internalNotes != null) {
      cleanNotes = _clampText(internalNotes, 1000);
      firestorePatch['internalNotes'] = cleanNotes;
      changedFields.add('ملاحظات داخلية');
    }

    if (idx != -1 && prevUser != null) {
      _users[idx] = prevUser.copyWith(
        fullName: cleanFullName ?? prevUser.fullName,
        rawPhone: cleanPhone ?? prevUser.rawPhone,
        maskedPhone: cleanPhone != null
            ? _maskPhone(cleanPhone)
            : prevUser.maskedPhone,
        email: cleanEmail ?? prevUser.email,
        city: cleanCity ?? prevUser.city,
        role: cleanRole ?? prevUser.role,
        internalNotes: cleanNotes ?? prevUser.internalNotes,
      );
    }

    if (Firebase.apps.isNotEmpty && firestorePatch.length > 1) {
      try {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.users)
            .doc(cleanUid)
            .set(firestorePatch, SetOptions(merge: true))
            .timeout(const Duration(seconds: 8));
      } catch (e) {
        _lastError = 'updateUserProfileAdmin($cleanUid): $e';
      }
    }

    final targetName =
        (idx != -1 ? _users[idx].fullName : null) ?? cleanFullName ?? cleanUid;
    _recordAudit(
      action: 'تحديث بيانات ملف مستخدم',
      target: 'مستخدم: $targetName',
      beforeAfter: changedFields.isEmpty
          ? 'تحديث ملف المستخدم'
          : 'الحقول المعدّلة: ${changedFields.join('، ')}',
    );
    notifyListeners();
    return true;
  }

  /// Sends a live direct admin support message to a user via `conversations/admin_support_$userId`
  /// + its `messages` subcollection (visible live in the consumer app's `الرسائل` tab)
  /// and sends a matching notification document to `notifications`.
  Future<bool> sendDirectMessageToUser({
    required String userId,
    required String messageText,
  }) async {
    final cleanUid = _clampText(userId, 128);
    final cleanText = _clampText(messageText, 2000);
    if (cleanUid.isEmpty || cleanText.isEmpty) {
      _lastError = 'sendDirectMessageToUser: missing recipient or message text.';
      notifyListeners();
      return false;
    }

    final idx = _users.indexWhere((u) => u.id == cleanUid);
    final userName = _clampText(
      idx != -1 ? _users[idx].fullName : cleanUid,
      100,
    );
    final rawAdminUid = _resolveAuditUid();
    final adminParticipantId =
        (rawAdminUid.isEmpty || rawAdminUid == cleanUid)
            ? 'mashwar_admin_support'
            : _clampText(rawAdminUid, 128);
    final threadId = _clampText('admin_support_$cleanUid', 128);
    final previewText = _clampText(cleanText, 500);

    if (Firebase.apps.isNotEmpty) {
      final db = FirebaseFirestore.instance;
      try {
        final sortedParticipants = <String>[adminParticipantId, cleanUid]
          ..sort();
        final convRef =
            db.collection(FirestoreCollections.conversations).doc(threadId);
        final existingSnap =
            await convRef.get().timeout(const Duration(seconds: 6));

        final convPayload = <String, dynamic>{
          'id': threadId,
          'participantIds': sortedParticipants,
          'participantNames': {
            adminParticipantId: 'إدارة رفيقك',
            cleanUid: userName.isNotEmpty ? userName : cleanUid,
          },
          'unreadCounts': {
            adminParticipantId: 0,
            cleanUid: FieldValue.increment(1),
          },
          'contextType': 'admin_support',
          'contextId': cleanUid,
          'tripRoute': 'دعم إدارة رفيقك',
          'lastMessage': previewText,
          'lastMessageTimestamp': FieldValue.serverTimestamp(),
          'lastSenderId': adminParticipantId,
          if (!existingSnap.exists) 'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        };

        await convRef
            .set(convPayload, SetOptions(merge: true))
            .timeout(const Duration(seconds: 8));

        final msgRef = convRef.collection(FirestoreCollections.messages).doc();
        await msgRef.set({
          'id': msgRef.id,
          'conversationId': threadId,
          'senderId': adminParticipantId,
          'senderName': 'إدارة رفيقك',
          'text': cleanText,
          'isRead': false,
          'timestamp': FieldValue.serverTimestamp(),
        }).timeout(const Duration(seconds: 8));

        await _writeValidatedAdminNotification(
          userId: cleanUid,
          senderId: adminParticipantId,
          senderName: 'إدارة رفيقك',
          titleAr: 'رسالة جديدة من إدارة رفيقك',
          titleEn: 'New message from RAFEEQAK Admin',
          bodyAr: previewText,
          bodyEn: previewText,
          type: 'admin_direct_message',
          category: 'messages',
          targetRoute: '/messages',
          conversationId: threadId,
        );
        _lastError = null;
      } catch (e) {
        _lastError = 'sendDirectMessageToUser($cleanUid): $e';
        notifyListeners();
        return false;
      }
    }

    _recordAudit(
      action: 'إرسال رسالة مباشرة لمستخدم',
      target: 'مستخدم: $userName',
      beforeAfter: previewText,
    );
    notifyListeners();
    return true;
  }

  /// Queues an outbound admin email to Firestore `admin_outbound_emails` and logs an audit entry.
  Future<bool> sendDirectEmailToUser({
    required String userId,
    required String toEmail,
    required String subject,
    required String body,
  }) async {
    final cleanUid = userId.trim();
    final cleanEmail = _clampText(toEmail, 160);
    final cleanSubject = _clampText(subject, 200);
    final cleanBody = _clampText(body, 4000);
    if (cleanEmail.isEmpty || cleanSubject.isEmpty || cleanBody.isEmpty) {
      return false;
    }

    final idx = _users.indexWhere((u) => u.id == cleanUid);
    final userName = idx != -1 ? _users[idx].fullName : cleanEmail;

    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('admin_outbound_emails')
            .add({
          'userId': cleanUid,
          'toEmail': cleanEmail,
          'subject': cleanSubject,
          'body': cleanBody,
          'sentBy': _resolveAuditUid(),
          'status': 'queued',
          'createdAt': FieldValue.serverTimestamp(),
        }).timeout(const Duration(seconds: 8));
      } catch (e) {
        _lastError = 'sendDirectEmailToUser($cleanUid): $e';
      }
    }

    _recordAudit(
      action: 'إرسال بريد إلكتروني لمستخدم',
      target: 'مستخدم: $userName ($cleanEmail)',
      beforeAfter: cleanSubject,
    );
    notifyListeners();
    return true;
  }

  /// Sends a bulk broadcast notification to a filtered user audience and returns the recipient count.
  Future<int> sendBulkBroadcastNotification({
    required String audience,
    required String titleAr,
    required String titleEn,
    required String bodyAr,
    required String bodyEn,
  }) async {
    final cleanTitleAr = _clampText(titleAr, 200);
    final cleanTitleEn = _clampText(titleEn, 200);
    final cleanBodyAr = _clampText(bodyAr, 1000);
    final cleanBodyEn = _clampText(bodyEn, 1000);
    if ((cleanTitleAr.isEmpty && cleanTitleEn.isEmpty) ||
        (cleanBodyAr.isEmpty && cleanBodyEn.isEmpty)) {
      return 0;
    }

    final normalizedAudience = audience.trim().toLowerCase();
    final recipients = _users.where((u) {
      switch (normalizedAudience) {
        case 'drivers':
          return u.role.contains('سائق') ||
              u.role.toLowerCase().contains('driver');
        case 'passengers':
          return u.role.contains('راكب') ||
              u.role.toLowerCase().contains('passenger');
        case 'verified':
          return u.qidStatus.contains('موثق') &&
              !u.qidStatus.contains('غير موثق');
        case 'active':
          return u.status == 'نشط' || u.status.toLowerCase() == 'active';
        case 'all':
        default:
          return true;
      }
    }).toList();

    final senderUid = _resolveAuditUid();
    final senderLabel = _staffName ?? 'RAFEEQAK Ops';
    int sentCount = 0;
    int failedCount = 0;
    String? firstFailure;

    for (final user in recipients) {
      if (Firebase.apps.isNotEmpty) {
        try {
          await _writeValidatedAdminNotification(
            userId: user.id,
            senderId: senderUid,
            senderName: senderLabel,
            titleAr: cleanTitleAr,
            titleEn: cleanTitleEn,
            bodyAr: cleanBodyAr,
            bodyEn: cleanBodyEn,
            type: 'admin_broadcast',
            category: 'admin_broadcast',
            targetRoute: '/notifications',
          );
          sentCount++;
        } catch (e) {
          failedCount++;
          firstFailure ??= 'sendBulkBroadcastNotification(${user.id}): $e';
        }
      } else {
        sentCount++;
      }
    }

    if (failedCount > 0) {
      _lastError =
          '$firstFailure (sent: $sentCount/${recipients.length}, failed: $failedCount)';
    } else {
      _lastError = null;
    }

    _recordAudit(
      action: 'إرسال إشعار جماعي ($normalizedAudience)',
      target: 'الجمهور: $normalizedAudience ($sentCount مستلم)',
      beforeAfter:
          '${cleanTitleAr.isNotEmpty ? cleanTitleAr : cleanTitleEn} — ${cleanBodyAr.isNotEmpty ? cleanBodyAr : cleanBodyEn}',
    );
    notifyListeners();
    return sentCount;
  }

  /// Safely refreshes all Admin operational streams and Firestore summaries without hanging.
  Future<void> refreshAll() async {
    if (_isRefreshingAll) return;
    _isRefreshingAll = true;
    _lastError = null;
    notifyListeners();
    try {
      if (!_isRealtimeAdminStreamsActive) {
        startRealtimeAdminStreams();
      }
      await Future.wait<void>([
        syncWorksiteOpsFromFirestore().catchError((Object e) {
          _lastError = 'refreshAll(worksite): $e';
        }),
        syncInquiriesFromFirestore().catchError((Object e) {
          _lastError = 'refreshAll(inquiries): $e';
        }),
      ]).timeout(const Duration(seconds: 20));
    } catch (e) {
      _lastError = 'refreshAll: $e';
    } finally {
      _isRefreshingAll = false;
      notifyListeners();
    }
  }

  void adjustUserWalletBalance(String userId, double deltaQar, String reason) {
    final user = _users.firstWhere((u) => u.id == userId);
    final prev = user.walletBalanceQar;
    final next = (prev + deltaQar).clamp(0.0, 999999.0);
    user.walletBalanceQar = next;
    _recordAudit(
      action: 'تعديل رصيد محفظة',
      target: 'مستخدم: ${user.fullName}',
      beforeAfter: '${prev.toStringAsFixed(0)} ر.س ← ${next.toStringAsFixed(0)} ر.س ($reason)',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(
        _persistWalletAdjustment(
          userId: userId,
          deltaQar: deltaQar,
          nextBalance: next,
          reason: reason,
        ),
      );
    }
    notifyListeners();
  }

  // Rides, Bookings, Parcels, Board Ads & B2B
  final List<AdminRideItem> _rides = [
    AdminRideItem(
      id: '#T-1021',
      driver: 'حمد الكواري',
      route: 'الرياض ← الدمام',
      time: '6 نوفمبر 7:30 ص',
      seats: '2 / 3',
      status: 'منشورة',
      governorate: 'منطقة الرياض',
    ),
    AdminRideItem(
      id: '#T-1020',
      driver: 'جاسم المري',
      route: 'جدة ← مكة المكرمة',
      time: '7 نوفمبر 9:00 ص',
      seats: '0 / 3',
      status: 'مكتملة الحجز',
      governorate: 'المنطقة الشرقية',
    ),
    AdminRideItem(
      id: '#T-1018',
      driver: 'مريم العطية',
      route: 'الرياض ← جدة',
      time: '5 نوفمبر 4:00 م',
      seats: '1 / 4',
      status: 'ملغاة',
      governorate: 'منطقة حائل',
    ),
    AdminRideItem(
      id: '#T-1015',
      driver: 'راشد النعيمي',
      route: 'الصناعية الثانية ← الجبيل',
      time: 'اليوم 6:00 م',
      seats: '3 / 4',
      status: 'جارية',
      governorate: 'منطقة مكة المكرمة',
    ),
  ];

  List<AdminRideItem> get rides => _rides;

  final List<AdminBookingItem> _bookings = [
    AdminBookingItem(
      id: '#B-3012',
      passenger: 'عبدالرحمن المهنا',
      driver: 'حمد الكواري',
      route: 'الرياض ← الدمام',
      time: '6 نوفمبر 7:30 ص',
      seats: 1,
      fare: 35.0,
      status: 'مؤكد',
      governorate: 'منطقة الرياض',
    ),
    AdminBookingItem(
      id: '#B-3011',
      passenger: 'نورة السليطي',
      driver: 'جاسم المري',
      route: 'جدة ← مكة المكرمة',
      time: '7 نوفمبر 9:00 ص',
      seats: 2,
      fare: 50.0,
      status: 'مؤكد',
      governorate: 'المنطقة الشرقية',
    ),
    AdminBookingItem(
      id: '#B-3009',
      passenger: 'طلال المناعي',
      driver: 'مريم العطية',
      route: 'الرياض ← جدة',
      time: '5 نوفمبر 4:00 م',
      seats: 1,
      fare: 45.0,
      status: 'ملغى',
      governorate: 'منطقة حائل',
    ),
  ];

  List<AdminBookingItem> get bookings => _bookings;

  final List<AdminParcelItem> _parcels = [
    AdminParcelItem(
      id: '#P-8419',
      sender: 'طلال المناعي',
      receiver: 'سارة المالك',
      driver: 'حمد الكواري',
      route: 'الرياض ← الدمام',
      item: 'أوراق ومستندات (صغير)',
      fee: 20.0,
      pin: '4821',
      status: 'تم التسليم',
      governorate: 'منطقة الرياض',
    ),
    AdminParcelItem(
      id: '#P-8422',
      sender: 'نورة السليطي',
      receiver: 'شيخة الهاجري',
      driver: 'جاسم المري',
      route: 'جدة ← مكة المكرمة',
      item: 'ملابس وهدايا (متوسط)',
      fee: 25.0,
      pin: '7391',
      status: 'في الطريق',
      governorate: 'المنطقة الشرقية',
    ),
    AdminParcelItem(
      id: '#P-8425',
      sender: 'فيصل الدوسري',
      receiver: 'خالد الكعبي',
      driver: 'راشد النعيمي',
      route: 'الصناعية الثانية ← الجبيل',
      item: 'قطع غيار إلكترونية (كبير)',
      fee: 45.0,
      pin: '1092',
      status: 'متنازع عليه',
      governorate: 'منطقة مكة المكرمة',
    ),
  ];

  List<AdminParcelItem> get parcels => _parcels;

  final List<BoardAdModel> _boardAds = List.from(MockData.initialBoardAds);
  List<BoardAdModel> get boardAds => _boardAds;

  final List<AdminB2BAccountItem> _b2bAccounts = [
    const AdminB2BAccountItem(
      id: 'b2b_1',
      companyAr: 'مؤسسة الخليج للمعدات والسباكة',
      companyEn: 'Gulf MEP & Hardware Co.',
      sectorAr: 'مقاولات وتوريد مواقع',
      sectorEn: 'Construction & MEP Supply',
      municipalityAr: 'الصناعية الثانية ↔ كافد',
      municipalityEn: '2nd Industrial City ↔ KAFD',
      monthlyRuns: 142,
      creditLimitQar: 15000,
      status: 'active',
      contactPhone: '4412 8890',
    ),
    const AdminB2BAccountItem(
      id: 'b2b_2',
      companyAr: 'صيدليات الواحة ومختبرات التشخيص',
      companyEn: 'Al Waha Pharmacies & Labs',
      sectorAr: 'طرود ومستلزمات طبية',
      sectorEn: 'Healthcare Micro-Cargo',
      municipalityAr: 'الرياض ↔ جدة ومكة المكرمة',
      municipalityEn: 'Riyadh ↔ Jeddah & Makkah',
      monthlyRuns: 98,
      creditLimitQar: 8500,
      status: 'active',
      contactPhone: '4490 2211',
    ),
    const AdminB2BAccountItem(
      id: 'b2b_3',
      companyAr: 'مجموعة مكة المكرمة للخدمات التعليمية',
      companyEn: 'Al-Makkah Education Services',
      sectorAr: 'اشتراكات تنقل يومي للكوادر',
      sectorEn: 'Scheduled Daily Staff Commutes',
      municipalityAr: 'مكة المكرمة ↔ كافد',
      municipalityEn: 'Makkah ↔ KAFD',
      monthlyRuns: 64,
      creditLimitQar: 6000,
      status: 'active',
      contactPhone: '4431 7740',
    ),
  ];

  List<AdminB2BAccountItem> get b2bAccounts => _b2bAccounts;

  void manualUpdateRideStatus(String rideId, String newStatus, String reason) {
    final ride = _rides.firstWhere((r) => r.id == rideId);
    final prev = ride.status;
    ride.status = newStatus;
    ride.statusOverrideReason = reason;
    _recordAudit(
      action: 'تعديل حالة رحلة يدوياً',
      target: 'رحلة $rideId',
      beforeAfter: '$prev ← $newStatus (السبب: $reason)',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(
        _persistRideStatusOverride(
          rideId: rideId,
          uiStatus: newStatus,
          reason: reason,
        ),
      );
    }
    notifyListeners();
  }

  void moderateBoardAd(String adId, BoardAdStatus newStatus, String reason) {
    final idx = _boardAds.indexWhere((a) => a.id == adId);
    if (idx == -1) return;
    final ad = _boardAds[idx];
    final prev = ad.status.name;
    _boardAds[idx] = ad.copyWith(status: newStatus);
    _recordAudit(
      action: 'إدارة إعلان باللوحة',
      target: 'إعلان ${ad.id} (${ad.authorName})',
      beforeAfter: '$prev ← ${newStatus.name} ($reason)',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(
        _persistBoardAdModeration(
          ad: ad,
          newStatus: newStatus,
          reason: reason,
        ),
      );
    }
    notifyListeners();
  }

  void moderateParcelStatus(String parcelId, String newStatus, String reason) {
    final idx = _parcels.indexWhere((p) => p.id == parcelId);
    if (idx == -1) return;
    final parcel = _parcels[idx];
    final prev = parcel.status;
    parcel.status = newStatus;
    _recordAudit(
      action: 'تعديل حالة طرد إدارياً',
      target: 'طرد $parcelId',
      beforeAfter: '$prev ← $newStatus ($reason)',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(
        _persistParcelStatusModeration(
          parcelId: parcelId,
          uiStatus: newStatus,
          reason: reason,
        ),
      );
    }
    notifyListeners();
  }

  /// Permanently deletes a ride from Firestore + local cache and writes an audit log.
  Future<bool> deleteRide(String rideId, {String reason = ''}) async {
    final idx = _rides.indexWhere((r) => r.id == rideId);
    final removed = idx != -1 ? _rides[idx] : null;
    if (idx != -1) {
      _rides.removeAt(idx);
      notifyListeners();
    }
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.rides)
            .doc(rideId)
            .delete();
      } catch (e) {
        if (removed != null) {
          _rides.insert(idx.clamp(0, _rides.length), removed);
        }
        _lastError = 'deleteRide($rideId): $e';
        notifyListeners();
        return false;
      }
    }
    _recordAudit(
      action: 'حذف رحلة إدارياً',
      target: 'رحلة $rideId${removed != null ? ' (${removed.route})' : ''}',
      beforeAfter:
          '${removed?.status ?? 'active'} ← deleted${reason.trim().isNotEmpty ? ' (${reason.trim()})' : ''}',
    );
    notifyListeners();
    return true;
  }

  /// Permanently deletes a parcel from Firestore + local cache and writes an audit log.
  Future<bool> deleteParcel(String parcelId, {String reason = ''}) async {
    final idx = _parcels.indexWhere((p) => p.id == parcelId);
    final removed = idx != -1 ? _parcels[idx] : null;
    if (idx != -1) {
      _parcels.removeAt(idx);
      notifyListeners();
    }
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.parcels)
            .doc(parcelId)
            .delete();
      } catch (e) {
        if (removed != null) {
          _parcels.insert(idx.clamp(0, _parcels.length), removed);
        }
        _lastError = 'deleteParcel($parcelId): $e';
        notifyListeners();
        return false;
      }
    }
    _recordAudit(
      action: 'حذف طرد إدارياً',
      target: 'طرد $parcelId${removed != null ? ' (${removed.route})' : ''}',
      beforeAfter:
          '${removed?.status ?? 'pending'} ← deleted${reason.trim().isNotEmpty ? ' (${reason.trim()})' : ''}',
    );
    notifyListeners();
    return true;
  }

  /// Cancels a board ad (`status: 'cancelled'`) in Firestore + local cache and notifies author.
  Future<bool> cancelBoardAd(String adId, {String reason = ''}) async {
    final idx = _boardAds.indexWhere((a) => a.id == adId);
    if (idx == -1) return false;
    final ad = _boardAds[idx];
    final prev = ad.status;
    _boardAds[idx] = ad.copyWith(status: BoardAdStatus.cancelled);
    notifyListeners();
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      try {
        await _persistBoardAdModeration(
          ad: ad,
          newStatus: BoardAdStatus.cancelled,
          reason: reason.trim().isNotEmpty ? reason.trim() : 'Admin moderation',
          rethrowOnError: true,
        );
      } catch (e) {
        _boardAds[idx] = ad.copyWith(status: prev);
        _lastError = 'cancelBoardAd($adId): $e';
        notifyListeners();
        return false;
      }
    }
    _recordAudit(
      action: 'إلغاء إعلان باللوحة',
      target: 'إعلان ${ad.id} (${ad.authorName})',
      beforeAfter:
          '${prev.name} ← cancelled${reason.trim().isNotEmpty ? ' (${reason.trim()})' : ''}',
    );
    notifyListeners();
    return true;
  }

  /// Permanently deletes a board ad from Firestore + local cache and writes an audit log.
  Future<bool> deleteBoardAd(String adId, {String reason = ''}) async {
    final idx = _boardAds.indexWhere((a) => a.id == adId);
    final removed = idx != -1 ? _boardAds[idx] : null;
    if (idx != -1) {
      _boardAds.removeAt(idx);
      notifyListeners();
    }
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.boardAds)
            .doc(adId)
            .delete();
      } catch (e) {
        if (removed != null) {
          _boardAds.insert(idx.clamp(0, _boardAds.length), removed);
        }
        _lastError = 'deleteBoardAd($adId): $e';
        notifyListeners();
        return false;
      }
    }
    _recordAudit(
      action: 'حذف إعلان باللوحة',
      target:
          'إعلان $adId${removed != null ? ' (${removed.authorName})' : ''}',
      beforeAfter:
          '${removed?.status.name ?? 'active'} ← deleted${reason.trim().isNotEmpty ? ' (${reason.trim()})' : ''}',
    );
    notifyListeners();
    return true;
  }

  /// Cancels a booking (`status: 'cancelled'`) in Firestore, notifies passenger & driver,
  /// and writes an audit log.
  Future<bool> cancelBooking(String bookingId, {String reason = ''}) async {
    final idx = _bookings.indexWhere((b) => b.id == bookingId);
    if (idx == -1) return false;
    final booking = _bookings[idx];
    final prev = booking.status;
    booking.status = 'ملغى';
    notifyListeners();

    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.bookings)
            .doc(bookingId)
            .update({
          'status': 'cancelled',
          'updatedAt': FieldValue.serverTimestamp(),
        });
        final meta = _bookingMetaById[bookingId];
        final recipients = <String>{
          if (meta?['passengerId'] != null &&
              meta!['passengerId'].toString().trim().isNotEmpty)
            meta['passengerId'].toString().trim(),
          if (meta?['driverId'] != null &&
              meta!['driverId'].toString().trim().isNotEmpty)
            meta['driverId'].toString().trim(),
        };
        final cleanReason = _clampText(reason, 300);
        for (final uid in recipients) {
          await FirebaseNotificationWriter.send(
            recipientId: uid,
            senderId: _resolveAuditUid(),
            senderName: _staffName ?? 'RAFEEQAK Ops',
            type: 'booking_cancelled_admin',
            category: 'bookings',
            rideId: meta?['rideId']?.toString(),
            title: 'تم إلغاء الحجز إدارياً',
            titleAr: 'تم إلغاء الحجز إدارياً',
            titleEn: 'Booking Cancelled by Admin',
            body: cleanReason.isNotEmpty
                ? 'تم إلغاء الحجز (${booking.route}). السبب: $cleanReason'
                : 'تم إلغاء الحجز (${booking.route}) من قِبل فريق التشغيل.',
            bodyAr: cleanReason.isNotEmpty
                ? 'تم إلغاء الحجز (${booking.route}). السبب: $cleanReason'
                : 'تم إلغاء الحجز (${booking.route}) من قِبل فريق التشغيل.',
            bodyEn: cleanReason.isNotEmpty
                ? 'Booking (${booking.route}) was cancelled. Reason: $cleanReason'
                : 'Booking (${booking.route}) was cancelled by Operations.',
            targetRoute: '/trips',
          );
        }
      } catch (e) {
        booking.status = prev;
        _lastError = 'cancelBooking($bookingId): $e';
        notifyListeners();
        return false;
      }
    }

    _recordAudit(
      action: 'إلغاء حجز إدارياً',
      target: 'حجز $bookingId (${booking.passenger})',
      beforeAfter:
          '$prev ← ملغى${reason.trim().isNotEmpty ? ' (${reason.trim()})' : ''}',
    );
    notifyListeners();
    return true;
  }

  void toggleB2BAccountStatus(String accountId) {
    final idx = _b2bAccounts.indexWhere((a) => a.id == accountId);
    if (idx == -1) return;
    final acc = _b2bAccounts[idx];
    final next = acc.status == 'active' ? 'suspended' : 'active';
    _b2bAccounts[idx] = acc.copyWith(status: next);
    _recordAudit(
      action: 'تحديث حساب أعمال B2B',
      target: acc.companyAr,
      beforeAfter: '${acc.status} ← $next',
    );
    notifyListeners();
  }

  void addB2BAccount(AdminB2BAccountItem item) {
    _b2bAccounts.insert(0, item);
    _recordAudit(
      action: 'تسجيل حساب أعمال B2B',
      target: item.companyAr,
      beforeAfter: 'جديد ← نشط (سقف ${item.creditLimitQar} ر.س)',
    );
    notifyListeners();
  }

  // Disputes & SOS Reports
  final List<AdminDisputeItem> _disputes = [
    AdminDisputeItem(
      id: '#5127',
      type: 'طرد',
      category: 'وصل تالف',
      complainantName: 'طلال المناعي',
      againstName: 'حمد الكواري',
      parcelOrRideDetails: 'أوراق · صغير · 300 ر.س',
      status: 'مفتوح',
      assignedTo: null,
      isSosPriority: true,
      linkedEscrowId: '#SA-8511',
      timeline: [
        '7 نوفمبر 7:35 ص: استلم السائق الطرد (صورة مرفقة)',
        '7 نوفمبر 9:50 ص: تسليم برمز صحيح للمستلم',
        '8 نوفمبر 10:12 ص: المستلم أبلغ عن تلف بالظرف وتعليق التسوية للمراجعة',
      ],
      internalNote: 'الصور تؤكد التلف الجزئي للمستندات، الطلب قيد مراجعة فريق التسوية.',
    ),
    AdminDisputeItem(
      id: '#5126',
      type: 'مستخدم',
      category: 'قيادة متهورة',
      complainantName: 'نورة السليطي',
      againstName: 'جاسم المري',
      parcelOrRideDetails: 'رحلة جدة ← مكة المكرمة',
      status: 'قيد المراجعة',
      assignedTo: 'راشد النعيمي (دعم)',
      isSosPriority: false,
      timeline: [
        '6 نوفمبر 11:30 ص: تقديم البلاغ وتجاوز السرعة',
        '6 نوفمبر 2:00 م: التواصل مع السائق لسماع إفادته',
      ],
    ),
    AdminDisputeItem(
      id: '#5120',
      type: 'رحلة',
      category: 'احتيال',
      complainantName: 'مريم العطية',
      againstName: 'سائق غير مسجل',
      parcelOrRideDetails: 'رحلة الرياض ← الدمام',
      status: 'محلول',
      assignedTo: 'راشد النعيمي (دعم)',
      resolutionDecision: 'تم حظر الحساب وتعويض الراكبة',
      timeline: [
        '1 نوفمبر: تم تقديم الشكوى والتحقق من التحويل البنكي',
        '2 نوفمبر: تم إيقاف الحساب ومعالجة التسوية للراكبة',
      ],
    ),
  ];

  List<AdminDisputeItem> get disputes => _disputes;

  void assignDispute(String disputeId, String staffName) {
    final d = _disputes.firstWhere((item) => item.id == disputeId);
    final prev = d.assignedTo ?? 'غير معيّن';
    d.assignedTo = staffName;
    if (d.status == 'مفتوح') {
      d.status = 'قيد المراجعة';
    }
    d.timeline.add('اليوم: تم إسناد البلاغ إلى $staffName لمباشرة التحقيق');
    _recordAudit(
      action: 'إسناد بلاغ لموظف',
      target: 'بلاغ $disputeId',
      beforeAfter: '$prev ← $staffName',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(
        _persistDisputeUpdate(
          dispute: d,
          statusCode: 'underReview',
          assignedTo: staffName,
          notifyDecision: null,
        ),
      );
    }
    notifyListeners();
  }

  void resolveDispute(String disputeId, String decision, String note) {
    final d = _disputes.firstWhere((item) => item.id == disputeId);
    d.status = 'محلول';
    d.resolutionDecision = decision;
    d.internalNote = note;
    d.timeline.add('الآن: اعتماد القرار الإداري ($decision)');
    _recordAudit(
      action: 'حل نزاع وبلاغ',
      target: 'بلاغ $disputeId',
      beforeAfter: 'مفتوح ← محلول ($decision)',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(
        _persistDisputeUpdate(
          dispute: d,
          statusCode: 'resolved',
          decision: decision,
          note: note,
          notifyDecision: decision,
        ),
      );
    }
    notifyListeners();
  }

  // 6+ Extensible Services Catalog
  late List<AdminServiceDefinition> _servicesCatalog = _buildDefaultServices();

  static List<AdminServiceDefinition> _buildDefaultServices() => [
        const AdminServiceDefinition(
          id: 'svc_store_errand',
          code: 'store_errand',
          nameAr: 'شراء وتوصيل بفاتورة حية',
          nameEn: 'Store Buy & Deliver',
          descriptionAr: 'مشتريات المحلات والطلبات اليومية مع إلزامية رفع الفاتورة وصورة السلعة قبل التحرك.',
          descriptionEn: 'Store purchases with live receipt & photo verification and direct OTP settlement.',
          iconName: 'shopping_bag',
          accentHex: 0xFFB45309,
          isEnabled: true,
          commissionPct: 18.0,
          minFeeQar: 20,
          maxFeeQar: 300,
          maxReceiptCapQar: 1500,
          requiresEscrow: true,
          requiresReceiptPhoto: true,
          requiresFourDigitOtp: true,
          allowsLadiesOnly: true,
          slaMinutes: 90,
          activeOrdersCount: 48,
        ),
        const AdminServiceDefinition(
          id: 'svc_site_supply',
          code: 'site_supply',
          nameAr: 'توريد مواقع ومعدات للمهندسين',
          nameEn: 'Engineer & Site Supply',
          descriptionAr: 'نقل قطع الغيار والأدوات من الصناعية الثانية إلى مواقع كافد والرياض وجدة.',
          descriptionEn: 'Urgent spare parts & tools run from 2nd Industrial City directly to KAFD/Riyadh worksites.',
          iconName: 'engineering',
          accentHex: 0xFF8A1538,
          isEnabled: true,
          commissionPct: 18.0,
          minFeeQar: 35,
          maxFeeQar: 800,
          maxReceiptCapQar: 2500,
          requiresEscrow: true,
          requiresReceiptPhoto: true,
          requiresFourDigitOtp: true,
          allowsLadiesOnly: false,
          slaMinutes: 120,
          activeOrdersCount: 34,
        ),
        const AdminServiceDefinition(
          id: 'svc_doc_parcel',
          code: 'doc_parcel',
          nameAr: 'جلب أوراق وأمانات على الطريق',
          nameEn: 'On-Route Paperwork & Parcels',
          descriptionAr: 'تسليم العقود والأختام والطرود العاجلة مع مسافري نفس الطريق بكود 4 أرقام.',
          descriptionEn: '2-4 hour same-day documents & parcel handover gated by 4-digit OTP.',
          iconName: 'description',
          accentHex: 0xFF0F766E,
          isEnabled: true,
          commissionPct: 18.0,
          minFeeQar: 20,
          maxFeeQar: 250,
          maxReceiptCapQar: 2000,
          requiresEscrow: true,
          requiresReceiptPhoto: false,
          requiresFourDigitOtp: true,
          allowsLadiesOnly: true,
          slaMinutes: 180,
          activeOrdersCount: 62,
        ),
        const AdminServiceDefinition(
          id: 'svc_nursery_commute',
          code: 'nursery_commute',
          nameAr: 'المشاوير العائلية والمناطق البعيدة',
          nameEn: 'Family & Daily Commutes',
          descriptionAr: 'توصيل مجدول وآمن للمشاوير العائلية واليومية والأحياء قليلة المواصلات مع فلتر للنساء.',
          descriptionEn: 'Scheduled neighborhood & family daily commutes with verified drivers & ladies-only filter.',
          iconName: 'family_restroom',
          accentHex: 0xFFBE185D,
          isEnabled: true,
          commissionPct: 11.0,
          minFeeQar: 20,
          maxFeeQar: 400,
          maxReceiptCapQar: 0,
          requiresEscrow: true,
          requiresReceiptPhoto: false,
          requiresFourDigitOtp: true,
          allowsLadiesOnly: true,
          slaMinutes: 30,
          activeOrdersCount: 29,
        ),
        const AdminServiceDefinition(
          id: 'svc_shared_seats',
          code: 'shared_seats',
          nameAr: 'مشاركة مقاعد بين المدن والبلديات',
          nameEn: 'Shared Empty Seats',
          descriptionAr: 'استثمار المقاعد الشاغرة على خطوط الرياض والدمام وجدة والطائف بتسعيرة عادلة.',
          descriptionEn: 'Inter-municipality seat sharing along active Saudi corridors with price guardrails.',
          iconName: 'directions_car',
          accentHex: 0xFF0F2A43,
          isEnabled: true,
          commissionPct: 11.0,
          minFeeQar: 20,
          maxFeeQar: 150,
          maxReceiptCapQar: 0,
          requiresEscrow: true,
          requiresReceiptPhoto: false,
          requiresFourDigitOtp: false,
          allowsLadiesOnly: true,
          slaMinutes: 45,
          activeOrdersCount: 91,
        ),
        const AdminServiceDefinition(
          id: 'svc_commercial_cargo',
          code: 'commercial_cargo',
          nameAr: 'نقل بضائع وشحنات الورش والمتاجر',
          nameEn: 'Commercial Micro-Cargo',
          descriptionAr: 'إمداد سريع للمتاجر والورش والعيادات مع أولوية لأصحاب المركبات الموثقين بالهوية الوطنية.',
          descriptionEn: 'Same-day stock transfers for SMEs, workshops & clinics with National ID priority dispatch.',
          iconName: 'local_shipping',
          accentHex: 0xFF4338CA,
          isEnabled: true,
          commissionPct: 18.0,
          minFeeQar: 40,
          maxFeeQar: 1200,
          maxReceiptCapQar: 3000,
          requiresEscrow: true,
          requiresReceiptPhoto: true,
          requiresFourDigitOtp: true,
          allowsLadiesOnly: false,
          slaMinutes: 150,
          activeOrdersCount: 24,
        ),
      ];

  List<AdminServiceDefinition> get servicesCatalog => _servicesCatalog;

  void toggleServiceEnabled(String serviceId) {
    final idx = _servicesCatalog.indexWhere((s) => s.id == serviceId);
    if (idx == -1) return;
    final prev = _servicesCatalog[idx];
    final nextVal = !prev.isEnabled;
    _servicesCatalog[idx] = prev.copyWith(isEnabled: nextVal);
    _recordAudit(
      action: 'تفعيل/تعطيل خدمة',
      target: prev.nameAr,
      beforeAfter: '${prev.isEnabled ? "مفعلة" : "معطلة"} ← ${nextVal ? "مفعلة" : "معطلة"}',
    );
    _persistSnapshot();
    notifyListeners();
  }

  void updateServiceConfig(AdminServiceDefinition updated) {
    final idx = _servicesCatalog.indexWhere((s) => s.id == updated.id);
    if (idx == -1) return;
    final prev = _servicesCatalog[idx];
    _servicesCatalog[idx] = updated;
    _recordAudit(
      action: 'تحديث قواعد خدمة',
      target: updated.nameAr,
      beforeAfter: 'عمولة ${prev.commissionPct}% ← ${updated.commissionPct}% | صيانة: ${updated.isMaintenance}',
    );
    _persistSnapshot();
    notifyListeners();
  }

  void addServiceDefinition(AdminServiceDefinition newService) {
    _servicesCatalog.add(newService);
    _recordAudit(
      action: 'إضافة خدمة مستقبلية جديدة',
      target: newService.nameAr,
      beforeAfter: 'جديد ← مفعّلة (عمولة ${newService.commissionPct}%)',
    );
    _persistSnapshot();
    notifyListeners();
  }

  // Saudi Corridors & Municipalities Control
  late List<AdminCorridorNode> _corridors = _buildDefaultCorridors();

  static List<AdminCorridorNode> _buildDefaultCorridors() => [
        const AdminCorridorNode(
          id: 'cor_1',
          fromCityAr: 'الرياض',
          fromCityEn: 'Riyadh',
          toCityAr: 'الدمام',
          toCityEn: 'Dammam',
          municipalityAr: 'المنطقة الشرقية',
          municipalityEn: 'Dammam & Al Khobar',
          status: 'peak',
          activeProviders: 34,
          openRequests: 94,
          conversionPct: 48.0,
          avgEtaMin: 38,
          incentiveMultiplier: 1.15,
          dailyGmvQar: 3850,
        ),
        const AdminCorridorNode(
          id: 'cor_2',
          fromCityAr: 'الصناعية الثانية',
          fromCityEn: '2nd Industrial City',
          toCityAr: 'كافد',
          toCityEn: 'KAFD',
          municipalityAr: 'منطقة عسير ومكة المكرمة',
          municipalityEn: 'Abha & Makkah',
          status: 'peak',
          activeProviders: 28,
          openRequests: 79,
          conversionPct: 52.0,
          avgEtaMin: 27,
          incentiveMultiplier: 1.25,
          dailyGmvQar: 4920,
        ),
        const AdminCorridorNode(
          id: 'cor_3',
          fromCityAr: 'الرياض',
          fromCityEn: 'Riyadh',
          toCityAr: 'جدة',
          toCityEn: 'Jeddah',
          municipalityAr: 'المنطقة الشرقية',
          municipalityEn: 'Jeddah Municipality',
          status: 'active',
          activeProviders: 26,
          openRequests: 61,
          conversionPct: 41.0,
          avgEtaMin: 21,
          incentiveMultiplier: 1.0,
          dailyGmvQar: 2640,
        ),
        const AdminCorridorNode(
          id: 'cor_4',
          fromCityAr: 'الرياض',
          fromCityEn: 'Riyadh',
          toCityAr: 'الطائف',
          toCityEn: 'Taif',
          municipalityAr: 'منطقة حائل',
          municipalityEn: 'Taif',
          status: 'active',
          activeProviders: 14,
          openRequests: 38,
          conversionPct: 36.0,
          avgEtaMin: 54,
          incentiveMultiplier: 1.2,
          dailyGmvQar: 1980,
        ),
        const AdminCorridorNode(
          id: 'cor_5',
          fromCityAr: 'الصناعية الثانية',
          fromCityEn: '2nd Industrial City',
          toCityAr: 'الجبيل',
          toCityEn: 'Jubail',
          municipalityAr: 'المنطقة الشرقية - الجبيل',
          municipalityEn: 'Jubail Industrial',
          status: 'active',
          activeProviders: 19,
          openRequests: 44,
          conversionPct: 45.0,
          avgEtaMin: 34,
          incentiveMultiplier: 1.1,
          dailyGmvQar: 3110,
        ),
        const AdminCorridorNode(
          id: 'cor_6',
          fromCityAr: 'مكة المكرمة',
          fromCityEn: 'Makkah',
          toCityAr: 'كافد',
          toCityEn: 'KAFD',
          municipalityAr: 'منطقة مكة المكرمة وأبها',
          municipalityEn: 'Makkah & Abha',
          status: 'active',
          activeProviders: 22,
          openRequests: 51,
          conversionPct: 43.0,
          avgEtaMin: 24,
          incentiveMultiplier: 1.0,
          dailyGmvQar: 2290,
        ),
      ];

  List<AdminCorridorNode> get corridors => _corridors;

  void setCorridorStatus(String corridorId, String status) {
    final idx = _corridors.indexWhere((c) => c.id == corridorId);
    if (idx == -1) return;
    final prev = _corridors[idx];
    _corridors[idx] = prev.copyWith(status: status);
    _recordAudit(
      action: 'تغيير حالة ممر جغرافي',
      target: '${prev.fromCityAr} ↔ ${prev.toCityAr}',
      beforeAfter: '${prev.status} ← $status',
    );
    _persistSnapshot();
    notifyListeners();
  }

  void setCorridorIncentive(String corridorId, double multiplier) {
    final idx = _corridors.indexWhere((c) => c.id == corridorId);
    if (idx == -1) return;
    final prev = _corridors[idx];
    _corridors[idx] = prev.copyWith(incentiveMultiplier: multiplier);
    _recordAudit(
      action: 'تعديل معامل تحفيز الممر',
      target: '${prev.fromCityAr} ↔ ${prev.toCityAr}',
      beforeAfter: '${prev.incentiveMultiplier.toStringAsFixed(2)}x ← ${multiplier.toStringAsFixed(2)}x',
    );
    _persistSnapshot();
    notifyListeners();
  }

  void addCorridor(AdminCorridorNode node) {
    _corridors.add(node);
    _selectedCorridorId = node.id;
    _recordAudit(
      action: 'إضافة ممر سعودي جديد',
      target: '${node.fromCityAr} ↔ ${node.toCityAr}',
      beforeAfter: 'جديد ← ${node.municipalityAr}',
    );
    _persistSnapshot();
    notifyListeners();
  }

  // Bilateral Escrow Ledger & Payment Gateways
  final List<AdminEscrowLedgerItem> _escrowItems = [
    const AdminEscrowLedgerItem(
      id: '#SA-8492',
      serviceCode: 'site_supply',
      serviceTitleAr: 'توريد موقع هندسي (كافد)',
      serviceTitleEn: 'Engineer Site Supply (KAFD)',
      requesterName: 'م. فهد المري',
      providerName: 'راشد النعيمي',
      corridorAr: 'الصناعية الثانية ← كافد',
      corridorEn: '2nd Industrial City -> KAFD',
      serviceFeeQar: 45,
      receiptCapQar: 180,
      actualReceiptQar: 164,
      platformCommissionQar: 8.1,
      paymentRail: 'Mada',
      hasReceiptPhoto: true,
      receiptApproved: true,
      otpCode: '5912',
      otpVerified: false,
      status: 'in_transit',
      createdAt: 'اليوم 10:15 ص',
    ),
    const AdminEscrowLedgerItem(
      id: '#SA-8503',
      serviceCode: 'store_errand',
      serviceTitleAr: 'شراء وتوصيل بفاتورة حية',
      serviceTitleEn: 'Store Buy & Receipt',
      requesterName: 'نورة السليطي',
      providerName: 'مريم العطية',
      corridorAr: 'كافد ← مكة المكرمة',
      corridorEn: 'KAFD -> Makkah',
      serviceFeeQar: 30,
      receiptCapQar: 220,
      actualReceiptQar: 195,
      platformCommissionQar: 5.4,
      paymentRail: 'STC Pay',
      hasReceiptPhoto: true,
      receiptApproved: false,
      otpCode: '3384',
      otpVerified: false,
      status: 'receipt_pending',
      createdAt: 'اليوم 11:02 ص',
    ),
    const AdminEscrowLedgerItem(
      id: '#SA-8511',
      serviceCode: 'doc_parcel',
      serviceTitleAr: 'جلب مستند رسمي من الدمام',
      serviceTitleEn: 'Dammam Stamped Document',
      requesterName: 'طلال المناعي',
      providerName: 'حمد الكواري',
      corridorAr: 'الدمام ← الرياض',
      corridorEn: 'Dammam -> Riyadh',
      serviceFeeQar: 35,
      receiptCapQar: 0,
      actualReceiptQar: 0,
      platformCommissionQar: 6.3,
      paymentRail: 'Wallet',
      hasReceiptPhoto: true,
      receiptApproved: true,
      otpCode: '4821',
      otpVerified: true,
      status: 'frozen',
      createdAt: 'أمس 9:50 ص',
    ),
    const AdminEscrowLedgerItem(
      id: '#SA-8519',
      serviceCode: 'shared_seats',
      serviceTitleAr: 'مقعدان تشاركيان مع تأمين',
      serviceTitleEn: '2 Shared Corridor Seats',
      requesterName: 'عبدالرحمن المهنا',
      providerName: 'جاسم المري',
      corridorAr: 'جدة ← مكة المكرمة',
      corridorEn: 'Riyadh -> Jeddah',
      serviceFeeQar: 50,
      receiptCapQar: 0,
      actualReceiptQar: 0,
      platformCommissionQar: 5.5,
      paymentRail: 'Apple Pay',
      hasReceiptPhoto: false,
      receiptApproved: true,
      otpCode: '7710',
      otpVerified: true,
      status: 'released',
      createdAt: 'اليوم 8:30 ص',
    ),
    const AdminEscrowLedgerItem(
      id: '#SA-8524',
      serviceCode: 'commercial_cargo',
      serviceTitleAr: 'شحنة قطع صيانة عاجلة',
      serviceTitleEn: 'B2B Maintenance Micro-Cargo',
      requesterName: 'مؤسسة الخليج للمعدات',
      providerName: 'راشد النعيمي',
      corridorAr: 'الصناعية الثانية ← الجبيل',
      corridorEn: '2nd Industrial City -> Jubail',
      serviceFeeQar: 75,
      receiptCapQar: 420,
      actualReceiptQar: 0,
      platformCommissionQar: 13.5,
      paymentRail: 'STC Pay',
      hasReceiptPhoto: false,
      receiptApproved: false,
      otpCode: '9024',
      otpVerified: false,
      status: 'held',
      createdAt: 'اليوم 12:10 م',
    ),
  ];

  List<AdminEscrowLedgerItem> get escrowItems => _escrowItems;

  final List<AdminPaymentGatewayConfig> _paymentGateways = [
    const AdminPaymentGatewayConfig(
      id: 'gw_fawran',
      nameAr: 'مدى (البنك المركزي السعودي SAMA Mada)',
      nameEn: 'SAMA Mada Instant',
      isEnabled: true,
      isPrimary: true,
      feePct: 0.35,
      settlementAr: 'فوري (أقل من 15 ثانية)',
      settlementEn: 'Instant (<15s)',
      latencyMs: 84,
      uptimePct: 99.98,
    ),
    const AdminPaymentGatewayConfig(
      id: 'gw_qpay',
      nameAr: 'بطاقة مدى / STC Pay',
      nameEn: 'STC Pay / Mada Debit',
      isEnabled: true,
      isPrimary: false,
      feePct: 1.15,
      settlementAr: 'نفس اليوم (T+0)',
      settlementEn: 'Same Day (T+0)',
      latencyMs: 112,
      uptimePct: 99.94,
    ),
    const AdminPaymentGatewayConfig(
      id: 'gw_skipcash',
      nameAr: 'بوابة STC Pay السعودية',
      nameEn: 'STC Pay Saudi Arabia',
      isEnabled: true,
      isPrimary: false,
      feePct: 1.60,
      settlementAr: '24 ساعة (T+1)',
      settlementEn: 'Next Day (T+1)',
      latencyMs: 145,
      uptimePct: 99.89,
    ),
    const AdminPaymentGatewayConfig(
      id: 'gw_applepay',
      nameAr: 'Apple Pay السريع',
      nameEn: 'Apple Pay Express',
      isEnabled: true,
      isPrimary: false,
      feePct: 1.75,
      settlementAr: '24 ساعة (T+1)',
      settlementEn: 'Next Day (T+1)',
      latencyMs: 96,
      uptimePct: 99.97,
    ),
    const AdminPaymentGatewayConfig(
      id: 'gw_wallet',
      nameAr: 'محفظة رفيقك الداخلية',
      nameEn: 'RAFEEQAK In-App Ledger',
      isEnabled: true,
      isPrimary: false,
      feePct: 0.0,
      settlementAr: 'دفتر حسابات فوري داخلي',
      settlementEn: 'Zero-fee Ledger Lock',
      latencyMs: 28,
      uptimePct: 100.0,
    ),
  ];

  List<AdminPaymentGatewayConfig> get paymentGateways => _paymentGateways;

  void approveEscrowReceipt(String escrowId) {
    final idx = _escrowItems.indexWhere((e) => e.id == escrowId);
    if (idx == -1) return;
    final prev = _escrowItems[idx];
    final nextUiStatus =
        prev.status == 'receipt_pending' ? 'held' : prev.status;
    _escrowItems[idx] = prev.copyWith(
      receiptApproved: true,
      status: nextUiStatus,
    );
    _recordAudit(
      action: 'اعتماد فاتورة ضمان مالي',
      target: 'Escrow $escrowId',
      beforeAfter:
          'بانتظار مراجعة الفاتورة ← معتمدة (${prev.actualReceiptQar} ر.س)',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(
        _persistEscrowAction(
          item: prev,
          firestoreStatus:
              const {'pending', 'held', 'locked', 'disputed', 'frozen', 'released', 'refunded', 'cancelled'}
                      .contains(nextUiStatus)
                  ? nextUiStatus
                  : 'held',
          receiptApproved: true,
          actionType: 'escrow_receipt_approved',
          titleAr: 'تم اعتماد فاتورة الضمان المالي',
          titleEn: 'Escrow Receipt Approved',
          bodyAr: 'تم اعتماد فاتورة الطلب ($escrowId) بنجاح.',
          bodyEn: 'Receipt for escrow ($escrowId) has been approved.',
        ),
      );
    }
    notifyListeners();
  }

  void releaseEscrow(String escrowId, String note) {
    final idx = _escrowItems.indexWhere((e) => e.id == escrowId);
    if (idx == -1) return;
    final prev = _escrowItems[idx];
    _escrowItems[idx] = prev.copyWith(
      status: 'released',
      otpVerified: true,
      receiptApproved: true,
      notes: note.trim().isNotEmpty ? note.trim() : prev.notes,
    );
    _recordAudit(
      action: 'تحرير مبلغ الضمان للمنفذ',
      target: 'Escrow $escrowId (${prev.providerName})',
      beforeAfter:
          '${prev.status} ← released (${prev.totalProtectedQar.toStringAsFixed(0)} ر.س: $note)',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(
        _persistEscrowAction(
          item: prev,
          firestoreStatus: 'released',
          receiptApproved: true,
          markReleased: true,
          note: note,
          actionType: 'escrow_released',
          titleAr: 'تم تحرير مبلغ الضمان المالي',
          titleEn: 'Escrow Funds Released',
          bodyAr:
              'تم تحرير مبلغ الضمان ($escrowId) بقيمة ${prev.totalProtectedQar.toStringAsFixed(0)} ر.س.',
          bodyEn:
              'Escrow ($escrowId) of ${prev.totalProtectedQar.toStringAsFixed(0)} SAR has been released.',
        ),
      );
    }
    notifyListeners();
  }

  void refundEscrow(String escrowId, String reason) {
    final idx = _escrowItems.indexWhere((e) => e.id == escrowId);
    if (idx == -1) return;
    final prev = _escrowItems[idx];
    _escrowItems[idx] = prev.copyWith(
      status: 'refunded',
      notes: reason.trim().isNotEmpty ? reason.trim() : prev.notes,
    );
    _recordAudit(
      action: 'استرداد مبلغ الضمان للطالب',
      target: 'Escrow $escrowId (${prev.requesterName})',
      beforeAfter: '${prev.status} ← refunded ($reason)',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(
        _persistEscrowAction(
          item: prev,
          firestoreStatus: 'refunded',
          markReleased: true,
          note: reason,
          actionType: 'escrow_refunded',
          titleAr: 'تم استرداد مبلغ الضمان المالي',
          titleEn: 'Escrow Funds Refunded',
          bodyAr: 'تم استرداد مبلغ الضمان ($escrowId). السبب: $reason',
          bodyEn: 'Escrow ($escrowId) has been refunded. Reason: $reason',
        ),
      );
    }
    notifyListeners();
  }

  void freezeEscrow(String escrowId, String reason) {
    final idx = _escrowItems.indexWhere((e) => e.id == escrowId);
    if (idx == -1) return;
    final prev = _escrowItems[idx];
    _escrowItems[idx] = prev.copyWith(
      status: 'frozen',
      notes: reason.trim().isNotEmpty ? reason.trim() : prev.notes,
    );
    _recordAudit(
      action: 'تجميد مبلغ الضمان للتحقيق',
      target: 'Escrow $escrowId',
      beforeAfter: '${prev.status} ← frozen ($reason)',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(
        _persistEscrowAction(
          item: prev,
          firestoreStatus: 'frozen',
          note: reason,
          actionType: 'escrow_frozen',
          titleAr: 'تم تجميد الضمان المالي للمراجعة',
          titleEn: 'Escrow Hold Frozen for Review',
          bodyAr: 'تم تجميد الضمان ($escrowId) مؤقتاً للتحقق. السبب: $reason',
          bodyEn:
              'Escrow ($escrowId) has been frozen pending review. Reason: $reason',
        ),
      );
    }
    notifyListeners();
  }

  void togglePaymentGateway(String gatewayId) {
    final idx = _paymentGateways.indexWhere((g) => g.id == gatewayId);
    if (idx == -1) return;
    final prev = _paymentGateways[idx];
    final next = !prev.isEnabled;
    _paymentGateways[idx] = prev.copyWith(isEnabled: next);
    _recordAudit(
      action: 'تغيير حالة بوابة دفع',
      target: prev.nameEn,
      beforeAfter: '${prev.isEnabled ? "Active" : "Disabled"} ← ${next ? "Active" : "Disabled"}',
    );
    notifyListeners();
  }

  // DevOps Feature Flags & Kill Switches
  late List<AdminFeatureFlag> _featureFlags = _buildDefaultFlags();

  static List<AdminFeatureFlag> _buildDefaultFlags() => [
        const AdminFeatureFlag(
          key: 'strict_qid_for_escrow',
          nameAr: 'إلزامية الهوية الوطنية للمدفوعات فوق 500 ر.س',
          nameEn: 'Strict National ID Check Above 500 SAR',
          descriptionAr: 'يفرض توثيق الهوية الوطنية / الإقامة قبل اعتماد التسويات للطلبات المرتفعة.',
          descriptionEn: 'Enforces verified National ID / Iqama before confirming high-value direct settlements.',
          category: 'security',
          isEnabled: true,
          rolloutPct: 100,
          environment: 'production',
          updatedAt: 'منذ ساعة',
        ),
        const AdminFeatureFlag(
          key: 'instant_fawran_payouts',
          nameAr: 'التحويل الفوري للمنفذين عبر مدى',
          nameEn: 'Instant SAMA Mada Payouts',
          descriptionAr: 'توثيق التسوية المباشرة للمنفذ تلقائياً فور تأكيد كود OTP.',
          descriptionEn: 'Verify direct provider settlement automatically upon 4-digit OTP completion.',
          category: 'payments',
          isEnabled: true,
          rolloutPct: 100,
          environment: 'production',
          updatedAt: 'اليوم 08:30 ص',
        ),
        const AdminFeatureFlag(
          key: 'ladies_only_corridor_mode',
          nameAr: 'وضع "السيدات فقط" للمشاوير العائلية',
          nameEn: 'Ladies-Only Matching Filter',
          descriptionAr: 'تخصيص كابتن سيدة لمشاوير الأسر والسيدات في كافة البلديات.',
          descriptionEn: 'Routes family & ladies-only requests strictly to verified female providers.',
          category: 'operations',
          isEnabled: true,
          rolloutPct: 100,
          environment: 'production',
          updatedAt: 'مستقر',
        ),
        const AdminFeatureFlag(
          key: 'ai_route_matching_v2',
          nameAr: 'مطابقة المسارات الذكية v2',
          nameEn: 'Smart Corridor Matcher v2',
          descriptionAr: 'إطلاق تدريجي لمحرك المطابقة متعدد المحطات على محور الصناعية - كافد.',
          descriptionEn: 'Gradual rollout of multi-stop corridor affinity scoring.',
          category: 'operations',
          isEnabled: true,
          rolloutPct: 65,
          environment: 'production',
          updatedAt: 'نسبة 65%',
        ),
        const AdminFeatureFlag(
          key: 'b2b_api_webhooks',
          nameAr: 'بوابة ربط الشركات والأعمال (Webhooks)',
          nameEn: 'Rafeeqak Business Webhooks',
          descriptionAr: 'إتاحة تتبع شحنات المتاجر والمقاولين لحظياً عبر REST Webhooks.',
          descriptionEn: 'Enables live order telemetry webhooks for B2B SME accounts.',
          category: 'infra',
          isEnabled: true,
          rolloutPct: 100,
          environment: 'production',
          updatedAt: 'نشط',
        ),
        const AdminFeatureFlag(
          key: 'maintenance_mode',
          nameAr: 'مفتاح الطوارئ: وضع الصيانة الشامل',
          nameEn: 'Kill-Switch: Global Maintenance Mode',
          descriptionAr: 'يوقف إنشاء الطلبات الجديدة مؤقتاً أثناء الصيانة الطارئة مع إبقاء التتبع.',
          descriptionEn: 'Emergency kill-switch pausing new orders while keeping active tracking live.',
          category: 'infra',
          isEnabled: false,
          rolloutPct: 0,
          environment: 'production',
          isKillSwitch: true,
          updatedAt: 'متوقف (آمن)',
        ),
      ];

  List<AdminFeatureFlag> get featureFlags => _featureFlags;

  void toggleFeatureFlag(String key) {
    final idx = _featureFlags.indexWhere((f) => f.key == key);
    if (idx == -1) return;
    final prev = _featureFlags[idx];
    final next = !prev.isEnabled;
    _featureFlags[idx] = prev.copyWith(
      isEnabled: next,
      rolloutPct: next ? (prev.rolloutPct == 0 ? 100 : prev.rolloutPct) : 0,
      updatedAt: 'الآن',
    );
    _recordAudit(
      action: 'تبديل Feature Flag',
      target: key,
      beforeAfter: '${prev.isEnabled} ← $next ($_activeEnvironment)',
    );
    _persistSnapshot();
    notifyListeners();
  }

  void updateFeatureFlagRollout(String key, int pct) {
    final idx = _featureFlags.indexWhere((f) => f.key == key);
    if (idx == -1) return;
    final prev = _featureFlags[idx];
    _featureFlags[idx] = prev.copyWith(
      rolloutPct: pct.clamp(0, 100),
      isEnabled: pct > 0,
      updatedAt: 'الآن',
    );
    _recordAudit(
      action: 'تعديل نسبة إطلاق Flag',
      target: key,
      beforeAfter: '${prev.rolloutPct}% ← $pct%',
    );
    _persistSnapshot();
    notifyListeners();
  }

  void addFeatureFlag(AdminFeatureFlag flag) {
    _featureFlags.insert(0, flag);
    _recordAudit(
      action: 'إضافة علم برمجي جديد',
      target: flag.key,
      beforeAfter: 'جديد ← ${flag.isEnabled ? "Enabled" : "Disabled"} (${flag.rolloutPct}%)',
    );
    _persistSnapshot();
    notifyListeners();
  }

  // DevOps / SRE Infrastructure Subsystems Health
  final List<AdminInfraServiceHealth> _infraServices = [
    const AdminInfraServiceHealth(
      id: 'srv_firestore',
      nameAr: 'قاعدة بيانات Cloud Firestore الحية',
      nameEn: 'Cloud Firestore Primary',
      region: 'me-central1 (Riyadh/Edge)',
      status: 'operational',
      uptimePct: 99.98,
      p50Ms: 24,
      p95Ms: 68,
      errorRatePct: 0.02,
      rps: 412,
      lastChecked: 'قبل 30 ثانية',
    ),
    const AdminInfraServiceHealth(
      id: 'srv_escrow',
      nameAr: 'محرك التسوية المباشرة والتحقق (OTP)',
      nameEn: 'Direct Settlement & OTP Engine',
      region: 'ksa-core-vault',
      status: 'operational',
      uptimePct: 99.99,
      p50Ms: 31,
      p95Ms: 82,
      errorRatePct: 0.00,
      rps: 138,
      lastChecked: 'قبل 30 ثانية',
    ),
    const AdminInfraServiceHealth(
      id: 'srv_auth_qid',
      nameAr: 'مصادقة Firebase والتحقق من الهوية الوطنية',
      nameEn: 'Firebase Auth & National ID Guard',
      region: 'europe-west1',
      status: 'operational',
      uptimePct: 99.95,
      p50Ms: 42,
      p95Ms: 115,
      errorRatePct: 0.04,
      rps: 94,
      lastChecked: 'قبل 30 ثانية',
    ),
    const AdminInfraServiceHealth(
      id: 'srv_qpay',
      nameAr: 'بوابة مدى (SAMA) و STC Pay للدفع',
      nameEn: 'Mada & STC Pay Rail Gateway',
      region: 'riyadh-banking-relay',
      status: 'operational',
      uptimePct: 99.92,
      p50Ms: 74,
      p95Ms: 185,
      errorRatePct: 0.08,
      rps: 62,
      lastChecked: 'قبل دقيقة',
    ),
    const AdminInfraServiceHealth(
      id: 'srv_geo',
      nameAr: 'محرك خرائط السعودية الـ 22 نقطة',
      nameEn: 'Saudi 22-Hub Geo Router',
      region: 'ruh-edge-1',
      status: 'operational',
      uptimePct: 99.97,
      p50Ms: 18,
      p95Ms: 49,
      errorRatePct: 0.01,
      rps: 528,
      lastChecked: 'قبل 30 ثانية',
    ),
    const AdminInfraServiceHealth(
      id: 'srv_cdn',
      nameAr: 'شبكة التوصيل Vercel Edge CDN',
      nameEn: 'Vercel Edge Distribution',
      region: 'global-ruh1',
      status: 'operational',
      uptimePct: 100.00,
      p50Ms: 12,
      p95Ms: 29,
      errorRatePct: 0.00,
      rps: 890,
      lastChecked: 'الآن',
    ),
  ];

  bool _isInfraHealthSimulated = true;
  bool get isInfraHealthSimulated => _isInfraHealthSimulated;

  List<AdminInfraServiceHealth> get infraServices => _infraServices;

  void runInfraHealthCheck({http.Client? httpClient, Uri? healthEndpoint}) {
    _applySimulatedInfraMetrics();
    MashwarApiClient.instance.recordRequest(
      'GET',
      '/v1/admin/health',
      body: {
        'env': _activeEnvironment,
        'services': _infraServices.length,
        'mode': 'simulated',
      },
      statusCode: 200,
    );
    _recordAudit(
      action: 'فحص صحة البنية التحتية',
      target: '6 أنظمة سحابية ($_activeEnvironment)',
      beforeAfter:
          'وضع محاكاة (simulated) — بانتظار استجابة طرف الفحص المباشر /health.json',
    );
    notifyListeners();

    if (kIsWeb || healthEndpoint != null) {
      unawaited(
        probeLiveInfraHealth(
          endpoint: healthEndpoint,
          httpClient: httpClient,
        ),
      );
    }
  }

  void _applySimulatedInfraMetrics() {
    _isInfraHealthSimulated = true;
    for (int i = 0; i < _infraServices.length; i++) {
      final item = _infraServices[i];
      final bumpedP50 = (item.p50Ms + (i.isEven ? -1 : 1)).clamp(8, 250);
      _infraServices[i] = item.copyWith(
        status: 'simulated',
        p50Ms: bumpedP50,
        lastChecked: 'محاكاة (simulated)',
      );
    }
  }

  /// Probes `/health.json` (on web or explicit [endpoint]) and updates
  /// [infraServices] with live latency and status when the endpoint responds.
  /// Falls back to clearly-tagged `simulated` metrics when no live probe responds.
  Future<bool> probeLiveInfraHealth({
    Uri? endpoint,
    http.Client? httpClient,
  }) async {
    final targetUri = endpoint ??
        (kIsWeb ? Uri.base.resolve('/health.json') : null);
    if (targetUri == null) {
      _applySimulatedInfraMetrics();
      notifyListeners();
      return false;
    }

    final ownsClient = httpClient == null;
    final client = httpClient ?? http.Client();
    final stopwatch = Stopwatch()..start();
    try {
      final response = await client
          .get(
            targetUri,
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 4));
      stopwatch.stop();

      if (response.statusCode >= 200 && response.statusCode < 300) {
        String liveStatus = 'operational';
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['status'] != null) {
            final rawStatus = decoded['status'].toString().trim().toLowerCase();
            if (rawStatus == 'degraded' || rawStatus == 'maintenance') {
              liveStatus = rawStatus;
            }
          }
        } catch (_) {
          // Non-JSON 2xx health payload still confirms live reachability.
        }

        final latencyMs = stopwatch.elapsedMilliseconds.clamp(1, 5000);
        _isInfraHealthSimulated = false;
        for (int i = 0; i < _infraServices.length; i++) {
          final item = _infraServices[i];
          _infraServices[i] = item.copyWith(
            status: liveStatus,
            p50Ms: latencyMs,
            lastChecked: 'مباشر (live · ${latencyMs}ms)',
          );
        }
        MashwarApiClient.instance.recordRequest(
          'GET',
          targetUri.path.isEmpty ? '/health.json' : targetUri.path,
          body: {
            'env': _activeEnvironment,
            'mode': 'live',
            'latencyMs': latencyMs,
          },
          statusCode: response.statusCode,
        );
        notifyListeners();
        return true;
      }
    } catch (_) {
      // Live probe unavailable — fall through to simulated tagging.
    } finally {
      if (ownsClient) {
        client.close();
      }
    }

    _applySimulatedInfraMetrics();
    notifyListeners();
    return false;
  }

  void updateBroadcastBanner(AdminBroadcastBanner banner) {
    _broadcastBanner = banner;
    _recordAudit(
      action: 'تحديث شريط البث المباشر للتطبيق',
      target: 'Consumer App Banner',
      beforeAfter: banner.isEnabled ? 'مفعل (${banner.severity}): ${banner.messageAr}' : 'معطل',
    );
    _persistSnapshot();
    notifyListeners();
  }

  // System Settings (Preserve exact initial keys & order tested in admin_web_test.dart)
  late List<AdminSystemSetting> _settingsList = _buildDefaultSettings();

  static List<AdminSystemSetting> _buildDefaultSettings() => [
        AdminSystemSetting(
          key: 'match_radius_m',
          nameAr: 'نصف السعودية المطابقة',
          nameEn: 'Match Radius',
          value: '3000',
          unitAr: 'م',
          unitEn: 'm',
          descriptionAr: 'أقصى بُعد عن مسار الرحلة لاقتراح الركاب والطرود',
          descriptionEn: 'Max distance from route for smart suggestions',
          category: 'geo',
        ),
        AdminSystemSetting(
          key: 'driver_timeout_min',
          nameAr: 'مهلة رد السائق',
          nameEn: 'Driver Timeout',
          value: '30',
          unitAr: 'دقيقة',
          unitEn: 'mins',
          descriptionAr: 'المهلة الممنوحة للسائق قبل إلغاء طلب الحجز تلقائياً',
          descriptionEn: 'Window given to driver before auto-expiration',
          category: 'operations',
        ),
        AdminSystemSetting(
          key: 'price_margin_pct',
          nameAr: 'هامش تعديل السعر',
          nameEn: 'Price Margin',
          value: '25',
          unitAr: '%',
          unitEn: '%',
          descriptionAr: 'النسبة المسموح بها حول السعر المقترح لتكلفة الرحلة',
          descriptionEn: 'Allowed percentage above or below suggested corridor fare',
          category: 'pricing',
        ),
        AdminSystemSetting(
          key: 'parcel_max_weight_kg',
          nameAr: 'أقصى وزن للطرد',
          nameEn: 'Max Parcel Weight',
          value: '15',
          unitAr: 'كجم',
          unitEn: 'kg',
          descriptionAr: 'الحد الأقصى المسموح به لشحن الطرود مع المسافرين',
          descriptionEn: 'Maximum package weight permissible in trunk',
          category: 'operations',
        ),
        AdminSystemSetting(
          key: 'parcel_max_declared_value',
          nameAr: 'أقصى قيمة مصرّحة',
          nameEn: 'Max Declared Value',
          value: '2000',
          unitAr: 'ر.س',
          unitEn: 'SAR',
          descriptionAr: 'القيمة المالية القصوى للتغطية التعويضية للطرد بالريال السعودي',
          descriptionEn: 'Max valuation in SAR covered under direct settlement & OTP verification',
          category: 'escrow',
        ),
        AdminSystemSetting(
          key: 'free_cancellation_window_min',
          nameAr: 'الإلغاء المجاني قبل الرحلة',
          nameEn: 'Free Cancellation Window',
          value: '120',
          unitAr: 'دقيقة',
          unitEn: 'mins',
          descriptionAr: 'المدة الزمنية قبل الانطلاق التي يتاح فيها الإلغاء بدون غرامة',
          descriptionEn: 'Minutes before departure where cancellation carries no penalty',
          category: 'pricing',
        ),
      ];

  List<AdminSystemSetting> get settingsList => _settingsList;

  void updateSetting(String key, String newValue) {
    final s = _settingsList.firstWhere((item) => item.key == key);
    final oldVal = s.value;
    s.value = newValue;
    _recordAudit(
      action: 'تعديل إعداد',
      target: key,
      beforeAfter: '$oldVal ← $newValue',
    );
    _persistSnapshot();
    notifyListeners();
  }

  void addSystemSetting(AdminSystemSetting setting) {
    _settingsList.add(setting);
    _recordAudit(
      action: 'إضافة معامل نظام جديد',
      target: setting.key,
      beforeAfter: 'جديد ← ${setting.value} ${setting.unitEn}',
    );
    _persistSnapshot();
    notifyListeners();
  }

  // Config Export / Import / Reset for Future-Proof DevOps Disaster Recovery
  Map<String, dynamic> toPlatformConfigMap() {
    return {
      'schemaVersion': '2.4.0',
      'environment': _activeEnvironment,
      'exportedAt': DateTime.now().toIso8601String(),
      'broadcastBanner': _broadcastBanner.toJson(),
      'maintenanceMode': isMaintenanceMode,
      if (_isLiveProductionMetrics)
        'pulseCounters': {
          'liveRidesCount': _rides.where((r) => r.status == 'منشورة' || r.status == 'جارية').length,
          'liveWorkRequestsCount': _worksiteRequests
              .where((r) => !WorkRequestStatusMachine.isTerminal(r.status))
              .length,
          'verifiedProvidersCount': _worksiteProviders
              .where((p) => p.profile.approvalStatus == ProviderApprovalStatus.approved)
              .length,
          'activeCorridorsCount': _corridors.where((c) => c.status != 'paused').length,
        },
      'settings': _settingsList.map((s) => s.toJson()).toList(),
      'featureFlags': _featureFlags.map((f) => f.toJson()).toList(),
      'services': _servicesCatalog.map((s) => s.toJson()).toList(),
      'corridors': _corridors.map((c) => c.toJson()).toList(),
    };
  }

  String exportPlatformConfigJson() {
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(toPlatformConfigMap());
  }

  bool importPlatformConfigJson(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) return false;

      if (decoded['environment'] is String) {
        _activeEnvironment = decoded['environment'] as String;
      }
      if (decoded['broadcastBanner'] is Map<String, dynamic>) {
        _broadcastBanner = AdminBroadcastBanner.fromJson(
          decoded['broadcastBanner'] as Map<String, dynamic>,
        );
      }
      if (decoded['settings'] is List) {
        final incoming = decoded['settings'] as List;
        final List<AdminSystemSetting> parsed = [];
        for (final row in incoming) {
          if (row is Map<String, dynamic>) {
            parsed.add(
              AdminSystemSetting(
                key: (row['key'] ?? '').toString(),
                nameAr: (row['nameAr'] ?? row['key'] ?? '').toString(),
                nameEn: (row['nameEn'] ?? row['key'] ?? '').toString(),
                value: (row['value'] ?? '').toString(),
                unitAr: (row['unitAr'] ?? '').toString(),
                unitEn: (row['unitEn'] ?? '').toString(),
                descriptionAr: (row['descriptionAr'] ?? '').toString(),
                descriptionEn: (row['descriptionEn'] ?? '').toString(),
                category: (row['category'] ?? 'operations').toString(),
              ),
            );
          }
        }
        if (parsed.isNotEmpty) _settingsList = parsed;
      }
      if (decoded['featureFlags'] is List) {
        final incoming = decoded['featureFlags'] as List;
        final parsed = incoming
            .whereType<Map<String, dynamic>>()
            .map(AdminFeatureFlag.fromJson)
            .toList();
        if (parsed.isNotEmpty) _featureFlags = parsed;
      }
      if (decoded['services'] is List) {
        final incoming = decoded['services'] as List;
        final parsed = incoming
            .whereType<Map<String, dynamic>>()
            .map(AdminServiceDefinition.fromJson)
            .toList();
        if (parsed.isNotEmpty) _servicesCatalog = parsed;
      }
      if (decoded['corridors'] is List) {
        final incoming = decoded['corridors'] as List;
        final parsed = incoming
            .whereType<Map<String, dynamic>>()
            .map(AdminCorridorNode.fromJson)
            .toList();
        if (parsed.isNotEmpty) _corridors = parsed;
      }

      _recordAudit(
        action: 'استيراد تكوين المنصة JSON',
        target: 'platform_config',
        beforeAfter: 'تم تطبيق اللقطة (${_servicesCatalog.length} خدمات، ${_featureFlags.length} أعلام)',
      );
      _persistSnapshot();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  void resetPlatformToDefaults() {
    _activeEnvironment = 'production';
    _broadcastBanner = const AdminBroadcastBanner();
    _settingsList = _buildDefaultSettings();
    _featureFlags = _buildDefaultFlags();
    _servicesCatalog = _buildDefaultServices();
    _corridors = _buildDefaultCorridors();
    AppRepositories.instance.admin.clearPlatformSnapshot();
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(_persistSnapshot());
    }
    _recordAudit(
      action: 'استعادة التكوين القياسي الآمن',
      target: 'platform_config',
      beforeAfter: 'تخصيص ← Baseline Default',
    );
    notifyListeners();
  }

  // Audit Logs
  final List<AdminAuditLogEntry> _auditLogs = [
    const AdminAuditLogEntry(
      time: '9:42 ص',
      actor: 'مشرف: راشد',
      action: 'قبول سائق',
      target: 'سائق: user:4821 (حمد الكواري)',
      beforeAfter: 'قيد المراجعة ← مقبول',
    ),
    const AdminAuditLogEntry(
      time: '9:10 ص',
      actor: 'مشرف: شيخة',
      action: 'حظر مستخدم',
      target: 'مستخدم: user:3390 (طلال المناعي)',
      beforeAfter: 'موقوف ← محظور',
    ),
    const AdminAuditLogEntry(
      time: '8:55 ص',
      actor: 'مشرف أول: مدير النظام',
      action: 'تعديل إعداد',
      target: 'match_radius_m',
      beforeAfter: '3000 ← 5000',
    ),
  ];

  List<AdminAuditLogEntry> get auditLogs => _auditLogs;

  String _currentActorLabel() {
    if (_staffName != null && _staffName!.trim().isNotEmpty) {
      return '${_staffName!.trim()} (${serverRoleName(_activeRole)})';
    }
    return 'مشرف أول: مدير النظام';
  }

  String _resolveAuditUid() {
    final direct = _staffUid?.trim();
    if (direct != null && direct.isNotEmpty) return direct;
    if (Firebase.apps.isNotEmpty) {
      final fbUid = fb_auth.FirebaseAuth.instance.currentUser?.uid.trim();
      if (fbUid != null && fbUid.isNotEmpty) return fbUid;
    }
    return 'dev_mock';
  }

  void _recordAudit({
    required String action,
    required String target,
    required String beforeAfter,
  }) {
    final resolvedUid = _resolveAuditUid();
    final actorLabel = _currentActorLabel();
    final entry = AdminAuditLogEntry(
      time: 'الآن',
      actor: actorLabel,
      action: action,
      target: target,
      beforeAfter: beforeAfter,
    );
    _auditLogs.insert(0, entry);
    AppRepositories.instance.admin.writeAuditEvent({
      ...entry.toJson(),
      'adminUid': resolvedUid,
      'actorId': resolvedUid,
      'adminRole': serverRoleName(_activeRole),
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> _writeStructuredAudit({
    required String action,
    required String targetCollection,
    required String targetEntityId,
    required String targetLabel,
    required Map<String, dynamic>? previousState,
    required Map<String, dynamic> newState,
    required String beforeAfter,
    String? reason,
    bool skipBackendWrite = false,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final actorLabel = _currentActorLabel();
    final resolvedUid = _resolveAuditUid();
    final entry = AdminAuditLogEntry(
      time: 'الآن',
      actor: actorLabel,
      action: action,
      target: targetLabel,
      beforeAfter: beforeAfter,
    );
    _auditLogs.insert(0, entry);

    if (skipBackendWrite) {
      return;
    }

    final payload = <String, dynamic>{
      'id': 'aud_${DateTime.now().toUtc().microsecondsSinceEpoch}',
      'adminUid': resolvedUid,
      'actorId': resolvedUid,
      'adminRole': serverRoleName(_activeRole),
      'actor': actorLabel,
      'action': action,
      'targetCollection': targetCollection,
      'targetEntityId': targetEntityId,
      'target': targetLabel,
      if (previousState != null) 'previousState': previousState,
      'newState': newState,
      'beforeAfter': beforeAfter,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      'createdAt': nowIso,
    };

    try {
      await _backendGateway.writeAuditLog(payload);
    } catch (_) {
      await AppRepositories.instance.admin.writeAuditEvent(payload);
    }
  }

  Future<void> _persistSnapshot() async {
    await AppRepositories.instance.admin.savePlatformSnapshot(toPlatformConfigMap());
  }

  // Staff (Extended to 5 roles while keeping first 3 baseline members exact)
  final List<AdminStaffMember> _staff = [
    const AdminStaffMember(
      id: 'staff_1',
      name: 'راشد النعيمي',
      email: 'rashed@mashwar.sa',
      role: AdminRole.reviewAdmin,
      isActive: true,
    ),
    const AdminStaffMember(
      id: 'staff_2',
      name: 'شيخة الهاجري',
      email: 'shaikha@mashwar.sa',
      role: AdminRole.supportAdmin,
      isActive: true,
    ),
    const AdminStaffMember(
      id: 'staff_3',
      name: 'مدير النظام',
      email: 'admin@mashwar.sa',
      role: AdminRole.superAdmin,
      isActive: true,
    ),
    const AdminStaffMember(
      id: 'staff_4',
      name: 'سارة الكعبي',
      email: 'finance@mashwar.sa',
      role: AdminRole.financeAdmin,
      isActive: true,
    ),
    const AdminStaffMember(
      id: 'staff_5',
      name: 'يوسف السويدي',
      email: 'devops@mashwar.sa',
      role: AdminRole.devopsAdmin,
      isActive: true,
    ),
  ];

  List<AdminStaffMember> get staff => _staff;

  void addStaff(String name, String email, AdminRole role) {
    final id = _isLiveProductionMetrics
        ? 'staff_${DateTime.now().toUtc().millisecondsSinceEpoch}'
        : 'staff_${_staff.length + 1}';
    final member = AdminStaffMember(
      id: id,
      name: name,
      email: email,
      role: role,
      isActive: true,
    );
    _staff.add(member);
    _recordAudit(
      action: 'إضافة موظف جديد',
      target: name,
      beforeAfter: 'جديد ← نشط',
    );
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      unawaited(_persistStaffMember(member, isCreate: true));
    }
    notifyListeners();
  }

  void editStaff(String staffId, {required AdminRole newRole, required bool isActive}) {
    final index = _staff.indexWhere((s) => s.id == staffId);
    if (index != -1) {
      final prev = _staff[index];
      final updated = prev.copyWith(role: newRole, isActive: isActive);
      _staff[index] = updated;
      _recordAudit(
        action: 'تعديل صلاحيات موظف',
        target: prev.name,
        beforeAfter: '${prev.roleTitleAr} ← ${updated.roleTitleAr}',
      );
      if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
        unawaited(_persistStaffMember(updated, isCreate: false));
      }
      notifyListeners();
    }
  }

  // Global Spotlight Command Search (Ctrl+K)
  List<AdminCommandSearchResult> searchGlobal(String query, bool isAr) {
    final q = query.trim().toLowerCase();
    final List<AdminCommandSearchResult> results = [];

    for (final m in modulesCatalog) {
      if (!canAccessMenu(m.index)) continue;
      if (q.isEmpty ||
          m.titleAr.toLowerCase().contains(q) ||
          m.titleEn.toLowerCase().contains(q) ||
          m.groupAr.toLowerCase().contains(q) ||
          m.groupEn.toLowerCase().contains(q)) {
        results.add(
          AdminCommandSearchResult(
            targetMenuIndex: m.index,
            title: isAr ? m.titleAr : m.titleEn,
            subtitle: isAr ? 'قسم: ${m.groupAr}' : 'Module: ${m.groupEn}',
            categoryTag: isAr ? 'قسم' : 'Module',
          ),
        );
      }
    }

    if (q.isEmpty) return results.take(8).toList();

    if (canAccessMenu(13)) {
      for (final p in _worksiteProviders) {
        final prof = p.profile;
        if (prof.fullName.toLowerCase().contains(q) ||
            (prof.qidNumber ?? '').toLowerCase().contains(q) ||
            prof.phone.toLowerCase().contains(q) ||
            (prof.vehiclePlate ?? '').toLowerCase().contains(q) ||
            prof.approvalStatus.value.toLowerCase().contains(q)) {
          results.add(
            AdminCommandSearchResult(
              targetMenuIndex: 13,
              title: '${prof.fullName} (ID: ${prof.qidNumber ?? '—'})',
              subtitle:
                  '${prof.approvalStatus.label(isArabic: isAr)} · ${prof.vehicleType ?? ''}',
              categoryTag: isAr ? 'مزود توريد' : 'Supply KYC',
            ),
          );
        }
      }
      for (final r in _worksiteRequests) {
        if (r.id.toLowerCase().contains(q) ||
            r.title.toLowerCase().contains(q) ||
            r.requesterName.toLowerCase().contains(q) ||
            r.municipality.toLowerCase().contains(q) ||
            (r.paymentReference ?? '').toLowerCase().contains(q) ||
            r.status.value.toLowerCase().contains(q)) {
          results.add(
            AdminCommandSearchResult(
              targetMenuIndex: 13,
              title: '${r.id} · ${r.title}',
              subtitle:
                  '${r.municipality} · ${r.paymentSettlementStatus.label(isArabic: isAr)} · ${r.effectiveTotalMinor.format(isArabic: isAr)}',
              categoryTag: isAr ? 'طلب توريد' : 'Worksite',
            ),
          );
        }
      }
    }

    if (canAccessMenu(10)) {
      for (final e in _escrowItems) {
        if (e.id.toLowerCase().contains(q) ||
            e.requesterName.toLowerCase().contains(q) ||
            e.providerName.toLowerCase().contains(q) ||
            e.serviceTitleAr.toLowerCase().contains(q)) {
          results.add(
            AdminCommandSearchResult(
              targetMenuIndex: 10,
              title: '${e.id} · ${isAr ? e.serviceTitleAr : e.serviceTitleEn}',
              subtitle: '${e.requesterName} -> ${e.providerName} (${e.totalProtectedQar.toStringAsFixed(0)} SAR)',
              categoryTag: 'Escrow',
            ),
          );
        }
      }
    }

    if (canAccessMenu(8)) {
      for (final s in _servicesCatalog) {
        if (s.nameAr.toLowerCase().contains(q) ||
            s.nameEn.toLowerCase().contains(q) ||
            s.code.toLowerCase().contains(q)) {
          results.add(
            AdminCommandSearchResult(
              targetMenuIndex: 8,
              title: isAr ? s.nameAr : s.nameEn,
              subtitle: '${s.commissionPct}% · ${s.minFeeQar}-${s.maxFeeQar} SAR',
              categoryTag: isAr ? 'خدمة' : 'Service',
            ),
          );
        }
      }
    }

    if (canAccessMenu(2)) {
      for (final u in _users) {
        if (u.fullName.toLowerCase().contains(q) || u.rawPhone.contains(q)) {
          results.add(
            AdminCommandSearchResult(
              targetMenuIndex: 2,
              title: u.fullName,
              subtitle: '${u.role} · ${u.status} · ${u.walletBalanceQar.toStringAsFixed(0)} SAR',
              categoryTag: isAr ? 'مستخدم' : 'User',
            ),
          );
        }
      }
    }

    if (canAccessMenu(9)) {
      for (final c in _corridors) {
        if (c.fromCityAr.toLowerCase().contains(q) ||
            c.toCityAr.toLowerCase().contains(q) ||
            c.fromCityEn.toLowerCase().contains(q) ||
            c.toCityEn.toLowerCase().contains(q)) {
          results.add(
            AdminCommandSearchResult(
              targetMenuIndex: 9,
              title: c.routeLabel(isAr),
              subtitle: '${c.activeProviders} providers · ${c.conversionPct.toStringAsFixed(0)}%',
              categoryTag: isAr ? 'محور' : 'Corridor',
            ),
          );
        }
      }
    }

    if (canAccessMenu(11)) {
      for (final f in _featureFlags) {
        if (f.key.toLowerCase().contains(q) ||
            f.nameAr.toLowerCase().contains(q) ||
            f.nameEn.toLowerCase().contains(q)) {
          results.add(
            AdminCommandSearchResult(
              targetMenuIndex: 11,
              title: isAr ? f.nameAr : f.nameEn,
              subtitle: 'Flag: ${f.key} (${f.rolloutPct}%)',
              categoryTag: 'DevOps',
            ),
          );
        }
      }
    }

    if (canAccessMenu(12)) {
      for (final inq in _inquiries) {
        if (inq.fullName.toLowerCase().contains(q) ||
            inq.organization.toLowerCase().contains(q) ||
            inq.email.toLowerCase().contains(q) ||
            inq.inquiryType.toLowerCase().contains(q) ||
            inq.shortRef.toLowerCase().contains(q)) {
          results.add(
            AdminCommandSearchResult(
              targetMenuIndex: 12,
              title: '${inq.fullName} (${inq.organization})',
              subtitle: '${inq.email} · #${inq.shortRef}',
              categoryTag: isAr ? 'مستثمر' : 'Inquiry',
            ),
          );
        }
      }
    }

    return results.take(12).toList();
  }

  // ---------------------------------------------------------------------------
  // Module 13: Saudi Worksite Supply Ops (Providers, Requests, Payments, Audit)
  // ---------------------------------------------------------------------------

  static String _formatLocationField(dynamic raw) {
    if (raw is Map) {
      final label = raw['label']?.toString().trim();
      final address = raw['address']?.toString().trim();
      final area = raw['area']?.toString().trim();
      if (label != null && label.isNotEmpty) return label;
      if (address != null && address.isNotEmpty) return address;
      if (area != null && area.isNotEmpty) return area;
    }
    return (raw ?? '').toString();
  }

  Future<void> syncWorksiteOpsFromBackend() => syncWorksiteOpsFromFirestore();

  Future<void> syncWorksiteOpsFromFirestore() async {
    _isSyncingWorksiteOps = true;
    _worksiteActionError = null;
    notifyListeners();

    try {
      if (Firebase.apps.isEmpty && _backendGateway is _FirebaseAdminBackendGateway) {
        _worksiteSyncStatus = isDevMockMode || _isTestingFixture
            ? 'وضع التطوير المحلي — بيانات تجريبية لقسم التوريد (${_worksiteProviders.length} مزود · ${_worksiteRequests.length} طلب)'
            : 'يتطلب الاتصال بـ Firebase لمزامنة سجلات التوريد الحية.';
        return;
      }

      final profilesRaw = await _backendGateway
          .fetchProviderProfiles()
          .timeout(const Duration(seconds: 12));
      final verificationsRaw = await _backendGateway
          .fetchProviderVerifications()
          .timeout(const Duration(seconds: 12));
      final requestsRaw = await _backendGateway
          .fetchWorkRequests()
          .timeout(const Duration(seconds: 12));
      final logsRaw = await _backendGateway
          .fetchAuditLogs()
          .timeout(const Duration(seconds: 12));

      final verByUid = <String, Map<String, dynamic>>{};
      for (final v in verificationsRaw) {
        final uid = (v['providerId'] ?? v['userId'] ?? v['id'] ?? '').toString();
        if (uid.isNotEmpty) verByUid[uid] = v;
      }

      final mergedProviders = <AdminWorksiteProviderRecord>[];
      final seenUids = <String>{};

      for (final p in profilesRaw) {
        final uid = (p['userId'] ?? p['id'] ?? '').toString();
        if (uid.isEmpty) continue;
        seenUids.add(uid);
        final v = verByUid[uid];
        final combined = <String, dynamic>{
          ...p,
          if (v != null) ...{
            'qidNumber': v['qidNumber'] ?? p['qidNumber'],
            'qidFrontUrl': v['qidFrontUrl'] ?? p['qidFrontUrl'],
            'qidBackUrl': v['qidBackUrl'] ?? p['qidBackUrl'],
            'selfieUrl': v['selfieUrl'] ?? p['selfieUrl'],
          },
        };
        final prof = ProviderProfile.fromJson(combined);
        mergedProviders.add(
          AdminWorksiteProviderRecord(
            profile: prof,
            vehicleLicenseUrl: v?['vehicleLicenseUrl'] as String?,
            reviewedBy: (p['reviewedBy'] ?? v?['reviewedBy']) as String?,
            reviewedAtUtc: DateTime.tryParse(
              (p['reviewedAtUtc'] ?? v?['reviewedAtUtc'] ?? '').toString(),
            )?.toUtc(),
            hasVerificationRecord: v != null,
          ),
        );
      }

      for (final entry in verByUid.entries) {
        if (seenUids.contains(entry.key)) continue;
        final v = entry.value;
        final prof = ProviderProfile.fromJson({
          ...v,
          'userId': entry.key,
          'approvalStatus': v['status'] ?? 'pending',
        });
        mergedProviders.add(
          AdminWorksiteProviderRecord(
            profile: prof,
            vehicleLicenseUrl: v['vehicleLicenseUrl'] as String?,
            reviewedBy: v['reviewedBy'] as String?,
            reviewedAtUtc: DateTime.tryParse(
              (v['reviewedAtUtc'] ?? '').toString(),
            )?.toUtc(),
            hasVerificationRecord: true,
          ),
        );
      }

      final parsedRequests = requestsRaw.map((raw) {
        final normalized = Map<String, dynamic>.from(raw);
        normalized['pickupLocation'] =
            _formatLocationField(normalized['pickupLocation']);
        normalized['dropoffWorksite'] = _formatLocationField(
          normalized['dropoffWorksite'] ?? normalized['deliveryLocation'],
        );
        return WorkRequest.fromJson(normalized);
      }).toList();

      if (mergedProviders.isNotEmpty || !isDevMockMode && !_isTestingFixture) {
        _worksiteProviders = mergedProviders;
      }
      if (parsedRequests.isNotEmpty || !isDevMockMode && !_isTestingFixture) {
        _worksiteRequests = parsedRequests;
      }

      if (logsRaw.isNotEmpty) {
        final parsedLogs = logsRaw.map((row) {
          final prev = row['previousState'];
          final next = row['newState'];
          final reason = row['reason']?.toString();
          final computedDiff = (row['beforeAfter'] ?? '').toString().isNotEmpty
              ? row['beforeAfter'].toString()
              : '${prev ?? '-'} ← ${next ?? '-'}${reason != null && reason.isNotEmpty ? ' ($reason)' : ''}';
          return AdminAuditLogEntry(
            time: (row['createdAt'] ?? row['time'] ?? '').toString(),
            actor: (row['actor'] ??
                    '${row['adminUid'] ?? 'admin'} (${row['adminRole'] ?? 'staff'})')
                .toString(),
            action: (row['action'] ?? '').toString(),
            target: (row['target'] ??
                    '${row['targetCollection'] ?? ''}/${row['targetEntityId'] ?? ''}')
                .toString(),
            beforeAfter: computedDiff,
          );
        }).toList();
        _auditLogs
          ..clear()
          ..addAll(parsedLogs);
      }

      _worksiteSyncStatus =
          'تمت المزامنة: ${_worksiteProviders.length} مزود · ${_worksiteRequests.length} طلب · ${_auditLogs.length} سجل تدقيق';
    } catch (e) {
      _worksiteSyncStatus = 'تعذر المزامنة من Firestore: ${e.toString()}';
    } finally {
      _isSyncingWorksiteOps = false;
      notifyListeners();
    }
  }

  Future<bool> reviewWorksiteProvider({
    required String userId,
    required ProviderApprovalStatus decision,
    String? reason,
  }) async {
    final idx = _worksiteProviders.indexWhere((p) => p.profile.userId == userId);
    if (idx == -1) {
      _worksiteActionError = 'Provider $userId not found.';
      notifyListeners();
      return false;
    }

    final cleanReason = reason?.trim();
    if ((decision == ProviderApprovalStatus.rejected ||
            decision == ProviderApprovalStatus.suspended) &&
        (cleanReason == null || cleanReason.isEmpty)) {
      _worksiteActionError =
          'سبب الرفض أو الإيقاف إلزامي / Mandatory reason required for reject or suspend.';
      notifyListeners();
      return false;
    }

    _worksiteActionError = null;
    final current = _worksiteProviders[idx];
    final prevStatus = current.profile.approvalStatus;
    final reviewerId = _staffUid ?? 'admin_staff';
    final nowUtc = DateTime.now().toUtc();

    try {
      final result = await _backendGateway.callAdminReviewProvider(
        providerId: userId,
        decision: decision.value,
        reviewerId: reviewerId,
        reason: cleanReason,
      );

      final updatedProfile = current.profile.copyWith(
        approvalStatus: decision,
        rejectionReason: (decision == ProviderApprovalStatus.rejected ||
                decision == ProviderApprovalStatus.suspended)
            ? cleanReason
            : null,
        isAvailable: decision == ProviderApprovalStatus.approved
            ? current.profile.isAvailable
            : false,
        updatedAt: nowUtc,
      );

      _worksiteProviders[idx] = current.copyWith(
        profile: updatedProfile,
        reviewedBy: reviewerId,
        reviewedAtUtc: nowUtc,
      );

      await _writeStructuredAudit(
        action: 'provider_review',
        targetCollection: 'provider_profiles',
        targetEntityId: userId,
        targetLabel: 'provider_profiles/$userId (${current.profile.fullName})',
        previousState: {'approvalStatus': prevStatus.value},
        newState: {'approvalStatus': decision.value},
        beforeAfter:
            '${prevStatus.value} ← ${decision.value}${cleanReason != null && cleanReason.isNotEmpty ? ' ($cleanReason)' : ''}',
        reason: cleanReason,
        skipBackendWrite: result['_auditLoggedByServer'] == true,
      );

      notifyListeners();
      return true;
    } catch (e) {
      _worksiteActionError = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> verifyWorksitePaymentSettlement({
    required String requestId,
    required String transactionReference,
  }) async {
    final idx = _worksiteRequests.indexWhere((r) => r.id == requestId);
    if (idx == -1) {
      _worksiteActionError = 'Work request $requestId not found.';
      notifyListeners();
      return false;
    }

    final ref = transactionReference.trim();
    if (ref.isEmpty) {
      _worksiteActionError =
          'مرجع التحويل البنكي مطلوب / Transaction reference is required.';
      notifyListeners();
      return false;
    }

    final req = _worksiteRequests[idx];
    if (req.paymentSettlementStatus == PaymentSettlementStatus.verifiedSettled) {
      _worksiteActionError =
          'الدفعة موثقة ومسواة مسبقاً (غير قابلة للتعديل) / Payment is already verified_settled.';
      notifyListeners();
      return false;
    }
    if (req.paymentSettlementStatus !=
        PaymentSettlementStatus.transferProofSubmitted) {
      _worksiteActionError =
          'يتطلب التحقق وجود إيصال تحويل مرفوع (transfer_proof_submitted).';
      notifyListeners();
      return false;
    }

    _worksiteActionError = null;
    final adminUid = _staffUid ?? 'admin_staff';
    final prevPaymentStatus = req.paymentSettlementStatus;

    try {
      final result = await _backendGateway.callAdminModerateWorkRequest(
        requestId: requestId,
        action: 'verify_payment_settled',
        adminUid: adminUid,
        reason: 'Ref: $ref',
      );

      _worksiteRequests[idx] = req.copyWith(
        paymentSettlementStatus: PaymentSettlementStatus.verifiedSettled,
        paymentReference: ref,
        updatedAt: DateTime.now().toUtc(),
      );

      await _writeStructuredAudit(
        action: 'verify_payment_settled',
        targetCollection: 'work_requests',
        targetEntityId: requestId,
        targetLabel: 'work_requests/$requestId',
        previousState: {'paymentStatus': prevPaymentStatus.value},
        newState: {
          'paymentStatus': PaymentSettlementStatus.verifiedSettled.value,
          'paymentReference': ref,
        },
        beforeAfter:
            '${prevPaymentStatus.value} ← verified_settled (Ref: $ref)',
        reason: 'Ref: $ref',
        skipBackendWrite: result['_auditLoggedByServer'] == true,
      );

      if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
        unawaited(
          _notifyWorksiteParties(
            req: req,
            type: 'worksite',
            titleAr: 'تم اعتماد وتوثيق تسوية الدفع البنكي',
            titleEn: 'Bank Transfer Settlement Verified',
            bodyAr: 'تم التحقق من مرجع الدفع ($ref) لطلب التوريد: ${req.title}',
            bodyEn: 'Payment reference ($ref) verified for order: ${req.title}',
          ),
        );
      }

      notifyListeners();
      return true;
    } catch (e) {
      _worksiteActionError = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> moderateWorksiteRequestDispute({
    required String requestId,
    required String action,
    WorkRequestStatus? targetStatus,
    required String reason,
  }) async {
    final idx = _worksiteRequests.indexWhere((r) => r.id == requestId);
    if (idx == -1) {
      _worksiteActionError = 'Work request $requestId not found.';
      notifyListeners();
      return false;
    }

    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      _worksiteActionError =
          'سبب الإجراء الرقابي إلزامي / Mandatory moderation reason is required.';
      notifyListeners();
      return false;
    }

    final req = _worksiteRequests[idx];
    final WorkRequestStatus resolvedNextStatus;

    if (action == 'flag_dispute') {
      if (!WorkRequestStatusMachine.canTransition(
        req.status,
        WorkRequestStatus.disputed,
        actorRole: 'admin',
      )) {
        _worksiteActionError =
            'Cannot flag dispute from status ${req.status.value}.';
        notifyListeners();
        return false;
      }
      resolvedNextStatus = WorkRequestStatus.disputed;
    } else if (action == 'resolve_dispute') {
      if (req.status != WorkRequestStatus.disputed || targetStatus == null) {
        _worksiteActionError =
            'Dispute resolution requires disputed status and targetStatus.';
        notifyListeners();
        return false;
      }
      if (!WorkRequestStatusMachine.canTransition(
        req.status,
        targetStatus,
        actorRole: 'admin',
      )) {
        _worksiteActionError =
            'Invalid dispute resolution target ${targetStatus.value}.';
        notifyListeners();
        return false;
      }
      resolvedNextStatus = targetStatus;
    } else if (action == 'cancel') {
      if (!WorkRequestStatusMachine.canTransition(
        req.status,
        WorkRequestStatus.cancelled,
        actorRole: 'admin',
      )) {
        _worksiteActionError = 'Cannot cancel from status ${req.status.value}.';
        notifyListeners();
        return false;
      }
      resolvedNextStatus = WorkRequestStatus.cancelled;
    } else {
      _worksiteActionError = 'Unsupported moderation action: $action';
      notifyListeners();
      return false;
    }

    _worksiteActionError = null;
    final adminUid = _staffUid ?? 'admin_staff';

    try {
      final result = await _backendGateway.callAdminModerateWorkRequest(
        requestId: requestId,
        action: action,
        adminUid: adminUid,
        targetStatus: targetStatus?.value,
        reason: cleanReason,
      );

      _worksiteRequests[idx] = req.copyWith(
        status: resolvedNextStatus,
        disputeReason: action == 'flag_dispute' ? cleanReason : req.disputeReason,
        cancellationReason: action == 'cancel' ||
                (action == 'resolve_dispute' &&
                    resolvedNextStatus == WorkRequestStatus.cancelled)
            ? cleanReason
            : req.cancellationReason,
        updatedAt: DateTime.now().toUtc(),
      );

      await _writeStructuredAudit(
        action: 'moderate_$action',
        targetCollection: 'work_requests',
        targetEntityId: requestId,
        targetLabel: 'work_requests/$requestId',
        previousState: {'status': req.status.value},
        newState: {'status': resolvedNextStatus.value},
        beforeAfter:
            '${req.status.value} ← ${resolvedNextStatus.value} ($cleanReason)',
        reason: cleanReason,
        skipBackendWrite: result['_auditLoggedByServer'] == true,
      );

      if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
        unawaited(
          _notifyWorksiteParties(
            req: req,
            type: 'worksite',
            titleAr: 'تحديث إداري على طلب التوريد: ${req.title}',
            titleEn: 'Admin Update on Worksite Order: ${req.title}',
            bodyAr:
                'الحالة الجديدة: ${resolvedNextStatus.label(isArabic: true)} · السبب: $cleanReason',
            bodyEn:
                'New status: ${resolvedNextStatus.label(isArabic: false)} · Reason: $cleanReason',
          ),
        );
      }

      notifyListeners();
      return true;
    } catch (e) {
      _worksiteActionError = e.toString();
      notifyListeners();
      return false;
    }
  }

  static List<AdminWorksiteProviderRecord> _buildDevWorksiteProviders() {
    final now = DateTime.utc(2026, 11, 24, 18, 0);
    final providers = <AdminWorksiteProviderRecord>[
      AdminWorksiteProviderRecord(
        profile: ProviderProfile(
          id: 'prov_101',
          userId: 'prov_101',
          fullName: 'حمد سعيد الكواري',
          phone: '+96655112233',
          qidNumber: '28963401842',
          qidFrontUrl: 'https://storage.mashwar.sa/kyc/prov_101/qid_front.jpg',
          qidBackUrl: 'https://storage.mashwar.sa/kyc/prov_101/qid_back.jpg',
          selfieUrl: 'https://storage.mashwar.sa/kyc/prov_101/selfie.jpg',
          vehicleType: 'Pickup 1.5 Ton',
          vehiclePlate: 'السعودية 418920',
          serviceMunicipalities: const ['الصناعية الثانية', 'كافد', 'الرياض'],
          supplySpecialties: const ['معدات كهربائية', 'سباكة ومواسير'],
          approvalStatus: ProviderApprovalStatus.pending,
          createdAt: now.subtract(const Duration(hours: 5)),
          updatedAt: now.subtract(const Duration(hours: 5)),
        ),
        vehicleLicenseUrl:
            'https://storage.mashwar.sa/kyc/prov_101/istamara.jpg',
      ),
      AdminWorksiteProviderRecord(
        profile: ProviderProfile(
          id: 'prov_102',
          userId: 'prov_102',
          fullName: 'راشد ناصر الهاجري',
          phone: '+96633884411',
          qidNumber: '29463409115',
          qidFrontUrl: 'https://storage.mashwar.sa/kyc/prov_102/qid_front.jpg',
          qidBackUrl: 'https://storage.mashwar.sa/kyc/prov_102/qid_back.jpg',
          selfieUrl: 'https://storage.mashwar.sa/kyc/prov_102/selfie.jpg',
          vehicleType: 'Toyota Hilux 4x4',
          vehiclePlate: 'السعودية 602114',
          serviceMunicipalities: const ['جدة', 'الجبيل'],
          supplySpecialties: const ['مواد بناء', 'أدوات سلامة'],
          approvalStatus: ProviderApprovalStatus.pending,
          createdAt: now.subtract(const Duration(hours: 3)),
          updatedAt: now.subtract(const Duration(hours: 3)),
        ),
        vehicleLicenseUrl:
            'https://storage.mashwar.sa/kyc/prov_102/istamara.jpg',
      ),
      AdminWorksiteProviderRecord(
        profile: ProviderProfile(
          id: 'prov_103',
          userId: 'prov_103',
          fullName: 'سالم فهد المري',
          phone: '+96655990044',
          qidNumber: '28563405519',
          qidFrontUrl: 'https://storage.mashwar.sa/kyc/prov_103/qid_front.jpg',
          qidBackUrl: 'https://storage.mashwar.sa/kyc/prov_103/qid_back.jpg',
          selfieUrl: 'https://storage.mashwar.sa/kyc/prov_103/selfie.jpg',
          vehicleType: 'Nissan Navara',
          vehiclePlate: 'السعودية 219084',
          serviceMunicipalities: const ['الرياض', 'مكة المكرمة', 'كافد'],
          supplySpecialties: const ['معدات ميكانيكية'],
          approvalStatus: ProviderApprovalStatus.approved,
          rating: 4.8,
          completedJobsCount: 19,
          isAvailable: true,
          createdAt: now.subtract(const Duration(days: 12)),
          updatedAt: now.subtract(const Duration(days: 2)),
        ),
        vehicleLicenseUrl:
            'https://storage.mashwar.sa/kyc/prov_103/istamara.jpg',
        reviewedBy: 'admin_seed',
        reviewedAtUtc: now.subtract(const Duration(days: 10)),
      ),
      AdminWorksiteProviderRecord(
        profile: ProviderProfile(
          id: 'prov_104',
          userId: 'prov_104',
          fullName: 'طلال جاسم المناعي',
          phone: '+96666771122',
          qidNumber: '29163407781',
          qidFrontUrl: 'https://storage.mashwar.sa/kyc/prov_104/qid_front.jpg',
          qidBackUrl: 'https://storage.mashwar.sa/kyc/prov_104/qid_back.jpg',
          selfieUrl: 'https://storage.mashwar.sa/kyc/prov_104/selfie.jpg',
          vehicleType: 'Mitsubishi L200',
          vehiclePlate: 'السعودية 339105',
          serviceMunicipalities: const ['أبها'],
          approvalStatus: ProviderApprovalStatus.rejected,
          rejectionReason: 'صورة الوجه الخلفي للهوية الوطنية غير مقروءة',
          createdAt: now.subtract(const Duration(days: 4)),
          updatedAt: now.subtract(const Duration(days: 3)),
        ),
        reviewedBy: 'admin_seed',
        reviewedAtUtc: now.subtract(const Duration(days: 3)),
      ),
    ];

    final demoBundle = MashwarDemoCasesCatalog.build();
    final seenIds = providers.map((p) => p.profile.userId).toSet();
    for (final entry in demoBundle.providers) {
      if (seenIds.add(entry.profile.userId)) {
        providers.add(
          AdminWorksiteProviderRecord(
            profile: entry.profile,
            vehicleLicenseUrl: entry.vehicleLicenseUrl,
            reviewedBy: entry.reviewedBy,
            reviewedAtUtc: entry.reviewedAtUtc,
            hasVerificationRecord: entry.hasVerificationRecord,
          ),
        );
      }
    }
    return providers;
  }

  static List<WorkRequest> _buildDevWorksiteRequests() {
    final now = DateTime.utc(2026, 11, 24, 18, 0);
    final requests = <WorkRequest>[
      WorkRequest(
        id: 'req_ws_901',
        requesterId: 'biz_almadar',
        requesterName: 'م. فهد المري (شركة المدار)',
        title: 'توريد لوحات قواطع كهربائية وكابلات 16mm',
        description: 'طلب توريد عاجل من مورد الكهرباء المعتمد إلى موقع أبراج كافد.',
        pickupLocation: 'الصناعية الثانية - شارع 14',
        dropoffWorksite: 'مشروع أبراج كافد - البوابة 3',
        municipality: 'منطقة عسير / كافد',
        estimatedItemsCostMinor: MoneyMinor.fromMajorQar(650),
        maxItemsCapMinor: MoneyMinor.fromMajorQar(800),
        deliveryFeeBudgetMinor: MoneyMinor.fromMajorQar(65),
        agreedFeeMinor: MoneyMinor.fromMajorQar(65),
        status: WorkRequestStatus.deliveredPendingConfirmation,
        paymentMethod: PaymentMethod.bankTransferManual,
        paymentSettlementStatus: PaymentSettlementStatus.transferProofSubmitted,
        paymentProofUrl: 'https://storage.mashwar.sa/proofs/req_ws_901_snb.jpg',
        assignedProviderId: 'prov_103',
        assignedProviderName: 'سالم فهد المري',
        createdAt: now.subtract(const Duration(hours: 6)),
        updatedAt: now.subtract(const Duration(minutes: 45)),
      ),
      WorkRequest(
        id: 'req_ws_902',
        requesterId: 'biz_gulf_mep',
        requesterName: 'شركة الخليج للمقاولات',
        title: 'قطع سباكة وصمامات ضغط عالي 2 إنش',
        description: 'توريد 12 صمام نحاسي مع وصلات تثبيت.',
        pickupLocation: 'طريق الخرج - سوق الحديد',
        dropoffWorksite: 'موقع جدة اللوجستي',
        municipality: 'المنطقة الشرقية',
        estimatedItemsCostMinor: MoneyMinor.fromMajorQar(420),
        maxItemsCapMinor: MoneyMinor.fromMajorQar(500),
        deliveryFeeBudgetMinor: MoneyMinor.fromMajorQar(50),
        agreedFeeMinor: MoneyMinor.fromMajorQar(45),
        status: WorkRequestStatus.disputed,
        paymentMethod: PaymentMethod.bankTransferManual,
        paymentSettlementStatus: PaymentSettlementStatus.disputed,
        paymentProofUrl: 'https://storage.mashwar.sa/proofs/req_ws_902_rjhi.jpg',
        disputeReason: 'اختلاف مواصفات الصمامات عن الفاتورة المرفوعة',
        assignedProviderId: 'prov_103',
        assignedProviderName: 'سالم فهد المري',
        createdAt: now.subtract(const Duration(days: 1)),
        updatedAt: now.subtract(const Duration(hours: 2)),
      ),
      WorkRequest(
        id: 'req_ws_903',
        requesterId: 'biz_adv_build',
        requesterName: 'شركة البناء المتقدم',
        title: 'خوذ سلامة وأحذية موقع (20 طقم)',
        description: 'مستلزمات HSE قياسية للموقع الشمالي.',
        pickupLocation: 'الصناعية الثانية - بوابة 7',
        dropoffWorksite: 'حي النرجس بالرياض - موقع B',
        municipality: 'منطقة الرياض',
        estimatedItemsCostMinor: MoneyMinor.fromMajorQar(1100),
        maxItemsCapMinor: MoneyMinor.fromMajorQar(1250),
        deliveryFeeBudgetMinor: MoneyMinor.fromMajorQar(75),
        status: WorkRequestStatus.open,
        paymentMethod: PaymentMethod.cashOnDelivery,
        paymentSettlementStatus: PaymentSettlementStatus.unpaid,
        offerCount: 2,
        createdAt: now.subtract(const Duration(hours: 2)),
        updatedAt: now.subtract(const Duration(hours: 1)),
      ),
      WorkRequest(
        id: 'req_ws_904',
        requesterId: 'biz_rayyan_eng',
        requesterName: 'مؤسسة مكة المكرمة الهندسية',
        title: 'مضخة مياه غاطسة مع خرطوم 25 متر',
        description: 'مضخة طوارئ لموقع الدمام الساحلي.',
        pickupLocation: 'المنطقة الصناعية الثانية',
        dropoffWorksite: 'مشروع الدمام الساحلي',
        municipality: 'المنطقة الشرقية',
        estimatedItemsCostMinor: MoneyMinor.fromMajorQar(890),
        maxItemsCapMinor: MoneyMinor.fromMajorQar(950),
        deliveryFeeBudgetMinor: MoneyMinor.fromMajorQar(90),
        agreedFeeMinor: MoneyMinor.fromMajorQar(85),
        status: WorkRequestStatus.completed,
        paymentMethod: PaymentMethod.bankTransferManual,
        paymentSettlementStatus: PaymentSettlementStatus.verifiedSettled,
        paymentReference: 'SNB-2026-77419',
        assignedProviderId: 'prov_103',
        assignedProviderName: 'سالم فهد المري',
        isHandoverVerified: true,
        createdAt: now.subtract(const Duration(days: 2)),
        updatedAt: now.subtract(const Duration(days: 1)),
      ),
    ];

    final demoBundle = MashwarDemoCasesCatalog.build();
    final seenIds = requests.map((r) => r.id).toSet();
    for (final extra in demoBundle.requests) {
      if (seenIds.add(extra.id)) {
        requests.add(extra);
      }
    }
    return requests;
  }

  // Landing Page Investor & Partner Inquiries (Firebase investor_inquiries)
  bool _isSyncingInquiries = false;
  String? _inquiriesSyncStatus;
  List<AdminInvestorInquiry> _inquiries = [
    const AdminInvestorInquiry(
      id: 'monshaat2026a1',
      fullName: 'طارق المنصور / Tariq Al-Mansoor',
      organization: 'Startup Saudi / Monsha\'at Venture',
      email: 'tariq.mansoor@monshaat.gov.sa',
      phone: '+966 55 128 8401',
      inquiryType: 'جلسة عرض ومراجعة النموذج المالي (Startup Saudi / VC)',
      notes: 'مراجعة أرقام M21 التعادل وخطة استقطاب المنفذين بالصناعية الثانية.',
      lang: 'ar',
      source: 'landing_page',
      pageUrl: 'https://mashwar-sa.vercel.app/#contact',
      status: 'new',
      createdAtIso: '2026-11-24T14:10:00Z',
    ),
    const AdminInvestorInquiry(
      id: 'kacst2026b2',
      fullName: 'Nadia Al-Qahtani',
      organization: 'The Garage / KACST Tech Review',
      email: 'n.alqahtani@kacst.gov.sa',
      phone: '+966 54 454 7120',
      inquiryType: 'Request iOS TestFlight / Android APK Build',
      notes: 'Requested reviewer TestFlight invite and Firebase security rules walk-through.',
      lang: 'en',
      source: 'landing_page',
      pageUrl: 'https://mashwar-sa.vercel.app/#contact',
      status: 'contacted',
      createdAtIso: '2026-11-23T11:25:00Z',
    ),
    const AdminInvestorInquiry(
      id: 'b2b2026c3',
      fullName: 'م. خالد العطية',
      organization: 'شركة المدار للمقاولات - كافد',
      email: 'khaled@almadar-contracting.sa',
      phone: '+966 50 312 2901',
      inquiryType: 'شراكة تجارية وتوريد مواقع في السعودية (B2B Pilot)',
      notes: 'توريد قطع غيار ومعدات خفيفة يومياً بين الصناعية الثانية وكافد.',
      lang: 'ar',
      source: 'landing_page',
      pageUrl: 'https://mashwar-sa.vercel.app/#contact',
      status: 'new',
      createdAtIso: '2026-11-22T09:40:00Z',
    ),
  ];

  bool get isSyncingInquiries => _isSyncingInquiries;
  String? get inquiriesSyncStatus => _inquiriesSyncStatus;
  List<AdminInvestorInquiry> get inquiries => _inquiries;
  int get newInquiriesCount =>
      _inquiries.where((inq) => inq.status == 'new').length;

  void addInquiryRecord(AdminInvestorInquiry item) {
    _inquiries = [
      item,
      ..._inquiries.where((existing) => existing.id != item.id),
    ];
    _recordAudit(
      action: 'تسجيل طلب تواصل جديد',
      target: '${item.fullName} (${item.organization})',
      beforeAfter: 'جديد (#${item.shortRef})',
    );
    notifyListeners();
  }

  Future<void> syncInquiriesFromFirestore() async {
    _isSyncingInquiries = true;
    notifyListeners();

    try {
      if (Firebase.apps.isEmpty) {
        _inquiriesSyncStatus =
            'وضع المعاينة المحلية — افتح Firestore Console لاستعراض السجلات المباشرة في ${FirebaseConfig.projectId}';
        return;
      }

      final snapshot = await FirebaseFirestore.instance
          .collection(FirestoreCollections.investorInquiries)
          .orderBy('createdAtIso', descending: true)
          .limit(100)
          .get()
          .timeout(const Duration(seconds: 12));

      if (snapshot.docs.isNotEmpty) {
        final cloudItems = snapshot.docs.map((doc) {
          final data = Map<String, dynamic>.from(doc.data());
          data['id'] = doc.id;
          return AdminInvestorInquiry.fromJson(data);
        }).toList();
        _inquiries = cloudItems;
        _inquiriesSyncStatus =
            'تمت المزامنة مع ${FirebaseConfig.projectId}: ${cloudItems.length} سجل مباشر';
      } else {
        if (AppEnvironment.isFirebaseRuntimeActive && !isDevMockMode) {
          _inquiries = <AdminInvestorInquiry>[];
        }
        _inquiriesSyncStatus =
            'متصل بـ ${FirebaseConfig.projectId} — لا توجد طلبات سحابية محفوظة بعد';
      }

      _recordAudit(
        action: 'مزامنة طلبات المستثمرين من Firebase',
        target: FirestoreCollections.investorInquiries,
        beforeAfter: 'عدد السجلات: ${_inquiries.length}',
      );
    } catch (e) {
      _inquiriesSyncStatus =
          'يتطلب القراءة المباشرة من Firestore جلسة مشرف مصادقة (isAdmin) أو المراجعة من Firebase Console.';
    } finally {
      _isSyncingInquiries = false;
      notifyListeners();
    }
  }

  Future<void> updateInquiryStatus(
    String inquiryId,
    String newStatus, {
    String? note,
    String? adminNotes,
  }) async {
    final idx = _inquiries.indexWhere((i) => i.id == inquiryId);
    if (idx == -1) return;

    final rawAdminNote = adminNotes ?? note;
    final clampedAdminNote = rawAdminNote == null
        ? null
        : (rawAdminNote.trim().length > 2000
            ? rawAdminNote.trim().substring(0, 2000)
            : rawAdminNote.trim());

    final prev = _inquiries[idx];
    // Keep visitor's original `notes` read-only and intact; store admin
    // follow-up remarks exclusively in `adminNotes`.
    final updated = prev.copyWith(
      status: newStatus,
      adminNotes: clampedAdminNote,
    );
    _inquiries[idx] = updated;

    _recordAudit(
      action: 'تحديث حالة طلب مستثمر',
      target: '${prev.fullName} (#${prev.shortRef})',
      beforeAfter: '${prev.status} ← $newStatus',
    );
    notifyListeners();

    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.investorInquiries)
            .doc(inquiryId)
            .update({
          'status': newStatus,
          if (clampedAdminNote != null) 'adminNotes': clampedAdminNote,
        });
      } catch (e) {
        _lastError = 'updateInquiryStatus($inquiryId): $e';
        notifyListeners();
      }
    }
  }

  Future<bool> deleteInquiry(String inquiryId) async {
    final idx = _inquiries.indexWhere((i) => i.id == inquiryId);
    final removed = idx != -1 ? _inquiries[idx] : null;
    if (idx != -1) {
      _inquiries = List<AdminInvestorInquiry>.from(_inquiries)..removeAt(idx);
      notifyListeners();
    }
    if (_isLiveProductionMetrics && Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.investorInquiries)
            .doc(inquiryId)
            .delete();
      } catch (e) {
        if (removed != null) {
          final restored = List<AdminInvestorInquiry>.from(_inquiries);
          restored.insert(idx.clamp(0, restored.length), removed);
          _inquiries = restored;
        }
        _lastError = 'deleteInquiry($inquiryId): $e';
        notifyListeners();
        return false;
      }
    }
    _recordAudit(
      action: 'حذف طلب تواصل / مستثمر',
      target: removed != null
          ? '${removed.fullName} (#${removed.shortRef})'
          : inquiryId,
      beforeAfter: '${removed?.status ?? 'new'} ← deleted',
    );
    notifyListeners();
    return true;
  }

  // ---------------------------------------------------------------------------
  // Real-Time Multi-Collection Firestore Streams (Admin Portal + Consumer Config)
  // ---------------------------------------------------------------------------

  static String _clampText(String value, int maxLen) {
    final trimmed = value.trim();
    if (trimmed.length <= maxLen) return trimmed;
    return trimmed.substring(0, maxLen);
  }

  static dynamic _normalizeStreamValue(dynamic value) {
    if (value is Timestamp) {
      return value.toDate().toUtc().toIso8601String();
    }
    if (value is DateTime) {
      return value.toUtc().toIso8601String();
    }
    if (value is Map) {
      return value.map(
        (k, v) => MapEntry(k.toString(), _normalizeStreamValue(v)),
      );
    }
    if (value is Iterable) {
      return value.map(_normalizeStreamValue).toList();
    }
    return value;
  }

  static Map<String, dynamic> _normalizeSnapshotDoc(
    String id,
    Map<String, dynamic> raw,
  ) {
    final out = <String, dynamic>{};
    for (final entry in raw.entries) {
      out[entry.key] = _normalizeStreamValue(entry.value);
    }
    if ((out['id'] ?? '').toString().trim().isEmpty) {
      out['id'] = id;
    }
    return out;
  }

  static DateTime? _parseAnyDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw.toUtc();
    if (raw is Timestamp) return raw.toDate().toUtc();
    final str = raw.toString().trim();
    if (str.isEmpty) return null;
    return DateTime.tryParse(str)?.toUtc();
  }

  static String _maskPhone(String raw) {
    final clean = raw.trim();
    if (clean.length <= 4) return clean.isEmpty ? '—' : clean;
    final visible = clean.substring(0, (clean.length - 4).clamp(2, 6));
    return '$visible ****';
  }

  static String _maskQid(String? raw) {
    final clean = (raw ?? '').trim();
    if (clean.length < 6) return clean.isEmpty ? '—' : clean;
    return '${clean.substring(0, 3)}•••••${clean.substring(clean.length - 3)}';
  }

  static String _formatShortDateTime(DateTime? dt) {
    if (dt == null) return 'حديثاً';
    final local = dt.toLocal();
    final mm = local.minute.toString().padLeft(2, '0');
    return '${local.month}/${local.day} ${local.hour}:$mm';
  }

  /// Starts lightweight real-time Firestore listeners for `platform_config/global`
  /// immediately (even before login so Maintenance Mode & Broadcast Banner work
  /// pre-auth), and attaches auth-scoped streams (`feature_flags`, `service_catalog`,
  /// `corridors`) once signed in.
  void startConsumerConfigStream() {
    if (_isTestingFixture || isDevMockMode || Firebase.apps.isEmpty) return;
    if (_isConsumerConfigStreamActive) return;
    _isConsumerConfigStreamActive = true;

    final db = FirebaseFirestore.instance;

    // 1. Public pre-login stream: `platform_config/global` (allowed unauthenticated).
    _consumerGlobalConfigSub?.cancel();
    _consumerGlobalConfigSub = db
        .collection(FirestoreCollections.platformConfig)
        .doc('global')
        .snapshots()
        .listen(
      (doc) {
        if (doc.exists && doc.data() != null) {
          _applyPlatformConfigDoc(
            _normalizeSnapshotDoc(doc.id, doc.data()!),
          );
          notifyListeners();
        }
      },
      onError: (Object err) {
        _lastStreamError = 'platform_config/global: $err';
        notifyListeners();
      },
    );

    void attachAuthStreams() {
      for (final sub in _consumerConfigSubs) {
        sub.cancel();
      }
      _consumerConfigSubs.clear();
      _consumerConfigSubs.add(
        db.collection(FirestoreCollections.featureFlags).limit(100).snapshots().listen(
          (snap) {
            _applyFeatureFlagsDocs(
              snap.docs.map((d) => _normalizeSnapshotDoc(d.id, d.data())).toList(),
            );
            notifyListeners();
          },
          onError: (Object err) {
            _lastStreamError = 'feature_flags: $err';
            notifyListeners();
          },
        ),
      );
      _consumerConfigSubs.add(
        db.collection(FirestoreCollections.serviceCatalog).limit(100).snapshots().listen(
          (snap) {
            _applyServiceCatalogDocs(
              snap.docs.map((d) => _normalizeSnapshotDoc(d.id, d.data())).toList(),
            );
            notifyListeners();
          },
          onError: (Object err) {
            _lastStreamError = 'service_catalog: $err';
            notifyListeners();
          },
        ),
      );
      _consumerConfigSubs.add(
        db.collection(FirestoreCollections.corridors).limit(100).snapshots().listen(
          (snap) {
            _applyCorridorsDocs(
              snap.docs.map((d) => _normalizeSnapshotDoc(d.id, d.data())).toList(),
            );
            notifyListeners();
          },
          onError: (Object err) {
            _lastStreamError = 'corridors: $err';
            notifyListeners();
          },
        ),
      );
    }

    void detachAuthStreams() {
      for (final sub in _consumerConfigSubs) {
        sub.cancel();
      }
      _consumerConfigSubs.clear();
    }

    if (fb_auth.FirebaseAuth.instance.currentUser != null) {
      attachAuthStreams();
    }
    _consumerAuthSub?.cancel();
    _consumerAuthSub =
        fb_auth.FirebaseAuth.instance.authStateChanges().listen((user) {
      if (!_isConsumerConfigStreamActive) return;
      if (user != null) {
        attachAuthStreams();
      } else {
        detachAuthStreams();
      }
    });
  }

  /// Stops Consumer App platform configuration streams.
  void stopConsumerConfigStream() {
    _isConsumerConfigStreamActive = false;
    _consumerAuthSub?.cancel();
    _consumerAuthSub = null;
    _consumerGlobalConfigSub?.cancel();
    _consumerGlobalConfigSub = null;
    for (final sub in _consumerConfigSubs) {
      sub.cancel();
    }
    _consumerConfigSubs.clear();
  }

  /// Starts real-time `.snapshots()` listeners across all 17 Admin operational collections.
  void startRealtimeAdminStreams() {
    if (_isTestingFixture || isDevMockMode || Firebase.apps.isEmpty) return;
    if (_isRealtimeAdminStreamsActive) return;
    _isRealtimeAdminStreamsActive = true;

    final db = FirebaseFirestore.instance;

    void listenCollection(
      Query<Map<String, dynamic>> query,
      void Function(QuerySnapshot<Map<String, dynamic>> snap) onData, {
      String? label,
      Query<Map<String, dynamic>> Function()? fallbackQuery,
    }) {
      late StreamSubscription<QuerySnapshot<Map<String, dynamic>>> sub;
      sub = query.snapshots().listen(
        onData,
        onError: (Object err) {
          if (fallbackQuery != null) {
            final fbSub = fallbackQuery().snapshots().listen(
              onData,
              onError: (Object fbErr) {
                _lastStreamError =
                    '${label ?? 'stream'}: $fbErr';
                notifyListeners();
              },
            );
            _adminStreamSubs.add(fbSub);
          } else {
            _lastStreamError = '${label ?? 'stream'}: $err';
            notifyListeners();
          }
        },
      );
      _adminStreamSubs.add(sub);
    }

    // 1. users
    listenCollection(
      db.collection(FirestoreCollections.users).limit(250),
      (snap) {
        _userCreatedAtById.clear();
        _userMetaById.clear();
        _users
          ..clear()
          ..addAll(snap.docs.map((d) {
            final data = _normalizeSnapshotDoc(d.id, d.data());
            _userMetaById[d.id] = data;
            final createdAt = _parseAnyDate(data['createdAt']);
            if (createdAt != null) _userCreatedAtById[d.id] = createdAt;
            final phone = (data['phone'] ?? '').toString();
            final isVerified = data['isVerified'] == true;
            final verStatus =
                (data['idVerificationStatus'] ?? 'unverified').toString();
            final acctStatus =
                (data['accountStatus'] ?? '').toString().toLowerCase();
            // Decouple KYC rejection from account suspension: only explicit
            // accountStatus values mark a user as Banned or Suspended.
            final String uiStatus;
            if (acctStatus == 'banned') {
              uiStatus = 'محظور';
            } else if (acctStatus == 'suspended') {
              uiStatus = 'موقوف';
            } else {
              uiStatus = 'نشط';
            }
            final String qidLabel;
            if (isVerified || verStatus == 'verified') {
              qidLabel = 'هوية وطنية موثقة';
            } else if (verStatus == 'underReview') {
              qidLabel = 'قيد المراجعة';
            } else if (verStatus == 'rejected') {
              qidLabel = 'مرفوض';
            } else {
              qidLabel = 'غير موثق';
            }
            final ridesCompleted =
                (data['completedRides'] as num?)?.toInt() ?? 0;
            final rawRole = (data['role'] ?? '').toString().trim();
            final roleText = rawRole.isNotEmpty
                ? rawRole
                : (isVerified ? 'راكب وسائق' : 'راكب');
            final email = (data['email'] ?? '').toString().trim();
            final rawCity = (data['city'] ??
                    data['region'] ??
                    data['governorate'] ??
                    '')
                .toString()
                .trim();
            final city = rawCity.isNotEmpty ? rawCity : 'الرياض';
            final rawAvatar = (data['avatarUrl'] ??
                    data['photoUrl'] ??
                    data['photoURL'] ??
                    data['avatar'] ??
                    '')
                .toString()
                .trim();
            final lastActiveDt =
                _parseAnyDate(data['lastActiveAt'] ?? data['updatedAt']);
            final rawCaps = data['capabilities'];
            Map<String, bool>? parsedCaps;
            if (rawCaps is Map) {
              parsedCaps = <String, bool>{};
              rawCaps.forEach((k, v) {
                final key = k.toString().trim();
                if (key.isNotEmpty) {
                  parsedCaps![key] = v == true;
                }
              });
            }
            return AdminUserItem(
              id: d.id,
              fullName: (data['fullName'] ?? data['email'] ?? d.id).toString(),
              maskedPhone: _maskPhone(phone),
              rawPhone: phone,
              role: roleText,
              status: uiStatus,
              registeredDate: _formatShortDateTime(createdAt),
              rideCount: ridesCompleted,
              strikesCount: (data['strikesCount'] as num?)?.toInt() ?? 0,
              currentStrikeReason: data['suspensionReason']?.toString() ??
                  data['idRejectionReason']?.toString(),
              internalNotes: data['internalNotes']?.toString(),
              walletBalanceQar:
                  (data['walletBalance'] as num?)?.toDouble() ?? 0.0,
              qidStatus: qidLabel,
              idFrontImage: data['idFrontImage']?.toString(),
              idBackImage: data['idBackImage']?.toString(),
              selfieImage: data['selfieImage']?.toString(),
              email: email,
              city: city,
              avatarUrl: rawAvatar.isNotEmpty ? rawAvatar : null,
              lastActiveAt: lastActiveDt != null
                  ? _formatShortDateTime(lastActiveDt)
                  : null,
              capabilities: parsedCaps,
              parcelsCount: (data['parcelsCount'] as num?)?.toInt() ?? 0,
              workRequestsCount:
                  (data['workRequestsCount'] as num?)?.toInt() ?? 0,
              boardAdsCount: (data['boardAdsCount'] as num?)?.toInt() ?? 0,
            );
          }));
        _rebuildDriverRequestsFromCache();
        _recomputeLiveDerivedMetrics();
        notifyListeners();
      },
      label: FirestoreCollections.users,
    );

    // 2. driver_verifications
    listenCollection(
      db.collection(FirestoreCollections.driverVerifications).limit(200),
      (snap) {
        _rawDriverVerifications = snap.docs
            .map((d) => _normalizeSnapshotDoc(d.id, d.data()))
            .toList();
        _rebuildDriverRequestsFromCache();
        notifyListeners();
      },
      label: FirestoreCollections.driverVerifications,
    );

    // 3 & 4. provider_profiles & provider_verifications
    listenCollection(
      db.collection(FirestoreCollections.providerProfiles).limit(200),
      (snap) {
        _rawProviderProfiles = snap.docs
            .map((d) => _normalizeSnapshotDoc(d.id, d.data()))
            .toList();
        _rebuildWorksiteProvidersFromCache();
        _recomputeLiveDerivedMetrics();
        notifyListeners();
      },
      label: FirestoreCollections.providerProfiles,
    );
    listenCollection(
      db.collection(FirestoreCollections.providerVerifications).limit(200),
      (snap) {
        _rawProviderVerifications = snap.docs
            .map((d) => _normalizeSnapshotDoc(d.id, d.data()))
            .toList();
        _rebuildWorksiteProvidersFromCache();
        _rebuildDriverRequestsFromCache();
        _recomputeLiveDerivedMetrics();
        notifyListeners();
      },
      label: FirestoreCollections.providerVerifications,
    );

    // 5. rides
    listenCollection(db.collection(FirestoreCollections.rides).limit(250), (snap) {
      _rideCreatedAtById.clear();
      _rideMetaById.clear();
      _rides
        ..clear()
        ..addAll(snap.docs.map((d) {
          final data = _normalizeSnapshotDoc(d.id, d.data());
          _rideMetaById[d.id] = data;
          final createdAt = _parseAnyDate(data['createdAt']);
          if (createdAt != null) _rideCreatedAtById[d.id] = createdAt;
          final rawStatus = (data['status'] ?? 'active').toString();
          final remSeats = (data['remainingSeats'] as num?)?.toInt() ?? 0;
          final totSeats = (data['totalSeats'] as num?)?.toInt() ?? remSeats;
          final String uiStatus;
          if (rawStatus == 'cancelled') {
            uiStatus = 'ملغاة';
          } else if (rawStatus == 'completed') {
            uiStatus = 'مكتملة الحجز';
          } else if (rawStatus == 'in_transit') {
            uiStatus = 'جارية';
          } else {
            uiStatus = remSeats == 0 ? 'مكتملة الحجز' : 'منشورة';
          }
          final fromCity = (data['fromCity'] ?? '').toString();
          final toCity = (data['toCity'] ?? '').toString();
          return AdminRideItem(
            id: d.id,
            driver: (data['driverName'] ?? 'Driver').toString(),
            route: '$fromCity ← $toCity',
            time:
                '${data['departureDate'] ?? ''} ${data['departureTime'] ?? ''}'.trim(),
            seats: '$remSeats / $totSeats',
            status: uiStatus,
            governorate: _inferMunicipality(fromCity, toCity),
          );
        }));
      _recomputeLiveDerivedMetrics();
      notifyListeners();
    });

    // 6. bookings
    listenCollection(
      db.collection(FirestoreCollections.bookings).limit(300),
      (snap) {
        _bookingCreatedAtById.clear();
        _bookingMetaById.clear();
        _bookings
          ..clear()
          ..addAll(snap.docs.map((d) {
            final data = _normalizeSnapshotDoc(d.id, d.data());
            _bookingMetaById[d.id] = data;
            final createdAt = _parseAnyDate(data['createdAt']);
            if (createdAt != null) _bookingCreatedAtById[d.id] = createdAt;
            final rawStatus = (data['status'] ?? 'pending').toString();
            final String uiStatus;
            switch (rawStatus) {
              case 'confirmed':
              case 'active':
                uiStatus = 'مؤكد';
                break;
              case 'completed':
                uiStatus = 'مكتمل';
                break;
              case 'cancelled':
                uiStatus = 'ملغى';
                break;
              default:
                uiStatus = 'قيد الانتظار';
            }
            final pickup = (data['pickupLocation'] ?? '').toString();
            final dropoff = (data['dropoffLocation'] ?? '').toString();
            final rideMeta = _rideMetaById[(data['rideId'] ?? '').toString()];
            final driverName =
                (rideMeta?['driverName'] ?? data['driverId'] ?? '—').toString();
            return AdminBookingItem(
              id: d.id,
              passenger: (data['passengerName'] ?? 'Passenger').toString(),
              driver: driverName,
              route: '$pickup ← $dropoff',
              time: _formatShortDateTime(createdAt),
              seats: (data['seats'] as num?)?.toInt() ?? 1,
              fare: (data['totalPrice'] as num?)?.toDouble() ?? 0.0,
              status: uiStatus,
              governorate: _inferMunicipality(pickup, dropoff),
            );
          }));
        _recomputeLiveDerivedMetrics();
        notifyListeners();
      },
    );

    // 7. parcels
    listenCollection(
      db.collection(FirestoreCollections.parcels).limit(250),
      (snap) {
        _parcelCreatedAtById.clear();
        _parcelMetaById.clear();
        _parcels
          ..clear()
          ..addAll(snap.docs.map((d) {
            final data = _normalizeSnapshotDoc(d.id, d.data());
            _parcelMetaById[d.id] = data;
            final createdAt = _parseAnyDate(data['createdAt']);
            if (createdAt != null) _parcelCreatedAtById[d.id] = createdAt;
            final rawStatus = (data['status'] ?? 'requested').toString();
            final String uiStatus;
            switch (rawStatus) {
              case 'delivered':
                uiStatus = 'تم التسليم';
                break;
              case 'inTransit':
              case 'handedOver':
                uiStatus = 'في الطريق';
                break;
              case 'disputed':
                uiStatus = 'متنازع عليه';
                break;
              case 'cancelled':
                uiStatus = 'ملغى';
                break;
              default:
                uiStatus = 'قيد الانتظار';
            }
            final fromCity = (data['fromCity'] ?? '').toString();
            final toCity = (data['toCity'] ?? '').toString();
            return AdminParcelItem(
              id: d.id,
              sender: (data['senderName'] ?? data['senderId'] ?? 'Sender')
                  .toString(),
              receiver: (data['receiverName'] ?? 'Receiver').toString(),
              driver: (data['driverName'] ?? '—').toString(),
              route: (data['route'] ?? '$fromCity ← $toCity').toString(),
              item: (data['description'] ?? 'Parcel').toString(),
              fee: (data['fee'] as num?)?.toDouble() ?? 0.0,
              pin: (data['pickupOtp'] ?? '—').toString(),
              status: uiStatus,
              governorate: _inferMunicipality(fromCity, toCity),
            );
          }));
        _recomputeLiveDerivedMetrics();
        notifyListeners();
      },
    );

    // 8. board_ads
    listenCollection(
      db.collection(FirestoreCollections.boardAds).limit(200),
      (snap) {
        _boardAdCreatedAtById.clear();
        _boardAds
          ..clear()
          ..addAll(snap.docs.map((d) {
            final data = _normalizeSnapshotDoc(d.id, d.data());
            final createdAt = _parseAnyDate(data['createdAt']);
            if (createdAt != null) _boardAdCreatedAtById[d.id] = createdAt;
            return BoardAdModel.fromJson(data);
          }));
        _recomputeLiveDerivedMetrics();
        notifyListeners();
      },
    );

    // 9. work_requests
    listenCollection(
      db.collection(FirestoreCollections.workRequests).limit(250),
      (snap) {
        _worksiteRequests = snap.docs.map((d) {
          final normalized = _normalizeSnapshotDoc(d.id, d.data());
          normalized['pickupLocation'] =
              _formatLocationField(normalized['pickupLocation']);
          normalized['dropoffWorksite'] = _formatLocationField(
            normalized['dropoffWorksite'] ?? normalized['deliveryLocation'],
          );
          return WorkRequest.fromJson(normalized);
        }).toList();
        _worksiteSyncStatus =
            'متصل حياً: ${_worksiteProviders.length} مزود · ${_worksiteRequests.length} طلب توريد';
        _recomputeLiveDerivedMetrics();
        notifyListeners();
      },
    );

    // 10. disputes
    listenCollection(
      db.collection(FirestoreCollections.disputes).limit(200),
      (snap) {
        _disputeMetaById.clear();
        _disputes
          ..clear()
          ..addAll(snap.docs.map((d) {
            final data = _normalizeSnapshotDoc(d.id, d.data());
            _disputeMetaById[d.id] = data;
            final rawStatus = (data['status'] ?? 'open').toString();
            final String uiStatus;
            if (rawStatus == 'resolved' ||
                rawStatus == 'closed' ||
                rawStatus == 'rejected' ||
                rawStatus == 'محلول') {
              uiStatus = 'محلول';
            } else if (rawStatus == 'underReview' ||
                rawStatus == 'قيد المراجعة') {
              uiStatus = 'قيد المراجعة';
            } else {
              uiStatus = 'مفتوح';
            }
            final rawTimeline = data['timeline'];
            final timeline = rawTimeline is List
                ? rawTimeline.map((e) => e.toString()).toList()
                : <String>[
                    if ((data['description'] ?? '').toString().trim().isNotEmpty)
                      data['description'].toString().trim(),
                  ];
            final category = (data['category'] ?? 'نزاع').toString();
            return AdminDisputeItem(
              id: d.id,
              type: (data['type'] ?? 'طرد').toString(),
              category: category,
              complainantName:
                  (data['complainantName'] ?? data['complainantId'] ?? 'User')
                      .toString(),
              againstName:
                  (data['againstName'] ?? data['respondentId'] ?? '—')
                      .toString(),
              parcelOrRideDetails:
                  (data['parcelOrRideDetails'] ?? data['description'] ?? '—')
                      .toString(),
              status: uiStatus,
              assignedTo: data['assignedTo']?.toString(),
              timeline: timeline.isEmpty ? ['تم فتح البلاغ'] : timeline,
              resolutionDecision: data['resolutionDecision']?.toString(),
              internalNote: data['internalNote']?.toString(),
              isSosPriority: category.toLowerCase().contains('sos') ||
                  category.contains('طوارئ'),
              linkedEscrowId: data['referenceId']?.toString(),
            );
          }));
        notifyListeners();
      },
    );

    // 11. escrow_holds
    listenCollection(
      db.collection(FirestoreCollections.escrowHolds).limit(200),
      (snap) {
        _escrowMetaById.clear();
        _escrowItems
          ..clear()
          ..addAll(snap.docs.map((d) {
            final data = _normalizeSnapshotDoc(d.id, d.data());
            _escrowMetaById[d.id] = data;
            final fee = (data['serviceFee'] as num?)?.toDouble() ??
                (data['amount'] as num?)?.toDouble() ??
                0.0;
            final budget = (data['itemBudget'] as num?)?.toDouble() ?? 0.0;
            final reqUid =
                (data['requesterId'] ?? data['payerId'] ?? '').toString().trim();
            final provUid =
                (data['providerId'] ?? data['payeeId'] ?? '').toString().trim();
            final reqName = (_userMetaById[reqUid]?['fullName'] ??
                    (reqUid.isNotEmpty ? reqUid : '—'))
                .toString();
            final provName = (_userMetaById[provUid]?['fullName'] ??
                    (provUid.isNotEmpty ? provUid : '—'))
                .toString();
            final receiptUrl = data['receiptImageUrl']?.toString();
            return AdminEscrowLedgerItem(
              id: d.id,
              serviceCode: (data['referenceType'] ?? 'service').toString(),
              serviceTitleAr: (data['notes'] ?? d.id).toString(),
              serviceTitleEn: (data['notes'] ?? d.id).toString(),
              requesterName: reqName,
              providerName: provName,
              requesterId: reqUid.isNotEmpty ? reqUid : null,
              providerId: provUid.isNotEmpty ? provUid : null,
              receiptImageUrl:
                  (receiptUrl != null && receiptUrl.trim().isNotEmpty)
                      ? receiptUrl.trim()
                      : null,
              notes: data['notes']?.toString(),
              corridorAr: 'السعودية',
              corridorEn: 'Saudi Arabia',
              serviceFeeQar: fee,
              receiptCapQar: budget,
              actualReceiptQar: budget,
              platformCommissionQar: fee * 0.18,
              paymentRail: (data['fundingChannel'] ?? 'Mada').toString(),
              hasReceiptPhoto:
                  receiptUrl != null && receiptUrl.trim().isNotEmpty,
              receiptApproved: data['receiptApproved'] == true,
              otpCode: (data['otpCode'] ?? '0000').toString(),
              otpVerified: data['status'] == 'released',
              status: (data['status'] ?? 'held').toString(),
              createdAt:
                  _formatShortDateTime(_parseAnyDate(data['createdAt'])),
            );
          }));
        notifyListeners();
      },
      label: FirestoreCollections.escrowHolds,
    );

    // 12. investor_inquiries (ordered with unordered fallback)
    listenCollection(
      db
          .collection(FirestoreCollections.investorInquiries)
          .orderBy('createdAtIso', descending: true)
          .limit(100),
      (snap) {
        final cloudItems = snap.docs
            .map((d) => AdminInvestorInquiry.fromJson(
                _normalizeSnapshotDoc(d.id, d.data())))
            .toList()
          ..sort((a, b) => b.createdAtIso.compareTo(a.createdAtIso));
        _inquiries = cloudItems;
        _inquiriesSyncStatus =
            'بث حي من ${FirebaseConfig.projectId}: ${cloudItems.length} طلب';
        notifyListeners();
      },
      label: FirestoreCollections.investorInquiries,
      fallbackQuery: () =>
          db.collection(FirestoreCollections.investorInquiries).limit(100),
    );

    // 13. admin_staff
    listenCollection(
      db.collection(FirestoreCollections.adminStaff).limit(100),
      (snap) {
        _staff
          ..clear()
          ..addAll(snap.docs.map((d) {
            final data = _normalizeSnapshotDoc(d.id, d.data());
            return AdminStaffMember(
              id: d.id,
              name: (data['name'] ?? data['email'] ?? d.id).toString(),
              email: (data['email'] ?? '').toString(),
              role: parseAdminRole(data['role']?.toString()) ??
                  AdminRole.supportAdmin,
              isActive: data['isActive'] == true,
            );
          }));
        notifyListeners();
      },
      label: FirestoreCollections.adminStaff,
    );

    // 14. admin_audit_logs (ordered with unordered fallback)
    listenCollection(
      db
          .collection(FirestoreCollections.adminAuditLogs)
          .orderBy('createdAt', descending: true)
          .limit(120),
      (snap) {
        final logs = snap.docs.map((d) {
          final row = _normalizeSnapshotDoc(d.id, d.data());
          final prev = row['previousState'];
          final next = row['newState'];
          final reason = row['reason']?.toString();
          final computedDiff = (row['beforeAfter'] ?? '').toString().isNotEmpty
              ? row['beforeAfter'].toString()
              : '${prev ?? '-'} ← ${next ?? '-'}${reason != null && reason.isNotEmpty ? ' ($reason)' : ''}';
          return AdminAuditLogEntry(
            time: (row['createdAt'] ?? row['time'] ?? '').toString(),
            actor: (row['actor'] ??
                    '${row['adminUid'] ?? 'admin'} (${row['adminRole'] ?? 'staff'})')
                .toString(),
            action: (row['action'] ?? '').toString(),
            target: (row['target'] ??
                    '${row['targetCollection'] ?? ''}/${row['targetEntityId'] ?? ''}')
                .toString(),
            beforeAfter: computedDiff,
          );
        }).toList()
          ..sort((a, b) => b.time.compareTo(a.time));
        _auditLogs
          ..clear()
          ..addAll(logs);
        notifyListeners();
      },
      label: FirestoreCollections.adminAuditLogs,
      fallbackQuery: () =>
          db.collection(FirestoreCollections.adminAuditLogs).limit(120),
    );

    // 15. platform_config/global
    _adminStreamSubs.add(
      db
          .collection(FirestoreCollections.platformConfig)
          .doc('global')
          .snapshots()
          .listen(
        (doc) {
          if (doc.exists && doc.data() != null) {
            _applyPlatformConfigDoc(_normalizeSnapshotDoc(doc.id, doc.data()!));
            notifyListeners();
          }
        },
        onError: (Object err) {
          _lastStreamError = 'platform_config/global: $err';
          notifyListeners();
        },
      ),
    );

    // 16. service_catalog
    listenCollection(
      db.collection(FirestoreCollections.serviceCatalog).limit(100),
      (snap) {
        _applyServiceCatalogDocs(
          snap.docs.map((d) => _normalizeSnapshotDoc(d.id, d.data())).toList(),
        );
        _recomputeLiveDerivedMetrics();
        notifyListeners();
      },
    );

    // 17. corridors
    listenCollection(
      db.collection(FirestoreCollections.corridors).limit(100),
      (snap) {
        _applyCorridorsDocs(
          snap.docs.map((d) => _normalizeSnapshotDoc(d.id, d.data())).toList(),
        );
        _recomputeLiveDerivedMetrics();
        notifyListeners();
      },
    );

    // 18. feature_flags
    listenCollection(
      db.collection(FirestoreCollections.featureFlags).limit(100),
      (snap) {
        _applyFeatureFlagsDocs(
          snap.docs.map((d) => _normalizeSnapshotDoc(d.id, d.data())).toList(),
        );
        notifyListeners();
      },
    );

    // 19. admin_notifications (real-time ordered stream with unordered fallback)
    _isNotificationsLoading = true;
    _notificationsError = null;
    void applyAdminNotificationsSnapshot(
      QuerySnapshot<Map<String, dynamic>> snap,
    ) {
      final parsed = <AdminNotificationItem>[];
      for (final doc in snap.docs) {
        final item = _parseFirestoreAdminNotification(doc.id, doc.data());
        if (item != null) parsed.add(item);
      }
      _firestoreAdminNotifications
        ..clear()
        ..addAll(parsed);
      _isNotificationsLoading = false;
      _notificationsError = null;
      notifyListeners();
    }

    late StreamSubscription<QuerySnapshot<Map<String, dynamic>>> notifSub;
    notifSub = db
        .collection(_adminNotificationsCollection)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .listen(
      applyAdminNotificationsSnapshot,
      onError: (Object err) {
        final fallbackSub = db
            .collection(_adminNotificationsCollection)
            .limit(50)
            .snapshots()
            .listen(
          applyAdminNotificationsSnapshot,
          onError: (Object fbErr) {
            _isNotificationsLoading = false;
            _notificationsError = fbErr.toString();
            _lastStreamError = '$_adminNotificationsCollection: $fbErr';
            notifyListeners();
          },
        );
        _adminStreamSubs.add(fallbackSub);
      },
    );
    _adminStreamSubs.add(notifSub);

    // 20. admin_notification_reads/{adminUid} (persisted read/dismissed keys)
    final notifAdminUid = _activeNotificationAdminUid;
    if (notifAdminUid != null && notifAdminUid.isNotEmpty) {
      _adminStreamSubs.add(
        db
            .collection(_adminNotificationReadsCollection)
            .doc(notifAdminUid)
            .snapshots()
            .listen(
          (doc) {
            _persistedReadNotificationKeys.clear();
            _persistedDismissedNotificationKeys.clear();
            if (doc.exists && doc.data() != null) {
              final data = doc.data()!;
              final rawReads = data['readKeys'];
              if (rawReads is Iterable) {
                for (final entry in rawReads) {
                  final key = entry?.toString().trim() ?? '';
                  if (key.isNotEmpty) _persistedReadNotificationKeys.add(key);
                }
              }
              final rawDismissed = data['dismissedKeys'];
              if (rawDismissed is Iterable) {
                for (final entry in rawDismissed) {
                  final key = entry?.toString().trim() ?? '';
                  if (key.isNotEmpty) {
                    _persistedDismissedNotificationKeys.add(key);
                  }
                }
              }
            }
            notifyListeners();
          },
          onError: (Object err) {
            _notificationsError = err.toString();
            _lastStreamError =
                '$_adminNotificationReadsCollection/$notifAdminUid: $err';
            notifyListeners();
          },
        ),
      );
    }
  }

  /// Cancels all active Admin real-time `.snapshots()` listeners.
  void stopRealtimeAdminStreams() {
    _isRealtimeAdminStreamsActive = false;
    _isNotificationsLoading = false;
    _pulseDebounceTimer?.cancel();
    for (final sub in _adminStreamSubs) {
      sub.cancel();
    }
    _adminStreamSubs.clear();
  }

  void _rebuildDriverRequestsFromCache() {
    if (_rawDriverVerifications.isEmpty && !_isLiveProductionMetrics) return;
    final provVerByUid = <String, Map<String, dynamic>>{};
    for (final v in _rawProviderVerifications) {
      final uid = (v['providerId'] ?? v['userId'] ?? v['id'] ?? '').toString();
      if (uid.isNotEmpty) provVerByUid[uid] = v;
    }

    String? firstNonEmpty(List<dynamic> candidates) {
      for (final raw in candidates) {
        final s = raw?.toString().trim() ?? '';
        if (s.isNotEmpty) return s;
      }
      return null;
    }

    _driverRequests
      ..clear()
      ..addAll(_rawDriverVerifications.map((data) {
        final docId = (data['id'] ?? '').toString();
        final driverUid = (data['driverId'] ?? docId).toString().trim();
        final userDoc = _userMetaById[driverUid];
        final provVer = provVerByUid[driverUid];
        final rawStatus = (data['status'] ?? 'pending').toString();
        final String uiStatus;
        if (rawStatus == 'accepted' ||
            rawStatus == 'approved' ||
            rawStatus == 'مقبولة') {
          uiStatus = 'مقبولة';
        } else if (rawStatus == 'rejected' || rawStatus == 'مرفوضة') {
          uiStatus = 'مرفوضة';
        } else {
          uiStatus = 'قيد المراجعة';
        }
        final submittedDt =
            _parseAnyDate(data['submittedAt'] ?? data['updatedAt']);
        final nId = firstNonEmpty([
          data['nationalId'],
          userDoc?['nationalId'],
          provVer?['qidNumber'],
        ]);
        final idFront = firstNonEmpty([
          data['idFrontImage'],
          userDoc?['idFrontImage'],
          provVer?['qidFrontUrl'],
        ]);
        final idBack = firstNonEmpty([
          data['idBackImage'],
          userDoc?['idBackImage'],
          provVer?['qidBackUrl'],
        ]);
        final selfie = firstNonEmpty([
          data['selfieImage'],
          userDoc?['selfieImage'],
          provVer?['selfieUrl'],
        ]);
        final licFront = firstNonEmpty([
          data['licenseFrontImage'],
          provVer?['vehicleLicenseUrl'],
        ]);
        final licBack = firstNonEmpty([data['licenseBackImage']]);
        final carFront = firstNonEmpty([data['carFrontImage']]);
        return AdminDriverVerificationRequest(
          id: docId,
          driverId: driverUid.isNotEmpty ? driverUid : docId,
          driverName: firstNonEmpty([
                data['driverName'],
                userDoc?['fullName'],
                provVer?['fullName'],
              ]) ??
              'Driver',
          governorate:
              (data['governorate'] ?? userDoc?['governorate'] ?? 'الرياض')
                  .toString(),
          submittedAt: _formatShortDateTime(submittedDt),
          durationText: uiStatus == 'مقبولة'
              ? 'معتمد'
              : (uiStatus == 'مرفوضة' ? 'مرفوض' : 'قيد المراجعة'),
          carModel: (data['carModel'] ?? '—').toString(),
          carPlate: (data['carPlate'] ?? '—').toString(),
          licenseExpiryDate: (data['licenseExpiryDate'] ?? '—').toString(),
          qidMasked: _maskQid(nId),
          nationalId: nId,
          idFrontImage: idFront,
          idBackImage: idBack,
          selfieImage: selfie,
          licenseFrontImage: licFront,
          licenseBackImage: licBack,
          carFrontImage: carFront,
          status: uiStatus,
          rejectionReason: data['rejectionReason']?.toString(),
          rejectionNote: data['rejectionNote']?.toString(),
        );
      }));
  }

  void _rebuildWorksiteProvidersFromCache() {
    final verByUid = <String, Map<String, dynamic>>{};
    for (final v in _rawProviderVerifications) {
      final uid = (v['providerId'] ?? v['userId'] ?? v['id'] ?? '').toString();
      if (uid.isNotEmpty) verByUid[uid] = v;
    }

    final merged = <AdminWorksiteProviderRecord>[];
    final seenUids = <String>{};

    for (final p in _rawProviderProfiles) {
      final uid = (p['userId'] ?? p['id'] ?? '').toString();
      if (uid.isEmpty) continue;
      seenUids.add(uid);
      final v = verByUid[uid];
      final combined = <String, dynamic>{
        ...p,
        if (v != null) ...{
          'qidNumber': v['qidNumber'] ?? p['qidNumber'],
          'qidFrontUrl': v['qidFrontUrl'] ?? p['qidFrontUrl'],
          'qidBackUrl': v['qidBackUrl'] ?? p['qidBackUrl'],
          'selfieUrl': v['selfieUrl'] ?? p['selfieUrl'],
        },
      };
      final prof = ProviderProfile.fromJson(combined);
      merged.add(
        AdminWorksiteProviderRecord(
          profile: prof,
          vehicleLicenseUrl: v?['vehicleLicenseUrl'] as String?,
          reviewedBy: (p['reviewedBy'] ?? v?['reviewedBy']) as String?,
          reviewedAtUtc: DateTime.tryParse(
            (p['reviewedAtUtc'] ?? v?['reviewedAtUtc'] ?? '').toString(),
          )?.toUtc(),
          hasVerificationRecord: v != null,
        ),
      );
    }

    for (final entry in verByUid.entries) {
      if (seenUids.contains(entry.key)) continue;
      final v = entry.value;
      final prof = ProviderProfile.fromJson({
        ...v,
        'userId': entry.key,
        'approvalStatus': v['status'] ?? 'pending',
      });
      merged.add(
        AdminWorksiteProviderRecord(
          profile: prof,
          vehicleLicenseUrl: v['vehicleLicenseUrl'] as String?,
          reviewedBy: v['reviewedBy'] as String?,
          reviewedAtUtc: DateTime.tryParse(
            (v['reviewedAtUtc'] ?? '').toString(),
          )?.toUtc(),
          hasVerificationRecord: true,
        ),
      );
    }

    _worksiteProviders = merged;
  }

  @visibleForTesting
  void applyPlatformConfigForTesting(Map<String, dynamic> data) {
    _applyPlatformConfigDoc(data);
    notifyListeners();
  }

  static const Set<String> _publicPulseThresholdKeys = {
    'liveRidesCount',
    'liveWorkRequestsCount',
    'verifiedProvidersCount',
    'activeCorridorsCount',
  };

  void _applyPlatformConfigDoc(Map<String, dynamic> data) {
    final bannerAr =
        (data['bannerAr'] ?? data['broadcastBannerAr'] ?? '').toString();
    final bannerEn =
        (data['bannerEn'] ?? data['broadcastBannerEn'] ?? '').toString();
    final bannerActive =
        data['bannerActive'] as bool? ?? data['broadcastActive'] as bool?;
    final bannerType = (data['bannerType'] ?? '').toString();
    if (bannerActive != null || bannerAr.isNotEmpty || bannerEn.isNotEmpty) {
      _broadcastBanner = _broadcastBanner.copyWith(
        isEnabled: bannerActive ?? _broadcastBanner.isEnabled,
        severity: bannerType.isNotEmpty
            ? AdminBroadcastBanner.normalizeSeverity(bannerType)
            : _broadcastBanner.severity,
        messageAr: bannerAr.isNotEmpty ? bannerAr : _broadcastBanner.messageAr,
        messageEn: bannerEn.isNotEmpty ? bannerEn : _broadcastBanner.messageEn,
      );
    }
    if (data['maintenanceMode'] is bool) {
      _maintenanceModeFromConfig = data['maintenanceMode'] as bool;
      final idx = _featureFlags.indexWhere((f) => f.key == 'maintenance_mode');
      if (idx != -1) {
        _featureFlags[idx] = _featureFlags[idx].copyWith(
          isEnabled: _maintenanceModeFromConfig,
          rolloutPct: _maintenanceModeFromConfig ? 100 : 0,
        );
      }
    }
    final thresholds = data['thresholds'];
    if (thresholds is Map) {
      final existingByKey = <String, AdminSystemSetting>{
        for (final s in _settingsList) s.key: s,
      };
      for (final entry in thresholds.entries) {
        final key = entry.key.toString().trim();
        if (key.isEmpty ||
            entry.value == null ||
            _publicPulseThresholdKeys.contains(key)) {
          continue;
        }
        final existing = existingByKey[key];
        if (existing != null) {
          existing.value = entry.value.toString();
        } else {
          // Preserve custom system settings added by admins across reloads.
          final custom = AdminSystemSetting(
            key: key,
            nameAr: key,
            nameEn: key,
            value: entry.value.toString(),
            unitAr: '',
            unitEn: '',
            descriptionAr: 'إعداد مخصص من platform_config',
            descriptionEn: 'Custom setting from platform_config',
            category: 'operations',
          );
          _settingsList.add(custom);
          existingByKey[key] = custom;
        }
      }
    }
  }

  void _applyFeatureFlagsDocs(List<Map<String, dynamic>> docs) {
    if (docs.isEmpty) return;
    final byKey = <String, AdminFeatureFlag>{
      for (final f in _featureFlags) f.key: f,
    };
    for (final raw in docs) {
      final key = (raw['key'] ?? raw['id'] ?? '').toString().trim();
      if (key.isEmpty) continue;
      final existing = byKey[key];
      final enabled =
          raw['enabled'] as bool? ?? raw['isEnabled'] as bool? ?? false;
      final rollout =
          (raw['rolloutPercentage'] as num?)?.toInt() ??
              (raw['rolloutPct'] as num?)?.toInt() ??
              (enabled ? 100 : 0);
      final targetEnvs = raw['targetEnvironments'];
      final env = (targetEnvs is List && targetEnvs.isNotEmpty)
          ? targetEnvs.first.toString()
          : (raw['environment'] ?? existing?.environment ?? 'production')
              .toString();
      if (existing != null) {
        byKey[key] = existing.copyWith(
          isEnabled: enabled,
          rolloutPct: rollout,
          environment: env,
          updatedAt: _formatShortDateTime(_parseAnyDate(raw['updatedAt'])),
        );
      } else {
        byKey[key] = AdminFeatureFlag(
          key: key,
          nameAr: (raw['nameAr'] ?? key).toString(),
          nameEn: (raw['nameEn'] ?? key).toString(),
          descriptionAr: (raw['description'] ?? '').toString(),
          descriptionEn: (raw['description'] ?? '').toString(),
          category: (raw['category'] ?? 'operations').toString(),
          isEnabled: enabled,
          rolloutPct: rollout,
          environment: env,
          isKillSwitch: key == 'maintenance_mode',
          updatedAt: _formatShortDateTime(_parseAnyDate(raw['updatedAt'])),
        );
      }
    }
    _featureFlags = byKey.values.toList();
  }

  void _applyServiceCatalogDocs(List<Map<String, dynamic>> docs) {
    if (docs.isEmpty) return;
    final byId = <String, AdminServiceDefinition>{
      for (final s in _servicesCatalog) s.id: s,
    };
    for (final raw in docs) {
      final id = (raw['id'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      final existing = byId[id];
      final isEnabled =
          raw['isActive'] as bool? ?? raw['isEnabled'] as bool? ?? true;
      if (existing != null) {
        byId[id] = existing.copyWith(
          code: (raw['code'] ?? existing.code).toString(),
          nameAr: (raw['nameAr'] ?? existing.nameAr).toString(),
          nameEn: (raw['nameEn'] ?? existing.nameEn).toString(),
          descriptionAr:
              (raw['descriptionAr'] ?? existing.descriptionAr).toString(),
          descriptionEn:
              (raw['descriptionEn'] ?? existing.descriptionEn).toString(),
          iconName: (raw['iconName'] ?? existing.iconName).toString(),
          accentHex:
              (raw['accentHex'] as num?)?.toInt() ?? existing.accentHex,
          commissionPct: (raw['commissionPct'] as num?)?.toDouble() ??
              existing.commissionPct,
          minFeeQar:
              (raw['minPrice'] as num?)?.toInt() ??
                  (raw['minFeeQar'] as num?)?.toInt() ??
                  existing.minFeeQar,
          maxFeeQar:
              (raw['maxPrice'] as num?)?.toInt() ??
                  (raw['maxFeeQar'] as num?)?.toInt() ??
                  existing.maxFeeQar,
          maxReceiptCapQar:
              (raw['maxReceiptCapQar'] as num?)?.toInt() ??
                  existing.maxReceiptCapQar,
          requiresEscrow:
              raw['escrowRequired'] as bool? ??
                  raw['requiresEscrow'] as bool? ??
                  existing.requiresEscrow,
          requiresReceiptPhoto:
              raw['requiresReceiptPhoto'] as bool? ??
                  existing.requiresReceiptPhoto,
          requiresFourDigitOtp:
              raw['requiresFourDigitOtp'] as bool? ??
                  existing.requiresFourDigitOtp,
          allowsLadiesOnly:
              raw['allowsLadiesOnly'] as bool? ?? existing.allowsLadiesOnly,
          slaMinutes:
              (raw['slaMinutes'] as num?)?.toInt() ?? existing.slaMinutes,
          isMaintenance:
              raw['isMaintenance'] as bool? ?? existing.isMaintenance,
          isEnabled: isEnabled,
        );
      } else {
        byId[id] = AdminServiceDefinition(
          id: id,
          code: (raw['code'] ?? id).toString(),
          nameAr: (raw['nameAr'] ?? id).toString(),
          nameEn: (raw['nameEn'] ?? id).toString(),
          descriptionAr: (raw['descriptionAr'] ?? '').toString(),
          descriptionEn: (raw['descriptionEn'] ?? '').toString(),
          iconName: (raw['iconName'] ?? 'apps').toString(),
          accentHex: (raw['accentHex'] as num?)?.toInt() ?? 0xFF0F2A43,
          isEnabled: isEnabled,
          isMaintenance: raw['isMaintenance'] as bool? ?? false,
          commissionPct:
              (raw['commissionPct'] as num?)?.toDouble() ?? 15.0,
          minFeeQar: (raw['minPrice'] as num?)?.toInt() ??
              (raw['minFeeQar'] as num?)?.toInt() ??
              20,
          maxFeeQar: (raw['maxPrice'] as num?)?.toInt() ??
              (raw['maxFeeQar'] as num?)?.toInt() ??
              300,
          maxReceiptCapQar:
              (raw['maxReceiptCapQar'] as num?)?.toInt() ?? 1500,
          requiresEscrow: raw['escrowRequired'] as bool? ??
              raw['requiresEscrow'] as bool? ??
              true,
          requiresReceiptPhoto:
              raw['requiresReceiptPhoto'] as bool? ?? false,
          requiresFourDigitOtp:
              raw['requiresFourDigitOtp'] as bool? ?? true,
          allowsLadiesOnly: raw['allowsLadiesOnly'] as bool? ?? true,
          slaMinutes: (raw['slaMinutes'] as num?)?.toInt() ?? 90,
        );
      }
    }
    _servicesCatalog = byId.values.toList();
  }

  void _applyCorridorsDocs(List<Map<String, dynamic>> docs) {
    if (docs.isEmpty) return;
    final byId = <String, AdminCorridorNode>{
      for (final c in _corridors) c.id: c,
    };
    for (final raw in docs) {
      final id = (raw['id'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      final existing = byId[id];
      final isActive = raw['isActive'] as bool? ?? true;
      final isPopular = raw['isPopular'] as bool? ?? false;
      final status = !isActive ? 'paused' : (isPopular ? 'peak' : 'active');
      final fromAr =
          (raw['fromCity'] ?? raw['fromCityAr'] ?? existing?.fromCityAr ?? '')
              .toString();
      final toAr =
          (raw['toCity'] ?? raw['toCityAr'] ?? existing?.toCityAr ?? '')
              .toString();
      final fromEn =
          (raw['fromCityEn'] ?? existing?.fromCityEn ?? fromAr).toString();
      final toEn =
          (raw['toCityEn'] ?? existing?.toCityEn ?? toAr).toString();
      final munAr =
          (raw['governorate'] ?? raw['municipalityAr'] ?? existing?.municipalityAr ?? 'السعودية')
              .toString();
      final munEn =
          (raw['municipalityEn'] ?? existing?.municipalityEn ?? munAr)
              .toString();
      final boost = (raw['incentiveMultiplier'] as num?)?.toDouble();
      if (existing != null) {
        byId[id] = existing.copyWith(
          fromCityAr: fromAr.isNotEmpty ? fromAr : existing.fromCityAr,
          fromCityEn: fromEn.isNotEmpty ? fromEn : existing.fromCityEn,
          toCityAr: toAr.isNotEmpty ? toAr : existing.toCityAr,
          toCityEn: toEn.isNotEmpty ? toEn : existing.toCityEn,
          municipalityAr: munAr,
          municipalityEn: munEn,
          avgEtaMin:
              (raw['estimatedMinutes'] as num?)?.toInt() ?? existing.avgEtaMin,
          incentiveMultiplier: boost ?? existing.incentiveMultiplier,
          status: status,
        );
      } else {
        byId[id] = AdminCorridorNode(
          id: id,
          fromCityAr: fromAr,
          fromCityEn: fromEn,
          toCityAr: toAr,
          toCityEn: toEn,
          municipalityAr: munAr,
          municipalityEn: munEn,
          status: status,
          avgEtaMin: (raw['estimatedMinutes'] as num?)?.toInt() ?? 30,
          incentiveMultiplier: boost ?? 1.0,
        );
      }
    }
    _corridors = byId.values.toList();
  }

  static String _inferMunicipality(String a, String b) {
    final joined = '$a $b';
    if (joined.contains('الدمام') || joined.contains('Dammam')) {
      return 'منطقة المدينة المنورة';
    }
    if (joined.contains('جدة') ||
        joined.contains('الجبيل') ||
        joined.contains('Jeddah')) {
      return 'المنطقة الشرقية';
    }
    if (joined.contains('مكة المكرمة') ||
        joined.contains('الصناعية') ||
        joined.contains('Makkah')) {
      return 'منطقة مكة المكرمة';
    }
    if (joined.contains('الطائف') || joined.contains('Taif')) {
      return 'منطقة حائل';
    }
    if (joined.contains('كافد') ||
        joined.contains('أبها') ||
        joined.contains('KAFD')) {
      return 'منطقة عسير';
    }
    return 'منطقة الرياض';
  }

  void _recomputeLiveDerivedMetrics() {
    if (!_isLiveProductionMetrics) return;

    final worksiteActiveCount = _worksiteRequests
        .where((r) => !WorkRequestStatusMachine.isTerminal(r.status))
        .length;
    final ridesCount =
        _rides.where((r) => r.status == 'منشورة' || r.status == 'جارية').length;
    final parcelsCount = _parcels
        .where((p) => p.status != 'تم التسليم' && p.status != 'ملغى')
        .length;
    final boardErrands = _boardAds
        .where((a) =>
            a.status == BoardAdStatus.active &&
            a.type == BoardAdType.errandService)
        .length;
    final boardCargo = _boardAds
        .where((a) =>
            a.status == BoardAdStatus.active &&
            a.type == BoardAdType.goodsDelivery)
        .length;
    final boardRides = _boardAds
        .where((a) =>
            a.status == BoardAdStatus.active &&
            (a.type == BoardAdType.rideOffer ||
                a.type == BoardAdType.rideRequest ||
                a.type == BoardAdType.localTrip))
        .length;

    _servicesCatalog = _servicesCatalog.map((svc) {
      int count = svc.activeOrdersCount;
      switch (svc.code) {
        case 'site_supply':
          count = worksiteActiveCount;
          break;
        case 'commercial_cargo':
          count = boardCargo;
          break;
        case 'store_errand':
          count = boardErrands;
          break;
        case 'doc_parcel':
          count = parcelsCount;
          break;
        case 'shared_seats':
          count = ridesCount;
          break;
        case 'nursery_commute':
          count = boardRides;
          break;
      }
      return svc.copyWith(activeOrdersCount: count);
    }).toList();

    final approvedProviders = _worksiteProviders
        .where((p) => p.profile.approvalStatus == ProviderApprovalStatus.approved)
        .toList();

    _corridors = _corridors.map((cor) {
      bool matchesCorridor(String text) {
        return text.contains(cor.fromCityAr) ||
            text.contains(cor.toCityAr) ||
            text.toLowerCase().contains(cor.fromCityEn.toLowerCase()) ||
            text.toLowerCase().contains(cor.toCityEn.toLowerCase());
      }

      final corRides =
          _rides.where((r) => matchesCorridor(r.route)).toList();
      final corRequests = _worksiteRequests
          .where((r) => matchesCorridor(
              '${r.pickupLocation} ${r.dropoffWorksite} ${r.municipality}'))
          .toList();
      final corBookings =
          _bookings.where((b) => matchesCorridor(b.route)).toList();
      final corProviders = approvedProviders.where((p) {
        final areas = p.profile.serviceMunicipalities.join(' ');
        return matchesCorridor(areas);
      }).length;

      final openCount = corRides
              .where((r) => r.status == 'منشورة' || r.status == 'جارية')
              .length +
          corRequests
              .where((r) => !WorkRequestStatusMachine.isTerminal(r.status))
              .length;

      final totalSignals = corRides.length + corRequests.length;
      final convertedSignals = corBookings
              .where((b) => b.status == 'مؤكد' || b.status == 'مكتمل')
              .length +
          corRequests
              .where((r) => r.status == WorkRequestStatus.completed)
              .length;
      final convPct = totalSignals > 0
          ? ((convertedSignals / totalSignals) * 100.0).clamp(0.0, 100.0)
          : 0.0;
      final gmv = corBookings.fold<double>(0.0, (s, b) => s + b.fare) +
          corRequests.fold<double>(
              0.0, (s, r) => s + (r.effectiveTotalMinor.minorUnits / 100.0));

      final distinctRideDrivers = corRides
          .map((r) => (_rideMetaById[r.id]?['driverId'] ?? r.driver).toString())
          .where((id) => id.trim().isNotEmpty)
          .toSet()
          .length;

      return cor.copyWith(
        activeProviders: corProviders + distinctRideDrivers,
        openRequests: openCount,
        conversionPct: convPct,
        dailyGmvQar: gmv,
      );
    }).toList();

    _schedulePublicPulseSync();
  }

  void _schedulePublicPulseSync() {
    if (!_isLiveProductionMetrics || Firebase.apps.isEmpty || !_isLoggedIn) {
      return;
    }
    final liveRides =
        _rides.where((r) => r.status == 'منشورة' || r.status == 'جارية').length;
    final liveWork = _worksiteRequests
        .where((r) => !WorkRequestStatusMachine.isTerminal(r.status))
        .length;
    final verifiedProvs = _worksiteProviders
        .where((p) => p.profile.approvalStatus == ProviderApprovalStatus.approved)
        .length;
    final activeCors = _corridors.where((c) => c.status != 'paused').length;
    final sig =
        '$liveRides|$liveWork|$verifiedProvs|$activeCors|${isMaintenanceMode ? 1 : 0}|${_broadcastBanner.isEnabled ? 1 : 0}';
    if (sig == _lastPulseSignature) return;

    _pulseDebounceTimer?.cancel();
    _pulseDebounceTimer = Timer(const Duration(milliseconds: 800), () async {
      _lastPulseSignature = sig;
      final repo = AppRepositories.instance.admin;
      if (repo is FirebaseAdminRepository) {
        await repo.syncPublicPulse(
          liveRidesCount: liveRides,
          liveWorkRequestsCount: liveWork,
          verifiedProvidersCount: verifiedProvs,
          activeCorridorsCount: activeCors,
          maintenanceMode: isMaintenanceMode,
          bannerAr: _broadcastBanner.messageAr,
          bannerEn: _broadcastBanner.messageEn,
          bannerActive: _broadcastBanner.isEnabled,
          bannerType: _broadcastBanner.severity,
          updatedBy: _staffUid,
        );
      }
    });
  }

  Future<void> _persistDriverVerificationDecision({
    required AdminDriverVerificationRequest req,
    required bool approved,
    String? reason,
    String? note,
  }) async {
    try {
      final db = FirebaseFirestore.instance;
      final targetUid =
          (req.driverId != null && req.driverId!.trim().isNotEmpty)
              ? req.driverId!.trim()
              : req.id;
      final cleanReason = (reason ?? '').trim();
      final cleanNote = (note ?? '').trim();
      final combinedReason = cleanNote.isNotEmpty
          ? (cleanReason.isNotEmpty ? '$cleanReason — $cleanNote' : cleanNote)
          : cleanReason;

      final verRef =
          db.collection(FirestoreCollections.driverVerifications).doc(req.id);
      final verSnap = await verRef.get();
      if (verSnap.exists) {
        await verRef.update({
          'status': approved ? 'accepted' : 'rejected',
          if (!approved && cleanReason.isNotEmpty)
            'rejectionReason': _clampText(cleanReason, 500)
          else
            'rejectionReason': FieldValue.delete(),
          if (!approved && cleanNote.isNotEmpty)
            'rejectionNote': _clampText(cleanNote, 500)
          else
            'rejectionNote': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      final userRef = db.collection(FirestoreCollections.users).doc(targetUid);
      final userSnap = await userRef.get();
      if (userSnap.exists) {
        await userRef.update({
          'isVerified': approved,
          'idVerificationStatus': approved ? 'verified' : 'rejected',
          if (!approved && combinedReason.isNotEmpty)
            'idRejectionReason': _clampText(combinedReason, 500)
          else
            'idRejectionReason': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      if (approved) {
        await _syncUserVerificationAcrossListings(
          targetUid,
          isVerified: true,
        );
      }

      await FirebaseNotificationWriter.send(
        recipientId: targetUid,
        senderId: _resolveAuditUid(),
        senderName: _staffName ?? 'RAFEEQAK Ops',
        type: approved ? 'admin_driver_approved' : 'admin_driver_rejected',
        category: 'verification',
        title: approved
            ? 'تم توثيق حسابك ككابتن في رفيقك!'
            : 'تحديث بخصوص طلب توثيق السائق',
        titleAr: approved
            ? 'تم توثيق حسابك ككابتن في رفيقك!'
            : 'تحديث بخصوص طلب توثيق السائق',
        titleEn: approved
            ? 'Your driver verification is approved!'
            : 'Driver Verification Update',
        body: approved
            ? 'حسابك موثّق الآن ويمكنك نشر الرحلات واستقبال الطلبات في السعودية.'
            : (combinedReason.isNotEmpty
                ? 'سبب الرفض: $combinedReason'
                : 'يرجى مراجعة المستندات وإعادة الإرسال.'),
        bodyAr: approved
            ? 'حسابك موثّق الآن ويمكنك نشر الرحلات واستقبال الطلبات في السعودية.'
            : (combinedReason.isNotEmpty
                ? 'سبب الرفض: $combinedReason'
                : 'يرجى مراجعة المستندات وإعادة الإرسال.'),
        bodyEn: approved
            ? 'Your driver verification is approved! You can now publish rides across Saudi Arabia.'
            : (combinedReason.isNotEmpty
                ? 'Reason: $combinedReason'
                : 'Please review your documents and resubmit.'),
        targetRoute: '/driver/verification',
      );
    } catch (e) {
      _lastError = 'driverVerification(${req.id}): $e';
      notifyListeners();
    }
  }

  Future<void> _notifyWorksiteParties({
    required WorkRequest req,
    required String type,
    required String titleAr,
    required String titleEn,
    required String bodyAr,
    required String bodyEn,
  }) async {
    final sender = _resolveAuditUid();
    final recipients = <String>{
      if (req.requesterId.trim().isNotEmpty) req.requesterId.trim(),
      if (req.assignedProviderId != null &&
          req.assignedProviderId!.trim().isNotEmpty)
        req.assignedProviderId!.trim(),
    };
    for (final uid in recipients) {
      await FirebaseNotificationWriter.send(
        recipientId: uid,
        senderId: sender,
        senderName: _staffName ?? 'RAFEEQAK Ops',
        type: type,
        category: 'worksite',
        requestId: req.id,
        title: titleAr,
        titleAr: titleAr,
        titleEn: titleEn,
        body: bodyAr,
        bodyAr: bodyAr,
        bodyEn: bodyEn,
        targetRoute: '/work-requests/${req.id}',
      );
    }
  }

  Future<void> _persistUserAccountStatus({
    required String userId,
    required String targetStatus, // 'active' | 'suspended' | 'banned'
    String? reason,
  }) async {
    try {
      final db = FirebaseFirestore.instance;
      final userRef = db.collection(FirestoreCollections.users).doc(userId);
      final cleanReason = _clampText(reason ?? '', 500);
      final normalized = targetStatus.trim().toLowerCase();
      final isBanned = normalized == 'banned';
      final isSuspended = normalized == 'suspended';
      final isRestricted = isBanned || isSuspended;

      await userRef.update({
        'accountStatus': isBanned
            ? 'banned'
            : (isSuspended ? 'suspended' : 'active'),
        if (isRestricted && cleanReason.isNotEmpty)
          'suspensionReason': cleanReason
        else
          'suspensionReason': FieldValue.delete(),
        if (isBanned) ...{
          'isVerified': false,
          'idVerificationStatus': 'unverified',
        },
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final String notifType;
      final String titleAr;
      final String titleEn;
      final String bodyAr;
      final String bodyEn;
      if (isBanned) {
        notifType = 'account_banned';
        titleAr = 'تنبيه إداري: تم حظر الحساب نهائياً';
        titleEn = 'Account Permanently Banned';
        bodyAr = cleanReason.isNotEmpty
            ? 'تم حظر حسابك وإلغاء التوثيق. السبب: $cleanReason'
            : 'تم حظر حسابك نهائياً من قِبل فريق الثقة والأمان.';
        bodyEn = cleanReason.isNotEmpty
            ? 'Your account has been permanently banned and verification revoked. Reason: $cleanReason'
            : 'Your account has been permanently banned by Trust & Safety.';
      } else if (isSuspended) {
        notifType = 'account_suspended';
        titleAr = 'تنبيه إداري: تم تعليق الحساب مؤقتاً';
        titleEn = 'Account Suspended';
        bodyAr = cleanReason.isNotEmpty
            ? 'تم تعليق حسابك مؤقتاً. السبب: $cleanReason'
            : 'تم تعليق حسابك من قِبل فريق الثقة والأمان.';
        bodyEn = cleanReason.isNotEmpty
            ? 'Your account has been suspended. Reason: $cleanReason'
            : 'Your account has been suspended by Trust & Safety.';
      } else {
        notifType = 'account_reactivated';
        titleAr = 'تم إعادة تفعيل حسابك';
        titleEn = 'Account Reactivated';
        bodyAr = 'تم رفع الإيقاف وإعادة تفعيل حسابك في رفيقك بنجاح.';
        bodyEn = 'Your RAFEEQAK account has been reactivated.';
      }

      await FirebaseNotificationWriter.send(
        recipientId: userId,
        senderId: _resolveAuditUid(),
        senderName: _staffName ?? 'RAFEEQAK Trust & Safety',
        type: notifType,
        category: 'account',
        title: titleAr,
        titleAr: titleAr,
        titleEn: titleEn,
        body: bodyAr,
        bodyAr: bodyAr,
        bodyEn: bodyEn,
        targetRoute: '/account',
      );
    } catch (e) {
      _lastError = 'userAccountStatus($userId, $targetStatus): $e';
      notifyListeners();
    }
  }

  Future<void> _persistWalletAdjustment({
    required String userId,
    required double deltaQar,
    required double nextBalance,
    required String reason,
  }) async {
    try {
      final db = FirebaseFirestore.instance;
      final userRef = db.collection(FirestoreCollections.users).doc(userId);
      final txId = 'tx_adm_${DateTime.now().toUtc().microsecondsSinceEpoch}';
      final txRef =
          db.collection(FirestoreCollections.walletTransactions).doc(txId);

      // Atomic Firestore transaction prevents lost updates and enforces >= 0 floor
      // matching `isValidUser` (`walletBalance >= 0`).
      await db.runTransaction((tx) async {
        final snap = await tx.get(userRef);
        final current =
            (snap.data()?['walletBalance'] as num?)?.toDouble() ?? 0.0;
        final computed = (current + deltaQar).clamp(0.0, 999999.0);
        tx.update(userRef, {
          'walletBalance': computed,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(txRef, {
          'id': txId,
          'userId': userId,
          'amount': deltaQar.abs(),
          'type': deltaQar >= 0 ? 'deposit' : 'withdraw',
          'method': 'fawran',
          'referenceNumber': 'ADM-$txId',
          'status': 'success',
          'titleAr': _clampText('تسوية محفظة إدارية: $reason', 200),
          'titleEn': _clampText('Admin wallet adjustment: $reason', 200),
          'timestamp': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
        });
      });

      await FirebaseNotificationWriter.send(
        recipientId: userId,
        senderId: _resolveAuditUid(),
        senderName: _staffName ?? 'RAFEEQAK Finance',
        type: 'wallet_adjustment',
        category: 'wallet',
        title: 'تحديث رصيد المحفظة',
        titleAr: 'تحديث رصيد المحفظة',
        titleEn: 'Wallet Balance Updated',
        body:
            'تم تعديل رصيد محفظتك بمقدار ${deltaQar >= 0 ? '+' : ''}${deltaQar.toStringAsFixed(0)} ر.س ($reason)',
        bodyAr:
            'تم تعديل رصيد محفظتك بمقدار ${deltaQar >= 0 ? '+' : ''}${deltaQar.toStringAsFixed(0)} ر.س ($reason)',
        bodyEn:
            'Your wallet was adjusted by ${deltaQar >= 0 ? '+' : ''}${deltaQar.toStringAsFixed(0)} SAR ($reason).',
        targetRoute: '/wallet',
      );
    } catch (e) {
      _lastError = 'walletAdjustment($userId): $e';
      notifyListeners();
    }
  }

  Future<void> _persistEscrowAction({
    required AdminEscrowLedgerItem item,
    required String firestoreStatus,
    bool? receiptApproved,
    bool markReleased = false,
    String? note,
    required String actionType,
    required String titleAr,
    required String titleEn,
    required String bodyAr,
    required String bodyEn,
  }) async {
    try {
      final db = FirebaseFirestore.instance;
      final adminUid = _resolveAuditUid();
      final cleanNote = _clampText(note ?? '', 1000);
      final patch = <String, dynamic>{
        'status': firestoreStatus,
        if (receiptApproved != null) 'receiptApproved': receiptApproved,
        if (markReleased) ...{
          'releasedBy': adminUid,
          'releasedAt': FieldValue.serverTimestamp(),
        },
        if (cleanNote.isNotEmpty) 'notes': cleanNote,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      await db
          .collection(FirestoreCollections.escrowHolds)
          .doc(item.id)
          .update(patch);

      final meta = _escrowMetaById[item.id];
      final recipients = <String>{
        if (item.requesterId != null && item.requesterId!.trim().isNotEmpty)
          item.requesterId!.trim(),
        if (item.providerId != null && item.providerId!.trim().isNotEmpty)
          item.providerId!.trim(),
        if (meta?['requesterId'] != null &&
            meta!['requesterId'].toString().trim().isNotEmpty)
          meta['requesterId'].toString().trim(),
        if (meta?['providerId'] != null &&
            meta!['providerId'].toString().trim().isNotEmpty)
          meta['providerId'].toString().trim(),
        if (meta?['payerId'] != null &&
            meta!['payerId'].toString().trim().isNotEmpty)
          meta['payerId'].toString().trim(),
        if (meta?['payeeId'] != null &&
            meta!['payeeId'].toString().trim().isNotEmpty)
          meta['payeeId'].toString().trim(),
      };

      for (final uid in recipients) {
        await FirebaseNotificationWriter.send(
          recipientId: uid,
          senderId: adminUid,
          senderName: _staffName ?? 'RAFEEQAK Finance',
          type: actionType,
          category: 'escrow',
          title: titleAr,
          titleAr: titleAr,
          titleEn: titleEn,
          body: bodyAr,
          bodyAr: bodyAr,
          bodyEn: bodyEn,
          targetRoute: '/wallet',
        );
      }
    } catch (e) {
      _lastError = 'escrow(${item.id}, $firestoreStatus): $e';
      notifyListeners();
    }
  }

  Future<void> _persistDisputeUpdate({
    required AdminDisputeItem dispute,
    required String statusCode,
    String? assignedTo,
    String? decision,
    String? note,
    String? notifyDecision,
  }) async {
    try {
      final db = FirebaseFirestore.instance;
      final patch = <String, dynamic>{
        'status': statusCode,
        'timeline': dispute.timeline.take(50).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (assignedTo != null && assignedTo.trim().isNotEmpty) {
        patch['assignedTo'] = _clampText(assignedTo, 128);
      }
      if (decision != null && decision.trim().isNotEmpty) {
        patch['resolutionDecision'] = _clampText(decision, 500);
        patch['resolvedBy'] = _resolveAuditUid();
        patch['resolvedAt'] = FieldValue.serverTimestamp();
      }
      if (note != null && note.trim().isNotEmpty) {
        patch['internalNote'] = _clampText(note, 1000);
      }
      await db
          .collection(FirestoreCollections.disputes)
          .doc(dispute.id)
          .update(patch);

      final meta = _disputeMetaById[dispute.id];
      final recipients = <String>{
        if (meta?['complainantId'] != null &&
            meta!['complainantId'].toString().trim().isNotEmpty)
          meta['complainantId'].toString().trim(),
        if (meta?['respondentId'] != null &&
            meta!['respondentId'].toString().trim().isNotEmpty)
          meta['respondentId'].toString().trim(),
      };
      final refId = meta?['referenceId']?.toString();
      final isParcel = dispute.type == 'parcel' || dispute.type == 'طرد';
      final isWork =
          dispute.type == 'work_request' || dispute.type == 'worksite_supply';

      for (final uid in recipients) {
        await FirebaseNotificationWriter.send(
          recipientId: uid,
          senderId: _resolveAuditUid(),
          senderName: _staffName ?? 'RAFEEQAK Trust & Safety',
          type: 'admin_dispute',
          category: 'disputes',
          parcelId: isParcel ? refId : null,
          requestId: isWork ? refId : null,
          title: notifyDecision != null
              ? 'تم حسم البلاغ #${dispute.id}'
              : 'تحديث حالة البلاغ #${dispute.id}',
          titleAr: notifyDecision != null
              ? 'تم حسم البلاغ #${dispute.id}'
              : 'تحديث حالة البلاغ #${dispute.id}',
          titleEn: notifyDecision != null
              ? 'Dispute #${dispute.id} Resolved'
              : 'Dispute #${dispute.id} Assigned for Review',
          body: notifyDecision != null
              ? 'القرار الإداري: $notifyDecision'
              : 'جاري مراجعة بلاغك من قِبل فريق الدعم (${assignedTo ?? "Trust & Safety"}).',
          bodyAr: notifyDecision != null
              ? 'القرار الإداري: $notifyDecision'
              : 'جاري مراجعة بلاغك من قِبل فريق الدعم (${assignedTo ?? "Trust & Safety"}).',
          bodyEn: notifyDecision != null
              ? 'Resolution decision: $notifyDecision'
              : 'Your report is now under review by ${assignedTo ?? "Trust & Safety"}.',
          targetRoute: '/disputes/${dispute.id}',
        );
      }
    } catch (e) {
      _lastError = 'disputeUpdate(${dispute.id}): $e';
      notifyListeners();
    }
  }

  Future<void> _persistRideStatusOverride({
    required String rideId,
    required String uiStatus,
    required String reason,
  }) async {
    try {
      final fsStatus = mapRideUiStatusToFirestore(uiStatus);
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.rides)
          .doc(rideId)
          .update({
        'status': fsStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final driverId = _rideMetaById[rideId]?['driverId']?.toString().trim();
      if (driverId != null && driverId.isNotEmpty) {
        await FirebaseNotificationWriter.send(
          recipientId: driverId,
          senderId: _resolveAuditUid(),
          senderName: _staffName ?? 'RAFEEQAK Ops',
          type: 'ride_status_override',
          category: 'rides',
          rideId: rideId,
          title: 'تحديث إداري لحالة الرحلة',
          titleAr: 'تحديث إداري لحالة الرحلة',
          titleEn: 'Admin Ride Status Update',
          body: 'تم تحديث حالة رحلتك إلى: $uiStatus · السبب: $reason',
          bodyAr: 'تم تحديث حالة رحلتك إلى: $uiStatus · السبب: $reason',
          bodyEn: 'Your ride status was updated to $fsStatus. Reason: $reason',
          targetRoute: '/rides/$rideId',
        );
      }
    } catch (e) {
      _lastError = 'rideStatusOverride($rideId): $e';
      notifyListeners();
    }
  }

  Future<void> _persistBoardAdModeration({
    required BoardAdModel ad,
    required BoardAdStatus newStatus,
    required String reason,
    bool rethrowOnError = false,
  }) async {
    try {
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.boardAds)
          .doc(ad.id)
          .update({
        'status': newStatus.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final authorId = ad.authorId?.trim();
      if (authorId != null && authorId.isNotEmpty) {
        await FirebaseNotificationWriter.send(
          recipientId: authorId,
          senderId: _resolveAuditUid(),
          senderName: _staffName ?? 'RAFEEQAK Ops',
          type: 'board_ad_moderated',
          category: 'board',
          adId: ad.id,
          title: 'تحديث إداري على إعلانك في اللوحة',
          titleAr: 'تحديث إداري على إعلانك في اللوحة',
          titleEn: 'Board Ad Moderation Update',
          body:
              'تم تحديث حالة إعلانك (${ad.route}) إلى ${newStatus.name} · $reason',
          bodyAr:
              'تم تحديث حالة إعلانك (${ad.route}) إلى ${newStatus.name} · $reason',
          bodyEn:
              'Your board ad (${ad.route}) status was updated to ${newStatus.name}. Reason: $reason',
          targetRoute: '/board/${ad.id}',
        );
      }
    } catch (e) {
      _lastError = 'boardAdModeration(${ad.id}): $e';
      notifyListeners();
      if (rethrowOnError) rethrow;
    }
  }

  Future<void> _persistParcelStatusModeration({
    required String parcelId,
    required String uiStatus,
    required String reason,
  }) async {
    try {
      final fsStatus = mapParcelUiStatusToFirestore(uiStatus);
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.parcels)
          .doc(parcelId)
          .update({
        'status': fsStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final meta = _parcelMetaById[parcelId];
      final recipients = <String>{
        if (meta?['senderId'] != null &&
            meta!['senderId'].toString().trim().isNotEmpty)
          meta['senderId'].toString().trim(),
        if (meta?['driverId'] != null &&
            meta!['driverId'].toString().trim().isNotEmpty)
          meta['driverId'].toString().trim(),
      };
      for (final uid in recipients) {
        await FirebaseNotificationWriter.send(
          recipientId: uid,
          senderId: _resolveAuditUid(),
          senderName: _staffName ?? 'RAFEEQAK Ops',
          type: 'parcel_moderated',
          category: 'parcels',
          parcelId: parcelId,
          title: 'تحديث إداري لحالة الطرد',
          titleAr: 'تحديث إداري لحالة الطرد',
          titleEn: 'Admin Parcel Status Update',
          body: 'تم تحديث حالة الطرد إلى $uiStatus · السبب: $reason',
          bodyAr: 'تم تحديث حالة الطرد إلى $uiStatus · السبب: $reason',
          bodyEn: 'Parcel status updated to $fsStatus. Reason: $reason',
          targetRoute: '/parcels/$parcelId',
        );
      }
    } catch (e) {
      _lastError = 'parcelModeration($parcelId): $e';
      notifyListeners();
    }
  }

  Future<void> _persistStaffMember(
    AdminStaffMember member, {
    required bool isCreate,
  }) async {
    try {
      final ref = FirebaseFirestore.instance
          .collection(FirestoreCollections.adminStaff)
          .doc(member.id);
      if (isCreate) {
        await ref.set({
          'id': member.id,
          'name': _clampText(member.name, 100),
          'email': _clampText(member.email, 100),
          'role': serverRoleName(member.role),
          'isActive': member.isActive,
          'createdBy': _resolveAuditUid(),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await ref.update({
          'role': serverRoleName(member.role),
          'isActive': member.isActive,
          'updatedBy': _resolveAuditUid(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      _lastError = 'staffMember(${member.id}): $e';
      notifyListeners();
    }
  }
}
