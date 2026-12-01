import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mashwar/core/localization/app_strings.dart';
import 'package:mashwar/core/theme/app_theme.dart';
import 'package:mashwar/core/widgets/mashwar_badge.dart';
import 'package:mashwar/data/models/admin_platform_models.dart';
import 'package:mashwar/data/models/board_ad_model.dart';
import 'package:mashwar/data/models/ride_model.dart';
import 'package:mashwar/data/models/user_model.dart';
import 'package:mashwar/screens/admin/admin_shell.dart';
import 'package:mashwar/screens/chat/chat_screen.dart';
import 'package:mashwar/screens/ride_details/ride_details_screen.dart';
import 'package:mashwar/screens/system/system_screens.dart';
import 'package:mashwar/screens/trip/rate_trip_screen.dart';
import 'package:mashwar/screens/vehicle/vehicle_registration_screen.dart';
import 'package:mashwar/state/admin_provider.dart';
import 'package:mashwar/state/auth_provider.dart';
import 'package:mashwar/state/rides_provider.dart';
import 'package:mashwar/state/settings_provider.dart';

Widget _wrapConsumerScreen(
  Widget child, {
  SettingsProvider? settings,
  AuthProvider? auth,
  RidesProvider? rides,
  Locale locale = const Locale('ar', 'QA'),
}) {
  final settingsProvider = settings ?? (SettingsProvider()..setLocale(locale));
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth ?? AuthProvider.forTesting(),
      ),
      ChangeNotifierProvider<RidesProvider>.value(
        value: rides ?? RidesProvider(),
      ),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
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
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Zero-Auto-Verify Gate Regression', () {
    test('UserModel, RideModel, and BoardAdModel all default isVerified to false', () {
      const userDefault = UserModel(
        id: 'u_default',
        fullName: 'مستخدم جديد',
        phone: '55112233',
        gender: UserGender.male,
      );
      expect(userDefault.isVerified, isFalse);
      expect(userDefault.idVerificationStatus, IdVerificationStatus.unverified);
      expect(UserModel.empty.isVerified, isFalse);
      expect(UserModel.fromJson({}).isVerified, isFalse);

      const rideDefault = RideModel(
        id: 'r_default',
        driverName: 'سالم الكواري',
        driverCar: 'تويوتا كامري',
        driverPhone: '55112233',
        fromCity: 'الدوحة',
        toCity: 'الخور',
        pickupPoint: 'مشيرب',
        dropoffPoint: 'بوابة الخور',
        departureTime: '08:00 ص',
        departureDate: 'اليوم',
        remainingSeats: 3,
        pricePerSeat: 35,
      );
      expect(rideDefault.isVerified, isFalse);
      expect(RideModel.fromJson({}).isVerified, isFalse);

      const adDefault = BoardAdModel(
        id: 'ad_default',
        type: BoardAdType.rideRequest,
        authorName: 'نورة المري',
        postedAgo: 'الآن',
        fromCity: 'لوسيل',
        toCity: 'الدوحة',
        timeText: 'اليوم 5:00 م',
        description: 'طلب توصيل',
        priceOrBudget: 40,
      );
      expect(adDefault.isVerified, isFalse);
      expect(BoardAdModel.fromJson({}).isVerified, isFalse);
    });

    testWidgets(
      'RideDetailsScreen hides verified badge when isVerified == false and renders it after approval',
      (tester) async {
        const unverifiedRide = RideModel(
          id: 'ride_gate_1',
          driverId: 'drv_1',
          driverName: 'سعد الهاجري',
          driverCar: 'لكزس ES · أبيض',
          driverPhone: '55443322',
          fromCity: 'الدوحة',
          toCity: 'الوكرة',
          pickupPoint: 'كتارا',
          dropoffPoint: 'سوق الوكرة',
          departureTime: '09:00 ص',
          departureDate: 'غداً',
          remainingSeats: 2,
          pricePerSeat: 30,
          isVerified: false,
        );

        await tester.pumpWidget(
          _wrapConsumerScreen(const RideDetailsScreen(ride: unverifiedRide)),
        );
        await tester.pumpAndSettle();

        expect(find.text('مسافر موثق'), findsNothing);
        expect(find.text('غير موثق بعد'), findsOneWidget);
        expect(find.byIcon(Icons.verified_rounded), findsNothing);
        expect(
          find.textContaining('هوية المسافر غير موثقة بعد من الإدارة'),
          findsOneWidget,
        );

        final verifiedRide = unverifiedRide.copyWith(isVerified: true);
        await tester.pumpWidget(
          _wrapConsumerScreen(RideDetailsScreen(ride: verifiedRide)),
        );
        await tester.pumpAndSettle();

        expect(find.text('مسافر موثق'), findsOneWidget);
        expect(find.text('غير موثق بعد'), findsNothing);
        expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
        expect(
          find.textContaining('هوية المسافر وبيانات المركبة موثقة'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'ChatScreen hides verified badge when isPeerVerified == false and shows it when true',
      (tester) async {
        await tester.pumpWidget(
          _wrapConsumerScreen(
            const ChatScreen(
              chatId: 'kyc_gate_chat_1',
              driverName: 'راشد السليطي',
              driverCar: 'نيسان باترول',
              tripRoute: 'الدوحة ← الخور',
              isPeerVerified: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(MashwarBadge), findsNothing);
        expect(find.text('موثق'), findsNothing);

        await tester.pumpWidget(
          _wrapConsumerScreen(
            const ChatScreen(
              chatId: 'kyc_gate_chat_2',
              driverName: 'راشد السليطي',
              driverCar: 'نيسان باترول',
              tripRoute: 'الدوحة ← الخور',
              isPeerVerified: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(MashwarBadge), findsOneWidget);
        expect(find.text('موثق'), findsOneWidget);
      },
    );

    testWidgets(
      'RateTripScreen hides verified badge when unverified and renders it when verified',
      (tester) async {
        await tester.pumpWidget(
          _wrapConsumerScreen(
            const RateTripScreen(
              rideId: 'rate_unverified_1',
              driverName: 'حمد المهندي',
              route: 'الدوحة ← الخور',
              isVerified: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(MashwarBadge), findsNothing);
        expect(find.text('موثق'), findsNothing);
        expect(find.byIcon(Icons.verified_rounded), findsNothing);

        await tester.pumpWidget(
          _wrapConsumerScreen(
            const RateTripScreen(
              rideId: 'rate_verified_1',
              driverName: 'حمد المهندي',
              route: 'الدوحة ← الخور',
              isVerified: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(MashwarBadge), findsOneWidget);
        expect(find.text('موثق'), findsOneWidget);
        expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
      },
    );

    testWidgets(
      'VehicleRegistrationScreen enforces unverified state until Admin KYC approval',
      (tester) async {
        final unverifiedAuth = AuthProvider.forTesting(
          user: const UserModel(
            id: 'usr_veh_1',
            fullName: 'خالد الكواري',
            phone: '55001122',
            gender: UserGender.male,
            isVerified: false,
            idVerificationStatus: IdVerificationStatus.unverified,
          ),
        );

        await tester.pumpWidget(
          _wrapConsumerScreen(
            const VehicleRegistrationScreen(),
            auth: unverifiedAuth,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('مركبة غير موثقة بعد'), findsOneWidget);
        expect(find.text('غير موثقة'), findsOneWidget);
        expect(find.text('معتمدة'), findsNothing);
        expect(find.byIcon(Icons.verified_rounded), findsNothing);

        final verifiedAuth = AuthProvider.forTesting(
          user: const UserModel(
            id: 'usr_veh_1',
            fullName: 'خالد الكواري',
            phone: '55001122',
            gender: UserGender.male,
            isVerified: true,
            idVerificationStatus: IdVerificationStatus.verified,
          ),
        );

        await tester.pumpWidget(
          _wrapConsumerScreen(
            const VehicleRegistrationScreen(),
            auth: verifiedAuth,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('مركبة معتمدة للرحلات'), findsOneWidget);
        expect(find.text('معتمدة'), findsWidgets);
        expect(find.text('غير موثقة'), findsNothing);
        expect(find.byIcon(Icons.verified_rounded), findsWidgets);
      },
    );
  });

  group('Admin -> App Real-Time Controls Regression', () {
    test('AdminProvider verifyUser and revokeUserVerification toggle status and log audits', () async {
      final admin = AdminProvider.forTesting();
      final target = admin.users.firstWhere((u) => u.id == 'user_3');
      expect(target.qidStatus, isNot('QID موثق'));

      final initialAuditCount = admin.auditLogs.length;
      final verifyOk = await admin.verifyUser(
        'user_3',
        reason: 'QID front/back and selfie verified',
      );
      expect(verifyOk, isTrue);
      expect(target.qidStatus, 'QID موثق');
      expect(target.role, 'راكب وسائق');
      expect(admin.auditLogs.length, initialAuditCount + 1);
      expect(admin.auditLogs.first.action, 'توثيق مستخدم إدارياً');
      expect(admin.auditLogs.first.beforeAfter, contains('QID موثق'));

      final revokeOk = await admin.revokeUserVerification(
        'user_3',
        reason: 'ID document expired',
      );
      expect(revokeOk, isTrue);
      expect(target.qidStatus, 'غير موثق');
      expect(target.role, 'راكب');
      expect(admin.auditLogs.length, initialAuditCount + 2);
      expect(admin.auditLogs.first.action, 'إلغاء توثيق مستخدم');
      expect(admin.auditLogs.first.beforeAfter, contains('غير موثق'));
      expect(admin.auditLogs.first.beforeAfter, contains('ID document expired'));
    });

    test('AdminProvider suspendUser vs banUser distinguish suspended vs banned and ban resets verification', () {
      final admin = AdminProvider.forTesting();
      final user = admin.users.firstWhere((u) => u.id == 'user_1');
      expect(user.status, 'نشط');
      expect(user.qidStatus, 'QID موثق');

      admin.suspendUser('user_1', 'مراجعة مؤقتة لحين التحقق');
      expect(user.status, 'موقوف');
      expect(user.qidStatus, 'QID موثق');
      expect(admin.auditLogs.first.action, 'إيقاف مستخدم مؤقتاً');
      expect(admin.auditLogs.first.beforeAfter, contains('موقوف'));

      admin.banUser('user_1', 'تكرار مخالفة السلامة');
      expect(user.status, 'محظور');
      expect(user.qidStatus, 'غير موثق');
      expect(user.role, 'راكب');
      expect(admin.auditLogs.first.action, 'حظر مستخدم نهائياً');
      expect(admin.auditLogs.first.beforeAfter, contains('محظور'));
    });

    test('AdminProvider updateInquiryStatus preserves visitor notes read-only and stores adminNotes', () async {
      final admin = AdminProvider.forTesting();
      admin.addInquiryRecord(
        const AdminInvestorInquiry(
          id: 'inq_kyc_reg_1',
          fullName: 'Nasser Al-Kuwari',
          organization: 'Qatar Capital',
          email: 'nasser@qatarcapital.qa',
          phone: '+97455129900',
          inquiryType: 'Series A Data Room',
          notes: 'Original visitor message must stay read-only',
          lang: 'en',
          source: 'landing_page',
          createdAtIso: '2026-12-01T10:00:00Z',
        ),
      );

      await admin.updateInquiryStatus(
        'inq_kyc_reg_1',
        'scheduled',
        adminNotes: 'Call booked with CFO for Sunday 10am',
      );
      final updated =
          admin.inquiries.firstWhere((i) => i.id == 'inq_kyc_reg_1');
      expect(updated.status, 'scheduled');
      expect(updated.notes, 'Original visitor message must stay read-only');
      expect(updated.adminNotes, 'Call booked with CFO for Sunday 10am');
    });

    test('AdminProvider maps ride override جارية -> in_transit and parcel cancel ملغاة/ملغى -> cancelled', () {
      expect(AdminProvider.mapRideUiStatusToFirestore('جارية'), 'in_transit');
      expect(AdminProvider.mapRideUiStatusToFirestore('ملغاة'), 'cancelled');
      expect(
        AdminProvider.mapRideUiStatusToFirestore('مكتملة الحجز'),
        'completed',
      );
      expect(AdminProvider.mapRideUiStatusToFirestore('منشورة'), 'active');

      expect(AdminProvider.mapParcelUiStatusToFirestore('ملغاة'), 'cancelled');
      expect(AdminProvider.mapParcelUiStatusToFirestore('ملغى'), 'cancelled');
      expect(
        AdminProvider.mapParcelUiStatusToFirestore('في الطريق'),
        'inTransit',
      );
      expect(
        AdminProvider.mapParcelUiStatusToFirestore('تم التسليم'),
        'delivered',
      );
      expect(
        AdminProvider.mapParcelUiStatusToFirestore('متنازع عليه'),
        'disputed',
      );

      final admin = AdminProvider.forTesting();
      final ride = admin.rides.first;
      admin.manualUpdateRideStatus(ride.id, 'جارية', 'تحقق ميداني');
      expect(ride.status, 'جارية');
      expect(ride.statusOverrideReason, 'تحقق ميداني');

      final parcel = admin.parcels.first;
      admin.moderateParcelStatus(parcel.id, 'ملغاة', 'إلغاء بطلب المرسل');
      expect(parcel.status, 'ملغاة');
      expect(admin.auditLogs.first.action, 'تعديل حالة طرد إدارياً');
    });

    testWidgets('AccountSuspendedScreen renders suspension reason and Sign Out action cleanly', (tester) async {
      var signedOut = false;
      await tester.pumpWidget(
        _wrapConsumerScreen(
          AccountSuspendedScreen(
            reason: 'مخالفة شروط التحقق والسلامة',
            onSignOut: () => signedOut = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('مخالفة شروط التحقق والسلامة'), findsOneWidget);
      final signOutBtn =
          find.byKey(const ValueKey('system_suspended_signout_btn'));
      expect(signOutBtn, findsOneWidget);

      await tester.ensureVisible(signOutBtn);
      await tester.tap(signOutBtn);
      await tester.pumpAndSettle();
      expect(signedOut, isTrue);
    });

    testWidgets('MaintenanceScreen renders custom messageAr in Arabic and messageEn in English', (tester) async {
      var retried = false;
      await tester.pumpWidget(
        _wrapConsumerScreen(
          MaintenanceScreen(
            messageAr: 'تحديث أمني مجدول لنظام مشوار حتى الساعة 3:00 ص',
            messageEn: 'Scheduled security upgrade until 3:00 AM AST',
            onRetry: () => retried = true,
          ),
          locale: const Locale('ar', 'QA'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('تحديث أمني مجدول لنظام مشوار حتى الساعة 3:00 ص'),
        findsOneWidget,
      );

      await tester.pumpWidget(
        _wrapConsumerScreen(
          MaintenanceScreen(
            messageAr: 'تحديث أمني مجدول لنظام مشوار حتى الساعة 3:00 ص',
            messageEn: 'Scheduled security upgrade until 3:00 AM AST',
            onRetry: () => retried = true,
          ),
          locale: const Locale('en', 'US'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Scheduled security upgrade until 3:00 AM AST'),
        findsOneWidget,
      );
      final retryBtn = find.byKey(const ValueKey('system_maintenance_retry_btn'));
      await tester.ensureVisible(retryBtn);
      await tester.tap(retryBtn);
      await tester.pumpAndSettle();
      expect(retried, isTrue);
    });

    testWidgets('AdminShell renders admin_shell_error_banner when lastError/lastStreamError is non-null and dismisses cleanly', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final admin = AdminProvider.forTesting();
      final settings = SettingsProvider()..setLocale(const Locale('en', 'US'));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
            ChangeNotifierProvider<AdminProvider>.value(value: admin),
          ],
          child: const MaterialApp(
            locale: Locale('en', 'US'),
            home: AdminShell(initialIndex: 0),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('admin_shell_error_banner')),
        findsNothing,
      );

      admin.setErrorsForTesting(
        lastError: 'verifyUser(usr_9): permission-denied',
        lastStreamError: 'platform_config/global: unavailable',
      );
      await tester.pumpAndSettle();

      final banner = find.byKey(const ValueKey('admin_shell_error_banner'));
      expect(banner, findsOneWidget);
      expect(
        find.textContaining('verifyUser(usr_9): permission-denied'),
        findsOneWidget,
      );
      expect(
        find.textContaining('platform_config/global: unavailable'),
        findsOneWidget,
      );

      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();

      expect(admin.lastError, isNull);
      expect(admin.lastStreamError, isNull);
      expect(banner, findsNothing);
    });
  });
}
