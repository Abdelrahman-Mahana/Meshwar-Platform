import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:mashwar/data/models/chat_message_model.dart';
import 'package:mashwar/data/repositories/app_repositories.dart';
import 'package:mashwar/data/repositories/contracts/i_chat_repository.dart';
import 'package:mashwar/data/repositories/implementations/call_repository_impl.dart';
import 'package:mashwar/models/voice_call_model.dart';
import 'package:mashwar/providers/call_provider.dart';
import 'package:mashwar/screens/chat/chat_screen.dart';
import 'package:mashwar/services/webrtc_voice_engine_stub.dart';
import 'package:mashwar/state/auth_provider.dart';
import 'package:mashwar/state/chat_provider.dart';
import 'package:mashwar/state/settings_provider.dart';

class _RecordingChatRepository implements IChatRepository {
  final List<ChatMessageModel> sentMessages = <ChatMessageModel>[];
  final Map<String, List<ChatMessageModel>> byConversation =
      <String, List<ChatMessageModel>>{};
  final Map<String, StreamController<List<ChatMessageModel>>> _controllers =
      <String, StreamController<List<ChatMessageModel>>>{};
  int _seq = 0;

  @override
  Future<List<ChatMessageModel>> getMessages(
    String conversationId, {
    String? peerName,
    String? routeContext,
  }) async {
    return List<ChatMessageModel>.from(
      byConversation[conversationId] ?? const <ChatMessageModel>[],
    );
  }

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
    final msg = ChatMessageModel(
      id: 'msg_test_${++_seq}',
      conversationId: conversationId,
      senderId: senderId,
      senderName: senderName,
      text: text,
      timestamp: DateTime.now(),
      isRead: false,
    );
    sentMessages.add(msg);
    final list = byConversation.putIfAbsent(
      conversationId,
      () => <ChatMessageModel>[],
    )..add(msg);
    final controller = _controllers[conversationId];
    if (controller != null && !controller.isClosed) {
      controller.add(List<ChatMessageModel>.from(list));
    }
    return msg;
  }

  @override
  Stream<List<ChatMessageModel>> streamMessages(String conversationId) {
    final controller = _controllers.putIfAbsent(
      conversationId,
      () => StreamController<List<ChatMessageModel>>.broadcast(),
    );
    return Stream<List<ChatMessageModel>>.multi((sub) {
      sub.add(
        List<ChatMessageModel>.from(
          byConversation[conversationId] ?? const <ChatMessageModel>[],
        ),
      );
      final s = controller.stream.listen(sub.add, onError: sub.addError);
      sub.onCancel = s.cancel;
    });
  }

  @override
  Stream<List<ConversationSummary>> streamMyConversations(String userId) {
    return const Stream<List<ConversationSummary>>.empty();
  }

  @override
  Future<void> markConversationRead({
    required String conversationId,
    required String userId,
  }) async {}

  @override
  void clearSessionCache() {
    sentMessages.clear();
    byConversation.clear();
  }
}

class _CapturedNotification {
  final String recipientId;
  final String senderId;
  final String senderName;
  final String title;
  final String body;
  final String conversationId;

  const _CapturedNotification({
    required this.recipientId,
    required this.senderId,
    required this.senderName,
    required this.title,
    required this.body,
    required this.conversationId,
  });
}

void main() {
  group('Call Log Bubbles in Chat & Missed-Call Notifications', () {
    test('Answered call logs once with formatted duration and no missed-call notification', () async {
      final callRepo = CallRepositoryImpl();
      final chatRepo = _RecordingChatRepository();
      final notifications = <_CapturedNotification>[];

      Future<void> captureNotification({
        required String recipientId,
        required String senderId,
        required String senderName,
        required String title,
        required String body,
        required String conversationId,
      }) async {
        notifications.add(
          _CapturedNotification(
            recipientId: recipientId,
            senderId: senderId,
            senderName: senderName,
            title: title,
            body: body,
            conversationId: conversationId,
          ),
        );
      }

      final caller = CallProvider(
        repository: callRepo,
        chatRepository: chatRepo,
        voiceEngine: PlatformMashwarVoiceEngine(),
        sendMissedCallNotification: captureNotification,
      )..syncAuthSession(uid: 'uid_caller_a', fullName: 'أحمد الراكب');

      final callee = CallProvider(
        repository: callRepo,
        chatRepository: chatRepo,
        voiceEngine: PlatformMashwarVoiceEngine(),
        sendMissedCallNotification: captureNotification,
      )..syncAuthSession(uid: 'uid_callee_a', fullName: 'سالم السائق');

      await caller.startCall(
        calleeId: 'uid_callee_a',
        calleeName: 'سالم السائق',
        contextType: 'ride',
        contextId: 'ride_77',
        tripRoute: 'الدوحة ← الخور',
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      await callee.acceptIncomingCall();
      await Future<void>.delayed(const Duration(milliseconds: 1150));

      // Callee hangs up twice to verify deduplication via _loggedCallIds.
      await callee.endCall();
      await callee.endCall();
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(chatRepo.sentMessages, hasLength(1));
      final logged = chatRepo.sentMessages.single;
      expect(logged.text, startsWith('📞 مكالمة صوتية · '));
      expect(logged.senderId, 'uid_callee_a');
      expect(
        logged.conversationId,
        IChatRepository.canonicalConversationId(
          uidA: 'uid_caller_a',
          uidB: 'uid_callee_a',
          contextType: 'ride',
          contextId: 'ride_77',
        ),
      );
      expect(notifications, isEmpty);

      caller.dispose();
      callee.dispose();
    });

    test('Missed call via ring timeout logs missed bubble once and sends missed-call notification', () async {
      final callRepo = CallRepositoryImpl();
      final chatRepo = _RecordingChatRepository();
      final notifications = <_CapturedNotification>[];

      final caller = CallProvider(
        repository: callRepo,
        chatRepository: chatRepo,
        voiceEngine: PlatformMashwarVoiceEngine(),
        ringTimeout: const Duration(milliseconds: 120),
        sendMissedCallNotification: ({
          required String recipientId,
          required String senderId,
          required String senderName,
          required String title,
          required String body,
          required String conversationId,
        }) async {
          notifications.add(
            _CapturedNotification(
              recipientId: recipientId,
              senderId: senderId,
              senderName: senderName,
              title: title,
              body: body,
              conversationId: conversationId,
            ),
          );
        },
      )..syncAuthSession(uid: 'uid_caller_m', fullName: 'فهد القحطاني');

      await caller.startCall(
        calleeId: 'uid_callee_m',
        calleeName: 'ناصر السائق',
        contextType: 'direct',
        contextId: '',
      );

      // Wait for ring timeout to fire and complete async writes
      await Future<void>.delayed(const Duration(milliseconds: 250));

      // Calling endCall after timeout must NOT create a duplicate log or notification
      await caller.endCall();
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(chatRepo.sentMessages, hasLength(1));
      expect(chatRepo.sentMessages.single.text, '📵 مكالمة فائتة');
      expect(chatRepo.sentMessages.single.senderId, 'uid_caller_m');

      expect(notifications, hasLength(1));
      expect(notifications.single.recipientId, 'uid_callee_m');
      expect(notifications.single.senderId, 'uid_caller_m');
      expect(notifications.single.title, 'مكالمة فائتة');
      expect(
        notifications.single.body,
        'حاول فهد القحطاني الاتصال بك عبر مشوار',
      );

      caller.dispose();
    });

    test('Declined call logs once by callee and notifies callee once from caller', () async {
      final callRepo = CallRepositoryImpl();
      final chatRepo = _RecordingChatRepository();
      final notifications = <_CapturedNotification>[];

      Future<void> captureNotification({
        required String recipientId,
        required String senderId,
        required String senderName,
        required String title,
        required String body,
        required String conversationId,
      }) async {
        notifications.add(
          _CapturedNotification(
            recipientId: recipientId,
            senderId: senderId,
            senderName: senderName,
            title: title,
            body: body,
            conversationId: conversationId,
          ),
        );
      }

      final caller = CallProvider(
        repository: callRepo,
        chatRepository: chatRepo,
        voiceEngine: PlatformMashwarVoiceEngine(),
        sendMissedCallNotification: captureNotification,
      )..syncAuthSession(uid: 'uid_caller_d', fullName: 'منى العتيبي');

      final callee = CallProvider(
        repository: callRepo,
        chatRepository: chatRepo,
        voiceEngine: PlatformMashwarVoiceEngine(),
        sendMissedCallNotification: captureNotification,
      )..syncAuthSession(uid: 'uid_callee_d', fullName: 'خالد السائق');

      await caller.startCall(
        calleeId: 'uid_callee_d',
        calleeName: 'خالد السائق',
        contextType: 'chat',
        contextId: 'dm_direct_uid_callee_d_uid_caller_d',
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      await callee.declineIncomingCall();
      await Future<void>.delayed(const Duration(milliseconds: 60));

      // Exactly 1 chat bubble in the exact conversationId (no duplication!)
      expect(chatRepo.sentMessages, hasLength(1));
      expect(
        chatRepo.sentMessages.single.text,
        '📵 مكالمة لم يتم الرد عليها',
      );
      expect(
        chatRepo.sentMessages.single.conversationId,
        'dm_direct_uid_callee_d_uid_caller_d',
      );

      // Exactly 1 missed-call notification sent by caller to callee
      expect(notifications, hasLength(1));
      expect(notifications.single.recipientId, 'uid_callee_d');
      expect(notifications.single.senderId, 'uid_caller_d');
      expect(notifications.single.title, 'مكالمة فائتة');
      expect(
        notifications.single.body,
        'حاول منى العتيبي الاتصال بك عبر مشوار',
      );

      caller.dispose();
      callee.dispose();
    });

    testWidgets(
      'ChatScreen renders WhatsApp-style answered & missed call log cards with 1-tap Call Back',
      (tester) async {
        final callRepo = CallRepositoryImpl();
        final settings = SettingsProvider();
        final auth = AuthProvider();
        final chatProvider = ChatProvider();
        const myUid = 'uid_me_chat_log';
        const peerId = 'uid_driver_chat_log';
        final callProvider = CallProvider(
          repository: callRepo,
          voiceEngine: PlatformMashwarVoiceEngine(),
        )..syncAuthSession(
            uid: myUid,
            fullName: 'عبدالله الراكب',
            phone: '55112233',
          );

        final convId = IChatRepository.canonicalConversationId(
          uidA: myUid,
          uidB: peerId,
          contextType: 'direct',
        );

        await AppRepositories.instance.chat.sendMessage(
          conversationId: convId,
          senderId: myUid,
          senderName: 'عبدالله الراكب',
          text: '📞 مكالمة صوتية · 02:15',
          recipientId: peerId,
          recipientName: 'جاسم الكواري',
        );
        await AppRepositories.instance.chat.sendMessage(
          conversationId: convId,
          senderId: peerId,
          senderName: 'جاسم الكواري',
          text: '📵 مكالمة فائتة',
          recipientId: myUid,
          recipientName: 'عبدالله الراكب',
        );

        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          callProvider.dispose();
          chatProvider.dispose();
          settings.dispose();
          auth.dispose();
        });

        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<SettingsProvider>.value(value: settings),
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<ChatProvider>.value(value: chatProvider),
              ChangeNotifierProvider<CallProvider>.value(value: callProvider),
            ],
            child: MaterialApp(
              locale: const Locale('ar'),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: ChatScreen(
                  chatId: convId,
                  driverName: 'جاسم الكواري',
                  recipientId: peerId,
                  driverPhone: '+97455234567',
                  tripRoute: 'الدوحة ← لوسيل',
                ),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 300));

        // Both call log cards render with green & red icons and Call Back buttons
        expect(find.text('مكالمة صوتية'), findsOneWidget);
        expect(find.textContaining('02:15'), findsOneWidget);
        expect(find.text('مكالمة فائتة'), findsOneWidget);
        expect(find.byIcon(Icons.phone_missed_rounded), findsOneWidget);
        expect(find.text('معاودة الاتصال'), findsNWidgets(2));

        // Tap Call Back on the missed call card -> starts voice call to peerId
        await tester.tap(find.text('معاودة الاتصال').last);
        await tester.pump(const Duration(milliseconds: 100));

        expect(callProvider.hasActiveCall, isTrue);
        expect(callProvider.activeCall!.calleeId, peerId);
        expect(callProvider.activeCall!.status, VoiceCallStatus.ringing);

        // Clean up active call & pending ring timer before test finishes
        await callProvider.endCall();
        callProvider.dismissEndedCall();
        await tester.pump();
      },
    );
  });
}
