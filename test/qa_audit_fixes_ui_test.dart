import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:mashwar/core/localization/app_strings.dart';
import 'package:mashwar/core/widgets/mashwar_worksite_icons.dart';
import 'package:mashwar/main.dart';
import 'package:mashwar/screens/account/legal_and_backend_screens.dart';
import 'package:mashwar/screens/admin/admin_login_screen.dart';
import 'package:mashwar/screens/auth/email_input_screen.dart';
import 'package:mashwar/screens/auth/welcome_screen.dart';
import 'package:mashwar/screens/driver/publish_ride_screen.dart';
import 'package:mashwar/screens/parcel/send_parcel_screen.dart';
import 'package:mashwar/state/admin_provider.dart';
import 'package:mashwar/state/auth_provider.dart';
import 'package:mashwar/state/board_provider.dart';
import 'package:mashwar/state/parcels_provider.dart';
import 'package:mashwar/state/rides_provider.dart';
import 'package:mashwar/state/settings_provider.dart';

Widget _wrapScreen(
  Widget child, {
  Locale locale = const Locale('en', 'US'),
  AuthProvider? auth,
  AdminProvider? admin,
  RidesProvider? rides,
  ParcelsProvider? parcels,
  BoardProvider? board,
}) {
  final settings = SettingsProvider()..setLocale(locale);
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => auth ?? AuthProvider(),
      ),
      ChangeNotifierProvider<AdminProvider>(
        create: (_) => admin ?? AdminProvider(),
      ),
      ChangeNotifierProvider<RidesProvider>(
        create: (_) => rides ?? RidesProvider(),
      ),
      ChangeNotifierProvider<ParcelsProvider>(
        create: (_) => parcels ?? ParcelsProvider(),
      ),
      ChangeNotifierProvider<BoardProvider>(
        create: (_) => board ?? BoardProvider(),
      ),
    ],
    child: MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    ),
  );
}

void main() {
  group('QA Audit Consumer UI/UX Fixes', () {
    testWidgets(
      'QA-FUNC-01 & QA-UX-04: AdminLoginScreen shows dedicated validation error on blank submit and moves focus from email to password',
      (tester) async {
        tester.view.physicalSize = const Size(800, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(_wrapScreen(const AdminLoginScreen()));
        await tester.pumpAndSettle();

        // Tap sign-in with blank fields
        final submitBtn = find.text('Sign in to Admin Portal');
        expect(submitBtn, findsOneWidget);
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        // Must show dedicated validation error and NEVER invalid credentials/attempts
        expect(
          find.text('Please enter your admin email and password.'),
          findsOneWidget,
        );
        expect(find.textContaining('Invalid credentials'), findsNothing);
        expect(find.textContaining('attempts remaining'), findsNothing);

        // Submitting email field moves focus to password field
        final emailField = find.byKey(const ValueKey('admin_login_email_input'));
        final passwordField =
            find.byKey(const ValueKey('admin_login_password_input'));
        await tester.tap(emailField);
        await tester.pump();
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pump();

        final passwordEditable = tester.widget<TextField>(passwordField);
        expect(passwordEditable.focusNode?.hasFocus, isTrue);
      },
    );

    testWidgets(
      'QA-FUNC-02: WelcomeScreen Terms of Service & Privacy Policy links open LegalComplianceScreen',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(_wrapScreen(const WelcomeScreen()));
        await tester.pumpAndSettle();

        final termsLink = find.byKey(const ValueKey('welcome_terms_link'));
        expect(termsLink, findsOneWidget);
        await tester.ensureVisible(termsLink);
        await tester.tap(termsLink);
        await tester.pumpAndSettle();

        expect(find.byType(LegalComplianceScreen), findsOneWidget);
        final termsScreen = tester.widget<LegalComplianceScreen>(
          find.byType(LegalComplianceScreen),
        );
        expect(termsScreen.initialTabIndex, 0);

        // Pop back and tap Privacy Policy link
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
        await tester.pumpAndSettle();

        final privacyLink = find.byKey(const ValueKey('welcome_privacy_link'));
        expect(privacyLink, findsOneWidget);
        await tester.ensureVisible(privacyLink);
        await tester.tap(privacyLink);
        await tester.pumpAndSettle();

        expect(find.byType(LegalComplianceScreen), findsOneWidget);
        final privacyScreen = tester.widget<LegalComplianceScreen>(
          find.byType(LegalComplianceScreen),
        );
        expect(privacyScreen.initialTabIndex, 1);
      },
    );

    testWidgets(
      'QA-FUNC-06: EmailInputScreen validates Full Name before Email in Create Account mode and uses name@mashwar.qa hint',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapScreen(const EmailInputScreen(initialIsRegister: true)),
        );
        await tester.pumpAndSettle();

        // Hint must be name@mashwar.qa (not name@mashwar.app)
        final emailTextField = tester.widget<TextField>(
          find.byKey(const ValueKey('auth_email_input')),
        );
        expect(emailTextField.decoration?.hintText, 'name@mashwar.qa');

        // Blank submit must validate Full Name first
        final submitBtn = find.byKey(const ValueKey('auth_submit_btn'));
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(
          find.text('Please enter your full name (at least 2 characters).'),
          findsOneWidget,
        );
        expect(
          find.text('Please enter a valid email address.'),
          findsNothing,
        );
      },
    );

    testWidgets(
      'QA-FUNC-03: SendParcelScreen prohibited-items checkbox defaults to unchecked (false)',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(_wrapScreen(const SendParcelScreen()));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('send_parcel_next_1')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('send_parcel_next_2')));
        await tester.pumpAndSettle();

        final checkboxFinder =
            find.byKey(const ValueKey('send_parcel_prohibited_checkbox'));
        expect(checkboxFinder, findsOneWidget);
        final checkbox = tester.widget<Checkbox>(checkboxFinder);
        expect(checkbox.value, isFalse);
      },
    );

    testWidgets(
      'QA-UX-05: MashwarApp onUnknownRoute renders localized 404 screen with Home CTA',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          const MashwarApp(initialStartupError: 'test-startup-error'),
        );
        await tester.pumpAndSettle();

        // Push an unknown named route via the Navigator inside MashwarApp
        final navState = tester.state<NavigatorState>(find.byType(Navigator));
        navState.pushNamed('/unknown-route-404');
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('mashwar_not_found_screen')),
          findsOneWidget,
        );
        expect(find.text('/unknown-route-404'), findsOneWidget);
        expect(find.byKey(const ValueKey('not_found_home_cta')), findsOneWidget);

        // Tapping Home CTA returns to the first route cleanly
        await tester.tap(find.byKey(const ValueKey('not_found_home_cta')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('mashwar_not_found_screen')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'QA-FUNC-05 & QA-UX-06: PublishRideScreen shows upfront KYC banner for unverified user and pillar icons localize Semantics',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(_wrapScreen(const PublishRideScreen()));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('publish_ride_kyc_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('publish_ride_kyc_verify_btn')),
          findsOneWidget,
        );

        // Arabic Semantics label on MashwarServicePillarIcon
        await tester.pumpWidget(
          _wrapScreen(
            const Scaffold(
              body: MashwarServicePillarIcon(
                pillar: MashwarServicePillar.sharedTrips,
              ),
            ),
            locale: const Locale('ar', 'QA'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('الرحلات التشاركية'), findsOneWidget);
      },
    );
  });
}
