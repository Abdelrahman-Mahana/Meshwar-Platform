import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_onboarding_shell.dart';
import '../../state/settings_provider.dart';
import '../main_nav_shell.dart';

const Color _kSaudiCanvasLight = Color(0xFFF4F7FB);
const Color _kSaudiCanvasDark = Color(0xFF0A1626);
const Color _kSaudiSurfaceLight = Color(0xFFFFFFFF);
const Color _kSaudiSurfaceDark = Color(0xFF13263E);
const Color _kSaudiNavy = Color(0xFF0A2240);
const Color _kSaudiGold = Color(0xFFF5A524);
const Color _kSaudiBorder = Color(0xFFDCE4EE);
const Color _kSaudiBorderDark = Color(0xFF233B59);

class NotificationPermissionScreen extends StatelessWidget {
  const NotificationPermissionScreen({super.key});

  void _finishOnboarding(
    BuildContext context, {
    required bool enableNotifications,
  }) {
    final settings = context.read<SettingsProvider?>();
    if (settings != null) {
      settings.setRidesNotifications(enableNotifications);
      settings.setParcelsNotifications(enableNotifications);
      settings.setBoardNotifications(enableNotifications);
      if (!enableNotifications) {
        settings.setMarketingNotifications(false);
      }
    }
    Navigator.of(context).pushAndRemoveUntil(
      MashwarPageRoute(builder: (_) => const MainNavShell()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _kSaudiCanvasDark : _kSaudiCanvasLight;
    final surfaceBg = isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight;
    final borderColor = isDark ? _kSaudiBorderDark : _kSaudiBorder;
    final primaryText = isDark ? Colors.white : _kSaudiNavy;
    final secondaryText =
        isDark ? Colors.white.withValues(alpha: 0.72) : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: canvasBg,
      body: SafeArea(
        child: MashwarOnboardingShell(
          isAr: isAr,
          showcaseBadge:
              isAr ? 'تنبيهات الرحلات والطلبات' : 'Live Trip & Order Alerts',
          showcaseTitle: isAr
              ? 'تابع قبول الحجوزات، الفواتير وأكواد التسليم لحظياً'
              : 'Track booking confirmations, receipts & OTP codes live',
          showcaseSubtitle: isAr
              ? 'إشعارات فورية لردود المسافرين، صور الفواتير الأصلية من المتجر، وأكواد OTP و QR لتأكيد التسليم.'
              : 'Instant alerts for driver replies, store receipts & OTP/QR handover codes.',
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.space24,
                vertical: AppDimens.space16,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - AppDimens.space32)
                      .clamp(0.0, double.infinity),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MashwarOnboardingStepBar(
                          currentStep: 4,
                          totalSteps: 4,
                          isAr: isAr,
                          stepTitle: isAr
                              ? 'اللمسة الأخيرة · التنبيهات'
                              : 'Final Step · Live Alerts',
                        ),
                        const SizedBox(height: 18),
                        MashwarFadeSlideIn(
                          duration: const Duration(milliseconds: 280),
                          child: Column(
                            children: [
                              // Executive Notification Example Preview Container (20px card)
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: surfaceBg,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: borderColor,
                                    width: AppDimens.borderWidth,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Container(
                                      key: const ValueKey(
                                        'notif_permission_example_label',
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _kSaudiGold.withValues(
                                          alpha: isDark ? 0.16 : 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: _kSaudiGold.withValues(
                                            alpha: 0.4,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.visibility_outlined,
                                            size: 15,
                                            color: isDark
                                                ? _kSaudiGold
                                                : _kSaudiNavy,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              isAr
                                                  ? 'معاينة توضيحية · مثال لما سيصلك فور بدء استخدامك للتطبيق'
                                                  : 'Example Preview · Sample alerts once you start using RAFEEQAK',
                                              style: AppTypography.label(
                                                color: isDark
                                                    ? _kSaudiGold
                                                    : _kSaudiNavy,
                                              ).copyWith(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    _buildPreviewNotificationTile(
                                      context: context,
                                      icon: Icons.directions_car_outlined,
                                      iconBg: isDark
                                          ? Colors.white.withValues(alpha: 0.08)
                                          : AppColors.cobaltSurface,
                                      iconColor:
                                          isDark ? Colors.white : _kSaudiNavy,
                                      title: isAr
                                          ? 'تم تأكيد مقعدك على مسار الرياض ← جدة'
                                          : 'Seat confirmed on Riyadh → Jeddah trip',
                                      subtitle: isAr
                                          ? 'بطاقة الصعود ورمز QR جاهزان للعرض'
                                          : 'Boarding pass & QR code ready',
                                      time: isAr ? 'مثال' : 'Sample',
                                    ),
                                    const SizedBox(height: 10),
                                    _buildPreviewNotificationTile(
                                      context: context,
                                      icon: Icons.receipt_long_rounded,
                                      iconBg: _kSaudiGold.withValues(
                                        alpha: isDark ? 0.18 : 0.14,
                                      ),
                                      iconColor: _kSaudiGold,
                                      title: isAr
                                          ? 'تم إرفاق فاتورة الشراء لموقع جدة'
                                          : 'Store purchase receipt attached',
                                      subtitle: isAr
                                          ? 'راجع الفاتورة قبل التحرك للتسليم'
                                          : 'Review receipt before dispatch',
                                      time: isAr ? 'مثال' : 'Sample',
                                    ),
                                    const SizedBox(height: 10),
                                    _buildPreviewNotificationTile(
                                      context: context,
                                      icon: Icons.verified_user_rounded,
                                      iconBg: isDark
                                          ? AppColors.teal
                                              .withValues(alpha: 0.18)
                                          : AppColors.tealSurface,
                                      iconColor: AppColors.teal,
                                      title: isAr
                                          ? 'كود أمان التسليم OTP و QR جاهز'
                                          : 'Handover OTP & QR code ready',
                                      subtitle: isAr
                                          ? 'توثيق فوري عند الالتقاء والاستلام'
                                          : 'Instant verification upon meetup',
                                      time: isAr ? 'مثال' : 'Sample',
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppDimens.space20),
                              Text(
                                isAr
                                    ? 'لا تفوّت أي تحديث'
                                    : "Don't miss any update",
                                textAlign: TextAlign.center,
                                style: AppTypography.largeTitle(
                                  color: primaryText,
                                ).copyWith(
                                  fontSize: 23.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                isAr
                                    ? 'سنبلغك فوراً بقبول حجوزاتك، عروض تنفيذ طلباتك، اعتماد الفواتير، وأكواد التسليم الآمنة بدون رسائل ترويجية مزعجة.'
                                    : 'Receive timely updates for booking confirmations, offers, receipts & secure handover codes — zero promotional spam.',
                                textAlign: TextAlign.center,
                                style: AppTypography.bodySecondary(
                                  color: secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: AppDimens.space24),
                        SizedBox(
                          height: 50,
                          child: ElevatedButton(
                            key:
                                const ValueKey('notif_permission_enable_btn'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  isDark ? _kSaudiGold : _kSaudiNavy,
                              foregroundColor:
                                  isDark ? _kSaudiNavy : Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () => _finishOnboarding(
                              context,
                              enableNotifications: true,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                isAr
                                    ? 'تفعيل التنبيهات'
                                    : 'Enable Notifications',
                                style: AppTypography.button(
                                  color: isDark ? _kSaudiNavy : Colors.white,
                                ).copyWith(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            key: const ValueKey('notif_permission_skip_btn'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: primaryText,
                              backgroundColor: surfaceBg,
                              side: BorderSide(color: borderColor, width: 1.0),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () => _finishOnboarding(
                              context,
                              enableNotifications: false,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                isAr ? 'تخطي الآن' : 'Not now',
                                style: AppTypography.button(color: primaryText)
                                    .copyWith(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewNotificationTile({
    required BuildContext context,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String time,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tileBg = isDark ? _kSaudiCanvasDark : _kSaudiCanvasLight;
    final borderColor = isDark ? _kSaudiBorderDark : _kSaudiBorder;
    final primaryText = isDark ? Colors.white : _kSaudiNavy;
    final secondaryText =
        isDark ? Colors.white.withValues(alpha: 0.72) : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tileBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor,
          width: AppDimens.borderWidth,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(color: primaryText).copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall(color: secondaryText),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              time,
              style: AppTypography.label(color: secondaryText)
                  .copyWith(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}
