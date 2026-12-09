import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:mashwar/core/localization/app_strings.dart';
import 'package:mashwar/core/theme/app_theme.dart';
import 'package:mashwar/data/models/user_model.dart';
import 'package:mashwar/data/repositories/implementations/provider_repository_impl.dart';
import 'package:mashwar/data/repositories/implementations/worksite_repository_impl.dart';
import 'package:mashwar/screens/home/home_screen.dart';
import 'package:mashwar/screens/main_nav_shell.dart';
import 'package:mashwar/state/admin_provider.dart';
import 'package:mashwar/state/alerts_provider.dart';
import 'package:mashwar/state/auth_provider.dart';
import 'package:mashwar/state/board_provider.dart';
import 'package:mashwar/state/chat_provider.dart';
import 'package:mashwar/state/parcels_provider.dart';
import 'package:mashwar/state/rides_provider.dart';
import 'package:mashwar/state/settings_provider.dart';
import 'package:mashwar/state/worksite_provider.dart';

void main() {
  Widget buildTestHarness({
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
            id: 'redesign_user_01',
            fullName: 'عبدالله الكواري',
            phone: '55112233',
            email: 'abdullah@mashwar.app',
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

  group('MASHWAR Home Screen Redesign & Bottom Nav Upgrade', () {
    testWidgets(
      'Renders Doha skyline hero, dual mode pills, 3 service cards, route card + swap, amber CTA, My Next Trip & Opportunity banner',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final rides = RidesProvider()..setRoute(from: 'الدوحة', to: 'لوسيل');
        await tester.pumpWidget(
          buildTestHarness(child: const HomeScreen(), rides: rides),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 1. Doha skyline hero asset rendered cleanly
        final images = tester.widgetList<Image>(find.byType(Image));
        final assetNames = images
            .map((img) => img.image)
            .whereType<AssetImage>()
            .map((a) => a.assetName)
            .toList();
        expect(assetNames, contains('assets/images/doha_skyline_hero.jpg'));
        expect(assetNames.toSet().length, equals(assetNames.length));

        // 2. Hero headline, subtitle, and dual mode pills
        expect(find.text('وين مشوارك اليوم؟'), findsOneWidget);
        expect(find.text('اطلب خدمة أو استفد من طريقك'), findsOneWidget);
        expect(find.byKey(const ValueKey('home_marketplace_mode_switch')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('home_mode_request')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_mode_provide')), findsOneWidget);
        expect(find.text('أحتاج خدمة'), findsOneWidget);
        expect(find.text('أقدم خدمة'), findsOneWidget);

        // 3. Three service cards
        expect(find.byKey(const ValueKey('home_hero_three_icons_row')),
            findsOneWidget);
        expect(find.text('رحلة مشتركة'), findsOneWidget);
        expect(find.text('إرسال طرد'), findsOneWidget);
        expect(find.text('طلبات وتوريد'), findsOneWidget);

        // 4. Default state: NO service auto-selected -> shows overview (Next Trip, Promo Posters, Platform Overview, Opportunity Banner)
        expect(find.text('اختر خدمتك'), findsOneWidget);
        expect(find.byKey(const ValueKey('home_hero_from_field')), findsNothing);
        expect(find.byKey(const ValueKey('home_hero_action_btn')), findsNothing);
        expect(find.text('رحلتي القادمة'), findsOneWidget);
        expect(
            find.byKey(const ValueKey('home_next_trip_card')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_promo_posters_carousel')),
            findsOneWidget);
        expect(find.byKey(const ValueKey('home_platform_overview_card')),
            findsOneWidget);
        expect(find.text('مشوارك فرصة'), findsOneWidget);
        expect(find.text('استفد من المساحة الفارغة في سيارتك'), findsOneWidget);
        expect(find.byKey(const ValueKey('home_opportunity_banner')),
            findsOneWidget);

        // 5. Selecting Trips service reveals Route card, swap button & Request + Trips amber CTA
        await tester.tap(find.byKey(const ValueKey('home_hero_mode_trips')));
        await tester.pumpAndSettle();
        expect(
            find.byKey(const ValueKey('home_hero_from_field')), findsOneWidget);
        expect(
            find.byKey(const ValueKey('home_hero_to_field')), findsOneWidget);
        expect(
            find.byKey(const ValueKey('home_route_swap_btn')), findsOneWidget);
        expect(
            find.byKey(const ValueKey('home_hero_action_btn')), findsOneWidget);
        expect(find.text('ابحث عن رحلة'), findsOneWidget);

        // Swap reverses origin & destination
        await tester.tap(find.byKey(const ValueKey('home_route_swap_btn')));
        await tester.pumpAndSettle();
        expect(rides.fromCity, 'لوسيل');
        expect(rides.toCity, 'الدوحة');

        // Forbidden strings absent
        expect(find.text('انشر رحلة'), findsNothing);
        expect(find.text('+ انشر رحلة'), findsNothing);

        rides.dispose();
      },
    );

    testWidgets(
      'Switching modes (Request <-> Provide) and service pillars updates section title and CTA labels smoothly',
      (tester) async {
        tester.view.physicalSize = const Size(390, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(buildTestHarness(child: const HomeScreen()));
        await tester.pumpAndSettle();

        // Request mode: tap Trips -> Parcels -> Supply
        expect(find.text('اختر خدمتك'), findsOneWidget);
        expect(find.byKey(const ValueKey('home_hero_action_btn')), findsNothing);

        await tester.tap(find.byKey(const ValueKey('home_hero_mode_trips')));
        await tester.pumpAndSettle();
        expect(find.text('ابحث عن رحلة'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('home_hero_mode_parcels')));
        await tester.pumpAndSettle();
        expect(find.text('أرسل طردك الآن'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('home_hero_mode_supply')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home_hero_action_btn')),
            matching: find.text('إنشاء طلب توريد'),
          ),
          findsOneWidget,
        );

        // Switch to Provide mode -> section header becomes "استفد من رحلتك"
        await tester.tap(find.byKey(const ValueKey('home_mode_provide')));
        await tester.pumpAndSettle();
        expect(find.text('استفد من رحلتك'), findsOneWidget);
        expect(find.byKey(const ValueKey('home_provider_hub')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home_hero_action_btn')),
            matching: find.text('تصفح طلبات التوريد'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('home_hero_mode_parcels')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home_hero_action_btn')),
            matching: find.text('تصفح الطرود المتاحة'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('home_hero_mode_trips')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home_hero_action_btn')),
            matching: find.text('انشر رحلتك'),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Zero layout overflow across 320x568, 375x812, 390x844 & 1280x900 in AR RTL & EN LTR (HomeScreen + MainNavShell)',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final settings = SettingsProvider();
        const viewports = [
          Size(320, 568),
          Size(375, 812),
          Size(390, 844),
          Size(1280, 900),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          // Arabic RTL
          settings.setLocale(const Locale('ar', 'QA'));
          await tester.pumpWidget(
            buildTestHarness(child: const MainNavShell(), settings: settings),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('وين مشوارك اليوم؟'), findsOneWidget);
          expect(find.textContaining('قطر · مباشر'), findsNothing);
          expect(find.textContaining('مارينا لوسيل'), findsNothing);
          expect(find.text('حدد موقعك'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('home_promo_posters_carousel')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('account_messages_inbox_btn')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('home_notifications_bell_btn')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('home_messages_inbox_btn')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('home_profile_avatar_btn')),
            findsNothing,
          );

          if (size.width < 840) {
            final bar = tester
                .widget<BottomNavigationBar>(find.byType(BottomNavigationBar));
            expect(bar.selectedItemColor, const Color(0xFF0D9488));
            expect(bar.items.length, 5);
            expect(
              bar.items.map((i) => i.label).toList(),
              ['الرئيسية', 'استكشف', 'نشاطي', 'الرسائل', 'حسابي'],
            );
          } else {
            final rail =
                tester.widget<NavigationRail>(find.byType(NavigationRail));
            expect(rail.selectedIconTheme?.color, const Color(0xFF0D9488));
            expect(rail.destinations.length, 5);
          }

          // English LTR
          settings.setLocale(const Locale('en', 'US'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Where is your trip today?'), findsOneWidget);
          expect(find.text('Need a Service'), findsOneWidget);
          expect(find.text('Offer a Service'), findsOneWidget);
        }

        settings.dispose();
      },
    );
  });
}
