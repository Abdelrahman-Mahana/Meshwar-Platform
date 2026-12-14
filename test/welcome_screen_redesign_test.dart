import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mashwar/core/localization/app_strings.dart';
import 'package:mashwar/core/theme/app_theme.dart';
import 'package:mashwar/core/widgets/brand_logo.dart';
import 'package:mashwar/screens/auth/email_input_screen.dart';
import 'package:mashwar/screens/auth/phone_input_screen.dart';
import 'package:mashwar/screens/auth/welcome_screen.dart';
import 'package:mashwar/screens/auth/widgets/google_sign_in_button.dart';
import 'package:mashwar/state/auth_provider.dart';
import 'package:mashwar/state/settings_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildHarness({
    required SettingsProvider settings,
    required AuthProvider auth,
    ThemeMode themeMode = ThemeMode.light,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, s, _) => MaterialApp(
          locale: s.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.lightTheme,
          darkTheme: ThemeData.dark(useMaterial3: true),
          themeMode: themeMode,
          home: const WelcomeScreen(),
        ),
      ),
    );
  }

  group('Saudi Emerald WelcomeScreen Redesign Tests', () {
    testWidgets(
      'Renders Riyadh skyline hero, brand lockup, segmented tabs, Phone & Email choice cards, Google Sign-In (no Identity Portal / QR), trust footer, and bilingual switch',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final settings = SettingsProvider();
        await settings.initFuture;
        final auth = AuthProvider(useDevMockAuth: true);

        await tester.pumpWidget(buildHarness(settings: settings, auth: auth));
        await tester.pumpAndSettle();

        // Hero brand lockup & Arabic headline/subtitle
        expect(find.byType(MashwarPinIcon), findsOneWidget);
        expect(find.text('مشوار'), findsOneWidget);
        expect(find.text('MASHWAR'), findsOneWidget);
        expect(find.text('وين مشوارك اليوم؟'), findsOneWidget);
        expect(find.text('لطلب خدمة أو استكشف من خياراتك'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('welcome_language_toggle_chip')),
          findsOneWidget,
        );

        // Segmented toggle tabs
        expect(find.byKey(const ValueKey('welcome_login_tab')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('welcome_signup_tab')),
          findsOneWidget,
        );
        expect(find.text('أهلاً وسهلاً'), findsOneWidget);
        expect(find.text('تسجيل الدخول'), findsOneWidget);
        expect(find.text('إنشاء حساب جديد'), findsOneWidget);

        // Login mode: prompt, Phone & Email choice cards, Google Sign-In, trust badge
        expect(find.text('اختر طريقة الدخول'), findsOneWidget);
        expect(find.byKey(const ValueKey('welcome_phone_btn')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('welcome_email_login_btn')),
          findsOneWidget,
        );
        expect(find.text('برقم الجوال'), findsOneWidget);
        expect(find.text('ادخل رقم هاتفك'), findsOneWidget);
        expect(find.text('بالبريد الإلكتروني'), findsOneWidget);
        expect(find.text('ادخل بريدك الإلكتروني'), findsOneWidget);
        expect(find.byType(GoogleSignInButton), findsOneWidget);
        expect(
          find.byKey(const ValueKey('welcome_google_login_btn')),
          findsOneWidget,
        );
        expect(find.text('المتابعة بحساب جوجل'), findsOneWidget);
        expect(find.text('معلوماتك آمنة ومحمية'), findsOneWidget);

        // Strictly NO QR Code and NO Identity Portal
        expect(find.textContaining('QR'), findsNothing);
        expect(find.textContaining('بوابة الهوية'), findsNothing);

        // Switch to Create Account tab
        await tester.tap(find.byKey(const ValueKey('welcome_signup_tab')));
        await tester.pumpAndSettle();

        expect(find.text('اختر طريقة إنشاء الحساب'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('welcome_email_register_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('welcome_google_signup_btn')),
          findsOneWidget,
        );
        expect(find.text('التسجيل عن طريق حساب جوجل'), findsOneWidget);
        expect(find.textContaining('QR'), findsNothing);
        expect(find.textContaining('بوابة الهوية'), findsNothing);

        // Toggle language to English via language chip
        await tester.tap(
          find.byKey(const ValueKey('welcome_language_toggle_chip')),
        );
        await tester.pumpAndSettle();

        expect(find.text("Where's your MASHWAR today?"), findsOneWidget);
        expect(
          find.text('Request a service or explore your options'),
          findsOneWidget,
        );
        expect(find.text('Choose how to sign up'), findsOneWidget);
        expect(find.text('Mobile Number'), findsOneWidget);
        expect(find.text('Email'), findsOneWidget);
        expect(find.text('Sign up with Google'), findsOneWidget);
        expect(find.text('Your data is safe & protected'), findsOneWidget);

        // Switch back to Sign In tab in English
        await tester.tap(find.byKey(const ValueKey('welcome_login_tab')));
        await tester.pumpAndSettle();

        expect(find.text('Choose how to sign in'), findsOneWidget);
        expect(find.text('Continue with Google'), findsOneWidget);

        auth.dispose();
        settings.dispose();
      },
    );

    testWidgets(
      'Sign Up tab navigates to EmailInputScreen(initialIsRegister: true) and PhoneInputScreen',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final settings = SettingsProvider();
        await settings.initFuture;
        final auth = AuthProvider(useDevMockAuth: true);

        await tester.pumpWidget(buildHarness(settings: settings, auth: auth));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('welcome_signup_tab')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('welcome_email_register_btn')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(EmailInputScreen), findsOneWidget);
        final emailScreen = tester.widget<EmailInputScreen>(
          find.byType(EmailInputScreen),
        );
        expect(emailScreen.initialIsRegister, isTrue);

        // Pop back and tap phone sign-up
        Navigator.of(tester.element(find.byType(EmailInputScreen))).pop();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('welcome_phone_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(PhoneInputScreen), findsOneWidget);

        auth.dispose();
        settings.dispose();
      },
    );

    testWidgets(
      'Zero overflow across all required screen sizes (360x640, 390x844, 1280x800, 1440x900) in Light & Dark modes, AR & EN',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final settings = SettingsProvider();
        await settings.initFuture;
        final auth = AuthProvider(useDevMockAuth: true);

        const viewports = [
          Size(360, 640),
          Size(390, 844),
          Size(1280, 800),
          Size(1440, 900),
        ];

        for (final locale in const [Locale('ar', 'SA'), Locale('en', 'US')]) {
          settings.setLocale(locale);
          for (final mode in [ThemeMode.light, ThemeMode.dark]) {
            for (final size in viewports) {
              tester.view.physicalSize = size;
              tester.view.devicePixelRatio = 1.0;

              await tester.pumpWidget(
                buildHarness(settings: settings, auth: auth, themeMode: mode),
              );
              await tester.pumpAndSettle();
              expect(
                tester.takeException(),
                isNull,
                reason: 'Overflow or exception at $size in $mode ($locale)',
              );
            }
          }
        }

        auth.dispose();
        settings.dispose();
      },
    );

    testWidgets(
      'Segmented tab labels never truncate with ellipsis and scale cleanly via FittedBox across 360px-1440px',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final settings = SettingsProvider();
        await settings.initFuture;
        final auth = AuthProvider(useDevMockAuth: true);

        const viewports = [
          Size(360, 640),
          Size(390, 844),
          Size(1440, 900),
        ];

        for (final locale in const [Locale('ar', 'SA'), Locale('en', 'US')]) {
          settings.setLocale(locale);
          final isAr = locale.languageCode == 'ar';
          final labels = isAr
              ? ['أهلاً وسهلاً', 'تسجيل الدخول', 'إنشاء حساب جديد']
              : ['Welcome back', 'Sign In', 'Create Account'];

          for (final size in viewports) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;

            await tester.pumpWidget(
              buildHarness(settings: settings, auth: auth),
            );
            await tester.pumpAndSettle();

            for (final label in labels) {
              final textFinder = find.text(label);
              expect(
                textFinder,
                findsOneWidget,
                reason: 'Expected "$label" at $size ($locale)',
              );
              final textWidget = tester.widget<Text>(textFinder);
              expect(
                textWidget.overflow,
                isNot(TextOverflow.ellipsis),
                reason: '"$label" must not truncate with ellipsis',
              );
              expect(textWidget.softWrap, isFalse);
              expect(textWidget.maxLines, 1);

              final fittedBoxFinder = find.ancestor(
                of: textFinder,
                matching: find.byType(FittedBox),
              );
              expect(
                fittedBoxFinder,
                findsOneWidget,
                reason: '"$label" must be wrapped in FittedBox.scaleDown',
              );
              final fittedBox = tester.widget<FittedBox>(fittedBoxFinder);
              expect(fittedBox.fit, BoxFit.scaleDown);
            }

            expect(
              tester.takeException(),
              isNull,
              reason: 'No overflow at $size ($locale)',
            );
          }
        }

        auth.dispose();
        settings.dispose();
      },
    );
  });
}
