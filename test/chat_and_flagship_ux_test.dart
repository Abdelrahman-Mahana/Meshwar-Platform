import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mashwar/core/localization/app_strings.dart';
import 'package:mashwar/core/theme/app_theme.dart';
import 'package:mashwar/data/models/ride_model.dart';
import 'package:mashwar/data/models/user_model.dart';
import 'package:mashwar/data/repositories/app_repositories.dart';
import 'package:mashwar/data/repositories/contracts/i_chat_repository.dart';
import 'package:mashwar/data/repositories/implementations/chat_repository_impl.dart';
import 'package:mashwar/data/repositories/implementations/provider_repository_impl.dart';
import 'package:mashwar/data/repositories/implementations/rides_repository_impl.dart';
import 'package:mashwar/data/repositories/implementations/worksite_repository_impl.dart';
import 'package:mashwar/data/services/chat_attachment_picker.dart';
import 'package:mashwar/screens/chat/chat_screen.dart';
import 'package:mashwar/screens/chat/messages_inbox_screen.dart';
import 'package:mashwar/screens/home/home_screen.dart';
import 'package:mashwar/screens/home/provider_earnings_calculator_sheet.dart';
import 'package:mashwar/state/admin_provider.dart';
import 'package:mashwar/state/alerts_provider.dart';
import 'package:mashwar/state/auth_provider.dart';
import 'package:mashwar/state/board_provider.dart';
import 'package:mashwar/state/chat_provider.dart';
import 'package:mashwar/state/parcels_provider.dart';
import 'package:mashwar/state/rides_provider.dart';
import 'package:mashwar/state/settings_provider.dart';
import 'package:mashwar/state/worksite_provider.dart';

/// Valid 1x1 transparent PNG so Image.memory decodes cleanly in widget tests.
final Uint8List _validTestPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// Minimal valid PDF header bytes for attachment upload & preview tests.
final Uint8List _validTestPdfBytes = Uint8List.fromList(
  utf8.encode('%PDF-1.4\n1 0 obj\n<< /Type /Catalog >>\nendobj\n%%EOF'),
);

class _SharedServerChatRepo extends ChatRepositoryImpl {
  @override
  void clearSessionCache() {
    // Preserve shared backend state across separate user ChatProvider instances.
  }
}

class _FakeChatAttachmentPicker extends ChatAttachmentPicker {
  @override
  Future<PickedChatAttachment?> pickImage({
    ImageSource source = ImageSource.gallery,
  }) async {
    return PickedChatAttachment(
      bytes: _validTestPngBytes,
      fileName: 'meetup_spot.png',
      mimeType: 'image/png',
      attachmentType: 'image',
    );
  }

  @override
  Future<PickedChatAttachment?> pickAnyFile() async {
    return PickedChatAttachment(
      bytes: _validTestPdfBytes,
      fileName: 'invoice.pdf',
      mimeType: 'application/pdf',
      attachmentType: 'file',
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    ChatAttachmentPicker.debugOverride = null;
    AppRepositories.instance.useLocalMocks();
  });

  Widget buildChatHarness({
    required Widget child,
    required AuthProvider auth,
    required ChatProvider chat,
    SettingsProvider? settings,
  }) {
    final effectiveSettings =
        settings ?? (SettingsProvider()..setLocale(const Locale('ar', 'QA')));
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>.value(
          value: effectiveSettings,
        ),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<ChatProvider>.value(value: chat),
        ChangeNotifierProvider<RidesProvider>(create: (_) => RidesProvider()),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, s, _) => MaterialApp(
          theme: AppTheme.lightTheme,
          locale: s.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: child,
        ),
      ),
    );
  }

  Widget buildHomeHarness({
    required Widget child,
    SettingsProvider? settings,
    AuthProvider? auth,
    RidesProvider? rides,
    BoardProvider? board,
    ParcelsProvider? parcels,
    WorksiteProvider? worksite,
    AdminProvider? admin,
  }) {
    final effectiveSettings =
        settings ?? (SettingsProvider()..setLocale(const Locale('ar', 'QA')));
    final effectiveAuth = auth ??
        AuthProvider.forTesting(
          user: const UserModel(
            id: 'qa_flagship_user',
            fullName: 'حمد السليطي',
            phone: '55112233',
            email: 'hamad@mashwar.app',
            gender: UserGender.male,
            isVerified: true,
          ),
        );
    final provRepo = ProviderRepositoryImpl(
      allowDevMocks: true,
      seedSampleData: true,
    );
    final wsRepo = WorksiteRepositoryImpl(
      providerRepository: provRepo,
      allowDevMocks: true,
      seedSampleData: true,
    );
    final effectiveWorksite = worksite ??
        WorksiteProvider(
          worksiteRepository: wsRepo,
          providerRepository: provRepo,
          initialUserId: effectiveAuth.user.id,
          initialUserName: effectiveAuth.user.fullName,
        );

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>.value(
          value: effectiveSettings,
        ),
        ChangeNotifierProvider<AuthProvider>.value(value: effectiveAuth),
        ChangeNotifierProvider<RidesProvider>.value(
          value: rides ?? RidesProvider(),
        ),
        ChangeNotifierProvider<BoardProvider>.value(
          value: board ?? BoardProvider(),
        ),
        ChangeNotifierProvider<ParcelsProvider>.value(
          value: parcels ?? ParcelsProvider(),
        ),
        ChangeNotifierProvider<WorksiteProvider>.value(
          value: effectiveWorksite,
        ),
        ChangeNotifierProvider<ChatProvider>(create: (_) => ChatProvider()),
        ChangeNotifierProvider<AlertsProvider>(create: (_) => AlertsProvider()),
        ChangeNotifierProvider<AdminProvider>.value(
          value: admin ?? AdminProvider(),
        ),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, s, _) => MaterialApp(
          theme: AppTheme.lightTheme,
          locale: s.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: child,
        ),
      ),
    );
  }

  group('1. ChatScreen Real Read Receipts (✓ vs ✓✓)', () {
    testWidgets(
      'Outgoing message stays single-tick (✓) even after sender re-opens chat, and flips to sky-blue double-tick (✓✓) only after recipient reads',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final sharedChatRepo = _SharedServerChatRepo();
        AppRepositories.instance.configure(chatRepo: sharedChatRepo);

        const userA = UserModel(
          id: 'user_a_sender',
          fullName: 'أحمد العلي',
          phone: '55110001',
          email: 'a@mashwar.app',
          gender: UserGender.male,
          isVerified: true,
        );
        const userB = UserModel(
          id: 'user_b_recipient',
          fullName: 'جاسم الكواري',
          phone: '55110002',
          email: 'b@mashwar.app',
          gender: UserGender.male,
          isVerified: true,
        );

        final canonicalId = IChatRepository.canonicalConversationId(
          uidA: userA.id,
          uidB: userB.id,
          contextType: 'ride',
          contextId: 'ride_qa_01',
        );

        final authA = AuthProvider.forTesting(user: userA);
        final chatA = ChatProvider(
          chatRepository: sharedChatRepo,
          initialUserId: userA.id,
        );

        Widget buildUserAChat() => buildChatHarness(
              auth: authA,
              chat: chatA,
              child: const ChatScreen(
                driverName: 'جاسم الكواري',
                tripRoute: 'الدوحة ← الخور',
                recipientId: 'user_b_recipient',
                contextType: 'ride',
                contextId: 'ride_qa_01',
              ),
            );

        // 1. User A opens ChatScreen and sends a message
        await tester.pumpWidget(buildUserAChat());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.enterText(
          find.byKey(const ValueKey('chat_message_input')),
          'السلام عليكم، وصلت نقطة الالتقاء',
        );
        await tester.tap(find.byKey(const ValueKey('chat_send_btn')));
        await tester.pumpAndSettle();

        final afterSendMessages = await sharedChatRepo.getMessages(canonicalId);
        final sentMsg = afterSendMessages.firstWhere(
          (m) => m.senderId == userA.id,
        );
        expect(sentMsg.isRead, isFalse);

        // Single-tick sent icon renders; double-tick read icon NEVER renders
        final sentTickFinder = find.byKey(ValueKey('msg_tick_sent_${sentMsg.id}'));
        expect(sentTickFinder, findsOneWidget);
        expect(tester.widget<Icon>(sentTickFinder).icon, Icons.check_rounded);
        expect(find.byIcon(Icons.done_all_rounded), findsNothing);

        // 2. User A closes and re-opens the chat (triggers markConversationRead for userA)
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pumpWidget(buildUserAChat());
        await tester.pumpAndSettle();

        // Sender opening their own thread must NEVER turn their own tick into ✓✓
        expect(sentTickFinder, findsOneWidget);
        expect(tester.widget<Icon>(sentTickFinder).icon, Icons.check_rounded);
        expect(find.byIcon(Icons.done_all_rounded), findsNothing);

        // 3. User B opens the chat (marks incoming messages from User A as read)
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        final authB = AuthProvider.forTesting(user: userB);
        final chatB = ChatProvider(
          chatRepository: sharedChatRepo,
          initialUserId: userB.id,
        );
        await tester.pumpWidget(
          buildChatHarness(
            auth: authB,
            chat: chatB,
            child: const ChatScreen(
              key: ValueKey('chat_screen_user_b'),
              driverName: 'أحمد العلي',
              tripRoute: 'الدوحة ← الخور',
              recipientId: 'user_a_sender',
              contextType: 'ride',
              contextId: 'ride_qa_01',
            ),
          ),
        );
        await tester.pumpAndSettle();

        final afterReadMessages = await sharedChatRepo.getMessages(canonicalId);
        final readMsg = afterReadMessages.firstWhere((m) => m.id == sentMsg.id);
        expect(readMsg.isRead, isTrue);

        // 4. User A opens ChatScreen -> sees sky-blue double-tick (✓✓)
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pumpWidget(buildUserAChat());
        await tester.pumpAndSettle();

        final readTickFinder = find.byKey(ValueKey('msg_tick_read_${sentMsg.id}'));
        expect(readTickFinder, findsOneWidget);
        final readIcon = tester.widget<Icon>(readTickFinder);
        expect(readIcon.icon, Icons.done_all_rounded);
        expect(readIcon.color, const Color(0xFF38BDF8));
        expect(sentTickFinder, findsNothing);

        // 5. Live read receipt transition while User A stays on ChatScreen
        await tester.enterText(
          find.byKey(const ValueKey('chat_message_input')),
          'أنا أمام البوابة الرئيسية',
        );
        await tester.tap(find.byKey(const ValueKey('chat_send_btn')));
        await tester.pumpAndSettle();

        final messagesAfterSecond =
            await sharedChatRepo.getMessages(canonicalId);
        final secondMsg = messagesAfterSecond.lastWhere(
          (m) => m.senderId == userA.id,
        );
        expect(
          find.byKey(ValueKey('msg_tick_sent_${secondMsg.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('msg_tick_read_${secondMsg.id}')),
          findsNothing,
        );

        await sharedChatRepo.markConversationRead(
          conversationId: canonicalId,
          userId: userB.id,
        );
        await tester.pumpAndSettle();

        final secondReadTick =
            find.byKey(ValueKey('msg_tick_read_${secondMsg.id}'));
        expect(secondReadTick, findsOneWidget);
        final secondReadIcon = tester.widget<Icon>(secondReadTick);
        expect(secondReadIcon.icon, Icons.done_all_rounded);
        expect(secondReadIcon.color, const Color(0xFF38BDF8));

        chatA.dispose();
        chatB.dispose();
      },
    );
  });

  group('2. Zero Quick-Reply Recommendations in ChatScreen', () {
    testWidgets(
      'ChatScreen hides all old quick-reply chips in both AR and EN',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final settings = SettingsProvider()..setLocale(const Locale('ar', 'QA'));
        final auth = AuthProvider.forTesting(
          user: const UserModel(
            id: 'qa_chat_user',
            fullName: 'سالم الدوسري',
            phone: '55110003',
            email: 'salem@mashwar.app',
            gender: UserGender.male,
            isVerified: true,
          ),
        );
        final chat = ChatProvider(
          chatRepository: AppRepositories.instance.chat,
          initialUserId: auth.user.id,
        );

        await tester.pumpWidget(
          buildChatHarness(
            auth: auth,
            chat: chat,
            settings: settings,
            child: const ChatScreen(
              driverName: 'جاسم الكواري',
              tripRoute: 'الدوحة ← الخور',
              recipientId: 'driver_qatar_01',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        for (final forbiddenAr in const [
          'أنا في الطريق',
          'وين موقعك؟',
          'وصلت الآن',
          'أنا عند نقطة الالتقاء',
        ]) {
          expect(find.text(forbiddenAr), findsNothing);
        }

        settings.setLocale(const Locale('en', 'US'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        for (final forbiddenEn in const [
          'On my way',
          'Where are you?',
          'I have arrived',
          'At pickup point',
        ]) {
          expect(find.text(forbiddenEn), findsNothing);
        }

        chat.dispose();
        settings.dispose();
      },
    );
  });

  group('3. Chat Photo & File Attachments (ChatScreen + MessagesInboxScreen)', () {
    testWidgets(
      'Supports sending photo & PDF file with empty text and renders clean previews in ChatScreen & MessagesInboxScreen',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final sharedChatRepo = _SharedServerChatRepo();
        AppRepositories.instance.configure(chatRepo: sharedChatRepo);
        ChatAttachmentPicker.debugOverride = _FakeChatAttachmentPicker();

        const sender = UserModel(
          id: 'attach_sender_01',
          fullName: 'عبدالعزيز المري',
          phone: '55110004',
          email: 'aziz@mashwar.app',
          gender: UserGender.male,
          isVerified: true,
        );
        final auth = AuthProvider.forTesting(user: sender);
        final chat = ChatProvider(
          chatRepository: sharedChatRepo,
          initialUserId: sender.id,
        );
        final settings = SettingsProvider()..setLocale(const Locale('ar', 'QA'));

        final cid = IChatRepository.canonicalConversationId(
          uidA: sender.id,
          uidB: 'attach_peer_02',
          contextType: 'worksite',
          contextId: 'ws_req_101',
        );

        await tester.pumpWidget(
          buildChatHarness(
            auth: auth,
            chat: chat,
            settings: settings,
            child: const ChatScreen(
              driverName: 'خالد النعيمي',
              tripRoute: 'الصناعية ← لوسيل',
              recipientId: 'attach_peer_02',
              contextType: 'worksite',
              contextId: 'ws_req_101',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Attach button renders inside composer
        final attachBtn = find.byKey(const ValueKey('chat_attach_btn'));
        expect(attachBtn, findsOneWidget);

        // 1. Pick & send Photo with empty text
        await tester.tap(attachBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('chat_attach_photo_opt')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('chat_attach_photo_opt')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('chat_pending_attachment_strip')),
          findsOneWidget,
        );
        expect(find.text('meetup_spot.png'), findsOneWidget);

        // Send with empty text field
        await tester.tap(find.byKey(const ValueKey('chat_send_btn')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final msgsAfterPhoto = await sharedChatRepo.getMessages(cid);
        final photoMsg = msgsAfterPhoto.firstWhere(
          (m) => m.senderId == sender.id && m.attachmentType == 'image',
        );
        expect(photoMsg.text, isEmpty);
        expect(
          find.byKey(ValueKey('msg_img_attachment_${photoMsg.id}')),
          findsOneWidget,
        );

        // Check MessagesInboxScreen photo preview before sending file
        await tester.pumpWidget(
          buildChatHarness(
            auth: auth,
            chat: chat,
            settings: settings,
            child: const MessagesInboxScreen(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(ValueKey('inbox_thread_$cid')), findsOneWidget);
        expect(find.byIcon(Icons.photo_outlined), findsOneWidget);
        expect(find.text('صورة'), findsOneWidget);
        expect(find.textContaining('data:image/'), findsNothing);

        // 2. Return to ChatScreen, pick & send PDF file with empty text
        await tester.pumpWidget(
          buildChatHarness(
            auth: auth,
            chat: chat,
            settings: settings,
            child: const ChatScreen(
              driverName: 'خالد النعيمي',
              tripRoute: 'الصناعية ← لوسيل',
              recipientId: 'attach_peer_02',
              contextType: 'worksite',
              contextId: 'ws_req_101',
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('chat_attach_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('chat_attach_file_opt')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('chat_attach_file_opt')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('chat_pending_attachment_strip')),
          findsOneWidget,
        );
        expect(find.text('invoice.pdf'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('chat_send_btn')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final msgsAfterFile = await sharedChatRepo.getMessages(cid);
        final fileMsg = msgsAfterFile.firstWhere(
          (m) => m.senderId == sender.id && m.attachmentType == 'file',
        );
        expect(fileMsg.text, isEmpty);
        expect(fileMsg.attachmentName, 'invoice.pdf');
        expect(
          find.byKey(ValueKey('msg_file_attachment_${fileMsg.id}')),
          findsOneWidget,
        );
        expect(find.text('invoice.pdf'), findsOneWidget);

        // 3. Check MessagesInboxScreen file preview
        await tester.pumpWidget(
          buildChatHarness(
            auth: auth,
            chat: chat,
            settings: settings,
            child: const MessagesInboxScreen(),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(ValueKey('inbox_thread_$cid')), findsOneWidget);
        expect(find.byIcon(Icons.attach_file_rounded), findsOneWidget);
        expect(find.text('invoice.pdf'), findsOneWidget);

        chat.dispose();
        settings.dispose();
      },
    );
  });

  group('4. Flagship HomeScreen Context-Aware UX & Zero Overflow', () {
    testWidgets(
      'Omits DriverEarningsCalculatorCard in Provide Mode and switches Request Mode discovery cleanly across Trips, Parcels, and Supply',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final ridesRepo = RidesRepositoryImpl(seedSampleData: false);
        await tester.runAsync(() async {
          await ridesRepo.publishRide(
            RideModel(
              id: 'flagship_ride_01',
              driverId: 'drv_qa_01',
              driverName: 'راشد الهاجري',
              driverCar: 'لاندكروزر 2025',
              driverPhone: '55123456',
              fromCity: 'الدوحة',
              toCity: 'الخور',
              pickupPoint: 'مشيرب',
              dropoffPoint: 'بوابة الخور',
              departureTime: '08:00 ص',
              departureDate: 'اليوم',
              departureAt: DateTime.now().toUtc().add(
                const Duration(hours: 2),
              ),
              remainingSeats: 3,
              totalSeats: 4,
              pricePerSeat: 30,
              acceptsParcels: true,
              parcelPrice: 25,
              isVerified: true,
              driverRating: 4.9,
            ),
          );
        });
        AppRepositories.instance.configure(ridesRepo: ridesRepo);

        final ridesProvider = RidesProvider();

        await tester.pumpWidget(
          buildHomeHarness(
            child: const HomeScreen(),
            rides: ridesProvider,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Default Overview (no service auto-selected): Platform overview + Promo posters shown, service discovery hidden
        expect(find.byKey(const ValueKey('home_platform_overview_card')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('home_promo_posters_carousel')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('home_contextual_discovery_section')),
            findsNothing);

        // Tap Trips pillar -> reveals "رحلات متاحة الآن", Supply grid absent
        await tester.tap(find.byKey(const ValueKey('home_hero_mode_trips')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('home_contextual_discovery_section')),
            findsOneWidget);
        expect(find.text('رحلات متاحة الآن'), findsOneWidget);
        expect(find.text('مسافرون يقبلون الطرود على طريقك'), findsNothing);
        expect(find.byKey(const ValueKey('home_worksite_supply_card')),
            findsNothing);

        // Tap Parcels pillar -> shows parcel travelers, still no Supply grid
        await tester.tap(find.byKey(const ValueKey('home_hero_mode_parcels')));
        await tester.pumpAndSettle();
        expect(find.text('مسافرون يقبلون الطرود على طريقك'), findsOneWidget);
        expect(find.text('رحلات متاحة الآن'), findsNothing);
        expect(find.byKey(const ValueKey('home_worksite_supply_card')),
            findsNothing);

        // Tap Supply pillar -> shows home_worksite_supply_card 2x2 grid
        await tester.tap(find.byKey(const ValueKey('home_hero_mode_supply')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('home_worksite_supply_card')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('home_quick_category_electrical')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('home_quick_category_plumbing')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('home_quick_category_tools_ppe')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('home_quick_category_general')),
            findsOneWidget);
        expect(find.text('رحلات متاحة الآن'), findsNothing);
        expect(find.text('مسافرون يقبلون الطرود على طريقك'), findsNothing);

        // Switch to Provide Mode -> DriverEarningsCalculatorCard MUST NOT render
        await tester.tap(find.byKey(const ValueKey('home_mode_provide')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('home_provider_hub')), findsOneWidget);
        expect(find.byType(DriverEarningsCalculatorCard), findsNothing);
        expect(find.byKey(const ValueKey('calc_net_earnings_value')),
            findsNothing);

        ridesProvider.dispose();
      },
    );

    testWidgets(
      'Zero layout overflow across 320x568, 375x812, 390x844 & 1280x900 in AR RTL & EN LTR (HomeScreen, Request & Provide)',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final settings = SettingsProvider();
        const viewports = <Size>[
          Size(320, 568),
          Size(375, 812),
          Size(390, 844),
          Size(1280, 900),
        ];

        for (final viewport in viewports) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;

          // Arabic RTL
          settings.setLocale(const Locale('ar', 'QA'));
          await tester.pumpWidget(
            buildHomeHarness(
              child: const HomeScreen(),
              settings: settings,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'AR Request HomeScreen overflowed at $viewport',
          );

          await tester.tap(find.byKey(const ValueKey('home_hero_mode_supply')));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'AR Supply HomeScreen overflowed at $viewport',
          );

          await tester.tap(find.byKey(const ValueKey('home_mode_provide')));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'AR Provide HomeScreen overflowed at $viewport',
          );
          expect(find.byType(DriverEarningsCalculatorCard), findsNothing);

          // English LTR
          settings.setLocale(const Locale('en', 'US'));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'EN Provide HomeScreen overflowed at $viewport',
          );

          await tester.tap(find.byKey(const ValueKey('home_mode_request')));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'EN Request HomeScreen overflowed at $viewport',
          );
        }

        settings.dispose();
      },
    );
  });
}
