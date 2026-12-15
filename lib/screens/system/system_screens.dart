import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/alert_banner.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../account/account_extra_screens.dart';
import '../auth/welcome_screen.dart';
import '../safety/safety_screens.dart';

const Color _kSaudiCanvasLight = Color(0xFFF4F7FB);
const Color _kSaudiCanvasDark = Color(0xFF0A1626);
const Color _kSaudiSurfaceLight = Color(0xFFFFFFFF);
const Color _kSaudiSurfaceDark = Color(0xFF13263E);
const Color _kSaudiNavy = Color(0xFF0A2240);
const Color _kSaudiGold = Color(0xFFF5A524);
const Color _kSaudiBorder = Color(0xFFDCE4EE);
const Color _kSaudiBorderDark = Color(0xFF233B59);

Widget _buildSystemPillButton({
  required BuildContext context,
  Key? key,
  required String label,
  required VoidCallback onPressed,
  bool isSecondary = false,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceBg = isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight;
  final borderColor = isDark ? _kSaudiBorderDark : _kSaudiBorder;
  final primaryText = isDark ? Colors.white : _kSaudiNavy;

  if (isSecondary) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        key: key,
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryText,
          backgroundColor: surfaceBg,
          side: BorderSide(color: borderColor, width: 1.0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: onPressed,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: AppTypography.button(color: primaryText).copyWith(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  return SizedBox(
    width: double.infinity,
    height: 50,
    child: ElevatedButton(
      key: key,
      style: ElevatedButton.styleFrom(
        backgroundColor: isDark ? _kSaudiGold : _kSaudiNavy,
        foregroundColor: isDark ? _kSaudiNavy : Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      onPressed: onPressed,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          style: AppTypography.button(
            color: isDark ? _kSaudiNavy : Colors.white,
          ).copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}

Widget _buildSystemStateScaffold({
  required BuildContext context,
  required IconData icon,
  required Color accentColor,
  required Color accentSurface,
  required String badgeLabel,
  required String title,
  required String subtitle,
  required List<Widget> actions,
  Widget? topBanner,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final canvasBg = isDark ? _kSaudiCanvasDark : _kSaudiCanvasLight;
  final surfaceBg = isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight;
  final borderColor = isDark ? _kSaudiBorderDark : _kSaudiBorder;
  final primaryText = isDark ? Colors.white : _kSaudiNavy;
  final secondaryText =
      isDark ? Colors.white.withValues(alpha: 0.74) : AppColors.textSecondary;
  final effectiveAccentSurface =
      isDark ? accentColor.withValues(alpha: 0.16) : accentSurface;
  final effectiveAccentColor =
      isDark && accentColor == _kSaudiNavy ? _kSaudiGold : accentColor;

  return Scaffold(
    backgroundColor: canvasBg,
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimens.space24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 48).clamp(0.0, 2000.0),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: MashwarFadeSlideIn(
                  duration: const Duration(milliseconds: 260),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (topBanner != null) ...[
                        topBanner,
                        const SizedBox(height: AppDimens.space20),
                      ],
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppDimens.space24),
                        decoration: BoxDecoration(
                          color: surfaceBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: borderColor, width: 1.0),
                        ),
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: effectiveAccentSurface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: effectiveAccentColor.withValues(
                                    alpha: 0.3,
                                  ),
                                ),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  badgeLabel,
                                  style: AppTypography.label(
                                    color: effectiveAccentColor,
                                  ).copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppDimens.space20),
                            Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                color: effectiveAccentSurface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: effectiveAccentColor.withValues(
                                    alpha: 0.3,
                                  ),
                                  width: 1.2,
                                ),
                              ),
                              child: Icon(
                                icon,
                                size: 38,
                                color: effectiveAccentColor,
                              ),
                            ),
                            const SizedBox(height: AppDimens.space20),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: AppTypography.largeTitle(
                                color: primaryText,
                              ).copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: AppDimens.space8),
                            Text(
                              subtitle,
                              textAlign: TextAlign.center,
                              style: AppTypography.bodySecondary(
                                color: secondaryText,
                              ),
                            ),
                            const SizedBox(height: AppDimens.space24),
                            ...actions,
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// SYS-02: Force Update Screen
class ForceUpdateScreen extends StatelessWidget {
  const ForceUpdateScreen({super.key, this.onUpdate});

  final VoidCallback? onUpdate;

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    return _buildSystemStateScaffold(
      context: context,
      icon: Icons.system_update_alt_rounded,
      accentColor: _kSaudiNavy,
      accentSurface: AppColors.cobaltSurface,
      badgeLabel: isAr ? 'إصدار جديد متاح' : 'New Release',
      title: isAr ? 'تحديث التطبيق مطلوب' : 'App Update Required',
      subtitle: isAr
          ? 'تتوفر نسخة جديدة تحتوي على تحسينات مهمة للأمان والأداء.'
          : 'A new version is available with important security and performance improvements.',
      actions: [
        _buildSystemPillButton(
          context: context,
          key: const ValueKey('system_force_update_btn'),
          label: isAr ? 'تحديث الآن' : 'Update Now',
          onPressed: onUpdate ??
              () async {
                final messenger = ScaffoldMessenger.maybeOf(context);
                final uri = Uri.parse('https://mashwar.sa/update');
                final ok = await launchMashwarExternalUri(
                  uri,
                  mode: LaunchMode.externalApplication,
                );
                if (!ok) {
                  messenger?.showSnackBar(
                    SnackBar(
                      content: Text(
                        isAr
                            ? 'جاري فتح متجر التطبيقات لتحديث رفيقك...'
                            : 'Opening app store to update RAFEEQAK...',
                      ),
                      backgroundColor: _kSaudiNavy,
                    ),
                  );
                }
              },
        ),
      ],
    );
  }
}

// SYS-03: Maintenance Screen
class MaintenanceScreen extends StatelessWidget {
  const MaintenanceScreen({
    super.key,
    this.onRetry,
    this.messageAr,
    this.messageEn,
  });

  final VoidCallback? onRetry;
  final String? messageAr;
  final String? messageEn;

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final customAr = messageAr?.trim() ?? '';
    final customEn = messageEn?.trim() ?? '';
    final customMsg = isAr
        ? (customAr.isNotEmpty ? customAr : customEn)
        : (customEn.isNotEmpty ? customEn : customAr);
    return _buildSystemStateScaffold(
      context: context,
      icon: Icons.build_circle_outlined,
      accentColor: _kSaudiGold,
      accentSurface: AppColors.goldSurface,
      badgeLabel: isAr ? 'صيانة مجدولة' : 'Maintenance',
      title: isAr ? 'نُجري تحديثات لتحسين الخدمة' : 'Scheduled Maintenance',
      subtitle: customMsg.isNotEmpty
          ? customMsg
          : (isAr
              ? 'سنعود خلال وقت قصير. شكراً لتفهمك وصبرك.'
              : 'We will be back shortly. Thank you for your patience.'),
      actions: [
        _buildSystemPillButton(
          context: context,
          key: const ValueKey('system_maintenance_retry_btn'),
          label: isAr ? 'إعادة المحاولة' : 'Try Again',
          isSecondary: true,
          onPressed: onRetry ??
              () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
              },
        ),
      ],
    );
  }
}

// SYS-04: Offline Screen
class OfflineScreen extends StatelessWidget {
  const OfflineScreen({super.key, this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    return _buildSystemStateScaffold(
      context: context,
      icon: Icons.wifi_off_rounded,
      accentColor: _kSaudiNavy,
      accentSurface: AppColors.cobaltSurface,
      badgeLabel: isAr ? 'غير متصل بالشبكة' : 'Offline Mode',
      topBanner: AlertBanner(
        message: isAr ? 'لا يوجد اتصال بالإنترنت' : 'No internet connection',
        type: AlertBannerType.offline,
      ),
      title: isAr ? 'لا يوجد اتصال بالإنترنت' : 'You\'re Offline',
      subtitle: isAr
          ? 'تأكد من اتصالك بالشبكة ثم أعد المحاولة.'
          : 'Check your internet connection and try again.',
      actions: [
        _buildSystemPillButton(
          context: context,
          key: const ValueKey('system_offline_retry_btn'),
          label: isAr ? 'إعادة المحاولة' : 'Try Again',
          onPressed: onRetry ??
              () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
              },
        ),
      ],
    );
  }
}

// SYS-04: General Error Screen
class GeneralErrorScreen extends StatelessWidget {
  const GeneralErrorScreen({super.key, this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    return _buildSystemStateScaffold(
      context: context,
      icon: Icons.error_outline_rounded,
      accentColor: AppColors.danger,
      accentSurface: AppColors.dangerBg,
      badgeLabel: isAr ? 'تنبيه النظام' : 'System Notice',
      title: isAr ? 'حدث خطأ غير متوقع' : 'Something Went Wrong',
      subtitle: isAr
          ? 'لا تقلق، بياناتك في أمان. يرجى المحاولة مرة أخرى.'
          : 'Don\'t worry, your data is safe. Please try again.',
      actions: [
        _buildSystemPillButton(
          context: context,
          key: const ValueKey('system_error_retry_btn'),
          label: isAr ? 'إعادة المحاولة' : 'Try Again',
          onPressed: onRetry ??
              () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
              },
        ),
        const SizedBox(height: AppDimens.space12),
        _buildSystemPillButton(
          context: context,
          key: const ValueKey('system_error_support_btn'),
          label: isAr ? 'تواصل مع الدعم' : 'Contact Support',
          isSecondary: true,
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const HelpSupportScreen()),
            );
          },
        ),
      ],
    );
  }
}

// SYS-05: Session Expired Screen
class SessionExpiredScreen extends StatelessWidget {
  const SessionExpiredScreen({super.key, this.onLogin});

  final VoidCallback? onLogin;

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    return _buildSystemStateScaffold(
      context: context,
      icon: Icons.lock_clock_outlined,
      accentColor: _kSaudiGold,
      accentSurface: AppColors.goldSurface,
      badgeLabel: isAr ? 'حماية الحساب' : 'Session Security',
      title: isAr ? 'انتهت جلستك' : 'Session Expired',
      subtitle: isAr
          ? 'يرجى تسجيل الدخول مرة أخرى للمتابعة بأمان.'
          : 'Please sign in again to continue securely.',
      actions: [
        _buildSystemPillButton(
          context: context,
          key: const ValueKey('system_session_login_btn'),
          label: isAr ? 'تسجيل الدخول' : 'Sign In',
          onPressed: onLogin ??
              () {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                  (route) => false,
                );
              },
        ),
      ],
    );
  }
}

// SYS-06: Account Suspended / Banned Screen (Live Admin Enforcement)
class AccountSuspendedScreen extends StatelessWidget {
  const AccountSuspendedScreen({
    super.key,
    this.reason,
    required this.onSignOut,
  });

  final String? reason;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final cleanReason = reason?.trim() ?? '';
    final baseMessage = isAr
        ? 'تم إيقاف أو حظر حسابك بواسطة فريق عمليات رفيقك. لا يمكنك الوصول إلى الخدمات حالياً.'
        : 'Your account has been suspended or banned by Rafeeqak Operations. Access to services is currently restricted.';
    final fullSubtitle = cleanReason.isNotEmpty
        ? (isAr
            ? '$baseMessage\n\nالسبب: $cleanReason\n\nللاستفسار أو تقديم تظلم: ops@mashwar.sa'
            : '$baseMessage\n\nReason: $cleanReason\n\nFor inquiries or appeals, contact: ops@mashwar.sa')
        : (isAr
            ? '$baseMessage\n\nللاستفسار أو تقديم تظلم تواصل مع الدعم: ops@mashwar.sa'
            : '$baseMessage\n\nFor inquiries or appeals, contact Support: ops@mashwar.sa');

    return _buildSystemStateScaffold(
      context: context,
      icon: Icons.gpp_bad_outlined,
      accentColor: AppColors.danger,
      accentSurface: AppColors.dangerBg,
      badgeLabel: isAr ? 'الحساب موقوف' : 'Account Suspended',
      title: isAr ? 'تم تقييد الوصول لحسابك' : 'Your Account Is Suspended',
      subtitle: fullSubtitle,
      actions: [
        _buildSystemPillButton(
          context: context,
          key: const ValueKey('system_suspended_signout_btn'),
          label: isAr ? 'تسجيل الخروج' : 'Sign Out',
          onPressed: onSignOut,
        ),
        const SizedBox(height: AppDimens.space12),
        _buildSystemPillButton(
          context: context,
          key: const ValueKey('system_suspended_support_btn'),
          label: isAr ? 'مراسلة ops@mashwar.sa' : 'Email ops@mashwar.sa',
          isSecondary: true,
          onPressed: () async {
            final uri = Uri(
              scheme: 'mailto',
              path: 'ops@mashwar.sa',
              query: 'subject=Rafeeqak%20Account%20Suspension%20Review',
            );
            await launchMashwarExternalUri(
              uri,
              mode: LaunchMode.externalApplication,
            );
          },
        ),
      ],
    );
  }
}
