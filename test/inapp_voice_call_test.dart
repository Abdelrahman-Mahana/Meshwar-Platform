import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:mashwar/data/repositories/implementations/call_repository_impl.dart';
import 'package:mashwar/models/voice_call_model.dart';
import 'package:mashwar/providers/call_provider.dart';
import 'package:mashwar/services/mashwar_call_launcher.dart';
import 'package:mashwar/services/webrtc_voice_engine_stub.dart';
import 'package:mashwar/state/auth_provider.dart';
import 'package:mashwar/state/settings_provider.dart';
import 'package:mashwar/widgets/mashwar_call_overlay_host.dart';

void main() {
  group('MASHWAR In-App WebRTC Voice Calling E2E', () {
    test('Passenger calls Driver -> Driver rings -> Driver accepts -> Both connect & exchange SDP/ICE -> Hangup syncs', () async {
      final sharedRepo = CallRepositoryImpl();
      final passengerEngine = PlatformMashwarVoiceEngine();
      final driverEngine = PlatformMashwarVoiceEngine();

      final passengerCall = CallProvider(
        repository: sharedRepo,
        voiceEngine: passengerEngine,
      )..syncAuthSession(
          uid: 'uid_passenger_1',
          fullName: 'عبدالله الراكب',
          phone: '55112233',
        );

      final driverCall = CallProvider(
        repository: sharedRepo,
        voiceEngine: driverEngine,
      )..syncAuthSession(
          uid: 'uid_driver_1',
          fullName: 'جاسم السائق',
          phone: '55234567',
        );

      // 1. Passenger places call to Driver
      final started = await passengerCall.startCall(
        calleeId: 'uid_driver_1',
        calleeName: 'جاسم السائق',
        calleePhone: '55234567',
        contextType: 'ride',
        contextId: 'ride_001',
        tripRoute: 'الدوحة ← لوسيل',
      );
      expect(started, isTrue);
      expect(passengerCall.activeCall, isNotNull);
      expect(passengerCall.activeCall!.status, VoiceCallStatus.ringing);
      expect(passengerCall.activeCall!.offer, isNotNull);
      expect(passengerEngine.isRingbackPlaying, isTrue);

      // Allow stream microtasks to deliver incoming call to Driver
      await Future<void>.delayed(const Duration(milliseconds: 30));

      // 2. Driver receives live incoming ring immediately
      expect(driverCall.hasIncomingCall, isTrue);
      expect(driverCall.incomingCall!.callerName, 'عبدالله الراكب');
      expect(driverCall.incomingCall!.tripRoute, 'الدوحة ← لوسيل');
      expect(driverEngine.isIncomingRingtonePlaying, isTrue);

      // 3. Driver accepts -> WebRTC answer written -> Both sides connect
      await driverCall.acceptIncomingCall();
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(driverCall.hasIncomingCall, isFalse);
      expect(driverCall.activeCall, isNotNull);
      expect(driverCall.activeCall!.status, VoiceCallStatus.connected);
      expect(driverCall.activeCall!.answer, isNotNull);
      expect(driverEngine.isIncomingRingtonePlaying, isFalse);

      expect(passengerCall.activeCall!.status, VoiceCallStatus.connected);
      expect(passengerCall.activeCall!.answer, isNotNull);
      expect(passengerEngine.isRingbackPlaying, isFalse);

      // 4. Audio controls toggle cleanly
      passengerCall.toggleMute();
      expect(passengerCall.isMuted, isTrue);
      passengerCall.toggleSpeaker();
      expect(passengerCall.isSpeakerOn, isFalse);

      // 5. Driver ends call -> Passenger sees ended state cleanly
      await driverCall.endCall();
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(driverCall.activeCall!.status, VoiceCallStatus.ended);
      expect(passengerCall.activeCall!.status, VoiceCallStatus.ended);

      passengerCall.dispose();
      driverCall.dispose();
    });

    test('Driver declines incoming call -> Passenger immediately sees declined state', () async {
      final sharedRepo = CallRepositoryImpl();
      final passengerCall = CallProvider(repository: sharedRepo)
        ..syncAuthSession(uid: 'uid_p2', fullName: 'سارة');
      final driverCall = CallProvider(repository: sharedRepo)
        ..syncAuthSession(uid: 'uid_d2', fullName: 'خالد');

      await passengerCall.startCall(
        calleeId: 'uid_d2',
        calleeName: 'خالد',
        calleePhone: '66789012',
      );
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(driverCall.hasIncomingCall, isTrue);

      await driverCall.declineIncomingCall();
      await Future<void>.delayed(const Duration(milliseconds: 25));

      expect(driverCall.hasIncomingCall, isFalse);
      expect(passengerCall.activeCall!.status, VoiceCallStatus.declined);

      passengerCall.dispose();
      driverCall.dispose();
    });

    testWidgets(
      'IncomingCallOverlay & VoiceCallScreen UI handle Accept, Mute, Minimize, Expand, End & zero overflow across viewports',
      (tester) async {
        final sharedRepo = CallRepositoryImpl();
        final settings = SettingsProvider();
        final auth = AuthProvider();
        final driverCall = CallProvider(repository: sharedRepo)
          ..syncAuthSession(
            uid: 'uid_driver_ui',
            fullName: 'حمد السائق',
            phone: '55234567',
          );
        final passengerCall = CallProvider(repository: sharedRepo)
          ..syncAuthSession(
            uid: 'uid_passenger_ui',
            fullName: 'منى الراكبة',
            phone: '55998877',
          );

        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          driverCall.dispose();
          passengerCall.dispose();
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
              ChangeNotifierProvider<CallProvider>.value(value: driverCall),
            ],
            child: Consumer<SettingsProvider>(
              builder: (context, s, _) => MaterialApp(
                locale: s.locale,
                builder: (ctx, child) => MashwarCallOverlayHost(
                  child: child ?? const SizedBox.shrink(),
                ),
                home: Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      key: const ValueKey('test_call_btn'),
                      onPressed: () => MashwarCallLauncher.callPeer(
                        context,
                        peerId: 'uid_passenger_ui',
                        peerName: 'منى الراكبة',
                        peerPhone: '55998877',
                        tripRoute: 'الدوحة ← الوكرة',
                        isAr: s.isArabic,
                      ),
                      child: const Text('اتصال'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Passenger rings Driver -> Incoming Call Overlay appears immediately
        await passengerCall.startCall(
          calleeId: 'uid_driver_ui',
          calleeName: 'حمد السائق',
          tripRoute: 'الدوحة ← لوسيل',
        );
        await tester.pump(const Duration(milliseconds: 80));

        expect(find.byKey(const ValueKey('incoming_call_overlay')), findsOneWidget);
        expect(find.text('منى الراكبة'), findsOneWidget);
        expect(find.text('الدوحة ← لوسيل'), findsOneWidget);

        // Driver taps Accept -> Full-screen VoiceCallScreen opens in connected state
        await tester.tap(find.byKey(const ValueKey('incoming_call_accept_btn')));
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byKey(const ValueKey('voice_call_screen')), findsOneWidget);
        expect(find.byKey(const ValueKey('voice_call_status_badge')), findsOneWidget);
        expect(driverCall.activeCall!.status, VoiceCallStatus.connected);

        // Toggle Mute & Speaker
        await tester.tap(find.byKey(const ValueKey('voice_call_mute_btn')));
        await tester.pump();
        expect(driverCall.isMuted, isTrue);

        await tester.tap(find.byKey(const ValueKey('voice_call_speaker_btn')));
        await tester.pump();
        expect(driverCall.isSpeakerOn, isFalse);

        // Minimize to floating pill & restore
        await tester.tap(find.byKey(const ValueKey('voice_call_minimize_btn')));
        await tester.pump();
        expect(find.byKey(const ValueKey('minimized_call_pill')), findsOneWidget);
        expect(find.byKey(const ValueKey('voice_call_screen')), findsNothing);

        await tester.tap(find.byKey(const ValueKey('minimized_call_pill')));
        await tester.pump();
        expect(find.byKey(const ValueKey('voice_call_screen')), findsOneWidget);

        // Zero overflow across 320x568 and 1280x900 in AR & EN
        for (final size in [const Size(320, 568), const Size(1280, 900)]) {
          tester.view.physicalSize = size;
          await tester.pump();
          expect(tester.takeException(), isNull);
          settings.setLocale(const Locale('en', 'US'));
          await tester.pump();
          expect(tester.takeException(), isNull);
          settings.setLocale(const Locale('ar', 'EG'));
          await tester.pump();
          expect(tester.takeException(), isNull);
        }

        // End call cleanly & dismiss
        await tester.tap(find.byKey(const ValueKey('voice_call_end_btn')));
        await tester.pump(const Duration(milliseconds: 80));
        expect(driverCall.activeCall!.status, VoiceCallStatus.ended);

        await tester.tap(find.byKey(const ValueKey('voice_call_dismiss_btn')));
        passengerCall.dismissEndedCall();
        await tester.pump();
        expect(find.byKey(const ValueKey('voice_call_screen')), findsNothing);
      },
    );
  });
}
