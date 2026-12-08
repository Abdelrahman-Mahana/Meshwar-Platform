import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_environment.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../state/auth_provider.dart';
import '../../state/settings_provider.dart';
import '../account/legal_and_backend_screens.dart';
import '../main_nav_shell.dart';
import 'email_input_screen.dart';
import 'phone_input_screen.dart';

/// Executive Saudi Welcome & Auth Entry screen for MASHWAR (مشوار).
/// Features sweeping navy & gold ribbons, Riyadh skyline silhouette,
/// frosted-white auth card with Sign In / Create Account segmented toggle,
/// and Email + Mobile Phone authentication flows.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  static const Color _deepNavy = Color(0xFF0D2440);
  static const Color _saudiGold = Color(0xFFF5A524);
  static const Color _trustGreen = Color(0xFF10B981);

  bool _isSignUp = false;

  void _openEmailAuth(AuthProvider auth, {required bool isRegister}) {
    auth.clearError();
    Navigator.of(context).push(
      MashwarPageRoute(
        builder: (_) => EmailInputScreen(initialIsRegister: isRegister),
      ),
    );
  }

  void _openPhoneAuth(AuthProvider auth) {
    auth.clearError();
    Navigator.of(context).push(
      MashwarPageRoute(builder: (_) => const PhoneInputScreen()),
    );
  }

  void _openLegal(int tabIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LegalComplianceScreen(initialTabIndex: tabIndex),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final auth = context.watch<AuthProvider>();
    final isAr = settings.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0A1626) : const Color(0xFFF4F7FB),
      body: Stack(
        children: [
          // Full-bleed Saudi executive canvas: gradient, corner ribbons,
          // map-pin route watermark, Riyadh skyline & curved highway.
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: isDark
                          ? const [
                              Color(0xFF0A1626),
                              Color(0xFF0F2138),
                              Color(0xFF0A1626),
                            ]
                          : const [
                              Color(0xFFF4F7FB),
                              Color(0xFFFFFFFF),
                              Color(0xFFF1F5FA),
                            ],
                    ),
                  ),
                  child: CustomPaint(
                    painter: _SaudiExecutiveCanvasPainter(isDark: isDark),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),

          // Foreground content
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact =
                    constraints.maxHeight <= 640 || constraints.maxWidth <= 350;
                final horizontalPadding = isCompact ? 16.0 : 24.0;

                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding,
                        vertical: isCompact ? 10 : 18,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Top bar: Language toggle pill positioned on the top-left
                          // away from the sweeping top-right navy/gold corner ribbon.
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _buildLanguageButton(
                              settings: settings,
                              isAr: isAr,
                              isDark: isDark,
                            ),
                          ),

                          // Centered Brand Header + Frosted Auth Card
                          Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: isCompact ? 10 : 18,
                            ),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 440),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildBrandHeader(
                                      isAr: isAr,
                                      isDark: isDark,
                                      isCompact: isCompact,
                                    ),
                                    SizedBox(height: isCompact ? 16 : 26),
                                    _buildAuthCard(
                                      context: context,
                                      auth: auth,
                                      isAr: isAr,
                                      isDark: isDark,
                                      isCompact: isCompact,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // Clean Legal Footer below card
                          Padding(
                            padding: EdgeInsets.only(
                              top: isCompact ? 6 : 10,
                              bottom: isCompact ? 4 : 8,
                            ),
                            child: _buildLegalFooter(isAr: isAr, isDark: isDark),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageButton({
    required SettingsProvider settings,
    required bool isAr,
    required bool isDark,
  }) {
    final bgColor = isDark
        ? const Color(0xFF142A45).withValues(alpha: 0.92)
        : Colors.white.withValues(alpha: 0.92);
    final fgColor = isDark ? Colors.white : _deepNavy;
    final borderColor =
        isDark ? Colors.white.withValues(alpha: 0.16) : const Color(0xFFDCE4EE);

    return ActionChip(
      key: const ValueKey('welcome_language_toggle_chip'),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: borderColor, width: 1.0),
      ),
      avatar: Icon(
        Icons.language_rounded,
        size: 16,
        color: fgColor,
      ),
      label: Text(
        isAr ? 'English' : 'العربية',
        style: AppTypography.label(color: fgColor).copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      onPressed: settings.toggleLanguage,
    );
  }

  Widget _buildBrandHeader({
    required bool isAr,
    required bool isDark,
    required bool isCompact,
  }) {
    final titleColor = isDark ? Colors.white : _deepNavy;
    final subtitleColor =
        isDark ? Colors.white.withValues(alpha: 0.72) : const Color(0xFF64748B);
    final taglineColor =
        isDark ? Colors.white.withValues(alpha: 0.90) : _deepNavy;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Background-free MASHWAR Pin Logo + مشوار / M A S H W A R lockup
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CustomPaint(
                  size: Size(isCompact ? 46 : 54, isCompact ? 54 : 64),
                  painter: _WelcomePinLogoPainter(isDark: isDark),
                ),
                SizedBox(width: isCompact ? 10 : 14),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      'مشوار',
                      style: AppTypography.brandLogo(
                        size: isCompact ? 34 : 40,
                        color: titleColor,
                      ).copyWith(
                        height: 1.02,
                        letterSpacing: 0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'M A S H W A R',
                      style: AppTypography.label(color: subtitleColor).copyWith(
                        fontSize: isCompact ? 11.5 : 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 4.2,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: isCompact ? 8 : 12),
        Text(
          isAr ? 'رحلتك أسهل .. وأقرب لوجهتك' : 'Your journey, easier and closer',
          textAlign: TextAlign.center,
          style: AppTypography.title(color: taglineColor).copyWith(
            fontSize: isCompact ? 15.5 : 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        // Sleek short golden accent underline (48px × 3px)
        Container(
          width: 48,
          height: 3,
          decoration: BoxDecoration(
            color: _saudiGold,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ],
    );
  }

  Widget _buildAuthCard({
    required BuildContext context,
    required AuthProvider auth,
    required bool isAr,
    required bool isDark,
    required bool isCompact,
  }) {
    final cardColor = isDark
        ? const Color(0xFF13263E).withValues(alpha: 0.95)
        : Colors.white.withValues(alpha: 0.96);
    final cardBorder = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE6EDF5);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 16 : 22,
        vertical: isCompact ? 18 : 24,
      ),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: cardBorder, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.35)
                : _deepNavy.withValues(alpha: 0.08),
            blurRadius: 32,
            spreadRadius: 0,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: isDark
                ? Colors.transparent
                : _deepNavy.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Segmented Toggle Pill at top of card
          _buildSegmentedToggle(
            isAr: isAr,
            isDark: isDark,
            isCompact: isCompact,
          ),
          SizedBox(height: isCompact ? 16 : 22),

          // Smoothly animated Login vs Sign Up actions
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _isSignUp
                ? _buildSignUpActions(
                    auth: auth,
                    isAr: isAr,
                    isDark: isDark,
                    isCompact: isCompact,
                  )
                : _buildLoginActions(
                    auth: auth,
                    isAr: isAr,
                    isDark: isDark,
                    isCompact: isCompact,
                  ),
          ),

          // Dev quick entry strictly gated by AppEnvironment.useDevMocks
          if (AppEnvironment.useDevMocks) ...[
            SizedBox(height: isCompact ? 8 : 12),
            Center(
              child: TextButton.icon(
                key: const ValueKey('welcome_dev_demo_btn'),
                onPressed: auth.isLoading
                    ? null
                    : () async {
                        final ok = await auth.loginWithEmail(
                          'pilot.dev@mashwar.sa',
                          'devpass123',
                        );
                        if (!context.mounted) return;
                        if (ok) {
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(
                              builder: (_) => const MainNavShell(),
                            ),
                            (_) => false,
                          );
                        } else {
                          final err = auth.localizedError(isArabic: isAr);
                          if (err != null && err.isNotEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(err)),
                            );
                          }
                        }
                      },
                icon: Icon(
                  Icons.developer_mode_rounded,
                  size: 16,
                  color: isDark ? _saudiGold : _deepNavy,
                ),
                label: Text(
                  isAr
                      ? 'دخول سريع لبيئة التطوير'
                      : 'Quick Development Sign-In',
                  style: AppTypography.label(
                    color: isDark ? _saudiGold : _deepNavy,
                  ),
                ),
              ),
            ),
          ],

          SizedBox(height: isCompact ? 14 : 18),

          // Trust Badge inside bottom of card
          _buildTrustBadge(isAr: isAr, isDark: isDark),
        ],
      ),
    );
  }

  Widget _buildSegmentedToggle({
    required bool isAr,
    required bool isDark,
    required bool isCompact,
  }) {
    return Row(
      children: [
        Expanded(
          child: _buildSegmentPill(
            key: const ValueKey('welcome_login_tab'),
            label: isAr ? 'تسجيل دخول' : 'Sign In',
            icon: Icons.person_outline_rounded,
            selected: !_isSignUp,
            isDark: isDark,
            isCompact: isCompact,
            onTap: () {
              if (_isSignUp) {
                setState(() => _isSignUp = false);
              }
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildSegmentPill(
            key: const ValueKey('welcome_signup_tab'),
            label: isAr ? 'إنشاء حساب جديد' : 'Create Account',
            icon: Icons.person_add_alt_1_rounded,
            selected: _isSignUp,
            isDark: isDark,
            isCompact: isCompact,
            onTap: () {
              if (!_isSignUp) {
                setState(() => _isSignUp = true);
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSegmentPill({
    required Key key,
    required String label,
    required IconData icon,
    required bool selected,
    required bool isDark,
    required bool isCompact,
    required VoidCallback onTap,
  }) {
    final activeBg = isDark ? _saudiGold : _deepNavy;
    final activeFg = isDark ? _deepNavy : Colors.white;
    final inactiveBg = isDark ? const Color(0xFF1A314F) : Colors.white;
    final inactiveFg = isDark ? Colors.white.withValues(alpha: 0.88) : _deepNavy;
    final inactiveBorder = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFFE2E8F0);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          height: isCompact ? 44 : 48,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: selected ? activeBg : inactiveBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? activeBg : inactiveBorder,
              width: 1.1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: activeBg.withValues(alpha: 0.22),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : const [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: isCompact ? 16 : 18,
                color: selected ? activeFg : inactiveFg,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label(
                    color: selected ? activeFg : inactiveFg,
                  ).copyWith(
                    fontSize: isCompact ? 12 : 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Login Mode: Phone pill -> "أو" divider -> Primary Navy Email pill.
  Widget _buildLoginActions({
    required AuthProvider auth,
    required bool isAr,
    required bool isDark,
    required bool isCompact,
  }) {
    return Column(
      key: const ValueKey('welcome_login_mode'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (auth.isPhoneAuthAvailable) ...[
          _buildSecondaryPhonePill(
            text: isAr ? 'تسجيل الدخول برقم الجوال' : 'Sign in with Mobile Number',
            isAr: isAr,
            isDark: isDark,
            isCompact: isCompact,
            onTap: () => _openPhoneAuth(auth),
          ),
          if (!auth.isDevMockAuthEnabled) ...[
            const SizedBox(height: 6),
            Text(
              isAr
                  ? 'تتوفر خدمة رسائل التحقق تدريجياً، ويمكنك الدخول فوراً بالبريد الإلكتروني أدناه.'
                  : 'SMS verification is rolling out gradually — you can sign in immediately with Email below.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.68)
                    : AppColors.textSecondary,
              ).copyWith(fontSize: 11.5),
            ),
          ],
        ] else
          _buildSmsUnavailableNotice(
            auth: auth,
            isAr: isAr,
            isDark: isDark,
            isRegister: false,
          ),
        SizedBox(height: isCompact ? 12 : 16),
        _buildOrDivider(isAr: isAr, isDark: isDark),
        SizedBox(height: isCompact ? 12 : 16),
        _buildPrimaryNavyPill(
          key: const ValueKey('welcome_email_login_btn'),
          text: isAr ? 'المتابعة بالبريد الإلكتروني' : 'Continue with Email',
          icon: Icons.mail_rounded,
          isDark: isDark,
          isCompact: isCompact,
          onTap: () => _openEmailAuth(auth, isRegister: false),
        ),
      ],
    );
  }

  /// Sign Up Mode: Primary Navy Email Register pill -> "أو" divider -> Phone pill.
  Widget _buildSignUpActions({
    required AuthProvider auth,
    required bool isAr,
    required bool isDark,
    required bool isCompact,
  }) {
    return Column(
      key: const ValueKey('welcome_signup_mode'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildPrimaryNavyPill(
          key: const ValueKey('welcome_email_register_btn'),
          text: isAr
              ? 'إنشاء حساب بالبريد الإلكتروني'
              : 'Create Account with Email',
          icon: Icons.mail_rounded,
          isDark: isDark,
          isCompact: isCompact,
          onTap: () => _openEmailAuth(auth, isRegister: true),
        ),
        SizedBox(height: isCompact ? 12 : 16),
        _buildOrDivider(isAr: isAr, isDark: isDark),
        SizedBox(height: isCompact ? 12 : 16),
        if (auth.isPhoneAuthAvailable) ...[
          _buildSecondaryPhonePill(
            text: isAr ? 'إنشاء حساب برقم الجوال' : 'Create Account with Mobile',
            isAr: isAr,
            isDark: isDark,
            isCompact: isCompact,
            onTap: () => _openPhoneAuth(auth),
          ),
        ] else
          _buildSmsUnavailableNotice(
            auth: auth,
            isAr: isAr,
            isDark: isDark,
            isRegister: true,
          ),
      ],
    );
  }

  Widget _buildSecondaryPhonePill({
    required String text,
    required bool isAr,
    required bool isDark,
    required bool isCompact,
    required VoidCallback onTap,
  }) {
    final bg = isDark ? const Color(0xFF19304D) : Colors.white;
    final fg = isDark ? Colors.white : _deepNavy;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.15)
        : const Color(0xFFE2E8F0);
    final chevronColor =
        isDark ? Colors.white.withValues(alpha: 0.65) : const Color(0xFF64748B);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const ValueKey('welcome_phone_btn'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: isCompact ? 48 : 54,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: 1.1),
          ),
          child: Row(
            children: [
              Icon(
                Icons.phone_in_talk_outlined,
                size: 20,
                color: fg,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.button(color: fg).copyWith(
                    fontSize: isCompact ? 13.5 : 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                isAr ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                size: 22,
                color: chevronColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrimaryNavyPill({
    required Key key,
    required String text,
    required IconData icon,
    required bool isDark,
    required bool isCompact,
    required VoidCallback onTap,
  }) {
    final bg = isDark ? _saudiGold : _deepNavy;
    final fg = isDark ? _deepNavy : Colors.white;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      elevation: 0,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: isCompact ? 48 : 54,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: bg.withValues(alpha: 0.24),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: fg),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.button(color: fg).copyWith(
                    fontSize: isCompact ? 14 : 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrDivider({required bool isAr, required bool isDark}) {
    final lineColor = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFFE2E8F0);
    final labelColor =
        isDark ? Colors.white.withValues(alpha: 0.65) : const Color(0xFF64748B);

    return Row(
      children: [
        Expanded(child: Divider(color: lineColor, thickness: 1, height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            isAr ? 'أو' : 'or',
            style: AppTypography.label(color: labelColor).copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(child: Divider(color: lineColor, thickness: 1, height: 1)),
      ],
    );
  }

  Widget _buildSmsUnavailableNotice({
    required AuthProvider auth,
    required bool isAr,
    required bool isDark,
    required bool isRegister,
  }) {
    final bg = isDark
        ? const Color(0xFF19304D).withValues(alpha: 0.75)
        : const Color(0xFFF8FAFC);
    final border = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFFE2E8F0);
    final textColor =
        isDark ? Colors.white.withValues(alpha: 0.78) : AppColors.textSecondary;
    final linkColor = isDark ? _saudiGold : _deepNavy;

    return Container(
      key: const ValueKey('welcome_sms_unavailable_notice'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppDimens.radiusAlert),
        border: Border.all(color: border, width: AppDimens.borderWidth),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.sms_failed_outlined,
                size: 18,
                color: textColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr
                      ? 'خدمة رسائل التحقق غير متاحة مؤقتاً، يرجى المحاولة لاحقاً أو استخدام البريد الإلكتروني وكلمة المرور.'
                      : 'SMS verification is temporarily unavailable. Please try again later or sign in with Email & Password.',
                  style: AppTypography.bodySmall(color: textColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              key: const ValueKey('welcome_sms_fallback_email_btn'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => _openEmailAuth(auth, isRegister: isRegister),
              icon: Icon(
                Icons.mail_outline_rounded,
                size: 15,
                color: linkColor,
              ),
              label: Text(
                isAr ? 'الدخول بالبريد وكلمة المرور' : 'Use Email & Password',
                style: AppTypography.label(color: linkColor),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrustBadge({required bool isAr, required bool isDark}) {
    final textColor =
        isDark ? Colors.white.withValues(alpha: 0.76) : const Color(0xFF64748B);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.verified_user_outlined,
          size: 17,
          color: _trustGreen,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            isAr ? 'بياناتك آمنة ومحمية' : 'Your data is safe & protected',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.label(color: textColor).copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLegalFooter({required bool isAr, required bool isDark}) {
    final mutedColor =
        isDark ? Colors.white.withValues(alpha: 0.70) : const Color(0xFF5B6470);
    final linkColor = isDark ? Colors.white : _deepNavy;

    final linkStyle = AppTypography.bodySmall(color: linkColor).copyWith(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.underline,
      decorationColor: linkColor.withValues(alpha: 0.65),
    );

    return Text.rich(
      TextSpan(
        style: AppTypography.bodySmall(color: mutedColor)
            .copyWith(fontSize: 11.5),
        children: isAr
            ? [
                const TextSpan(text: 'بالمتابعة أنت توافق على '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: GestureDetector(
                    key: const ValueKey('welcome_terms_link'),
                    onTap: () => _openLegal(0),
                    child: Text('شروط الاستخدام', style: linkStyle),
                  ),
                ),
                const TextSpan(text: ' و '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: GestureDetector(
                    key: const ValueKey('welcome_privacy_link'),
                    onTap: () => _openLegal(1),
                    child: Text('سياسة الخصوصية', style: linkStyle),
                  ),
                ),
              ]
            : [
                const TextSpan(text: 'By continuing, you agree to '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: GestureDetector(
                    key: const ValueKey('welcome_terms_link'),
                    onTap: () => _openLegal(0),
                    child: Text('Terms of Use', style: linkStyle),
                  ),
                ),
                const TextSpan(text: ' & '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: GestureDetector(
                    key: const ValueKey('welcome_privacy_link'),
                    onTap: () => _openLegal(1),
                    child: Text('Privacy Policy', style: linkStyle),
                  ),
                ),
              ],
      ),
      textAlign: TextAlign.center,
    );
  }
}

/// Background-free MASHWAR pin logo matching the Saudi executive brand mark:
/// deep navy circular ring, center dot, and warm Saudi gold teardrop tail.
class _WelcomePinLogoPainter extends CustomPainter {
  const _WelcomePinLogoPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.5, h * 0.37);
    final outerRadius = w * 0.44;
    final innerRadius = w * 0.21;

    // Outer deep navy ring (white in dark mode)
    final ringPaint = Paint()
      ..color = isDark ? Colors.white : const Color(0xFF0D2440)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final ringPath = Path()
      ..addOval(Rect.fromCircle(center: center, radius: outerRadius))
      ..addOval(Rect.fromCircle(center: center, radius: innerRadius))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(ringPath, ringPaint);

    // Subtle center dot inside ring
    final dotPaint = Paint()
      ..color = isDark ? Colors.white : const Color(0xFF0D2440)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawCircle(center, w * 0.052, dotPaint);

    // Warm Saudi gold teardrop tail curving down-left
    final goldPaint = Paint()
      ..color = const Color(0xFFF5A524)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final tail = Path()
      ..moveTo(w * 0.41, h * 0.52)
      ..quadraticBezierTo(w * 0.46, h * 0.80, w * 0.33, h * 0.96)
      ..quadraticBezierTo(w * 0.62, h * 0.84, w * 0.59, h * 0.52)
      ..close();
    canvas.drawPath(tail, goldPaint);
  }

  @override
  bool shouldRepaint(covariant _WelcomePinLogoPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Paints the full Saudi executive backdrop:
/// - Top-right sweeping curved deep navy + warm Saudi gold corner ribbon
/// - Top-left faint map-pin & curved route line watermark
/// - Bottom faint Riyadh skyline silhouette (Kingdom Centre, Al Faisaliyah, KAFD)
/// - Bottom curved highway road with a golden destination pin
/// - Bottom-left sweeping curved navy + gold corner ribbon
class _SaudiExecutiveCanvasPainter extends CustomPainter {
  const _SaudiExecutiveCanvasPainter({required this.isDark});

  final bool isDark;

  static const Color _navy = Color(0xFF0D2440);
  static const Color _gold = Color(0xFFF5A524);

  @override
  void paint(Canvas canvas, Size size) {
    _paintTopLeftMapWatermark(canvas, size);
    _paintTopRightRibbon(canvas, size);
    _paintRiyadhSkyline(canvas, size);
    _paintCurvedHighwayAndPin(canvas, size);
    _paintBottomLeftRibbon(canvas, size);
  }

  void _paintTopRightRibbon(Canvas canvas, Size size) {
    final w = size.width;
    final ribbonW = math.min(w * 0.42, 260.0);
    final ribbonH = math.min(size.height * 0.14, 130.0);

    // Gold accent wave underneath / along the edge
    final goldPath = Path()
      ..moveTo(w - ribbonW * 1.12, 0)
      ..cubicTo(
        w - ribbonW * 0.88,
        ribbonH * 0.58,
        w - ribbonW * 0.32,
        ribbonH * 0.52,
        w,
        ribbonH * 1.08,
      )
      ..lineTo(w, 0)
      ..close();

    canvas.drawPath(
      goldPath,
      Paint()
        ..color = _gold
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Deep navy sweeping wave on top
    final navyPath = Path()
      ..moveTo(w - ribbonW * 0.96, 0)
      ..cubicTo(
        w - ribbonW * 0.72,
        ribbonH * 0.48,
        w - ribbonW * 0.24,
        ribbonH * 0.44,
        w,
        ribbonH * 0.96,
      )
      ..lineTo(w, 0)
      ..close();

    canvas.drawPath(
      navyPath,
      Paint()
        ..color = isDark ? const Color(0xFF173558) : _navy
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  void _paintTopLeftMapWatermark(Canvas canvas, Size size) {
    final watermarkColor = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : const Color(0xFF94A3B8).withValues(alpha: 0.22);
    final gridColor = isDark
        ? Colors.white.withValues(alpha: 0.03)
        : const Color(0xFFCBD5E1).withValues(alpha: 0.26);

    // Subtle diagonal map street grid lines in top-left
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(0, size.height * 0.16),
      Offset(size.width * 0.38, 0),
      gridPaint,
    );
    canvas.drawLine(
      Offset(0, size.height * 0.26),
      Offset(size.width * 0.46, size.height * 0.05),
      gridPaint,
    );

    // Curved S-route flowing down-left from the watermark pin
    final pinX = math.min(size.width * 0.16, 110.0);
    final pinTipY = math.min(size.height * 0.155, 138.0);

    final routePaint = Paint()
      ..color = watermarkColor
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;

    final routePath = Path()
      ..moveTo(pinX, pinTipY + 2)
      ..cubicTo(
        pinX - 52,
        pinTipY + 12,
        pinX - 58,
        pinTipY + 34,
        pinX - 18,
        pinTipY + 42,
      )
      ..cubicTo(
        pinX + 12,
        pinTipY + 48,
        pinX - 24,
        pinTipY + 74,
        -10,
        pinTipY + 102,
      );
    canvas.drawPath(routePath, routePaint);

    // Faint teardrop map pin
    const r = 17.0;
    final pinCenter = Offset(pinX, pinTipY - 26);
    final pinPath = Path()
      ..moveTo(pinX, pinTipY)
      ..cubicTo(
        pinX - r * 1.15,
        pinTipY - 12,
        pinX - r,
        pinCenter.dy - r * 0.2,
        pinX - r,
        pinCenter.dy,
      )
      ..arcToPoint(
        Offset(pinX + r, pinCenter.dy),
        radius: const Radius.circular(r),
        clockwise: true,
      )
      ..cubicTo(
        pinX + r,
        pinCenter.dy - r * 0.2,
        pinX + r * 1.15,
        pinTipY - 12,
        pinX,
        pinTipY,
      )
      ..close();

    final holePath = Path()
      ..addOval(Rect.fromCircle(center: pinCenter, radius: r * 0.42));

    final combinedPin = Path.combine(PathOperation.difference, pinPath, holePath);
    canvas.drawPath(
      combinedPin,
      Paint()
        ..color = watermarkColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  void _paintRiyadhSkyline(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final baseY = h * 0.90;
    final skylineH = math.min(h * 0.13, 110.0);

    final skylineColor = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : const Color(0xFF94A3B8).withValues(alpha: 0.17);
    final skylinePaint = Paint()
      ..color = skylineColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Helper for simple rectangular/angled KAFD buildings
    void drawTower(double xFrac, double widthFrac, double heightFrac,
        {double slantTop = 0}) {
      final x = w * xFrac;
      final tw = math.max(w * widthFrac, 10.0);
      final th = skylineH * heightFrac;
      final path = Path()
        ..moveTo(x, baseY)
        ..lineTo(x, baseY - th + slantTop)
        ..lineTo(x + tw, baseY - th)
        ..lineTo(x + tw, baseY)
        ..close();
      canvas.drawPath(path, skylinePaint);
    }

    // Left KAFD modern cluster
    drawTower(0.08, 0.032, 0.34);
    drawTower(0.12, 0.038, 0.56, slantTop: 6);
    drawTower(0.17, 0.030, 0.42);
    drawTower(0.21, 0.036, 0.68, slantTop: -6);

    // Kingdom Centre Tower (iconic parabolic arch cutout at top)
    final kcX = w * 0.27;
    final kcW = math.max(w * 0.056, 20.0);
    final kcH = skylineH * 0.96;
    final kcOuter = Path()
      ..moveTo(kcX, baseY)
      ..lineTo(kcX + kcW * 0.08, baseY - kcH * 0.84)
      ..quadraticBezierTo(
        kcX + kcW * 0.18,
        baseY - kcH,
        kcX + kcW * 0.5,
        baseY - kcH,
      )
      ..quadraticBezierTo(
        kcX + kcW * 0.82,
        baseY - kcH,
        kcX + kcW * 0.92,
        baseY - kcH * 0.84,
      )
      ..lineTo(kcX + kcW, baseY)
      ..close();

    // Inverted arch hole near top of Kingdom Centre
    final archCutout = Path()
      ..moveTo(kcX + kcW * 0.25, baseY - kcH * 0.82)
      ..quadraticBezierTo(
        kcX + kcW * 0.5,
        baseY - kcH * 0.54,
        kcX + kcW * 0.75,
        baseY - kcH * 0.82,
      )
      ..lineTo(kcX + kcW * 0.75, baseY - kcH * 0.92)
      ..quadraticBezierTo(
        kcX + kcW * 0.5,
        baseY - kcH * 0.76,
        kcX + kcW * 0.25,
        baseY - kcH * 0.92,
      )
      ..close();

    canvas.drawPath(
      Path.combine(PathOperation.difference, kcOuter, archCutout),
      skylinePaint,
    );

    // Mid-skyline Olaya & KAFD towers
    drawTower(0.35, 0.032, 0.50);
    drawTower(0.39, 0.042, 0.64, slantTop: 8);
    drawTower(0.45, 0.028, 0.40);
    drawTower(0.49, 0.034, 0.52);

    // Al Faisaliyah Tower (iconic slender pyramid + top sphere)
    final afX = w * 0.56;
    final afW = math.max(w * 0.044, 16.0);
    final afH = skylineH * 0.92;
    final afPath = Path()
      ..moveTo(afX, baseY)
      ..lineTo(afX + afW * 0.5, baseY - afH)
      ..lineTo(afX + afW, baseY)
      ..close();
    canvas.drawPath(afPath, skylinePaint);
    // Signature orb near the peak
    canvas.drawCircle(
      Offset(afX + afW * 0.5, baseY - afH * 0.78),
      afW * 0.19,
      skylinePaint,
    );

    // Right skyline towers
    drawTower(0.63, 0.030, 0.46);
    drawTower(0.67, 0.038, 0.62, slantTop: -7);
    drawTower(0.72, 0.028, 0.38);
    drawTower(0.76, 0.034, 0.48, slantTop: 5);
  }

  void _paintCurvedHighwayAndPin(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final roadFill = isDark
        ? const Color(0xFF1D3554).withValues(alpha: 0.75)
        : const Color(0xFFD5DFEC).withValues(alpha: 0.85);
    final dashColor = isDark
        ? Colors.white.withValues(alpha: 0.25)
        : Colors.white.withValues(alpha: 0.88);

    // Perspective S-curved highway sweeping from bottom center-right to right horizon
    final roadPath = Path()
      ..moveTo(w * 0.24, h)
      ..cubicTo(w * 0.52, h * 0.95, w * 0.62, h * 0.92, w * 0.88, h * 0.88)
      ..lineTo(w, h * 0.875)
      ..lineTo(w, h * 0.892)
      ..cubicTo(w * 0.76, h * 0.91, w * 0.88, h * 0.96, w * 0.78, h)
      ..close();

    canvas.drawPath(
      roadPath,
      Paint()
        ..color = roadFill
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Subtle dashed center lane lines along the road
    final dashPaint = Paint()
      ..color = dashColor
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final dashCurve = Path()
      ..moveTo(w * 0.54, h * 0.985)
      ..cubicTo(w * 0.72, h * 0.95, w * 0.74, h * 0.915, w * 0.87, h * 0.888);

    for (final metric in dashCurve.computeMetrics()) {
      double distance = 0;
      const dashLen = 10.0;
      const gapLen = 10.0;
      while (distance < metric.length) {
        final next = math.min(distance + dashLen, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), dashPaint);
        distance = next + gapLen;
      }
    }

    // Golden location pin at the highway destination on the right
    final pinTip = Offset(w * 0.87, h * 0.885);
    const pinR = 11.5;
    final pinCenter = Offset(pinTip.dx, pinTip.dy - 20);

    // Soft ground shadow beneath pin
    canvas.drawOval(
      Rect.fromCenter(center: Offset(pinTip.dx, pinTip.dy + 1), width: 16, height: 5),
      Paint()..color = _navy.withValues(alpha: isDark ? 0.40 : 0.16),
    );

    final pinPath = Path()
      ..moveTo(pinTip.dx, pinTip.dy)
      ..cubicTo(
        pinTip.dx - pinR * 1.15,
        pinTip.dy - 9,
        pinTip.dx - pinR,
        pinCenter.dy - pinR * 0.2,
        pinTip.dx - pinR,
        pinCenter.dy,
      )
      ..arcToPoint(
        Offset(pinTip.dx + pinR, pinCenter.dy),
        radius: const Radius.circular(pinR),
        clockwise: true,
      )
      ..cubicTo(
        pinTip.dx + pinR,
        pinCenter.dy - pinR * 0.2,
        pinTip.dx + pinR * 1.15,
        pinTip.dy - 9,
        pinTip.dx,
        pinTip.dy,
      )
      ..close();

    canvas.drawPath(
      pinPath,
      Paint()
        ..color = _gold
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    canvas.drawCircle(
      pinCenter,
      pinR * 0.40,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  void _paintBottomLeftRibbon(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final ribbonW = math.min(w * 0.46, 290.0);
    final ribbonH = math.min(h * 0.11, 96.0);

    // Warm Saudi gold top edge wave
    final goldPath = Path()
      ..moveTo(0, h - ribbonH)
      ..cubicTo(
        ribbonW * 0.34,
        h - ribbonH * 0.82,
        ribbonW * 0.72,
        h - ribbonH * 0.30,
        ribbonW * 1.05,
        h,
      )
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      goldPath,
      Paint()
        ..color = _gold
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Deep navy sweeping base wave
    final navyPath = Path()
      ..moveTo(0, h - ribbonH * 0.76)
      ..cubicTo(
        ribbonW * 0.32,
        h - ribbonH * 0.62,
        ribbonW * 0.66,
        h - ribbonH * 0.16,
        ribbonW * 0.94,
        h,
      )
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      navyPath,
      Paint()
        ..color = isDark ? const Color(0xFF173558) : _navy
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _SaudiExecutiveCanvasPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Vector Google "G" emblem retained for shared widget compatibility.
class GoogleLogo extends StatelessWidget {
  final double size;
  const GoogleLogo({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GoogleLogoPainter(),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final center = Offset(w / 2, size.height / 2);
    final radius = w / 2;
    final strokeWidth = w * 0.22;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    final rect =
        Rect.fromCircle(center: center, radius: radius - strokeWidth / 2);

    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.65, 1.4, false, paint);

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTRB(
        center.dx - 1,
        center.dy - strokeWidth / 2,
        center.dx + radius,
        center.dy + strokeWidth / 2,
      ),
      barPaint,
    );

    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.75, 1.5, false, paint);

    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.25, 1.45, false, paint);

    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, 3.7, 1.5, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
