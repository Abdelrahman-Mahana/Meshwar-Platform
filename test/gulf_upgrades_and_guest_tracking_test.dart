import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mashwar/core/config/app_environment.dart';
import 'package:mashwar/core/localization/app_strings.dart';
import 'package:mashwar/core/theme/app_theme.dart';
import 'package:mashwar/core/utils/route_compatibility.dart';
import 'package:mashwar/core/utils/trip_stop_planner.dart';
import 'package:mashwar/data/models/booking_model.dart';
import 'package:mashwar/data/models/parcel_model.dart';
import 'package:mashwar/data/models/ride_model.dart';
import 'package:mashwar/data/models/user_model.dart';
import 'package:mashwar/data/repositories/app_repositories.dart';
import 'package:mashwar/data/repositories/implementations/parcels_repository_impl.dart';
import 'package:mashwar/data/repositories/implementations/rides_repository_impl.dart';
import 'package:mashwar/screens/driver/driver_rides_management_screens.dart';
import 'package:mashwar/screens/driver/publish_ride_screen.dart';
import 'package:mashwar/screens/home/home_screen.dart';
import 'package:mashwar/screens/home/provider_earnings_calculator_sheet.dart';
import 'package:mashwar/screens/parcel/parcel_tracking_screen.dart';
import 'package:mashwar/state/admin_provider.dart';
import 'package:mashwar/state/alerts_provider.dart';
import 'package:mashwar/state/auth_provider.dart';
import 'package:mashwar/state/board_provider.dart';
import 'package:mashwar/state/chat_provider.dart';
import 'package:mashwar/state/parcels_provider.dart';
import 'package:mashwar/state/rides_provider.dart';
import 'package:mashwar/state/settings_provider.dart';
import 'package:mashwar/state/worksite_provider.dart';

class _TestLiveRidesRepo extends RidesRepositoryImpl {
  final List<BookingModel> _seededBookings = [];
  final StreamController<void> _bookingsStreamTick =
      StreamController<void>.broadcast();

  _TestLiveRidesRepo() : super(seedSampleData: false);

  void seedBooking(BookingModel booking) {
    _seededBookings.removeWhere((b) => b.id == booking.id);
    _seededBookings.add(booking);
    if (!_bookingsStreamTick.isClosed) {
      _bookingsStreamTick.add(null);
    }
  }

  @override
  Future<List<BookingModel>> getBookingsForMyRides(String driverId) async {
    final cleanDriver = driverId.trim();
    if (cleanDriver.isEmpty) {
      return List<BookingModel>.unmodifiable(_seededBookings);
    }
    return List<BookingModel>.unmodifiable(
      _seededBookings.where((b) => b.driverId == cleanDriver),
    );
  }

  @override
  Stream<List<BookingModel>> streamBookingsForDriver(String driverId) {
    final cleanDriver = driverId.trim();
    List<BookingModel> snapshot() => List<BookingModel>.unmodifiable(
          _seededBookings.where((b) => b.driverId == cleanDriver),
        );
    return Stream<List<BookingModel>>.multi((subscriber) {
      subscriber.add(snapshot());
      final sub = _bookingsStreamTick.stream.listen((_) {
        if (!subscriber.isClosed) subscriber.add(snapshot());
      });
      subscriber.onCancel = sub.cancel;
    });
  }

  Future<void> dispose() async {
    await _bookingsStreamTick.close();
  }
}

Widget _wrapTestApp(
  Widget child, {
  SettingsProvider? settings,
  AuthProvider? auth,
  RidesProvider? rides,
  ParcelsProvider? parcels,
  BoardProvider? board,
  WorksiteProvider? worksite,
  AdminProvider? admin,
  ChatProvider? chat,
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
      ChangeNotifierProvider<ParcelsProvider>.value(
        value: parcels ?? ParcelsProvider(),
      ),
      ChangeNotifierProvider<BoardProvider>.value(
        value: board ?? BoardProvider(),
      ),
      ChangeNotifierProvider<AlertsProvider>(
        create: (_) => AlertsProvider(),
      ),
      ChangeNotifierProvider<AdminProvider>.value(
        value: admin ?? AdminProvider(),
      ),
      ChangeNotifierProvider<WorksiteProvider>.value(
        value: worksite ?? WorksiteProvider(),
      ),
      ChangeNotifierProvider<ChatProvider>.value(
        value: chat ?? ChatProvider(),
      ),
    ],
    child: Consumer<SettingsProvider>(
      builder: (context, s, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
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

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppEnvironment.setFirebaseRuntimeActive(false);
    AppRepositories.instance.useLocalMocks(allowDevMocks: true);
  });

  tearDown(() {
    AppEnvironment.setFirebaseRuntimeActive(false);
    AppRepositories.instance.useLocalMocks(allowDevMocks: true);
  });

  group('1. Gulf Palette & Route Compatibility Engine', () {
    test('AppTheme and GulfPalette expose official Qatar executive tokens', () {
      expect(GulfPalette.navy, const Color(0xFF092B43));
      expect(GulfPalette.teal, const Color(0xFF0F766E));
      expect(GulfPalette.amber, const Color(0xFFF5A524));
      expect(GulfPalette.pearl, const Color(0xFFF5F8F8));
      expect(GulfPalette.slate, const Color(0xFF64748B));
      expect(GulfPalette.success, const Color(0xFF15803D));
      expect(GulfPalette.safetyRed, const Color(0xFFDC2626));

      expect(AppTheme.gulfNavy, GulfPalette.navy);
      expect(AppTheme.gulfTeal, GulfPalette.teal);
      expect(AppTheme.gulfAmber, GulfPalette.amber);
      expect(AppTheme.gulfPearl, GulfPalette.pearl);
      expect(AppTheme.gulfSlate, GulfPalette.slate);
      expect(AppTheme.gulfSuccess, GulfPalette.success);
      expect(AppTheme.gulfSafetyRed, GulfPalette.safetyRed);
      expect(AppTheme.gulfCardRadius, 16.0);
      expect(AppTheme.gulfSurfaceRadius, 14.0);
    });

    test(
      'RouteCompatibility.evaluate handles Doha -> Al Khor / Doha -> Lusail detour, capacity, and 11%/18% fees',
      () {
        // Direct match Doha -> Al Khor
        final direct = RouteCompatibility.evaluate(
          driverFrom: 'الدوحة',
          driverTo: 'الخور',
          requestFrom: 'Doha',
          requestTo: 'Al Khor',
          payoutQar: 100,
          kind: RouteOpportunityKind.parcel,
          acceptsParcels: true,
        );
        expect(direct.isOnRoute, isTrue);
        expect(direct.extraMinutes, 0);
        expect(direct.fitsCapacity, isTrue);
        expect(direct.platformFeeRate, 0.18);
        expect(direct.platformFeeQar, 18.0);
        expect(direct.netPayoutQar, 82.0);

        // Doha -> Lusail along Doha -> Al Khor corridor
        final lusailParcel = RouteCompatibility.evaluate(
          driverFrom: 'Doha',
          driverTo: 'Al Khor',
          requestFrom: 'Doha',
          requestTo: 'Lusail',
          payoutQar: 50,
          kind: RouteOpportunityKind.parcel,
          acceptsParcels: true,
          maxDetourMinutes: 18,
        );
        expect(lusailParcel.isOnRoute, isTrue);
        expect(lusailParcel.extraMinutes, inInclusiveRange(0, 5));
        expect(lusailParcel.fitsCapacity, isTrue);
        expect(lusailParcel.platformFeeQar, 9.0); // 18% of 50
        expect(lusailParcel.netPayoutQar, 41.0);

        // Parcel capacity rejected when driver does not accept parcels
        final noParcelCapacity = RouteCompatibility.evaluate(
          driverFrom: 'Doha',
          driverTo: 'Al Khor',
          requestFrom: 'Doha',
          requestTo: 'Lusail',
          payoutQar: 50,
          kind: RouteOpportunityKind.parcel,
          acceptsParcels: false,
        );
        expect(noParcelCapacity.fitsCapacity, isFalse);
        expect(noParcelCapacity.capacityLabel(false), 'Exceeds capacity');

        // Shared ride applies 11% fee and checks remaining seat capacity
        final rideFits = RouteCompatibility.evaluate(
          driverFrom: 'الدوحة',
          driverTo: 'الخور',
          requestFrom: 'الدوحة',
          requestTo: 'لوسيل',
          payoutQar: 100,
          kind: RouteOpportunityKind.sharedRide,
          availableSeats: 2,
          requiredSeats: 2,
        );
        expect(rideFits.isOnRoute, isTrue);
        expect(rideFits.fitsCapacity, isTrue);
        expect(rideFits.platformFeeRate, 0.11);
        expect(rideFits.platformFeeQar, 11.0);
        expect(rideFits.netPayoutQar, 89.0);

        final rideOverCapacity = RouteCompatibility.evaluate(
          driverFrom: 'الدوحة',
          driverTo: 'الخور',
          requestFrom: 'الدوحة',
          requestTo: 'لوسيل',
          payoutQar: 100,
          kind: RouteOpportunityKind.sharedRide,
          availableSeats: 1,
          requiredSeats: 2,
        );
        expect(rideOverCapacity.fitsCapacity, isFalse);

        // Large off-corridor detour (Al Wakrah -> Dukhan vs Doha -> Al Khor)
        final offRoute = RouteCompatibility.evaluate(
          driverFrom: 'Doha',
          driverTo: 'Al Khor',
          requestFrom: 'Al Wakrah',
          requestTo: 'Dukhan',
          payoutQar: 80,
          kind: RouteOpportunityKind.parcel,
          maxDetourMinutes: 15,
        );
        expect(offRoute.isOnRoute, isFalse);
        expect(offRoute.extraMinutes, greaterThan(15));
      },
    );

    test(
      'RouteCompatibility.estimateTripEarnings computes exact 11% ride & 18% fulfillment net QAR',
      () {
        final defaults = RouteCompatibility.estimateTripEarnings(
          passengers: 2,
          parcels: 1,
          supplyOrders: 1,
        );
        expect(defaults.rideGrossQar, 54.0); // 2 * 27
        expect(defaults.fulfillmentGrossQar, 86.0); // 35 + 51
        expect(defaults.grossRevenueQar, 140.0);
        expect(defaults.ridePlatformFeeQar, 5.94); // 11% of 54
        expect(defaults.fulfillmentPlatformFeeQar, 15.48); // 18% of 86
        expect(defaults.platformFeesQar, 21.42);
        expect(defaults.extraExpensesQar, 10.0);
        expect(defaults.netEarningsQar, 108.58);

        final custom = RouteCompatibility.estimateTripEarnings(
          passengers: 3,
          parcels: 2,
          supplyOrders: 1,
          passengerPrice: 40,
          parcelPrice: 30,
          supplyPrice: 60,
          extraExpenses: 15,
        );
        expect(custom.rideGrossQar, 120.0);
        expect(custom.fulfillmentGrossQar, 120.0);
        expect(custom.grossRevenueQar, 240.0);
        expect(custom.ridePlatformFeeQar, 13.2);
        expect(custom.fulfillmentPlatformFeeQar, 21.6);
        expect(custom.platformFeesQar, 34.8);
        expect(custom.netEarningsQar, 190.2);
      },
    );
  });

  group('2. Home Two-Sided Marketplace Switch & Executive Provider Hub', () {
    testWidgets(
      'Default Request Mode switches to Provide Mode with Zero-Auto-Verify gate, live opportunities, and live Earnings Calculator steppers',
      (tester) async {
        tester.view.physicalSize = const Size(430, 920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        const unverifiedUser = UserModel(
          id: 'drv_unverified_gulf',
          fullName: 'سالم المري',
          phone: '55112233',
          gender: UserGender.male,
          isVerified: false,
          idVerificationStatus: IdVerificationStatus.unverified,
        );
        final auth = AuthProvider.forTesting(user: unverifiedUser);
        final rides = RidesProvider(initialUserId: unverifiedUser.id);
        final parcels = ParcelsProvider(initialUserId: unverifiedUser.id);
        final worksite = WorksiteProvider(
          initialUserId: unverifiedUser.id,
          initialUserName: unverifiedUser.fullName,
        );
        final board = BoardProvider();
        final admin = AdminProvider();
        final chat = ChatProvider();

        final seededOppParcel = parcels.sendParcel(
          senderId: 'other_sender_gulf',
          senderName: 'ناصر الكواري',
          fromCity: 'الدوحة',
          toCity: 'الخور',
          description: 'طرد وثائق سريع للخور',
          fee: 120,
          receiverName: 'علي المري',
          receiverPhone: '55112233',
        );

        await tester.pumpWidget(
          _wrapTestApp(
            const HomeScreen(),
            auth: auth,
            rides: rides,
            parcels: parcels,
            worksite: worksite,
            board: board,
            admin: admin,
            chat: chat,
            locale: const Locale('en', 'QA'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();

        expect(
          Theme.of(tester.element(find.byType(HomeScreen)))
              .scaffoldBackgroundColor,
          AppTheme.gulfPearl,
        );

        // Default is Request Mode
        expect(find.byKey(const ValueKey('home_mode_request')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_mode_provide')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_provider_hub')), findsNothing);

        // Switch to Provide Mode
        await tester.tap(find.byKey(const ValueKey('home_mode_provide')));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('home_provider_hub')), findsOneWidget);
        // Zero-Auto-Verify gate banner is shown for unverified user
        expect(
          find.byKey(const ValueKey('home_provider_verification_banner')),
          findsOneWidget,
        );
        expect(find.text('Account awaiting verification'), findsOneWidget);

        // Live matching opportunities section renders seeded open requests
        expect(
          find.byKey(const ValueKey('home_provider_opportunities_section')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('provider_opp_parcel_${seededOppParcel.id}')),
          findsOneWidget,
        );

        // Interactive DriverEarningsCalculatorCard updates gross & net QAR live
        final calcFinder = find.byType(DriverEarningsCalculatorCard);
        expect(calcFinder, findsOneWidget);
        await tester.ensureVisible(calcFinder);
        await tester.pumpAndSettle();

        // Initial defaults: 2 passengers (27), 1 parcel (35), 1 supply (51), 10 expenses => gross 140, net 108.58
        expect(find.text('140 QAR'), findsOneWidget);
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('calc_net_earnings_value')))
              .data,
          '108.58 QAR',
        );

        // Increment passengers -> 3 passengers => gross 167, net 132.61
        final paxPlus = find.byKey(const ValueKey('calc_passengers_plus'));
        await tester.ensureVisible(paxPlus);
        await tester.pumpAndSettle();
        await tester.tap(paxPlus);
        await tester.pumpAndSettle();

        expect(find.text('167 QAR'), findsOneWidget);
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('calc_net_earnings_value')))
              .data,
          '132.61 QAR',
        );

        // Increment parcels -> 2 parcels => gross 202, net 161.31
        final parcelPlus = find.byKey(const ValueKey('calc_parcels_plus'));
        await tester.ensureVisible(parcelPlus);
        await tester.pumpAndSettle();
        await tester.tap(parcelPlus);
        await tester.pumpAndSettle();

        expect(find.text('202 QAR'), findsOneWidget);
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('calc_net_earnings_value')))
              .data,
          '161.31 QAR',
        );

        // Verified user hides KYC gate banner inside Provide Mode
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        final verifiedAuth = AuthProvider.forTesting(
          user: unverifiedUser.copyWith(
            isVerified: true,
            idVerificationStatus: IdVerificationStatus.verified,
          ),
        );
        await tester.pumpWidget(
          _wrapTestApp(
            const HomeScreen(),
            auth: verifiedAuth,
            rides: rides,
            parcels: parcels,
            worksite: worksite,
            board: board,
            admin: admin,
            chat: chat,
            locale: const Locale('en', 'QA'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('home_mode_provide')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('home_provider_hub')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('home_provider_verification_banner')),
          findsNothing,
        );
      },
    );
  });

  group('3. Driver Multi-Stop Planner & Publish Controls', () {
    test(
      'TripStopPlanner.buildCombinedJourneyPlan orders pickups/drop-offs and computes exact 11% + 18% net QAR',
      () {
        const ride = RideModel(
          id: 'ride_plan_01',
          driverId: 'drv_01',
          driverName: 'خالد الهاجري',
          driverCar: 'لاندكروزر 2025',
          driverPhone: '55112233',
          fromCity: 'الدوحة',
          toCity: 'الخور',
          pickupPoint: 'مشيرب',
          dropoffPoint: 'بوابة الخور',
          departureTime: '08:00 ص',
          departureDate: 'اليوم',
          remainingSeats: 1,
          totalSeats: 4,
          pricePerSeat: 35,
          acceptsParcels: true,
          parcelPrice: 35,
        );

        final bookings = [
          BookingModel(
            id: 'bk_2',
            rideId: ride.id,
            driverId: 'drv_01',
            passengerId: 'p_2',
            passengerName: 'نورة',
            passengerPhone: '55223344',
            seats: 1,
            totalPrice: 25,
            pickupLocation: 'لوسيل',
            dropoffLocation: 'الخور',
            status: BookingStatus.confirmed,
            otpCode: '1111',
            createdAt: DateTime(2026, 12, 2, 7, 0),
          ),
          BookingModel(
            id: 'bk_1',
            rideId: ride.id,
            driverId: 'drv_01',
            passengerId: 'p_1',
            passengerName: 'راشد',
            passengerPhone: '55334455',
            seats: 2,
            totalPrice: 70,
            pickupLocation: 'الدوحة',
            dropoffLocation: 'الخور',
            status: BookingStatus.active,
            otpCode: '2222',
            createdAt: DateTime(2026, 12, 2, 7, 5),
          ),
        ];

        const parcels = [
          ParcelModel(
            id: 'pcl_1',
            senderId: 'snd_1',
            driverId: 'drv_01',
            driverName: 'خالد الهاجري',
            route: 'الدوحة ← لوسيل',
            fromCity: 'الدوحة',
            toCity: 'لوسيل',
            description: 'ملف مناقصة',
            size: ParcelSize.small,
            weightKg: 2.0,
            estimatedValue: 200,
            receiverName: 'سارة',
            receiverPhone: '55445566',
            fee: 35,
            pickupOtp: '4821',
            status: ParcelStatusStep.accepted,
          ),
        ];

        final plan = TripStopPlanner.buildCombinedJourneyPlan(
          ride: ride,
          acceptedBookings: bookings,
          acceptedParcels: parcels,
          isAr: false,
        );

        expect(plan.hasAcceptedItems, isTrue);
        expect(plan.acceptedPassengersSeats, 3);
        expect(plan.totalSeats, 4);
        expect(plan.acceptedParcelsCount, 1);
        expect(plan.totalExtraMinutes, greaterThanOrEqualTo(6));
        // 2 terminal stops + 3 pickups + 3 drop-offs = 8 ordered stops
        expect(plan.stops.length, 8);
        expect(plan.stops.first.isTerminal, isTrue);
        expect(plan.stops.first.city, 'الدوحة');
        expect(plan.stops.last.isTerminal, isTrue);
        expect(plan.stops.last.city, 'الخور');

        final intermediateStops =
            plan.stops.sublist(1, plan.stops.length - 1);
        final pickups = intermediateStops.take(3).toList();
        final dropoffs = intermediateStops.skip(3).toList();
        expect(pickups.every((s) => s.isPickup), isTrue);
        expect(dropoffs.every((s) => !s.isPickup), isTrue);
        // Doha pickups ordered before Lusail pickup
        expect(pickups.last.city, 'لوسيل');
        // Lusail parcel drop-off ordered before Al Khor passenger drop-offs
        expect(dropoffs.first.city, 'لوسيل');
        expect(dropoffs.first.isParcel, isTrue);

        // Gross = (25 + 70) seats + 35 parcel = 130.0 QAR
        // Fee = 95 * 0.11 (10.45) + 35 * 0.18 (6.30) = 16.75 QAR
        // Net = 130.0 - 16.75 = 113.25 QAR
        expect(plan.grossEarningsQar, 130.0);
        expect(plan.platformFeeQar, 16.75);
        expect(plan.netEarningsQar, 113.25);
      },
    );

    testWidgets(
      'PublishRideScreen renders cargo capacity chips when acceptsParcels is ON, detour tolerance chips, and publish_combined_earnings_preview',
      (tester) async {
        tester.view.physicalSize = const Size(430, 920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapTestApp(
            const PublishRideScreen(),
            locale: const Locale('en', 'QA'),
          ),
        );
        await tester.pumpAndSettle();

        // Advance Step 1 -> Step 2
        await tester.tap(find.byKey(const ValueKey('publish_trip_next_1')));
        await tester.pumpAndSettle();

        // Cargo capacity chips render while acceptsParcels switch is ON
        expect(
          find.byKey(const ValueKey('publish_accepts_parcels_switch')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('publish_cargo_weight_15')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('publish_cargo_weight_30')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('publish_cargo_weight_40')),
          findsOneWidget,
        );

        // Toggle acceptsParcels OFF -> cargo chips hide
        final parcelSwitch =
            find.byKey(const ValueKey('publish_accepts_parcels_switch'));
        await tester.ensureVisible(parcelSwitch);
        await tester.pumpAndSettle();
        await tester.tap(parcelSwitch);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('publish_cargo_weight_30')),
          findsNothing,
        );

        // Toggle acceptsParcels back ON -> cargo chips reappear
        await tester.tap(parcelSwitch);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('publish_cargo_weight_30')),
          findsOneWidget,
        );

        // Advance Step 2 -> Step 3
        await tester.tap(find.byKey(const ValueKey('publish_trip_next_2')));
        await tester.pumpAndSettle();

        // Detour tolerance chips render
        for (final mins in [5, 10, 15, 20]) {
          expect(
            find.byKey(ValueKey('publish_detour_tolerance_$mins')),
            findsOneWidget,
          );
        }

        // Combined earnings preview renders with default 3 * 35 + 25 = 130 gross,
        // fee = 11.55 + 4.50 = 16.05 (16.1 formatted), net = 113.95 (114.0 formatted)
        final previewFinder =
            find.byKey(const ValueKey('publish_combined_earnings_preview'));
        await tester.ensureVisible(previewFinder);
        await tester.pumpAndSettle();
        expect(previewFinder, findsOneWidget);
        expect(find.text('130 QAR'), findsOneWidget);
        expect(find.text('114.0 QAR'), findsOneWidget);
      },
    );

    testWidgets(
      'DriverRequestsScreen renders driver_combined_stop_planner for accepted items and route-compatibility chips on incoming parcels',
      (tester) async {
        tester.view.physicalSize = const Size(430, 920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        AppEnvironment.setFirebaseRuntimeActive(true);
        final ridesRepo = _TestLiveRidesRepo();
        final parcelsRepo = ParcelsRepositoryImpl(seedSampleData: false);
        AppRepositories.instance.configure(
          ridesRepo: ridesRepo,
          parcelsRepo: parcelsRepo,
        );

        const driverUser = UserModel(
          id: 'drv_planner_01',
          fullName: 'حمد الكواري',
          phone: '55112233',
          gender: UserGender.male,
          isVerified: true,
          idVerificationStatus: IdVerificationStatus.verified,
        );

        final auth = AuthProvider.forTesting(user: driverUser);
        final rides = RidesProvider(initialUserId: driverUser.id);
        rides.syncAuthSession(uid: driverUser.id);
        final parcels = ParcelsProvider(initialUserId: driverUser.id);
        parcels.syncAuthSession(uid: driverUser.id);
        final settings = SettingsProvider()..setLocale(const Locale('en', 'QA'));

        late final RideModel published;
        await tester.runAsync(() async {
          published = await rides.publishRideAsync(
            driverId: driverUser.id,
            driverName: driverUser.fullName,
            driverCar: 'لاندكروزر 2025',
            driverPhone: driverUser.phone,
            fromCity: 'الدوحة',
            toCity: 'الخور',
            departureTime: '08:00 ص',
            departureDate: 'اليوم',
            availableSeats: 4,
            pricePerSeat: 35,
            acceptsParcels: true,
            parcelPrice: 25,
            maxParcelSize: 'medium',
            notes: 'Max Detour: +15 min · Cargo Capacity: 30 kg',
          );

          // Seed 1 confirmed passenger booking
          ridesRepo.seedBooking(
            BookingModel(
              id: 'bk_confirmed_01',
              rideId: published.id,
              driverId: driverUser.id,
              passengerId: 'pax_01',
              passengerName: 'راشد المري',
              passengerPhone: '55221100',
              seats: 1,
              totalPrice: 35,
              pickupLocation: 'الدوحة',
              dropoffLocation: 'الخور',
              status: BookingStatus.confirmed,
              otpCode: '4821',
              createdAt: DateTime.now().toUtc(),
            ),
          );
          await rides.loadDriverBookings(driverId: driverUser.id);

          // Seed 1 accepted parcel + 1 incoming open parcel on the Doha -> Lusail corridor
          await parcelsRepo.createParcel(
            const ParcelModel(
              id: 'pcl_accepted_01',
              senderId: 'snd_01',
              senderName: 'طلال المناعي',
              driverId: 'drv_planner_01',
              driverName: 'حمد الكواري',
              route: 'الدوحة ← لوسيل',
              fromCity: 'الدوحة',
              toCity: 'لوسيل',
              description: 'وثائق شركة',
              size: ParcelSize.small,
              weightKg: 2.0,
              estimatedValue: 300,
              receiverName: 'سارة',
              receiverPhone: '55443322',
              fee: 25,
              pickupOtp: '1122',
              status: ParcelStatusStep.accepted,
            ),
          );
          await parcelsRepo.createParcel(
            const ParcelModel(
              id: 'pcl_incoming_02',
              senderId: 'snd_02',
              senderName: 'مريم الكبيسي',
              route: 'الدوحة ← لوسيل',
              fromCity: 'الدوحة',
              toCity: 'لوسيل',
              description: 'طرد مستلزمات',
              size: ParcelSize.small,
              weightKg: 3.0,
              estimatedValue: 180,
              receiverName: 'ناصر',
              receiverPhone: '55887766',
              fee: 30,
              pickupOtp: '3344',
              status: ParcelStatusStep.requested,
            ),
          );
          await parcels.loadParcels();
        });

        await tester.pumpWidget(
          _wrapTestApp(
            DriverRequestsScreen(ride: published),
            settings: settings,
            auth: auth,
            rides: rides,
            parcels: parcels,
          ),
        );
        await tester.pumpAndSettle();

        // Combined multi-stop planner card renders on Bookings tab
        expect(
          find.byKey(const ValueKey('driver_combined_stop_planner')),
          findsOneWidget,
        );
        expect(find.textContaining('1/4 seats · 1 parcels'), findsOneWidget);
        expect(find.text('60 QAR'), findsOneWidget); // 35 + 25 gross

        // Switch to Parcels tab -> planner + incoming parcel route-compatibility chips render
        await tester.tap(find.textContaining('Parcels ('));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('driver_combined_stop_planner')),
          findsOneWidget,
        );
        expect(find.text('On your route'), findsAtLeastNWidgets(1));
        expect(find.textContaining('extra min'), findsAtLeastNWidgets(1));
        expect(find.text('Fits capacity'), findsAtLeastNWidgets(1));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        parcels.dispose();
        rides.dispose();
        auth.dispose();
        settings.dispose();
        await ridesRepo.dispose();
      },
    );
  });

  group('4. Guest Parcel Recipient Tracking & Share Link Security', () {
    test(
      'ParcelModel.generateTrackingToken produces 24-char alphanumeric tokens (>=16 && <=64)',
      () {
        final tokens = <String>{};
        for (var i = 0; i < 20; i++) {
          final token = ParcelModel.generateTrackingToken();
          expect(token.length, 24);
          expect(token.length, inInclusiveRange(16, 64));
          expect(RegExp(r'^[A-Za-z0-9]{24}$').hasMatch(token), isTrue);
          tokens.add(token);
        }
        expect(tokens.length, 20);
      },
    );

    test(
      'ParcelsProvider.ensureParcelTrackingToken backfills token on legacy parcel and persists sanitized public tracking doc',
      () async {
        final repo = ParcelsRepositoryImpl(seedSampleData: true);
        AppRepositories.instance.configure(parcelsRepo: repo);
        final provider = ParcelsProvider(initialUserId: 'user_01');
        await provider.loadParcels();

        final legacyBefore =
            provider.parcels.firstWhere((p) => p.id == 'parcel_991');
        expect(legacyBefore.trackingToken, isNull);

        final token = await provider.ensureParcelTrackingToken('parcel_991');
        expect(token.length, 24);
        expect(RegExp(r'^[A-Za-z0-9]{16,64}$').hasMatch(token), isTrue);

        // Updated in provider state
        final updatedLocal =
            provider.parcels.firstWhere((p) => p.id == 'parcel_991');
        expect(updatedLocal.trackingToken, token);

        // Persisted in repository
        final persisted = await repo.getParcelDetails('parcel_991');
        expect(persisted?.trackingToken, token);

        // Sanitized public doc excludes PII / OTPs
        final publicDoc = repo.publicTrackingDocs[token];
        expect(publicDoc, isNotNull);
        expect(publicDoc!['parcelId'], 'parcel_991');
        expect(publicDoc['trackingToken'], token);
        expect(publicDoc.containsKey('senderPhone'), isFalse);
        expect(publicDoc.containsKey('receiverPhone'), isFalse);
        expect(publicDoc.containsKey('pickupOtp'), isFalse);
        expect(publicDoc.containsKey('deliveryOtp'), isFalse);

        // Idempotent on repeat calls
        final secondCall =
            await provider.ensureParcelTrackingToken('parcel_991');
        expect(secondCall, token);
      },
    );

    testWidgets(
      'ParcelTrackingScreen renders share_recipient_tracking_link for active Sender, and hides it for cancelled, expired, and Carrier views',
      (tester) async {
        tester.view.physicalSize = const Size(430, 920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        const senderUser = UserModel(
          id: 'sender_guest_01',
          fullName: 'عبدالرحمن المهنا',
          phone: '55123456',
          gender: UserGender.male,
          isVerified: true,
          idVerificationStatus: IdVerificationStatus.verified,
        );
        const carrierUser = UserModel(
          id: 'carrier_guest_01',
          fullName: 'حمد الكواري',
          phone: '55998877',
          gender: UserGender.male,
          isVerified: true,
          idVerificationStatus: IdVerificationStatus.verified,
        );

        const activeParcel = ParcelModel(
          id: 'parcel_share_active',
          senderId: 'sender_guest_01',
          senderName: 'عبدالرحمن المهنا',
          senderPhone: '55123456',
          driverId: 'carrier_guest_01',
          driverName: 'حمد الكواري',
          route: 'الدوحة ← الخور',
          fromCity: 'الدوحة',
          toCity: 'الخور',
          description: 'مستندات عاجلة',
          size: ParcelSize.small,
          weightKg: 1.5,
          estimatedValue: 250,
          receiverName: 'سارة المالك',
          receiverPhone: '55112233',
          fee: 25,
          pickupOtp: '4821',
          deliveryOtp: '7394',
          status: ParcelStatusStep.accepted,
          trackingToken: 'AbCdEf123456GhIjKl789012',
        );

        // Capture Clipboard.setData calls cleanly in test environment
        String? copiedClipboardText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>?;
            copiedClipboardText = args?['text']?.toString();
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final parcelsRepo = ParcelsRepositoryImpl(seedSampleData: false);
        AppRepositories.instance.configure(parcelsRepo: parcelsRepo);
        final parcelsProvider = ParcelsProvider(initialUserId: senderUser.id);
        await tester.runAsync(() async {
          await parcelsRepo.createParcel(activeParcel);
          await parcelsProvider.loadParcels();
        });

        // 1. Active Sender sees share_recipient_tracking_link and can open share sheet
        await tester.pumpWidget(
          _wrapTestApp(
            const ParcelTrackingScreen(parcel: activeParcel),
            auth: AuthProvider.forTesting(user: senderUser),
            parcels: parcelsProvider,
            locale: const Locale('en', 'QA'),
          ),
        );
        await tester.pumpAndSettle();

        final shareBtnFinder =
            find.byKey(const ValueKey('share_recipient_tracking_link'));
        expect(shareBtnFinder, findsOneWidget);
        await tester.ensureVisible(shareBtnFinder);
        await tester.pumpAndSettle();
        await tester.tap(shareBtnFinder);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('copy_recipient_tracking_link_btn')),
          findsOneWidget,
        );
        final urlWidget = tester.widget<SelectableText>(
          find.byType(SelectableText),
        );
        expect(
          urlWidget.data,
          contains('/track/?t=AbCdEf123456GhIjKl789012'),
        );
        expect(
          copiedClipboardText,
          contains('/track/?t=AbCdEf123456GhIjKl789012'),
        );

        // Close sheet
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();

        // 2. Cancelled parcel hides share_recipient_tracking_link
        final cancelledParcel = activeParcel.copyWith(isCancelled: true);
        await tester.pumpWidget(
          _wrapTestApp(
            ParcelTrackingScreen(parcel: cancelledParcel),
            auth: AuthProvider.forTesting(user: senderUser),
            locale: const Locale('en', 'QA'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('share_recipient_tracking_link')),
          findsNothing,
        );

        // 3. Expired parcel hides share_recipient_tracking_link
        final expiredParcel = ParcelModel(
          id: 'parcel_share_expired',
          senderId: 'sender_guest_01',
          senderName: 'عبدالرحمن المهنا',
          route: 'الدوحة ← الخور',
          fromCity: 'الدوحة',
          toCity: 'الخور',
          description: 'طرد منتهي',
          size: ParcelSize.small,
          weightKg: 1.0,
          estimatedValue: 100,
          receiverName: 'سارة المالك',
          receiverPhone: '55112233',
          fee: 20,
          pickupOtp: '4821',
          status: ParcelStatusStep.requested,
          expiresAt: DateTime.now().subtract(const Duration(hours: 2)),
        );
        await tester.pumpWidget(
          _wrapTestApp(
            ParcelTrackingScreen(parcel: expiredParcel),
            auth: AuthProvider.forTesting(user: senderUser),
            locale: const Locale('en', 'QA'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('share_recipient_tracking_link')),
          findsNothing,
        );

        // 4. Carrier view hides share_recipient_tracking_link
        await tester.pumpWidget(
          _wrapTestApp(
            const ParcelTrackingScreen(parcel: activeParcel),
            auth: AuthProvider.forTesting(user: carrierUser),
            locale: const Locale('en', 'QA'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('share_recipient_tracking_link')),
          findsNothing,
        );
      },
    );
  });
}
