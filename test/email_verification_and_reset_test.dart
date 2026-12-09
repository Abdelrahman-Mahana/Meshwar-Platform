import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mashwar/core/config/app_environment.dart';
import 'package:mashwar/core/localization/app_strings.dart';
import 'package:mashwar/core/theme/app_theme.dart';
import 'package:mashwar/data/models/user_model.dart';
import 'package:mashwar/data/repositories/contracts/i_auth_repository.dart';
import 'package:mashwar/screens/auth/email_input_screen.dart';
import 'package:mashwar/screens/auth/email_verification_screen.dart';
import 'package:mashwar/screens/auth/profile_setup_screen.dart';
import 'package:mashwar/screens/auth/welcome_screen.dart';
import 'package:mashwar/screens/main_nav_shell.dart';
import 'package:mashwar/state/admin_provider.dart';
import 'package:mashwar/state/alerts_provider.dart';
import 'package:mashwar/state/auth_provider.dart';
import 'package:mashwar/state/board_provider.dart';
import 'package:mashwar/state/parcels_provider.dart';
import 'package:mashwar/state/rides_provider.dart';
import 'package:mashwar/state/settings_provider.dart';
import 'package:mashwar/state/worksite_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppEnvironment.setFirebaseRuntimeActive(false);
  });

  tearDown(() {
    AppEnvironment.setFirebaseRuntimeActive(false);
  });

  Widget buildAppWidget({
    required Widget child,
    required AuthProvider auth,
    SettingsProvider? settings,
  }) {
    final effectiveSettings = settings ??
        (SettingsProvider()..setLocale(const Locale('ar', 'SA')));

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<SettingsProvider>.value(
          value: effectiveSettings,
        ),
        ChangeNotifierProvider(create: (_) => RidesProvider()),
        ChangeNotifierProvider(create: (_) => ParcelsProvider()),
        ChangeNotifierProvider(create: (_) => BoardProvider()),
        ChangeNotifierProvider(create: (_) => AlertsProvider()),
        ChangeNotifierProvider(create: (_) => AdminProvider()),
        ChangeNotifierProvider(create: (_) => WorksiteProvider()),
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

  group('Forgot Password Bottom Sheet Tests', () {
    testWidgets(
      'Tapping Forgot Password opens bottom sheet pre-filled with email, allows editing, sends reset link, and shows green confirmation state',
      (WidgetTester tester) async {
        final fakeRepo = _FakeAuthRepository();
        final auth = AuthProvider(
          authRepository: fakeRepo,
          useDevMockAuth: false,
        );

        await tester.pumpWidget(
          buildAppWidget(child: const EmailInputScreen(), auth: auth),
        );
        await tester.pumpAndSettle();

        // Pre-fill email in login form
        await tester.enterText(
          find.byKey(const ValueKey('auth_email_input')),
          'fahad@mashwar.sa',
        );

        // Tap "نسيت كلمة المرور؟"
        final forgotBtn = find.byKey(const ValueKey('auth_forgot_password_btn'));
        await tester.ensureVisible(forgotBtn);
        await tester.tap(forgotBtn);
        await tester.pumpAndSettle();

        // Bottom sheet opens with title & pre-filled email
        expect(find.byKey(const ValueKey('forgot_password_sheet')), findsOneWidget);
        expect(find.text('استعادة كلمة المرور'), findsOneWidget);

        final sheetInputFinder =
            find.byKey(const ValueKey('forgot_password_email_input'));
        final sheetField = tester.widget<TextField>(sheetInputFinder);
        expect(sheetField.controller?.text, 'fahad@mashwar.sa');

        // Edit email inside the sheet to invalid first -> shows inline error
        await tester.enterText(sheetInputFinder, 'bad-email');
        await tester.tap(find.byKey(const ValueKey('forgot_password_submit_btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('forgot_password_error_banner')),
          findsOneWidget,
        );
        expect(fakeRepo.passwordResetEmails, isEmpty);

        // Edit email to valid address and submit
        await tester.enterText(sheetInputFinder, 'updated@mashwar.sa');
        await tester.tap(find.byKey(const ValueKey('forgot_password_submit_btn')));
        await tester.pumpAndSettle();

        expect(fakeRepo.passwordResetEmails, ['updated@mashwar.sa']);
        expect(
          find.byKey(const ValueKey('forgot_password_success_state')),
          findsOneWidget,
        );
        expect(
          find.text(
            'تم إرسال رابط إعادة تعيين كلمة المرور إلى updated@mashwar.sa — راجع البريد الوارد أو الرسائل غير المرغوب فيها (Spam)',
          ),
          findsOneWidget,
        );
        expect(find.text('حسناً'), findsOneWidget);

        // Tap "حسناً" closes the sheet
        await tester.tap(find.byKey(const ValueKey('forgot_password_done_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('forgot_password_sheet')), findsNothing);

        auth.dispose();
      },
    );
  });

  group('Post-Signup Email Verification Screen Tests', () {
    testWidgets(
      'Live Firebase registration pushes EmailVerificationScreen instead of skipping verification',
      (WidgetTester tester) async {
        AppEnvironment.setFirebaseRuntimeActive(true);
        final fakeRepo = _FakeAuthRepository();
        final auth = AuthProvider(
          authRepository: fakeRepo,
          useDevMockAuth: false,
        );

        await tester.pumpWidget(
          buildAppWidget(
            child: const EmailInputScreen(initialIsRegister: true),
            auth: auth,
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('auth_fullname_input')),
          'م. فهد العتيبي',
        );
        await tester.enterText(
          find.byKey(const ValueKey('auth_email_input')),
          'newuser@mashwar.sa',
        );
        await tester.enterText(
          find.byKey(const ValueKey('auth_password_input')),
          'secure123',
        );
        await tester.enterText(
          find.byKey(const ValueKey('auth_confirm_password_input')),
          'secure123',
        );

        final submitBtn = find.byKey(const ValueKey('auth_submit_btn'));
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(find.byType(EmailVerificationScreen), findsOneWidget);
        expect(find.byIcon(Icons.mark_email_read_outlined), findsOneWidget);
        expect(find.text('تأكيد البريد الإلكتروني'), findsOneWidget);
        expect(
          find.textContaining('أرسلنا رسالة تأكيد إلى newuser@mashwar.sa'),
          findsOneWidget,
        );

        // Tapping "تعديل البريد الإلكتروني" pops back cleanly to EmailInputScreen
        final changeBtn =
            find.byKey(const ValueKey('email_verify_change_email_btn'));
        await tester.ensureVisible(changeBtn);
        await tester.tap(changeBtn);
        await tester.pumpAndSettle();

        expect(find.byType(EmailVerificationScreen), findsNothing);
        expect(find.byType(EmailInputScreen), findsOneWidget);

        auth.dispose();
      },
    );

    testWidgets(
      'EmailVerificationScreen shows gentle notice when not verified, enforces 60s resend cooldown, and enters ProfileSetupScreen once verified',
      (WidgetTester tester) async {
        final fakeRepo = _FakeAuthRepository(isEmailVerified: false);
        final auth = AuthProvider.forTesting(
          authRepository: fakeRepo,
          status: AuthStatus.authenticated,
          useDevMockAuth: false,
          user: const UserModel(
            id: 'uid_new_1',
            fullName: 'م. فهد العتيبي',
            phone: '',
            email: 'verify@mashwar.sa',
            gender: UserGender.male,
          ),
        );

        await tester.pumpWidget(
          buildAppWidget(
            child: const EmailVerificationScreen(email: 'verify@mashwar.sa'),
            auth: auth,
          ),
        );
        await tester.pumpAndSettle();

        // Tap primary button while not yet verified
        await tester.tap(find.byKey(const ValueKey('email_verify_check_btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('email_verify_notice_banner')),
          findsOneWidget,
        );
        expect(
          find.text(
            'لم يتم تأكيد الرابط بعد — افتح الرسالة في بريدك واضغط رابط التفعيل ثم حاول مرة أخرى.',
          ),
          findsOneWidget,
        );

        // Tap resend button -> calls sendEmailVerification and starts 60s cooldown
        final resendBtn = find.byKey(const ValueKey('email_verify_resend_btn'));
        await tester.ensureVisible(resendBtn);
        await tester.tap(resendBtn);
        await tester.pump();

        expect(fakeRepo.sendVerificationCount, 1);
        expect(
          find.byKey(const ValueKey('email_verify_success_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('60 ث'), findsOneWidget);

        // Tapping resend again during cooldown does not re-send
        await tester.tap(resendBtn);
        await tester.pump();
        expect(fakeRepo.sendVerificationCount, 1);

        // Now mark email verified and tap primary button -> navigates to ProfileSetupScreen
        fakeRepo.isEmailVerified = true;
        await tester.tap(find.byKey(const ValueKey('email_verify_check_btn')));
        await tester.pumpAndSettle();

        expect(find.byType(ProfileSetupScreen), findsOneWidget);
        auth.dispose();
      },
    );

    testWidgets(
      'EmailVerificationScreen enters MainNavShell directly when profile is already complete',
      (WidgetTester tester) async {
        final fakeRepo = _FakeAuthRepository(isEmailVerified: true);
        final auth = AuthProvider.forTesting(
          authRepository: fakeRepo,
          status: AuthStatus.authenticated,
          useDevMockAuth: false,
          user: const UserModel(
            id: 'uid_complete_1',
            fullName: 'م. سلطان الحربي',
            phone: '551234567',
            email: 'complete@mashwar.sa',
            gender: UserGender.male,
            governorate: 'الرياض',
          ),
        );

        await tester.pumpWidget(
          buildAppWidget(
            child: const EmailVerificationScreen(
              email: 'complete@mashwar.sa',
              isNewRegistration: false,
            ),
            auth: auth,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('email_verify_check_btn')));
        await tester.pumpAndSettle();

        expect(find.byType(MainNavShell), findsOneWidget);
        auth.dispose();
      },
    );
  });

  group('WelcomeScreen Same-Window Google Redirect UX Tests', () {
    testWidgets(
      'Does NOT show error SnackBar when Google Sign-In throws redirect-in-progress',
      (WidgetTester tester) async {
        final fakeRepo = _FakeAuthRepository(
          googleError: const AuthException(
            code: 'redirect-in-progress',
            messageAr: 'جاري التحويل إلى جوجل...',
            messageEn: 'Redirecting to Google...',
          ),
        );
        final auth = AuthProvider(
          authRepository: fakeRepo,
          useDevMockAuth: false,
        );

        await tester.pumpWidget(
          buildAppWidget(child: const WelcomeScreen(), auth: auth),
        );
        await tester.pumpAndSettle();

        final googleBtn = find.byKey(const ValueKey('welcome_google_login_btn'));
        await tester.ensureVisible(googleBtn);
        await tester.tap(googleBtn);
        await tester.pumpAndSettle();

        expect(find.byType(SnackBar), findsNothing);
        auth.dispose();
      },
    );

    testWidgets(
      'Shows error SnackBar when Google Sign-In fails with a real error',
      (WidgetTester tester) async {
        final fakeRepo = _FakeAuthRepository(
          googleError: const AuthException(
            code: 'network-request-failed',
            messageAr: 'تعذر الاتصال بالشبكة. حاول مرة أخرى.',
            messageEn: 'Network error. Please try again.',
          ),
        );
        final auth = AuthProvider(
          authRepository: fakeRepo,
          useDevMockAuth: false,
        );

        await tester.pumpWidget(
          buildAppWidget(child: const WelcomeScreen(), auth: auth),
        );
        await tester.pumpAndSettle();

        final googleBtn = find.byKey(const ValueKey('welcome_google_login_btn'));
        await tester.ensureVisible(googleBtn);
        await tester.tap(googleBtn);
        await tester.pumpAndSettle();

        expect(find.byType(SnackBar), findsOneWidget);
        expect(
          find.text('تعذر الاتصال بالشبكة. حاول مرة أخرى.'),
          findsOneWidget,
        );
        auth.dispose();
      },
    );
  });
}

class _FakeAuthRepository extends IAuthRepository {
  bool isEmailVerified;
  AuthException? googleError;
  final List<String> passwordResetEmails = [];
  int sendVerificationCount = 0;

  _FakeAuthRepository({
    this.isEmailVerified = false,
    this.googleError,
  });

  @override
  Future<void> sendPasswordReset(String email) async {
    passwordResetEmails.add(email);
  }

  @override
  Future<void> sendEmailVerification() async {
    sendVerificationCount++;
  }

  @override
  Future<bool> checkEmailVerified() async => isEmailVerified;

  @override
  Future<UserModel> registerWithEmail({
    required String email,
    required String password,
    String? fullName,
    String? phone,
  }) async {
    return UserModel(
      id: 'uid_registered_1',
      fullName: fullName ?? '',
      phone: phone ?? '',
      email: email,
      gender: UserGender.male,
    );
  }

  @override
  Future<UserModel> signInWithGoogle() async {
    if (googleError != null) {
      throw googleError!;
    }
    return const UserModel(
      id: 'uid_google_1',
      fullName: 'Google User',
      phone: '551234567',
      email: 'google@mashwar.sa',
      gender: UserGender.male,
      governorate: 'الرياض',
    );
  }

  @override
  Future<UserModel> loginWithEmail(String email, String password) async {
    return UserModel(
      id: 'uid_login_1',
      fullName: 'Login User',
      phone: '551234567',
      email: email,
      gender: UserGender.male,
      governorate: 'الرياض',
    );
  }

  @override
  Future<bool> sendPhoneOtp(String phone) async => true;

  @override
  Future<UserModel> verifyPhoneOtp(String phone, String code) async =>
      UserModel.empty;

  @override
  Future<bool> isSignedIn() async => false;

  @override
  Future<String?> currentUid() async => null;

  @override
  Future<UserModel?> getCurrentUser() async => null;

  @override
  Future<UserModel> updateProfile(UserModel user) async => user;

  @override
  Future<bool> submitNationalId({
    required String nationalId,
    required String idFrontImage,
    required String idBackImage,
    required String selfieImage,
  }) async =>
      true;

  @override
  Future<void> deleteAccount({String? reason}) async {}

  @override
  Future<void> signOut() async {}
}
