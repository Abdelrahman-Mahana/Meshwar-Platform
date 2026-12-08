import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mashwar/core/widgets/mashwar_top_notification_host.dart';

void main() {
  tearDown(() {
    MashwarTopNotificationController.instance.reset();
  });

  Widget buildTestApp({
    MashwarTopNotificationController? controller,
    ThemeMode themeMode = ThemeMode.light,
  }) {
    return MaterialApp(
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      themeMode: themeMode,
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: MashwarTopNotificationHost(
            controller: controller,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      home: const Scaffold(
        body: Center(child: Text('Home Content')),
      ),
    );
  }

  testWidgets('banner slides down and displays title, body, and pill', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp());

    final shown = MashwarTopNotificationController.instance.show(
      id: 'msg_1',
      title: 'رسالة جديدة من أحمد',
      body: 'وصلت عند البوابة الرئيسية الآن',
      type: MashwarBannerType.message,
      duration: const Duration(seconds: 4),
    );
    expect(shown, isTrue);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const ValueKey<String>('mashwar_top_notification_card')), findsOneWidget);
    expect(find.text('رسالة جديدة من أحمد'), findsOneWidget);
    expect(find.text('وصلت عند البوابة الرئيسية الآن'), findsOneWidget);
    expect(find.text('الآن'), findsOneWidget);
    expect(find.byIcon(Icons.chat_bubble_rounded), findsOneWidget);

    // Let auto-dismiss finish so no pending timer remains.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('deduplicates notifications by id', (tester) async {
    await tester.pumpWidget(buildTestApp());

    final first = MashwarTopNotificationController.instance.show(
      id: 'notif_dup_1',
      title: 'إشعار أول',
      body: 'تفاصيل الإشعار الأول',
      type: MashwarBannerType.notification,
    );
    expect(first, isTrue);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('إشعار أول'), findsOneWidget);

    // Dismiss first banner, then try showing the exact same ID again.
    MashwarTopNotificationController.instance.dismiss();
    await tester.pumpAndSettle();
    expect(find.text('إشعار أول'), findsNothing);

    final duplicate = MashwarTopNotificationController.instance.show(
      id: 'notif_dup_1',
      title: 'إشعار مكرر',
      body: 'لا يجب أن يظهر',
      type: MashwarBannerType.notification,
    );
    expect(duplicate, isFalse);

    await tester.pumpAndSettle();
    expect(find.text('إشعار مكرر'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('mashwar_top_notification_card')),
      findsNothing,
    );
  });

  testWidgets('tap triggers onTap callback and dismisses cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp());

    var tapped = false;
    MashwarTopNotificationController.instance.show(
      id: 'missed_call_1',
      title: 'مكالمة فائتة',
      body: 'لديك مكالمة فائتة من سارة',
      type: MashwarBannerType.missedCall,
      onTap: () => tapped = true,
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byIcon(Icons.phone_missed_rounded), findsOneWidget);
    expect(find.text('مكالمة فائتة'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('mashwar_top_notification_card')),
    );
    await tester.pumpAndSettle();

    expect(tapped, isTrue);
    expect(MashwarTopNotificationController.instance.isVisible, isFalse);
    expect(find.text('مكالمة فائتة'), findsNothing);
  });

  testWidgets('auto-dismisses cleanly without pending timer leaks', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp(themeMode: ThemeMode.dark));

    MashwarTopNotificationController.instance.show(
      id: 'info_auto_1',
      title: 'تحديث مشوار',
      body: 'تم تأكيد رحلتك بنجاح',
      type: MashwarBannerType.info,
      duration: const Duration(milliseconds: 1200),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('تحديث مشوار'), findsOneWidget);
    expect(find.byIcon(Icons.info_rounded), findsOneWidget);

    // Advance past auto-dismiss duration + exit animation.
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    expect(MashwarTopNotificationController.instance.isVisible, isFalse);
    expect(find.text('تحديث مشوار'), findsNothing);
  });

  testWidgets('swipe up dismisses banner immediately without leaks', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp());

    MashwarTopNotificationController.instance.show(
      id: 'swipe_up_1',
      title: 'إشعار قابل للسحب',
      body: 'اسحب للأعلى للإغلاق',
      type: MashwarBannerType.notification,
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('إشعار قابل للسحب'), findsOneWidget);

    await tester.fling(
      find.byKey(const ValueKey<String>('mashwar_top_notification_card')),
      const Offset(0, -300),
      1000,
    );
    await tester.pumpAndSettle();

    expect(MashwarTopNotificationController.instance.isVisible, isFalse);
    expect(find.text('إشعار قابل للسحب'), findsNothing);
  });
}
