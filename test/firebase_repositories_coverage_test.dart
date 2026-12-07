import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:mashwar/core/config/app_environment.dart';
import 'package:mashwar/data/models/booking_model.dart';
import 'package:mashwar/data/models/ride_model.dart';
import 'package:mashwar/data/models/worksite_models.dart';
import 'package:mashwar/data/repositories/implementations/firebase/firebase_admin_repository.dart';
import 'package:mashwar/data/repositories/implementations/firebase/firebase_board_repository.dart';
import 'package:mashwar/data/repositories/implementations/firebase/firebase_call_repository.dart';
import 'package:mashwar/data/repositories/implementations/firebase/firebase_chat_repository.dart';
import 'package:mashwar/data/repositories/implementations/firebase/firebase_parcels_repository.dart';
import 'package:mashwar/data/repositories/implementations/firebase/firebase_rides_repository.dart';
import 'package:mashwar/data/repositories/implementations/firebase/firebase_worksite_repository.dart';
import 'package:mashwar/data/services/firebase_firestore_service.dart';
import 'package:mashwar/data/services/mashwar_error_reporter.dart';
import 'package:mashwar/state/admin_provider.dart';

class _InMemorySecretWorksiteStore
    implements FirebaseWorksiteStore, FirebaseWorkRequestSecretStore {
  final Map<String, Map<String, dynamic>> requests = {};
  final Map<String, Map<String, dynamic>> handoverViews = {};
  final Map<String, Map<String, dynamic>> secrets = {};

  @override
  Future<Map<String, dynamic>?> getHandoverViewDoc(String requestId) async =>
      handoverViews[requestId];

  @override
  Future<Map<String, dynamic>?> getWorkRequestDoc(String requestId) async =>
      requests[requestId];

  @override
  Future<Map<String, dynamic>?> getWorkRequestSecretDoc(
    String requestId,
  ) async =>
      secrets[requestId];

  @override
  Future<void> setWorkRequestSecretDoc(
    String requestId,
    Map<String, dynamic> secretDoc,
  ) async {
    secrets[requestId] = Map<String, dynamic>.from(secretDoc);
  }

  @override
  Future<List<Map<String, dynamic>>> queryRequestEvents(
    String requestId,
  ) async =>
      const [];

  @override
  Future<List<Map<String, dynamic>>> queryWorkOffers(String requestId) async =>
      const [];

  @override
  Future<List<Map<String, dynamic>>> queryWorkRequests({
    WorkRequestStatus? status,
    String? municipality,
    String? requesterId,
    String? assignedProviderId,
    int limit = 50,
  }) async =>
      requests.values.take(limit).toList();
}

void main() {
  group('QA-REG-05: MashwarErrorReporter capture & ring-buffer behavior', () {
    tearDown(MashwarErrorReporter.clearForTesting);

    test('captures structured errors and evicts oldest beyond maxBufferSize',
        () {
      final reporter = MashwarErrorReporter(
        maxBufferSize: 3,
        endpoint: '',
        clock: () => DateTime.utc(2026, 12, 7, 12, 0),
      );

      for (var i = 1; i <= 5; i++) {
        reporter.captureError(
          StateError('err-$i'),
          entrypoint: 'consumer',
          source: 'repository',
          context: 'step-$i',
          extras: {'index': i},
        );
      }

      expect(reporter.bufferedCount, 3);
      expect(
        reporter.bufferedEvents.map((e) => e.context).toList(),
        ['step-3', 'step-4', 'step-5'],
      );
      expect(reporter.bufferedEvents.last.errorType, 'StateError');
      expect(reporter.bufferedEvents.last.message, contains('err-5'));
      expect(reporter.bufferedEvents.last.toJson()['entrypoint'], 'consumer');
    });

    test('captures FlutterErrorDetails via static facade', () {
      MashwarErrorReporter.clearForTesting();
      final details = FlutterErrorDetails(
        exception: ArgumentError('bad layout'),
        library: 'widgets library',
        context: ErrorDescription('while building TestWidget'),
      );

      final event = MashwarErrorReporter.recordFlutterError(
        details,
        entrypoint: 'admin',
      );

      expect(event.entrypoint, 'admin');
      expect(event.source, 'flutter_error');
      expect(event.library, 'widgets library');
      expect(event.context, contains('while building TestWidget'));
      expect(MashwarErrorReporter.recentErrors, isNotEmpty);
    });

    test('validates HTTPS telemetry endpoint and dispatches JSON payload',
        () async {
      expect(
        MashwarErrorReporter.parseValidHttpsEndpoint(
          'http://insecure.example.com/errors',
        ),
        isNull,
      );
      expect(
        MashwarErrorReporter.parseValidHttpsEndpoint(
          'https://telemetry.mashwar.qa/v1/errors',
        ),
        isNotNull,
      );

      final receivedPayloads = <Map<String, dynamic>>[];
      final mockClient = MockClient((request) async {
        expect(request.url.toString(), 'https://telemetry.mashwar.qa/v1/errors');
        expect(request.method, 'POST');
        receivedPayloads.add(
          Map<String, dynamic>.from(jsonDecode(request.body) as Map),
        );
        return http.Response('{"ok":true}', 202);
      });

      final reporter = MashwarErrorReporter(
        endpoint: 'https://telemetry.mashwar.qa/v1/errors',
        httpClient: mockClient,
      );

      final event = reporter.captureError(
        Exception('sync failure'),
        entrypoint: 'consumer',
        source: 'platform_error',
        fatal: true,
      );
      final delivered = await reporter.dispatchEvent(event);

      expect(delivered, isTrue);
      expect(receivedPayloads, isNotEmpty);
      expect(receivedPayloads.last['source'], 'platform_error');
      expect(receivedPayloads.last['fatal'], isTrue);
    });
  });

  group('QA-REG-04: Digital wallet disabled-state safety', () {
    test('AppEnvironment keeps digital wallet & automated escrow disabled', () {
      expect(AppEnvironment.enableDigitalWallet, isFalse);
      expect(AppEnvironment.enableEscrowClaims, isFalse);
    });
  });

  group('QA-INT-08: FirebaseRidesRepository date matching & instant booking',
      () {
    test('matchesSearchDate handles ISO, DMY, Arabic-Indic digits, and mismatch',
        () {
      final ride = RideModel(
        id: 'ride_cov_01',
        driverName: 'خالد',
        driverCar: 'لاندكروزر',
        driverPhone: '55110022',
        fromCity: 'الدوحة',
        toCity: 'الوكرة',
        pickupPoint: 'السد',
        dropoffPoint: 'الوكرة',
        departureTime: '09:30 ص',
        departureDate: '2026-12-20',
        departureAt: DateTime(2026, 12, 20, 9, 30),
        remainingSeats: 3,
        pricePerSeat: 25,
      );

      expect(
        FirebaseRidesRepository.matchesSearchDate(ride, '2026-12-20'),
        isTrue,
      );
      expect(
        FirebaseRidesRepository.matchesSearchDate(ride, '20/12/2026'),
        isTrue,
      );
      expect(
        FirebaseRidesRepository.matchesSearchDate(ride, '٢٠٢٦-١٢-٢٠'),
        isTrue,
      );
      expect(
        FirebaseRidesRepository.matchesSearchDate(ride, '2026-12-21'),
        isFalse,
      );
    });

    test('resolveInitialBookingStatus returns confirmed iff isInstantBooking is true',
        () {
      expect(
        FirebaseRidesRepository.resolveInitialBookingStatus(
          {'isInstantBooking': true},
        ),
        BookingStatus.confirmed,
      );
      expect(
        FirebaseRidesRepository.resolveInitialBookingStatus(
          {'isInstantBooking': false},
        ),
        BookingStatus.pending,
      );
      expect(
        FirebaseRidesRepository.resolveInitialBookingStatus(const {}),
        BookingStatus.pending,
      );
      expect(
        FirebaseRidesRepository.resolveInitialBookingStatus(
          {'isInstantBooking': 'true'},
        ),
        BookingStatus.pending,
      );
    });
  });

  group('QA-INT-10: FirebaseParcelsRepository public tracking sanitization', () {
    test('buildSanitizedPublicTrackingPayload clamps description and excludes PII',
        () {
      final payload =
          FirebaseParcelsRepository.buildSanitizedPublicTrackingPayload(
        trackingToken: 'trk_abcdef1234567890',
        parcelId: 'pcl_cov_01',
        senderId: 'usr_sender_cov',
        fromCity: 'الدوحة',
        toCity: 'لوسيل',
        status: 'inTransit',
        sizeLabel: 'small',
        description: 'X' * 360,
        driverVerified: true,
      );

      expect(payload['trackingToken'], 'trk_abcdef1234567890');
      expect(payload['parcelId'], 'pcl_cov_01');
      expect(payload['status'], 'inTransit');
      expect(payload['driverVerified'], isTrue);
      expect((payload['description'] as String).length, 300);
      expect(payload.containsKey('senderPhone'), isFalse);
      expect(payload.containsKey('receiverPhone'), isFalse);
      expect(payload.containsKey('pickupPin'), isFalse);
      expect(payload.containsKey('deliveryPin'), isFalse);

      // Unknown statuses are safely normalized to 'requested'
      final normalized =
          FirebaseParcelsRepository.buildSanitizedPublicTrackingPayload(
        trackingToken: 'trk_abcdef1234567890',
        parcelId: 'pcl_cov_02',
        senderId: 'usr_sender_cov',
        fromCity: 'الدوحة',
        toCity: 'لوسيل',
        status: 'invalid_status',
        sizeLabel: 'small',
        description: 'test',
        driverVerified: false,
      );
      expect(normalized['status'], 'requested');
    });
  });

  group('QA-INT-10: Firebase repositories lazy-Firestore constructor safety', () {
    test('constructing Firebase repositories does not eagerly touch Firestore',
        () async {
      final callRepo = FirebaseCallRepository();
      final chatRepo = FirebaseChatRepository();
      final boardRepo = FirebaseBoardRepository();
      final adminRepo = FirebaseAdminRepository();
      final ridesRepo = FirebaseRidesRepository();
      final parcelsRepo = FirebaseParcelsRepository();

      expect(callRepo, isA<FirebaseCallRepository>());
      expect(chatRepo, isA<FirebaseChatRepository>());
      expect(boardRepo, isA<FirebaseBoardRepository>());
      expect(adminRepo, isA<FirebaseAdminRepository>());
      expect(ridesRepo, isA<FirebaseRidesRepository>());
      expect(parcelsRepo, isA<FirebaseParcelsRepository>());

      // Safe no-Firebase runtime behavior
      expect(await ridesRepo.streamPublicRides().first, isEmpty);
      expect(await boardRepo.streamBoardAds().first, isEmpty);
      expect(
        await callRepo.watchIncomingCalls('   ').first,
        isEmpty,
      );
      expect(() => chatRepo.clearSessionCache(), returnsNormally);
      expect(FirebaseAdminRepository.formatAccentHex(0xFF0F2A43), '#FF0F2A43');
    });
  });

  group('QA-SEC-02: Worksite Spark handoverCode reads from work_request_secrets',
      () {
    test(
        'getRequesterHandoverCode reads from work_request_secrets and ignores public work_requests doc',
        () async {
      final store = _InMemorySecretWorksiteStore();
      store.requests['req_sec_01'] = {
        'id': 'req_sec_01',
        'requesterId': 'usr_req_01',
        // Stale/planted public field must NEVER be trusted or returned.
        'handoverCode': 'PUBLIC',
      };
      store.secrets['req_sec_01'] = {
        'requestId': 'req_sec_01',
        'requesterId': 'usr_req_01',
        'handoverCode': 'K7M9P2',
      };

      final repo = FirebaseWorksiteRepository.withDeps(
        store: store,
        functionsClient: FirebaseFunctionsCallableClient(
          httpClient: MockClient((_) async => http.Response('{}', 404)),
        ),
        currentUidProvider: () async => 'usr_req_01',
      );

      final code = await repo.getRequesterHandoverCode(
        requestId: 'req_sec_01',
        requesterId: 'usr_req_01',
      );
      expect(code, 'K7M9P2');

      // Remove secret doc -> must fail with not-found, NOT fall back to public doc.
      store.secrets.remove('req_sec_01');
      await expectLater(
        () => repo.getRequesterHandoverCode(
          requestId: 'req_sec_01',
          requesterId: 'usr_req_01',
        ),
        throwsA(
          isA<WorksiteRepositoryException>().having(
            (e) => e.code,
            'code',
            'not-found',
          ),
        ),
      );
    });
  });

  group('QA-INT-11: AdminProvider infra health check live probe & simulated tag',
      () {
    test('tags metrics as simulated when no live endpoint responds', () async {
      final admin = AdminProvider.forTesting(loggedIn: true);

      admin.runInfraHealthCheck();
      expect(admin.isInfraHealthSimulated, isTrue);
      expect(
        admin.infraServices.every((s) => s.status == 'simulated'),
        isTrue,
      );
      expect(
        admin.infraServices.every((s) => s.lastChecked.contains('simulated')),
        isTrue,
      );

      final ok = await admin.probeLiveInfraHealth(
        endpoint: Uri.parse('https://mashwar.qa/health.json'),
        httpClient: MockClient((_) async => http.Response('unavailable', 503)),
      );
      expect(ok, isFalse);
      expect(admin.isInfraHealthSimulated, isTrue);
    });

    test('switches to live metrics when /health.json responds 200', () async {
      final admin = AdminProvider.forTesting(loggedIn: true);

      final ok = await admin.probeLiveInfraHealth(
        endpoint: Uri.parse('https://mashwar.qa/health.json'),
        httpClient: MockClient(
          (_) async => http.Response('{"status":"operational"}', 200),
        ),
      );
      expect(ok, isTrue);
      expect(admin.isInfraHealthSimulated, isFalse);
      expect(
        admin.infraServices.every((s) => s.status == 'operational'),
        isTrue,
      );
      expect(
        admin.infraServices.every((s) => s.lastChecked.contains('live')),
        isTrue,
      );
    });
  });
}
