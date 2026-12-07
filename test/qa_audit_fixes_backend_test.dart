import 'package:flutter_test/flutter_test.dart';

import 'package:mashwar/data/models/admin_platform_models.dart';
import 'package:mashwar/data/models/ride_model.dart';
import 'package:mashwar/data/repositories/implementations/firebase/firebase_admin_repository.dart';
import 'package:mashwar/data/repositories/implementations/firebase/firebase_parcels_repository.dart';
import 'package:mashwar/data/repositories/implementations/firebase/firebase_rides_repository.dart';
import 'package:mashwar/data/services/chat_attachment_picker.dart';
import 'package:mashwar/services/webrtc_voice_engine_stub.dart';
import 'package:mashwar/state/admin_provider.dart';

class _ThrowingStaffRecordGateway implements AdminBackendGateway {
  final bool throwOnFetch;
  final Map<String, dynamic>? staffRecord;
  final AdminAuthSessionResult? activeSession;
  int signOutCalls = 0;

  _ThrowingStaffRecordGateway({
    this.throwOnFetch = false,
    this.staffRecord,
    this.activeSession,
  });

  @override
  Future<AdminAuthSessionResult> signInWithEmailAndPassword(
    String email,
    String password,
  ) async {
    return AdminAuthSessionResult(
      uid: 'non_admin_uid_01',
      email: email,
      displayName: 'Regular Consumer',
      idToken: 'fake-token',
    );
  }

  @override
  Future<void> signOut() async {
    signOutCalls += 1;
  }

  @override
  AdminAuthSessionResult? currentSession() => activeSession;

  @override
  Future<Map<String, dynamic>?> fetchAdminStaffRecord(String uid) async {
    if (throwOnFetch) {
      throw StateError('permission-denied on admin_staff/$uid');
    }
    return staffRecord;
  }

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
  }) async =>
      const {};

  @override
  Future<Map<String, dynamic>> callAdminModerateWorkRequest({
    required String requestId,
    required String action,
    required String adminUid,
    String? targetStatus,
    String? reason,
  }) async =>
      const {};
}

void main() {
  group('QA-INT-01: accentHex hex string serialization & dual parsing', () {
    test('FirebaseAdminRepository.formatAccentHex formats int as #AARRGGBB', () {
      expect(
        FirebaseAdminRepository.formatAccentHex(0xFF0F2A43),
        '#FF0F2A43',
      );
      expect(
        FirebaseAdminRepository.formatAccentHex(0x0000ABCD),
        '#0000ABCD',
      );
      expect(
        FirebaseAdminRepository.formatAccentHex('#FF8A1538'),
        '#FF8A1538',
      );
      expect(FirebaseAdminRepository.formatAccentHex(null), isNull);
    });

    test('AdminServiceDefinition.fromJson parses both String hex and int', () {
      final fromHash8 = AdminServiceDefinition.fromJson({
        'id': 'svc_1',
        'code': 'rides',
        'nameAr': 'مشاوير',
        'nameEn': 'Rides',
        'descriptionAr': '',
        'descriptionEn': '',
        'accentHex': '#FF8A1538',
      });
      expect(fromHash8.accentHex, 0xFF8A1538);

      final fromHash6 = AdminServiceDefinition.fromJson({
        'id': 'svc_2',
        'code': 'parcels',
        'nameAr': 'طرود',
        'nameEn': 'Parcels',
        'descriptionAr': '',
        'descriptionEn': '',
        'accentHex': '#10B981',
      });
      expect(fromHash6.accentHex, 0xFF10B981);

      final fromInt = AdminServiceDefinition.fromJson({
        'id': 'svc_3',
        'code': 'worksite',
        'nameAr': 'توريد',
        'nameEn': 'Worksite',
        'descriptionAr': '',
        'descriptionEn': '',
        'accentHex': 0xFF1D4ED8,
      });
      expect(fromInt.accentHex, 0xFF1D4ED8);

      final fromInvalid = AdminServiceDefinition.fromJson({
        'id': 'svc_4',
        'code': 'fallback',
        'nameAr': 'افتراضي',
        'nameEn': 'Fallback',
        'descriptionAr': '',
        'descriptionEn': '',
        'accentHex': 'not-a-color',
      });
      expect(fromInvalid.accentHex, 0xFF0F2A43);
    });
  });

  group('QA-INT-06: buildSanitizedPublicTrackingPayload 300-char clamp', () {
    test('clamps description to 300 characters matching firestore.rules', () {
      final longDescription = 'A' * 450;
      final payload =
          FirebaseParcelsRepository.buildSanitizedPublicTrackingPayload(
        trackingToken: 'tok_1234567890abcdef',
        parcelId: 'pcl_001',
        senderId: 'usr_sender_01',
        fromCity: 'الدوحة',
        toCity: 'الخور',
        status: 'requested',
        sizeLabel: 'medium',
        description: longDescription,
        driverVerified: false,
      );

      expect(payload['description'], isA<String>());
      expect((payload['description'] as String).length, 300);
      expect(payload['description'], 'A' * 300);
    });
  });

  group('QA-SEC-13: AdminProvider always signs out on failed staff auth', () {
    test('signInStaffWithFirebase calls signOut when fetchAdminStaffRecord throws', () async {
      final gateway = _ThrowingStaffRecordGateway(throwOnFetch: true);
      final admin = AdminProvider.forTesting(
        loggedIn: false,
        backendGateway: gateway,
      );

      final ok = await admin.signInStaffWithFirebase(
        'consumer@example.com',
        'Password123!',
      );

      expect(ok, isFalse);
      expect(admin.isLoggedIn, isFalse);
      expect(admin.staffUid, isNull);
      expect(gateway.signOutCalls, 1);
    });

    test('signInStaffWithFirebase calls signOut when staff record is missing', () async {
      final gateway = _ThrowingStaffRecordGateway(staffRecord: null);
      final admin = AdminProvider.forTesting(
        loggedIn: false,
        backendGateway: gateway,
      );

      final ok = await admin.signInStaffWithFirebase(
        'consumer@example.com',
        'Password123!',
      );

      expect(ok, isFalse);
      expect(admin.isLoggedIn, isFalse);
      expect(gateway.signOutCalls, 1);
    });

    test('restoreStaffSession calls signOut when fetchAdminStaffRecord throws', () async {
      final gateway = _ThrowingStaffRecordGateway(
        throwOnFetch: true,
        activeSession: const AdminAuthSessionResult(
          uid: 'leaked_consumer_uid',
          email: 'consumer@example.com',
        ),
      );
      final admin = AdminProvider.forTesting(
        loggedIn: false,
        backendGateway: gateway,
      );

      final ok = await admin.restoreStaffSession();

      expect(ok, isFalse);
      expect(admin.isLoggedIn, isFalse);
      expect(admin.staffUid, isNull);
      expect(gateway.signOutCalls, 1);
    });
  });

  group('QA-INT-08: FirebaseRidesRepository.matchesSearchDate', () {
    test('matches departureAt and departureDate on the same calendar day', () {
      final ride = RideModel(
        id: 'r_date_1',
        driverName: 'سالم',
        driverCar: 'كامري',
        driverPhone: '55112233',
        fromCity: 'الدوحة',
        toCity: 'الخور',
        pickupPoint: 'مشيرب',
        dropoffPoint: 'الخور',
        departureTime: '08:00 ص',
        departureDate: '2026-12-15',
        departureAt: DateTime(2026, 12, 15, 8, 0),
        remainingSeats: 3,
        pricePerSeat: 35,
      );

      expect(
        FirebaseRidesRepository.matchesSearchDate(ride, '2026-12-15'),
        isTrue,
      );
      expect(
        FirebaseRidesRepository.matchesSearchDate(ride, '15/12/2026'),
        isTrue,
      );
      expect(
        FirebaseRidesRepository.matchesSearchDate(ride, '2026-12-16'),
        isFalse,
      );
    });
  });

  group('QA-INT-03: PlatformMashwarVoiceEngine stub support gate', () {
    test('respects explicit isSupportedOverride and supports test runs', () {
      expect(
        PlatformMashwarVoiceEngine(isSupportedOverride: false).isSupported,
        isFalse,
      );
      expect(
        PlatformMashwarVoiceEngine(isSupportedOverride: true).isSupported,
        isTrue,
      );
      expect(PlatformMashwarVoiceEngine().isSupported, isTrue);
    });
  });

  group('QA-SEC-11: ChatAttachmentPicker URL validation', () {
    test('rejects javascript: and active-content data: URIs', () {
      expect(
        ChatAttachmentPicker.isSafeAttachmentUrl('javascript:alert(1)'),
        isFalse,
      );
      expect(
        ChatAttachmentPicker.isSafeAttachmentUrl(
          'data:text/html;base64,PHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg==',
        ),
        isFalse,
      );
      expect(
        ChatAttachmentPicker.isSafeAttachmentUrl(
          'data:image/svg+xml;base64,PHN2Zy8+',
        ),
        isFalse,
      );
      expect(
        ChatAttachmentPicker.isSafeAttachmentUrl(
          'data:application/xhtml+xml;base64,PGh0bWwvPg==',
        ),
        isFalse,
      );
      expect(
        ChatAttachmentPicker.isSafeAttachmentUrl(
          'https://firebasestorage.googleapis.com/v0/b/mashwar/o/file.pdf',
        ),
        isTrue,
      );
      expect(
        ChatAttachmentPicker.isSafeAttachmentUrl(
          'data:image/png;base64,iVBORw0KGgo=',
        ),
        isTrue,
      );
    });
  });
}
