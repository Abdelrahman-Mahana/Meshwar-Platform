import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mashwar/core/config/app_environment.dart';
import 'package:mashwar/data/models/board_ad_model.dart';
import 'package:mashwar/data/models/booking_model.dart';
import 'package:mashwar/data/models/chat_message_model.dart';
import 'package:mashwar/data/models/parcel_model.dart';
import 'package:mashwar/data/models/user_model.dart';
import 'package:mashwar/data/models/worksite_models.dart';
import 'package:mashwar/data/repositories/app_repositories.dart';
import 'package:mashwar/data/repositories/contracts/i_auth_repository.dart';
import 'package:mashwar/data/repositories/contracts/i_board_repository.dart';
import 'package:mashwar/data/repositories/contracts/i_chat_repository.dart';
import 'package:mashwar/data/repositories/contracts/i_worksite_repository.dart';
import 'package:mashwar/data/repositories/implementations/parcels_repository_impl.dart';
import 'package:mashwar/data/repositories/implementations/provider_repository_impl.dart';
import 'package:mashwar/data/repositories/implementations/rides_repository_impl.dart';
import 'package:mashwar/data/repositories/implementations/worksite_repository_impl.dart';
import 'package:mashwar/screens/driver/driver_rides_management_screens.dart';
import 'package:mashwar/state/admin_provider.dart';
import 'package:mashwar/state/auth_provider.dart';
import 'package:mashwar/state/board_provider.dart';
import 'package:mashwar/state/chat_provider.dart';
import 'package:mashwar/state/parcels_provider.dart';
import 'package:mashwar/state/rides_provider.dart';
import 'package:mashwar/state/settings_provider.dart';
import 'package:mashwar/state/worksite_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubChatRepo implements IChatRepository {
  int clearCacheCalls = 0;
  final Map<String, StreamController<List<ConversationSummary>>> _controllers =
      {};

  StreamController<List<ConversationSummary>> controllerFor(String uid) =>
      _controllers.putIfAbsent(
        uid,
        () => StreamController<List<ConversationSummary>>.broadcast(),
      );

  @override
  void clearSessionCache() {
    clearCacheCalls++;
  }

  @override
  Future<List<ChatMessageModel>> getMessages(
    String conversationId, {
    String? peerName,
    String? routeContext,
  }) async =>
      const [];

  @override
  Future<void> markConversationRead({
    required String conversationId,
    required String userId,
  }) async {}

  @override
  Future<ChatMessageModel> sendMessage({
    required String conversationId,
    required String senderId,
    required String senderName,
    required String text,
    String? attachmentUrl,
    String? attachmentName,
    String? attachmentType,
    int? attachmentSizeBytes,
    String? recipientId,
    String? recipientName,
    String? tripRoute,
    String? contextType,
    String? contextId,
  }) async {
    return ChatMessageModel(
      id: 'm1',
      conversationId: conversationId,
      senderId: senderId,
      senderName: senderName,
      text: text,
      timestamp: DateTime.now().toUtc(),
      attachmentUrl: attachmentUrl,
      attachmentName: attachmentName,
      attachmentType: attachmentType,
      attachmentSizeBytes: attachmentSizeBytes,
    );
  }

  @override
  Stream<List<ChatMessageModel>> streamMessages(String conversationId) =>
      const Stream.empty();

  @override
  Stream<List<ConversationSummary>> streamMyConversations(String userId) =>
      controllerFor(userId).stream;

  Future<void> dispose() async {
    for (final c in _controllers.values) {
      await c.close();
    }
  }
}

class _StubBoardRepo implements IBoardRepository, IBoardLifecycleRepository {
  bool shouldSucceed = true;
  final List<BoardOfferModel> storedOffers = [];
  final List<String> completedAdIds = [];

  @override
  Future<BoardAdModel> createBoardAd(BoardAdModel ad) async => ad;

  @override
  Future<bool> deleteAd(String adId) async => shouldSucceed;

  @override
  Future<List<BoardAdModel>> getBoardAds({
    BoardAdType? type,
    String? fromCity,
    String? toCity,
  }) async =>
      const [];

  @override
  Future<List<BoardAdModel>> getMyAds() async => const [];

  @override
  Future<List<BoardAdModel>> getMySentOffers() async => const [];

  @override
  Future<List<BoardOfferModel>> getOffersForAd(String adId) async =>
      storedOffers.where((o) => o.adId == adId).toList();

  @override
  Future<bool> makeOffer({
    required String adId,
    required int offerPrice,
    required String timeText,
    required String driverName,
    String? note,
    String? driverId,
    double? driverRating,
  }) async {
    if (!shouldSucceed) return false;
    storedOffers.add(
      BoardOfferModel(
        id: 'off_${storedOffers.length + 1}',
        adId: adId,
        driverId: driverId ?? 'driver_2',
        driverName: driverName,
        price: offerPrice,
        note: note,
        timeText: timeText,
        createdAt: DateTime.now().toUtc(),
      ),
    );
    return true;
  }

  @override
  Future<bool> respondToOffer({
    required String adId,
    required String offerId,
    required String status,
    String? offererId,
    String? adTitle,
    String? responderName,
  }) async {
    if (!shouldSucceed) return false;
    for (var i = 0; i < storedOffers.length; i++) {
      if (storedOffers[i].id == offerId) {
        storedOffers[i] = storedOffers[i].copyWith(status: status);
      }
    }
    return true;
  }

  @override
  Stream<List<BoardOfferModel>> streamOffersForAd(String adId) =>
      Stream.value(storedOffers.where((o) => o.adId == adId).toList());

  @override
  Future<bool> withdrawOffer(String adId) async => shouldSucceed;

  @override
  Future<bool> completeMatchedAd({
    required String adId,
    String? peerUserId,
    String? adTitle,
  }) async {
    if (!shouldSucceed) return false;
    completedAdIds.add(adId);
    return true;
  }
}

class _LiveStreamWorksiteRepo implements IWorksiteRepository {
  final WorksiteRepositoryImpl delegate = WorksiteRepositoryImpl();
  final Map<String, StreamController<List<AppNotificationModel>>>
      _notifControllers = {};
  final List<String> subscribedUsers = [];

  StreamController<List<AppNotificationModel>> controllerFor(String uid) =>
      _notifControllers.putIfAbsent(
        uid,
        () => StreamController<List<AppNotificationModel>>.broadcast(),
      );

  @override
  Stream<List<AppNotificationModel>> streamNotifications({
    required String userId,
    int limit = 50,
  }) {
    subscribedUsers.add(userId);
    return controllerFor(userId).stream;
  }

  @override
  Future<void> markNotificationRead(
    String notificationId, {
    String? userId,
  }) =>
      delegate.markNotificationRead(notificationId, userId: userId);

  @override
  Future<WorkRequest> acceptOffer({
    required String requestId,
    required String offerId,
    required String requesterId,
  }) =>
      delegate.acceptOffer(
        requestId: requestId,
        offerId: offerId,
        requesterId: requesterId,
      );

  @override
  Future<WorkRequest> cancelRequest({
    required String requestId,
    required String requesterId,
    String? reason,
  }) =>
      delegate.cancelRequest(
        requestId: requestId,
        requesterId: requesterId,
        reason: reason,
      );

  @override
  Future<WorkRequest> createRequest(WorkRequest request) =>
      delegate.createRequest(request);

  @override
  Future<WorkRequest?> getRequestById(String requestId) =>
      delegate.getRequestById(requestId);

  @override
  Future<String> getRequesterHandoverCode({
    required String requestId,
    required String requesterId,
  }) =>
      delegate.getRequesterHandoverCode(
        requestId: requestId,
        requesterId: requesterId,
      );

  @override
  Future<List<WorkOffer>> listOffersForRequest(String requestId) =>
      delegate.listOffersForRequest(requestId);

  @override
  Future<List<RequestEvent>> listRequestEvents(String requestId) =>
      delegate.listRequestEvents(requestId);

  @override
  Future<List<WorkRequest>> listRequests({
    WorkRequestStatus? status,
    String? municipality,
    String? requesterId,
    String? assignedProviderId,
    int limit = 50,
  }) =>
      delegate.listRequests(
        status: status,
        municipality: municipality,
        requesterId: requesterId,
        assignedProviderId: assignedProviderId,
        limit: limit,
      );

  @override
  Future<WorkRequest> recordPaymentStatus({
    required String requestId,
    required PaymentMethod method,
    required PaymentSettlementStatus settlementStatus,
    required String actorId,
    required String actorRole,
    String? proofUrl,
    String? referenceNumber,
  }) =>
      delegate.recordPaymentStatus(
        requestId: requestId,
        method: method,
        settlementStatus: settlementStatus,
        actorId: actorId,
        actorRole: actorRole,
        proofUrl: proofUrl,
        referenceNumber: referenceNumber,
      );

  @override
  Future<WorkRequest> reportDispute({
    required String requestId,
    required String reporterId,
    required String reporterRole,
    required String reason,
  }) =>
      delegate.reportDispute(
        requestId: requestId,
        reporterId: reporterId,
        reporterRole: reporterRole,
        reason: reason,
      );

  @override
  Future<WorkOffer> submitOffer(WorkOffer offer) => delegate.submitOffer(offer);

  @override
  Future<RequestRating> submitRating(RequestRating rating) =>
      delegate.submitRating(rating);

  @override
  Future<WorkRequest> updateFulfillmentStatus({
    required String requestId,
    required WorkRequestStatus nextStatus,
    required String actorId,
    required String actorRole,
    String? note,
    String? receiptImageUrl,
    MoneyMinor? actualReceiptTotalMinor,
  }) =>
      delegate.updateFulfillmentStatus(
        requestId: requestId,
        nextStatus: nextStatus,
        actorId: actorId,
        actorRole: actorRole,
        note: note,
        receiptImageUrl: receiptImageUrl,
        actualReceiptTotalMinor: actualReceiptTotalMinor,
      );

  @override
  Future<HandoverVerificationResult> verifyHandoverCode({
    required String requestId,
    required String providerId,
    required String code,
  }) =>
      delegate.verifyHandoverCode(
        requestId: requestId,
        providerId: providerId,
        code: code,
      );

  @override
  Future<void> withdrawOffer({
    required String requestId,
    required String offerId,
    required String providerId,
  }) =>
      delegate.withdrawOffer(
        requestId: requestId,
        offerId: offerId,
        providerId: providerId,
      );

  Future<void> dispose() async {
    for (final c in _notifControllers.values) {
      await c.close();
    }
  }
}

class _DriverAuthStub implements IAuthRepository {
  UserModel? _current;
  _DriverAuthStub(this._current);

  @override
  bool get isPhoneOtpSupported => false;

  @override
  Future<String?> currentUid() async => _current?.id;

  @override
  Future<void> deleteAccount({String? reason}) async {
    _current = null;
  }

  @override
  Future<UserModel?> getCurrentUser() async => _current;

  @override
  Future<bool> isSignedIn() async => _current != null;

  @override
  Future<UserModel> loginWithEmail(String email, String password) async =>
      _current!;

  @override
  Future<UserModel> registerWithEmail({
    required String email,
    required String password,
    String? fullName,
    String? phone,
  }) async =>
      _current!;

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<bool> sendPhoneOtp(String phone) async => false;

  @override
  Future<void> signOut() async {
    _current = null;
  }

  @override
  Future<bool> submitNationalId({
    required String nationalId,
    required String idFrontImage,
    required String idBackImage,
    required String selfieImage,
  }) async =>
      true;

  @override
  Future<UserModel> updateProfile(UserModel user) async {
    _current = user;
    return user;
  }

  @override
  Future<UserModel> verifyPhoneOtp(String phone, String code) async =>
      _current!;
}

class _SeedableLiveRidesRepo extends RidesRepositoryImpl {
  final List<BookingModel> _customBookings = [];
  final StreamController<void> _customBookingsChanged =
      StreamController<void>.broadcast();
  int bookRideCallCount = 0;

  _SeedableLiveRidesRepo() : super(seedSampleData: false);

  void seedBooking(BookingModel booking) {
    _customBookings.removeWhere((b) => b.id == booking.id);
    _customBookings.insert(0, booking);
    if (!_customBookingsChanged.isClosed) {
      _customBookingsChanged.add(null);
    }
  }

  @override
  Future<BookingModel> bookRide({
    required String rideId,
    required int seats,
    required String pickupLocation,
    required String dropoffLocation,
  }) async {
    bookRideCallCount++;
    final created = await super.bookRide(
      rideId: rideId,
      seats: seats,
      pickupLocation: pickupLocation,
      dropoffLocation: dropoffLocation,
    );
    _customBookings.insert(0, created);
    if (!_customBookingsChanged.isClosed) {
      _customBookingsChanged.add(null);
    }
    return created;
  }

  List<BookingModel> _driverSlice(String driverId) =>
      List<BookingModel>.unmodifiable(
        _customBookings.where((b) => b.driverId == driverId),
      );

  @override
  Future<List<BookingModel>> getBookingsForMyRides(String driverId) async =>
      _driverSlice(driverId.trim());

  @override
  Stream<List<BookingModel>> streamBookingsForDriver(String driverId) {
    final clean = driverId.trim();
    return Stream<List<BookingModel>>.multi((sub) {
      sub.add(_driverSlice(clean));
      final s = _customBookingsChanged.stream.listen((_) {
        if (!sub.isClosed) sub.add(_driverSlice(clean));
      });
      sub.onCancel = s.cancel;
    });
  }

  @override
  Stream<List<BookingModel>> streamDriverBookings(String driverId) =>
      streamBookingsForDriver(driverId);

  @override
  Future<bool> respondToBooking({
    required String bookingId,
    required String status,
    String? passengerId,
    String? rideTitle,
    String? reason,
  }) async {
    final idx = _customBookings.indexWhere((b) => b.id == bookingId);
    if (idx == -1) return false;
    await super.respondToBooking(
      bookingId: bookingId,
      status: status,
      passengerId: passengerId,
      rideTitle: rideTitle,
      reason: reason,
    );
    final parsed = BookingStatus.values.firstWhere(
      (e) => e.name == status,
      orElse: () => status == 'rejected'
          ? BookingStatus.cancelled
          : BookingStatus.confirmed,
    );
    _customBookings[idx] = _customBookings[idx].copyWith(
      status: parsed,
      cancellationReason: reason,
    );
    if (!_customBookingsChanged.isClosed) {
      _customBookingsChanged.add(null);
    }
    return true;
  }

  @override
  Future<bool> startRide(String rideId) async {
    final ok = await super.startRide(rideId);
    for (var i = 0; i < _customBookings.length; i++) {
      final b = _customBookings[i];
      if (b.rideId != rideId) continue;
      if (b.status == BookingStatus.confirmed) {
        _customBookings[i] = b.copyWith(status: BookingStatus.active);
      } else if (b.status == BookingStatus.pending) {
        _customBookings[i] = b.copyWith(
          status: BookingStatus.cancelled,
          cancellationReason: 'ride_departed',
        );
      }
    }
    if (!_customBookingsChanged.isClosed) {
      _customBookingsChanged.add(null);
    }
    return ok;
  }

  Future<void> dispose() => _customBookingsChanged.close();
}

void main() {
  tearDown(() {
    AppEnvironment.setFirebaseRuntimeActive(false);
    AppRepositories.instance.useLocalMocks(allowDevMocks: true);
  });

  group('Cross-Account Real-Time Sync Regressions', () {
    test(
      'IChatRepository.canonicalConversationId is symmetric regardless of UID order',
      () {
        final ab = IChatRepository.canonicalConversationId(
          uidA: 'uid_khalid_001',
          uidB: 'uid_ahmed_002',
          contextType: 'board',
          contextId: 'ad_lusail_alkhor',
        );
        final ba = IChatRepository.canonicalConversationId(
          uidA: 'uid_ahmed_002',
          uidB: 'uid_khalid_001',
          contextType: 'board',
          contextId: 'ad_lusail_alkhor',
        );

        expect(ab, equals(ba));
        expect(ab, startsWith('dm_board_ad_lusail_alkhor_'));
        expect(ab.contains('uid_ahmed_002'), isTrue);
        expect(ab.contains('uid_khalid_001'), isTrue);
      },
    );

    test('BoardAdModel.isOwnedBy checks real authorId instead of my_ad_ prefix',
        () {
      const firestoreAd = BoardAdModel(
        id: 'seed_ad_lusail_alkhor',
        authorId: 'uid_khalid_001',
        type: BoardAdType.rideRequest,
        authorName: 'م. خالد الكواري',
        postedAgo: 'الآن',
        fromCity: 'لوسيل',
        toCity: 'الخور',
        timeText: 'اليوم 5:00 م',
        description: 'طلب توصيل',
        priceOrBudget: 40,
      );

      expect(firestoreAd.isOwnedBy('uid_khalid_001'), isTrue);
      expect(firestoreAd.isOwnedBy('uid_ahmed_002'), isFalse);
      expect(firestoreAd.isOwnedBy(null), isFalse);
      expect(firestoreAd.isOwnedBy(''), isFalse);
    });

    test(
      'BoardProvider.submitOffer & respondToOffer return real status and revert on failure',
      () async {
        final stubRepo = _StubBoardRepo();
        AppRepositories.instance.configure(boardRepo: stubRepo);

        final provider = BoardProvider(initialUserId: 'uid_ahmed_002');
        final ad = provider.postAd(
          type: BoardAdType.rideRequest,
          fromCity: 'لوسيل',
          toCity: 'الخور',
          timeText: '5:00 PM',
          description: 'Need seat',
          priceOrBudget: 40,
          authorId: 'uid_khalid_001',
          authorName: 'Eng. Khalid',
        );

        // Failure case must return false, set lastError, and NOT leave offerSent
        stubRepo.shouldSucceed = false;
        final failed = await provider.submitOffer(
          adId: ad.id,
          offerPrice: 35,
          note: 'Can pick up',
          driverId: 'uid_ahmed_002',
          driverName: 'Ahmed',
        );
        expect(failed, isFalse);
        expect(provider.lastError, isNotNull);
        expect(
          provider.allAds.firstWhere((a) => a.id == ad.id).status,
          BoardAdStatus.active,
        );

        // Success case persists offer and responds cleanly
        stubRepo.shouldSucceed = true;
        final succeeded = await provider.submitOffer(
          adId: ad.id,
          offerPrice: 35,
          note: 'Can pick up',
          driverId: 'uid_ahmed_002',
          driverName: 'Ahmed',
        );
        expect(succeeded, isTrue);
        expect(stubRepo.storedOffers.length, 1);

        final responded = await provider.respondToOffer(
          adId: ad.id,
          offerId: stubRepo.storedOffers.first.id,
          status: 'accepted',
          offererId: 'uid_ahmed_002',
          acceptedPrice: 35,
        );
        expect(responded, isTrue);
        expect(stubRepo.storedOffers.first.status, 'accepted');
        expect(
          provider.allAds.firstWhere((a) => a.id == ad.id).status,
          BoardAdStatus.matched,
        );
        expect(
          provider.myAds.firstWhere((a) => a.id == ad.id).status,
          BoardAdStatus.matched,
        );
        expect(
          provider.filteredAds.any((a) => a.id == ad.id),
          isFalse,
        );

        final completed = await provider.completeMatchedAd(
          ad.id,
          peerUserId: 'uid_ahmed_002',
          adTitle: ad.route,
        );
        expect(completed, isTrue);
        expect(stubRepo.completedAdIds, contains(ad.id));
        expect(
          provider.allAds.firstWhere((a) => a.id == ad.id).status,
          BoardAdStatus.completed,
        );
        expect(
          provider.myAds.firstWhere((a) => a.id == ad.id).status,
          BoardAdStatus.completed,
        );
      },
    );

    test(
      'ChatProvider.syncAuthSession clears session cache and resets unread counts on account switch',
      () async {
        final stubChat = _StubChatRepo();
        final provider = ChatProvider(chatRepository: stubChat);

        provider.syncAuthSession(uid: 'uid_user_a');
        stubChat.controllerFor('uid_user_a').add([
          ConversationSummary(
            id: 'dm_board_ad1_uid_user_a_uid_user_b',
            participantIds: const ['uid_user_a', 'uid_user_b'],
            participantNames: const {
              'uid_user_a': 'User A',
              'uid_user_b': 'User B',
            },
            lastMessage: 'Hello from B',
            lastSenderId: 'uid_user_b',
            lastMessageTimestamp: DateTime.now().toUtc(),
            unreadCount: 2,
            unreadCounts: const {'uid_user_a': 2, 'uid_user_b': 0},
          ),
        ]);
        await Future<void>.delayed(Duration.zero);
        expect(provider.conversations.length, 1);
        expect(provider.totalUnreadCount, 2);

        // Switch to User B -> stale User A threads & counts cleared immediately
        final prevClearCount = stubChat.clearCacheCalls;
        provider.syncAuthSession(uid: 'uid_user_b');
        expect(stubChat.clearCacheCalls, greaterThan(prevClearCount));
        expect(provider.conversations, isEmpty);
        expect(provider.totalUnreadCount, 0);

        // User B receives live thread update
        stubChat.controllerFor('uid_user_b').add([
          ConversationSummary(
            id: 'dm_board_ad1_uid_user_a_uid_user_b',
            participantIds: const ['uid_user_a', 'uid_user_b'],
            participantNames: const {
              'uid_user_a': 'User A',
              'uid_user_b': 'User B',
            },
            lastMessage: 'Hello from A',
            lastSenderId: 'uid_user_a',
            lastMessageTimestamp: DateTime.now().toUtc(),
            unreadCount: 1,
            unreadCounts: const {'uid_user_a': 0, 'uid_user_b': 1},
          ),
        ]);
        await Future<void>.delayed(Duration.zero);
        expect(provider.conversations.length, 1);
        expect(provider.totalUnreadCount, 1);

        provider.dispose();
        await stubChat.dispose();
      },
    );

    test(
      'WorksiteProvider.syncAuthSession re-subscribes to live streamNotifications on account switch',
      () async {
        AppEnvironment.setFirebaseRuntimeActive(true);
        final repo = _LiveStreamWorksiteRepo();
        final provider = WorksiteProvider(worksiteRepository: repo);

        provider.syncAuthSession(uid: 'uid_account_a', fullName: 'Account A');
        expect(repo.subscribedUsers, contains('uid_account_a'));

        repo.controllerFor('uid_account_a').add([
          AppNotificationModel(
            id: 'notif_a_1',
            userId: 'uid_account_a',
            title: 'Offer for A',
            titleAr: 'عرض لحساب أ',
            titleEn: 'Offer for A',
            body: 'Body A',
            bodyAr: 'تفاصيل أ',
            bodyEn: 'Body A',
            type: 'board_offer',
            category: 'board',
            adId: 'ad_1',
            isRead: false,
            createdAt: DateTime.now().toUtc(),
          ),
        ]);
        await Future<void>.delayed(Duration.zero);
        expect(provider.notifications.length, 1);
        expect(provider.unreadNotificationsCount, 1);

        // Switch to Account B -> clears Account A notifications and subscribes to B
        provider.syncAuthSession(uid: 'uid_account_b', fullName: 'Account B');
        expect(provider.notifications, isEmpty);
        expect(provider.unreadNotificationsCount, 0);
        expect(repo.subscribedUsers, contains('uid_account_b'));

        repo.controllerFor('uid_account_b').add([
          AppNotificationModel(
            id: 'notif_b_1',
            userId: 'uid_account_b',
            title: 'New Chat Message',
            titleAr: 'رسالة جديدة',
            titleEn: 'New Chat Message',
            body: 'Hi Khalid',
            bodyAr: 'مرحباً خالد',
            bodyEn: 'Hi Khalid',
            type: 'chat_message',
            category: 'chat',
            conversationId: 'dm_board_ad1_a_b',
            isRead: false,
            createdAt: DateTime.now().toUtc(),
          ),
        ]);
        await Future<void>.delayed(Duration.zero);
        expect(provider.notifications.length, 1);
        expect(provider.notifications.first.id, 'notif_b_1');
        expect(provider.unreadNotificationsCount, 1);

        provider.dispose();
        await repo.dispose();
      },
    );

    testWidgets(
      'DriverRequestsScreen accepting a pending booking confirms it, stays on screen (no auto-push to DriverPreTripScreen), and updates Roster & Start bar',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        AppEnvironment.setFirebaseRuntimeActive(true);
        final ridesRepo = _SeedableLiveRidesRepo();
        final parcelsRepo = ParcelsRepositoryImpl(seedSampleData: false);
        AppRepositories.instance.configure(
          ridesRepo: ridesRepo,
          parcelsRepo: parcelsRepo,
        );

        const driverUser = UserModel(
          id: 'driver_live_01',
          fullName: 'سالم القحطاني',
          phone: '55998877',
          gender: UserGender.male,
          email: 'driver@mashwar.qa',
          isVerified: true,
        );
        final auth = AuthProvider(
          authRepository: _DriverAuthStub(driverUser),
          useDevMockAuth: false,
        );
        await auth.loginWithEmail('driver@mashwar.qa', 'Pass1234!');

        final rides = RidesProvider(initialUserId: driverUser.id);
        rides.syncAuthSession(uid: driverUser.id);
        final parcels = ParcelsProvider(initialUserId: driverUser.id);
        parcels.syncAuthSession(uid: driverUser.id);
        final settings = SettingsProvider();

        final published = rides.publishRide(
          driverId: driverUser.id,
          driverName: driverUser.fullName,
          driverCar: 'لاندكروزر 2025',
          driverPhone: driverUser.phone,
          fromCity: 'الدوحة',
          toCity: 'لوسيل',
          departureTime: '08:00 ص',
          departureDate: 'اليوم',
          availableSeats: 3,
          pricePerSeat: 25,
        );
        await tester.pump(const Duration(milliseconds: 450));

        ridesRepo.seedBooking(
          BookingModel(
            id: 'bk_pending_01',
            rideId: published.id,
            driverId: driverUser.id,
            passengerId: 'passenger_live_01',
            passengerName: 'راشد المري',
            passengerPhone: '55112233',
            seats: 1,
            totalPrice: 25,
            pickupLocation: 'مشيرب',
            dropoffLocation: 'مارينا لوسيل',
            status: BookingStatus.pending,
            otpCode: '4821',
            createdAt: DateTime.now().toUtc(),
          ),
        );
        await rides.loadDriverBookings(driverId: driverUser.id);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<SettingsProvider>.value(value: settings),
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<RidesProvider>.value(value: rides),
              ChangeNotifierProvider<ParcelsProvider>.value(value: parcels),
            ],
            child: MaterialApp(
              home: DriverRequestsScreen(ride: published),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Sticky Roster & Start bar is visible initially with 0 confirmed passengers
        expect(
          find.byKey(const ValueKey('driver_requests_roster_bar')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('driver_requests_open_roster_btn')),
          findsOneWidget,
        );
        expect(find.textContaining('0 ركاب'), findsOneWidget);
        expect(find.byType(DriverPreTripScreen), findsNothing);

        // Tap Accept on the pending booking card -> opens passenger details sheet
        await tester.tap(find.widgetWithText(ElevatedButton, 'قبول'));
        await tester.pumpAndSettle();

        // Tap Accept inside the confirmation sheet
        await tester.tap(find.text('قبول').last);
        await tester.pumpAndSettle();

        // Booking is confirmed, DriverRequestsScreen remains active (NO auto-push to DriverPreTripScreen),
        // and sticky Roster & Start bar updates to 1 confirmed passenger!
        expect(find.byType(DriverRequestsScreen), findsOneWidget);
        expect(find.byType(DriverPreTripScreen), findsNothing);
        expect(
          rides.confirmedBookingsForRide(published.id).map((b) => b.id),
          contains('bk_pending_01'),
        );
        expect(find.textContaining('1 ركاب'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        parcels.dispose();
        rides.dispose();
        auth.dispose();
        settings.dispose();
        await ridesRepo.dispose();
      },
    );

    test(
      'RidesProvider.confirmBooking is idempotent and startRide transitions active -> in_transit with bookingForRide & confirmedBookingsForRide',
      () async {
        AppEnvironment.setFirebaseRuntimeActive(true);
        final ridesRepo = _SeedableLiveRidesRepo();
        AppRepositories.instance.configure(ridesRepo: ridesRepo);

        final passengerRides = RidesProvider(initialUserId: 'usr_me_01');
        passengerRides.syncAuthSession(uid: 'usr_me_01');

        final ride = passengerRides.publishRide(
          driverId: 'driver_01',
          driverName: 'سالم القحطاني',
          driverCar: 'برادو 2025',
          driverPhone: '55998877',
          fromCity: 'الدوحة',
          toCity: 'الخور',
          departureTime: '09:00 ص',
          departureDate: 'اليوم',
          availableSeats: 3,
          pricePerSeat: 30,
        );
        await Future<void>.delayed(const Duration(milliseconds: 450));

        // First confirmBooking books 1 seat; second confirmBooking is idempotent (no duplicate booking)
        final firstOk = await passengerRides.confirmBooking(ride, seats: 1);
        final secondOk = await passengerRides.confirmBooking(ride, seats: 1);
        expect(firstOk, isTrue);
        expect(secondOk, isTrue);
        expect(ridesRepo.bookRideCallCount, 1);
        expect(passengerRides.passengerBookings.length, 1);
        final booked = passengerRides.bookingForRide(ride.id);
        expect(booked, isNotNull);
        expect(booked!.rideId, ride.id);
        expect(booked.status, BookingStatus.pending);

        // Driver view: explicitly accept passenger booking + 1 confirmed booking + 1 lingering pending booking
        final driverRides = RidesProvider(initialUserId: 'driver_01');
        driverRides.syncAuthSession(uid: 'driver_01');
        await driverRides.loadDriverBookings(driverId: 'driver_01');
        await driverRides.respondToBooking(
          bookingId: booked.id,
          status: 'confirmed',
        );
        ridesRepo.seedBooking(
          BookingModel(
            id: 'bk_confirmed_a',
            rideId: ride.id,
            driverId: 'driver_01',
            passengerId: 'pass_a',
            passengerName: 'Passenger A',
            passengerPhone: '55110011',
            seats: 1,
            totalPrice: 30,
            pickupLocation: 'الدوحة',
            dropoffLocation: 'الخور',
            status: BookingStatus.confirmed,
            otpCode: '1122',
            createdAt: DateTime.now().toUtc(),
          ),
        );
        ridesRepo.seedBooking(
          BookingModel(
            id: 'bk_pending_b',
            rideId: ride.id,
            driverId: 'driver_01',
            passengerId: 'pass_b',
            passengerName: 'Passenger B',
            passengerPhone: '55220022',
            seats: 1,
            totalPrice: 30,
            pickupLocation: 'الدوحة',
            dropoffLocation: 'الخور',
            status: BookingStatus.pending,
            otpCode: '3344',
            createdAt: DateTime.now().toUtc(),
          ),
        );
        await driverRides.loadDriverBookings(driverId: 'driver_01');
        expect(
          driverRides.confirmedBookingsForRide(ride.id).map((b) => b.id),
          containsAll(['bk_confirmed_a', booked.id]),
        );

        final started = await driverRides.startRide(ride.id);
        await Future<void>.delayed(Duration.zero);
        expect(started, isTrue);
        expect(
          driverRides.allRides.firstWhere((r) => r.id == ride.id).status,
          'in_transit',
        );
        final activeConfirmed = driverRides.confirmedBookingsForRide(ride.id);
        expect(activeConfirmed.length, 2);
        expect(
          activeConfirmed.every((b) => b.status == BookingStatus.active),
          isTrue,
        );
        final cancelledPending = driverRides.driverBookings
            .firstWhere((b) => b.id == 'bk_pending_b');
        expect(cancelledPending.status, BookingStatus.cancelled);
        expect(cancelledPending.cancellationReason, 'ride_departed');

        passengerRides.dispose();
        driverRides.dispose();
        await ridesRepo.dispose();
      },
    );

    test(
      'AdminProvider live config state updates isMaintenanceMode, broadcastBanner, and thresholds cleanly',
      () {
        final admin = AdminProvider.forTesting();
        expect(admin.isMaintenanceMode, isFalse);
        expect(admin.broadcastBanner.isEnabled, isFalse);

        admin.applyPlatformConfigForTesting({
          'maintenanceMode': true,
          'bannerActive': true,
          'bannerType': 'warning',
          'bannerAr': 'تحديث مجدول للمنصة الساعة 2 صباحاً',
          'bannerEn': 'Scheduled platform upgrade at 2:00 AM',
          'thresholds': {'match_radius_m': '4500'},
        });

        expect(admin.isMaintenanceMode, isTrue);
        expect(admin.broadcastBanner.isEnabled, isTrue);
        expect(admin.broadcastBanner.severity, 'warning');
        expect(
          admin.broadcastBanner.messageAr,
          'تحديث مجدول للمنصة الساعة 2 صباحاً',
        );
        expect(
          admin.broadcastBanner.messageEn,
          'Scheduled platform upgrade at 2:00 AM',
        );
        expect(
          admin.settingsList
              .firstWhere((s) => s.key == 'match_radius_m')
              .value,
          '4500',
        );

        admin.applyPlatformConfigForTesting({
          'maintenanceMode': false,
          'bannerActive': false,
        });
        expect(admin.isMaintenanceMode, isFalse);
        expect(admin.broadcastBanner.isEnabled, isFalse);

        admin.dispose();
      },
    );

    test(
      'Approval Gate — Ride booking ALWAYS starts pending; driver Accept unlocks and driver Decline restores seats & marks declined',
      () async {
        AppEnvironment.setFirebaseRuntimeActive(true);
        final ridesRepo = _SeedableLiveRidesRepo();
        AppRepositories.instance.configure(ridesRepo: ridesRepo);

        final passengerRides = RidesProvider(initialUserId: 'usr_me_01');
        passengerRides.syncAuthSession(uid: 'usr_me_01');

        final ride = passengerRides.publishRide(
          driverId: 'driver_gate_01',
          driverName: 'خالد الكواري',
          driverCar: 'لاندكروزر',
          driverPhone: '55112233',
          fromCity: 'الدوحة',
          toCity: 'الوكرة',
          departureTime: '10:00 ص',
          departureDate: 'اليوم',
          availableSeats: 4,
          pricePerSeat: 25,
        );
        await Future<void>.delayed(const Duration(milliseconds: 450));

        // 1. Booking ALWAYS creates BookingStatus.pending
        final ok1 = await passengerRides.confirmBooking(ride, seats: 2);
        expect(ok1, isTrue);
        final pendingBooking = passengerRides.bookingForRide(ride.id);
        expect(pendingBooking, isNotNull);
        expect(pendingBooking!.status, BookingStatus.pending);
        expect(passengerRides.confirmedBookingsForRide(ride.id), isEmpty);

        // 2. Driver Decline marks cancelled, restores seats, and surfaces in declinedPassengerBookings
        final declined = await passengerRides.respondToBooking(
          bookingId: pendingBooking.id,
          status: 'cancelled',
          passengerId: 'usr_me_01',
          reason: 'driver_declined',
        );
        expect(declined, isTrue);
        await passengerRides.loadRides();
        expect(
          passengerRides.declinedPassengerBookings.map((b) => b.id),
          contains(pendingBooking.id),
        );
        expect(
          passengerRides.allRides
              .firstWhere((r) => r.id == ride.id)
              .remainingSeats,
          4,
        );

        // 3. New booking starts pending -> Driver Accept unlocks confirmed status
        final ok2 = await passengerRides.confirmBooking(ride, seats: 1);
        expect(ok2, isTrue);
        final secondBooking = passengerRides.bookingForRide(ride.id);
        expect(secondBooking, isNotNull);
        expect(secondBooking!.status, BookingStatus.pending);

        final confirmed = await passengerRides.respondToBooking(
          bookingId: secondBooking.id,
          status: 'confirmed',
          passengerId: 'usr_me_01',
        );
        expect(confirmed, isTrue);
        expect(
          passengerRides.bookingForRide(ride.id)?.status,
          BookingStatus.confirmed,
        );
        expect(
          passengerRides.confirmedBookingsForRide(ride.id).map((b) => b.id),
          contains(secondBooking.id),
        );

        passengerRides.dispose();
        await ridesRepo.dispose();
      },
    );

    test(
      'Approval Gate — Parcel request ALWAYS starts requested and carrier decline sets declinedByCarrier: true',
      () async {
        AppEnvironment.setFirebaseRuntimeActive(true);
        final parcelsRepo = ParcelsRepositoryImpl(seedSampleData: false);
        AppRepositories.instance.configure(parcelsRepo: parcelsRepo);

        final senderParcels = ParcelsProvider(initialUserId: 'sender_gate_01');
        senderParcels.syncAuthSession(uid: 'sender_gate_01');
        await Future<void>.delayed(Duration.zero);

        final created = await senderParcels.sendParcelAsync(
          fromCity: 'الدوحة',
          toCity: 'الخور',
          description: 'وثائق رسمية',
          size: ParcelSize.envelope,
          weightKg: 0.5,
          estimatedValue: 100,
          receiverName: 'سعد المري',
          receiverPhone: '55443322',
          fee: 25,
          senderId: 'sender_gate_01',
          driverId: 'carrier_gate_01',
          driverName: 'سالم النعيمي',
        );
        expect(created, isNotNull);
        expect(created!.senderId, 'sender_gate_01');
        expect(created.status, ParcelStatusStep.requested);
        expect(created.hasAssignedTraveler, isFalse);

        final declined = await senderParcels.declineParcelRequest(
          parcelId: created.id,
          reason: 'السيارة ممتلئة',
        );
        expect(declined, isTrue);
        await Future<void>.delayed(Duration.zero);
        expect(senderParcels.parcels.map((p) => p.id), contains(created.id));
        final stored = senderParcels.parcels.firstWhere((p) => p.id == created.id);
        expect(stored.isCancelled, isTrue);
        expect(stored.declinedByCarrier, isTrue);
        expect(stored.declineReason, 'السيارة ممتلئة');

        senderParcels.dispose();
      },
    );

    test(
      'Approval Gate — Worksite rejectOffer marks offer rejected, reverts offerReceived -> open when last pending rejected, and notifies runner',
      () async {
        final provRepo = ProviderRepositoryImpl(allowDevMocks: true);
        final worksiteRepo = WorksiteRepositoryImpl(
          providerRepository: provRepo,
          allowDevMocks: true,
          seedSampleData: false,
        );
        const requesterId = 'req_gate_01';
        const runnerId = ProviderRepositoryImpl.pilotApprovedProviderId;

        final createdReq = await worksiteRepo.createRequest(
          WorkRequest(
            id: '',
            requesterId: requesterId,
            requesterName: 'المقاول حمد',
            title: 'مواد سباكة موقع لوسيل',
            description: 'أنابيب ومستلزمات',
            supplyCategory: 'plumbing',
            pickupLocation: 'المنطقة الصناعية',
            dropoffWorksite: 'لوسيل بوليفارد',
            municipality: 'الضعاين',
            estimatedItemsCostMinor: const MoneyMinor(20000),
            maxItemsCapMinor: const MoneyMinor(30000),
            deliveryFeeBudgetMinor: const MoneyMinor(5000),
            status: WorkRequestStatus.open,
            paymentMethod: PaymentMethod.cashOnDelivery,
            paymentSettlementStatus: PaymentSettlementStatus.unpaid,
            requiresPurchaseReceipt: true,
            createdAt: DateTime.now().toUtc(),
            updatedAt: DateTime.now().toUtc(),
          ),
        );

        final submittedOffer = await worksiteRepo.submitOffer(
          WorkOffer(
            id: '',
            requestId: createdReq.id,
            providerId: runnerId,
            providerName: 'مندوب التوريد علي',
            proposedFeeMinor: const MoneyMinor(4500),
            estimatedItemsCostMinor: const MoneyMinor(20000),
            estimatedEtaMinutes: 40,
            status: 'pending',
            isSelected: false,
            createdAt: DateTime.now().toUtc(),
            updatedAt: DateTime.now().toUtc(),
          ),
        );

        final ws = WorksiteProvider(
          worksiteRepository: worksiteRepo,
          currentUidProvider: () => requesterId,
        );
        ws.syncAuthSession(uid: requesterId, fullName: 'المقاول حمد');
        await ws.selectAndLoadRequest(createdReq.id);
        expect(ws.selectedRequest?.status, WorkRequestStatus.offerReceived);

        final rejected = await ws.rejectOffer(
          requestId: createdReq.id,
          offerId: submittedOffer.id,
          reason: 'السعر مرتفع',
        );
        expect(rejected, isTrue);
        expect(ws.selectedRequest?.status, WorkRequestStatus.open);
        expect(
          ws.selectedOffers
              .firstWhere((o) => o.id == submittedOffer.id)
              .status,
          'rejected',
        );

        final runnerNotifs = await worksiteRepo
            .streamNotifications(userId: runnerId)
            .first;
        expect(
          runnerNotifs.any((n) => n.type == 'worksite_offer_rejected'),
          isTrue,
        );

        ws.dispose();
      },
    );
  });
}
