import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mashwar/core/config/app_environment.dart';
import 'package:mashwar/data/models/board_ad_model.dart';
import 'package:mashwar/data/models/chat_message_model.dart';
import 'package:mashwar/data/models/worksite_models.dart';
import 'package:mashwar/data/repositories/app_repositories.dart';
import 'package:mashwar/data/repositories/contracts/i_board_repository.dart';
import 'package:mashwar/data/repositories/contracts/i_chat_repository.dart';
import 'package:mashwar/data/repositories/contracts/i_worksite_repository.dart';
import 'package:mashwar/data/repositories/implementations/worksite_repository_impl.dart';
import 'package:mashwar/state/board_provider.dart';
import 'package:mashwar/state/chat_provider.dart';
import 'package:mashwar/state/worksite_provider.dart';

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

class _StubBoardRepo implements IBoardRepository {
  bool shouldSucceed = true;
  final List<BoardOfferModel> storedOffers = [];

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
  });
}
