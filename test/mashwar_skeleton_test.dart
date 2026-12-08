import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mashwar/core/widgets/brand_logo.dart';
import 'package:mashwar/core/widgets/mashwar_skeleton.dart';

void main() {
  group('Mashwar Skeleton & Boot Splash Widgets', () {
    testWidgets(
      'MashwarShimmerBox adapts to light/dark brightness and RTL without hanging pumpAndSettle',
      (tester) async {
        for (final brightness in [Brightness.light, Brightness.dark]) {
          for (final dir in [TextDirection.rtl, TextDirection.ltr]) {
            await tester.pumpWidget(
              MaterialApp(
                theme: ThemeData(brightness: brightness),
                home: Directionality(
                  textDirection: dir,
                  child: const Scaffold(
                    body: Column(
                      children: [
                        MashwarShimmerBox(width: 180, height: 18),
                        SizedBox(height: 8),
                        MashwarShimmerBox(height: 44, borderRadius: 16),
                      ],
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(find.byType(MashwarShimmerBox), findsNWidgets(2));
          }
        }
      },
    );

    testWidgets(
      'MashwarCardSkeleton and MashwarListSkeleton render cleanly in light and dark themes',
      (tester) async {
        for (final brightness in [Brightness.light, Brightness.dark]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: const Scaffold(
                body: MashwarListSkeleton(
                  count: 3,
                  lines: 3,
                  showAvatar: true,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(MashwarListSkeleton), findsOneWidget);
          expect(find.byType(MashwarCardSkeleton), findsNWidgets(3));
          expect(find.byType(CircularProgressIndicator), findsNothing);
        }
      },
    );

    testWidgets(
      'MashwarBootSplashView renders #F4F7FB background, BrandLogo, and zero CircularProgressIndicator',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: MashwarBootSplashView(),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('mashwar_boot_splash_view')),
            findsOneWidget);
        expect(find.byType(BrandLogo), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);

        final scaffold = tester.widget<Scaffold>(
          find.byKey(const ValueKey('mashwar_boot_splash_view')),
        );
        expect(scaffold.backgroundColor, const Color(0xFFF4F7FB));
      },
    );
  });
}
