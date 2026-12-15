import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_environment.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../state/auth_provider.dart';
import '../../state/settings_provider.dart';
import '../account/legal_and_backend_screens.dart';
import '../main_nav_shell.dart';
import 'email_input_screen.dart';
import 'phone_input_screen.dart';
import 'profile_setup_screen.dart';
import 'widgets/google_sign_in_button.dart';

/// Saudi Emerald Welcome & Auth Entry screen for MASHWAR (مشوار).
/// Features the Riyadh skyline hero with curved Saudi Emerald (#006C35) wave,
/// floating elevated auth card with Login / Create Account segmented tabs,
/// side-by-side Phone & Email choice cards, Google Sign-In, and bottom skyline.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  static const Color _deepNavy = Color(0xFF0A2240);
  static const Color _saudiEmerald = Color(0xFFF5A524);
  static const Color _emeraldBright = Color(0xFFF7B928);
  static const Color _lightCanvas = Color(0xFFF4F7FB);
  static const Color _darkCanvas = Color(0xFF0A1626);
  static const Color _softBorder = Color(0xFFDCE4EE);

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

  Future<void> _handleGoogleSignIn(AuthProvider auth, {required bool isAr}) async {
    if (auth.isLoading) return;
    auth.clearError();
    final ok = await auth.signInWithGoogle();
    if (!mounted) return;
    if (ok) {
      final Widget destination = auth.needsProfileSetup
          ? const ProfileSetupScreen()
          : const MainNavShell();
      Navigator.of(context).pushAndRemoveUntil(
        MashwarPageRoute(builder: (_) => destination),
        (_) => false,
      );
      return;
    }
    final code = auth.lastAuthException?.code ?? '';
    if (code == 'popup-closed-by-user' ||
        code == 'cancelled-popup-request' ||
        code == 'redirect-in-progress') {
      return;
    }
    final err = auth.localizedError(isArabic: isAr);
    if (err != null && err.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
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
    final canvasColor = isDark ? _darkCanvas : _lightCanvas;

    return Scaffold(
      backgroundColor: canvasColor,
      body: Stack(
        children: [
          // Full-bleed subtle map watermarks, bottom Riyadh skyline silhouette,
          // and sweeping Navy + Saudi Emerald bottom-left corner ribbon.
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _SaudiBackdropCanvasPainter(isDark: isDark),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),

          // Scrollable foreground: Riyadh skyline hero + floating auth card + legal footer
          LayoutBuilder(
            builder: (context, constraints) {
              final isCompact =
                  constraints.maxHeight <= 680 || constraints.maxWidth <= 360;
              final heroHeight = isCompact ? 208.0 : 250.0;
              final horizontalPadding = isCompact ? 12.0 : 18.0;

              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Top Riyadh Skyline Hero with curved Saudi Emerald wave
                          _buildSkylineHero(
                            settings: settings,
                            isAr: isAr,
                            isDark: isDark,
                            isCompact: isCompact,
                            heroHeight: heroHeight,
                            canvasColor: canvasColor,
                          ),

                          // Floating Elevated Auth Card
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              horizontalPadding,
                              isCompact ? 4 : 10,
                              horizontalPadding,
                              0,
                            ),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 440),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildAuthCard(
                                      context: context,
                                      auth: auth,
                                      isAr: isAr,
                                      isDark: isDark,
                                      isCompact: isCompact,
                                    ),
                                    SizedBox(height: isCompact ? 12 : 16),
                                    _buildLegalFooter(
                                      isAr: isAr,
                                      isDark: isDark,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Breathing space so bottom Riyadh skyline & sweeping Navy/Emerald corner wave remain visible
                      SafeArea(
                        top: false,
                        child: SizedBox(height: isCompact ? 34 : 58),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSkylineHero({
    required SettingsProvider settings,
    required bool isAr,
    required bool isDark,
    required bool isCompact,
    required double heroHeight,
    required Color canvasColor,
  }) {
    return SizedBox(
      height: heroHeight,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Riyadh skyline photography
          Image.asset(
            'assets/images/saudi_skyline_hero.jpg',
            fit: BoxFit.cover,
            alignment: Alignment.center,
            errorBuilder: (_, __, ___) => const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0A2240),
                    Color(0xFF163558),
                    Color(0xFF0A2240),
                  ],
                ),
              ),
            ),
          ),

          // Deep navy / Saudi emerald atmospheric gradient overlay for crisp text contrast
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.45, 0.85, 1.0],
                colors: [
                  _deepNavy.withValues(alpha: 0.72),
                  _deepNavy.withValues(alpha: 0.42),
                  _deepNavy.withValues(alpha: 0.74),
                  _deepNavy.withValues(alpha: 0.90),
                ],
              ),
            ),
          ),

          // Subtle directional emerald-navy vignette behind headline
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: isAr ? Alignment.centerRight : Alignment.centerLeft,
                end: isAr ? Alignment.centerLeft : Alignment.centerRight,
                colors: [
                  _deepNavy.withValues(alpha: 0.48),
                  _deepNavy.withValues(alpha: 0.12),
                  Colors.transparent,
                ],
              ),
            ),
          ),

          // Glowing Saudi emerald location pins + sweeping Saudi emerald & canvas bottom arch wave
          IgnorePointer(
            child: CustomPaint(
              painter: _HeroWaveAndPinsPainter(
                canvasColor: canvasColor,
                isDark: isDark,
              ),
            ),
          ),

          // Hero foreground: Top bar (Brand + Language pill) and Headline
          SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                isCompact ? 16 : 22,
                isCompact ? 8 : 12,
                isCompact ? 16 : 22,
                isCompact ? 34 : 44,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Bar: Start (RTL right) = Official Logo, End (RTL left) = Language pill
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildHeroBrandLockup(isCompact: isCompact),
                      _buildLanguageButton(
                        settings: settings,
                        isAr: isAr,
                      ),
                    ],
                  ),

                  // Hero Headline (Start-aligned: RTL right, LTR left)
                  Align(
                    alignment: AlignmentDirectional.bottomStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr
                                ? 'وين رحلتك اليوم؟'
                                : "Where to with RAFEEQAK today?",
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.title(color: Colors.white)
                                .copyWith(
                              fontSize: isCompact ? 20 : 25,
                              fontWeight: FontWeight.w800,
                              height: 1.18,
                              shadows: [
                                Shadow(
                                  color: Colors.black.withValues(alpha: 0.38),
                                  blurRadius: 10,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: isCompact ? 2 : 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              isAr
                                  ? 'لطلب خدمة أو استكشف من خياراتك'
                                  : 'Request a service or explore your options',
                              maxLines: 1,
                              softWrap: false,
                              style: AppTypography.body(
                                color: Colors.white.withValues(alpha: 0.90),
                              ).copyWith(
                                fontSize: isCompact ? 12.5 : 14,
                                fontWeight: FontWeight.w500,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    blurRadius: 8,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroBrandLockup({required bool isCompact}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        MashwarPinIcon(
          size: isCompact ? 34 : 40,
          isLight: true,
        ),
        const SizedBox(width: 8),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              'رفيقك',
              style: AppTypography.brandLogo(
                size: isCompact ? 22 : 26,
                color: Colors.white,
              ).copyWith(
                height: 1.0,
                letterSpacing: 0,
                shadows: [
                  Shadow(
                    color: Colors.black.withValues(alpha: 0.30),
                    blurRadius: 6,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 1),
            Text(
              'RAFEEQAK',
              style: AppTypography.label(
                color: Colors.white.withValues(alpha: 0.90),
              ).copyWith(
                fontSize: isCompact ? 8.5 : 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.6,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLanguageButton({
    required SettingsProvider settings,
    required bool isAr,
  }) {
    return ActionChip(
      key: const ValueKey('welcome_language_toggle_chip'),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: _deepNavy.withValues(alpha: 0.42),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(
          color: Colors.white.withValues(alpha: 0.36),
          width: 1.0,
        ),
      ),
      avatar: const Icon(
        Icons.language_rounded,
        size: 16,
        color: Colors.white,
      ),
      label: Text(
        isAr ? 'English' : 'العربية',
        style: AppTypography.label(color: Colors.white).copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      onPressed: settings.toggleLanguage,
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
        ? const Color(0xFF13263E).withValues(alpha: 0.96)
        : Colors.white;
    final cardBorder = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE6EDF5);
    final promptColor = isDark ? Colors.white : _deepNavy;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 12 : 18,
        vertical: isCompact ? 15 : 20,
      ),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cardBorder, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.32)
                : _deepNavy.withValues(alpha: 0.07),
            blurRadius: 24,
            spreadRadius: 0,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: isDark
                ? Colors.transparent
                : _deepNavy.withValues(alpha: 0.025),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Segmented Top Tabs (exact mockup geometry + Saudi Emerald bottom accent)
          _buildSegmentedToggle(
            isAr: isAr,
            isDark: isDark,
            isCompact: isCompact,
          ),
          SizedBox(height: isCompact ? 14 : 20),

          // Prompt Title inside Card
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: Text(
              _isSignUp
                  ? (isAr ? 'اختر طريقة إنشاء الحساب' : 'Choose how to sign up')
                  : (isAr ? 'اختر طريقة الدخول' : 'Choose how to sign in'),
              key: ValueKey('welcome_prompt_$_isSignUp'),
              textAlign: TextAlign.center,
              style: AppTypography.title(color: promptColor).copyWith(
                fontSize: isCompact ? 14.5 : 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SizedBox(height: isCompact ? 12 : 16),

          // 2 Side-by-Side Rounded Choice Cards (Phone & Email) + Divider + Google Sign-In
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _buildAuthActions(
              auth: auth,
              isAr: isAr,
              isDark: isDark,
              isCompact: isCompact,
            ),
          ),

          // Dev quick entry strictly gated by AppEnvironment.useDevMocks
          if (AppEnvironment.useDevMocks) ...[
            SizedBox(height: isCompact ? 8 : 10),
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
                  color: isDark ? _emeraldBright : _saudiEmerald,
                ),
                label: Text(
                  isAr
                      ? 'دخول سريع لبيئة التطوير'
                      : 'Quick Development Sign-In',
                  style: AppTypography.label(
                    color: isDark ? _emeraldBright : _saudiEmerald,
                  ),
                ),
              ),
            ),
          ],

          SizedBox(height: isCompact ? 12 : 16),

          // Trust Footer inside Card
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
    final trackBg = isDark ? const Color(0xFF0E1F35) : const Color(0xFFF3F6FA);
    final trackBorder =
        isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE3EAF2);

    return Container(
      padding: EdgeInsets.all(isCompact ? 3.5 : 4),
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: trackBorder, width: 1.0),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _buildSegmentTab(
                key: const ValueKey('welcome_login_tab'),
                eyebrow: isAr ? 'أهلاً وسهلاً' : 'Welcome back',
                label: isAr ? 'تسجيل الدخول' : 'Sign In',
                icon: Icons.smartphone_rounded,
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
            SizedBox(width: isCompact ? 4 : 6),
            Expanded(
              child: _buildSegmentTab(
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
        ),
      ),
    );
  }

  Widget _buildSegmentTab({
    required Key key,
    String? eyebrow,
    required String label,
    required IconData icon,
    required bool selected,
    required bool isDark,
    required bool isCompact,
    required VoidCallback onTap,
  }) {
    final activeBg = isDark ? const Color(0xFF1A3A5C) : _deepNavy;
    const activeFg = Colors.white;
    final inactiveFg =
        isDark ? Colors.white.withValues(alpha: 0.82) : _deepNavy;
    final accentColor = isDark ? _emeraldBright : _saudiEmerald;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          constraints: BoxConstraints(minHeight: isCompact ? 52 : 60),
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 6 : 9,
            vertical: isCompact ? 7 : 9,
          ),
          decoration: BoxDecoration(
            color: selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: _deepNavy.withValues(alpha: isDark ? 0.28 : 0.14),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : const [],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: isCompact ? 16 : 18,
                      color: selected ? activeFg : inactiveFg,
                    ),
                    SizedBox(width: isCompact ? 5 : 6),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (eyebrow != null)
                          Text(
                            eyebrow,
                            maxLines: 1,
                            softWrap: false,
                            style: AppTypography.label(
                              color: selected
                                  ? Colors.white.withValues(alpha: 0.80)
                                  : inactiveFg.withValues(alpha: 0.65),
                            ).copyWith(
                              fontSize: isCompact ? 9.5 : 10.5,
                              fontWeight: FontWeight.w500,
                              height: 1.15,
                            ),
                          ),
                        Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          style: AppTypography.label(
                            color: selected ? activeFg : inactiveFg,
                          ).copyWith(
                            fontSize: isCompact ? 12.5 : 13.5,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 5),
              // Thin warm gold active underline pill
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: selected ? (isCompact ? 38 : 48) : 0,
                height: 3.0,
                decoration: BoxDecoration(
                  color: selected ? accentColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAuthActions({
    required AuthProvider auth,
    required bool isAr,
    required bool isDark,
    required bool isCompact,
  }) {
    final emailKey = _isSignUp
        ? const ValueKey('welcome_email_register_btn')
        : const ValueKey('welcome_email_login_btn');
    final googleKey = _isSignUp
        ? const ValueKey('welcome_google_signup_btn')
        : const ValueKey('welcome_google_login_btn');
    final googleLabel = _isSignUp
        ? (isAr ? 'التسجيل عن طريق حساب جوجل' : 'Sign up with Google')
        : (isAr ? 'المتابعة بحساب جوجل' : 'Continue with Google');

    return Column(
      key: ValueKey(_isSignUp ? 'welcome_signup_mode' : 'welcome_login_mode'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (auth.isPhoneAuthAvailable) ...[
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _buildChoiceCard(
                    key: const ValueKey('welcome_phone_btn'),
                    icon: Icons.smartphone_rounded,
                    title: isAr ? 'برقم الجوال' : 'Mobile Number',
                    subtitle: isAr ? 'ادخل رقم هاتفك' : 'Enter your phone',
                    isDark: isDark,
                    isCompact: isCompact,
                    onTap: () => _openPhoneAuth(auth),
                  ),
                ),
                SizedBox(width: isCompact ? 8 : 10),
                Expanded(
                  child: _buildChoiceCard(
                    key: emailKey,
                    icon: Icons.email_outlined,
                    title: isAr ? 'بالبريد الإلكتروني' : 'Email',
                    subtitle:
                        isAr ? 'ادخل بريدك الإلكتروني' : 'Enter your email',
                    isDark: isDark,
                    isCompact: isCompact,
                    onTap: () => _openEmailAuth(auth, isRegister: _isSignUp),
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          _buildChoiceCard(
            key: emailKey,
            icon: Icons.email_outlined,
            title: isAr ? 'بالبريد الإلكتروني' : 'Email',
            subtitle: isAr ? 'ادخل بريدك الإلكتروني' : 'Enter your email',
            isDark: isDark,
            isCompact: isCompact,
            onTap: () => _openEmailAuth(auth, isRegister: _isSignUp),
          ),
          SizedBox(height: isCompact ? 10 : 12),
          _buildSmsUnavailableNotice(
            auth: auth,
            isAr: isAr,
            isDark: isDark,
            isRegister: _isSignUp,
          ),
        ],
        SizedBox(height: isCompact ? 14 : 18),
        _buildOrDivider(isAr: isAr, isDark: isDark),
        SizedBox(height: isCompact ? 14 : 18),
        GoogleSignInButton(
          key: googleKey,
          label: googleLabel,
          isLoading: auth.isLoading,
          isDark: isDark,
          isCompact: isCompact,
          onTap: () => _handleGoogleSignIn(auth, isAr: isAr),
        ),
      ],
    );
  }

  Widget _buildChoiceCard({
    required Key key,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isDark,
    required bool isCompact,
    required VoidCallback onTap,
  }) {
    final bg = isDark ? const Color(0xFF19304D) : Colors.white;
    final fg = isDark ? Colors.white : _deepNavy;
    final iconColor = isDark ? _emeraldBright : _deepNavy;
    final subtitleColor =
        isDark ? Colors.white.withValues(alpha: 0.70) : const Color(0xFF64748B);
    final borderColor =
        isDark ? Colors.white.withValues(alpha: 0.14) : _softBorder;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 8 : 10,
            vertical: isCompact ? 13 : 16,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor, width: 1.1),
            boxShadow: isDark
                ? const []
                : [
                    BoxShadow(
                      color: _deepNavy.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: isCompact ? 18 : 20,
                      color: iconColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      title,
                      maxLines: 1,
                      softWrap: false,
                      style: AppTypography.button(color: fg).copyWith(
                        fontSize: isCompact ? 13 : 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  softWrap: false,
                  style: AppTypography.bodySmall(color: subtitleColor).copyWith(
                    fontSize: isCompact ? 11 : 12,
                    fontWeight: FontWeight.w500,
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
    final linkColor = isDark ? _emeraldBright : _saudiEmerald;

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
    final iconColor =
        isDark ? Colors.white.withValues(alpha: 0.76) : const Color(0xFF64748B);

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.center,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: 16,
            color: iconColor,
          ),
          const SizedBox(width: 6),
          Text(
            isAr ? 'معلوماتك آمنة ومحمية' : 'Your data is safe & protected',
            maxLines: 1,
            softWrap: false,
            style: AppTypography.label(color: textColor).copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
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
                const TextSpan(text: ' · '),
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
                const TextSpan(text: ' · '),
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

/// Paints the glowing Saudi Emerald highway location pins and the sweeping
/// Saudi Emerald Green (#006C35) + crisp canvas arch wave at the bottom of the hero.
class _HeroWaveAndPinsPainter extends CustomPainter {
  const _HeroWaveAndPinsPainter({
    required this.canvasColor,
    required this.isDark,
  });

  final Color canvasColor;
  final bool isDark;

  static const Color _saudiEmerald = Color(0xFFF5A524);
  static const Color _emeraldBright = Color(0xFFF7B928);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Glowing Saudi Emerald location pins on the highway
    _drawEmeraldPin(
      canvas,
      tip: Offset(w * 0.11, h * 0.78),
      radius: 9.5,
      fillColor: _emeraldBright,
    );
    _drawEmeraldPin(
      canvas,
      tip: Offset(w * 0.44, h * 0.85),
      radius: 6.5,
      fillColor: _saudiEmerald,
    );

    // Saudi Emerald Green sweeping accent ribbon along the left-to-center curve
    final emeraldWave = Path()
      ..moveTo(0, h * 0.77)
      ..cubicTo(
        w * 0.22,
        h * 0.84,
        w * 0.46,
        h * 0.98,
        w * 0.72,
        h * 0.96,
      )
      ..lineTo(w, h * 0.90)
      ..lineTo(w, h + 1)
      ..lineTo(0, h + 1)
      ..close();

    canvas.drawPath(
      emeraldWave,
      Paint()
        ..color = isDark ? _emeraldBright : _saudiEmerald
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Crisp canvas arch wave cleanly transitioning hero into the background
    final canvasWave = Path()
      ..moveTo(0, h * 0.83)
      ..cubicTo(
        w * 0.25,
        h * 0.90,
        w * 0.56,
        h * 1.01,
        w,
        h * 0.84,
      )
      ..lineTo(w, h + 1)
      ..lineTo(0, h + 1)
      ..close();

    canvas.drawPath(
      canvasWave,
      Paint()
        ..color = canvasColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  void _drawEmeraldPin(
    Canvas canvas, {
    required Offset tip,
    required double radius,
    required Color fillColor,
  }) {
    final center = Offset(tip.dx, tip.dy - radius * 1.85);

    // Subtle warm gold halo
    canvas.drawCircle(
      center,
      radius * 1.55,
      Paint()
        ..color = _emeraldBright.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    final pinPath = Path()
      ..moveTo(tip.dx, tip.dy)
      ..cubicTo(
        tip.dx - radius * 1.15,
        tip.dy - radius * 0.85,
        tip.dx - radius,
        center.dy - radius * 0.2,
        tip.dx - radius,
        center.dy,
      )
      ..arcToPoint(
        Offset(tip.dx + radius, center.dy),
        radius: Radius.circular(radius),
        clockwise: true,
      )
      ..cubicTo(
        tip.dx + radius,
        center.dy - radius * 0.2,
        tip.dx + radius * 1.15,
        tip.dy - radius * 0.85,
        tip.dx,
        tip.dy,
      )
      ..close();

    canvas.drawPath(
      pinPath,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    canvas.drawCircle(
      center,
      radius * 0.40,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _HeroWaveAndPinsPainter oldDelegate) =>
      oldDelegate.canvasColor != canvasColor || oldDelegate.isDark != isDark;
}

/// Paints the subtle map-grid & emerald pin watermarks, bottom Riyadh skyline
/// silhouette, and sweeping Deep Navy (#0A2240) + Saudi Emerald (#006C35)
/// bottom-left corner ribbon.
class _SaudiBackdropCanvasPainter extends CustomPainter {
  const _SaudiBackdropCanvasPainter({required this.isDark});

  final bool isDark;

  static const Color _navy = Color(0xFF0A2240);
  static const Color _saudiEmerald = Color(0xFFF5A524);
  static const Color _emeraldBright = Color(0xFFF7B928);

  @override
  void paint(Canvas canvas, Size size) {
    _paintSubtleMapWatermarks(canvas, size);
    _paintRiyadhSkyline(canvas, size);
    _paintBottomLeftRibbon(canvas, size);
  }

  void _paintSubtleMapWatermarks(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final gridColor = isDark
        ? Colors.white.withValues(alpha: 0.03)
        : const Color(0xFFCBD5E1).withValues(alpha: 0.28);
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;

    // Soft diagonal street lines flanking the floating auth card
    canvas.drawLine(Offset(0, h * 0.34), Offset(w * 0.24, h * 0.56), gridPaint);
    canvas.drawLine(Offset(0, h * 0.48), Offset(w * 0.18, h * 0.68), gridPaint);
    canvas.drawLine(Offset(w, h * 0.32), Offset(w * 0.78, h * 0.54), gridPaint);
    canvas.drawLine(Offset(w, h * 0.46), Offset(w * 0.82, h * 0.68), gridPaint);

    // Subtle floating slate-gray map pins near the canvas edges (matching mockup)
    final pinColor = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : const Color(0xFF8FA1B5).withValues(alpha: 0.52);

    _drawWatermarkPin(canvas, Offset(w * 0.055, h * 0.45), 9.0, pinColor);
    _drawWatermarkPin(canvas, Offset(w * 0.945, h * 0.38), 8.0, pinColor);
    _drawWatermarkPin(canvas, Offset(w * 0.94, h * 0.86), 9.5, pinColor);
  }

  void _drawWatermarkPin(
    Canvas canvas,
    Offset tip,
    double radius,
    Color color,
  ) {
    final center = Offset(tip.dx, tip.dy - radius * 1.8);
    final pinPath = Path()
      ..moveTo(tip.dx, tip.dy)
      ..cubicTo(
        tip.dx - radius * 1.15,
        tip.dy - radius * 0.8,
        tip.dx - radius,
        center.dy - radius * 0.2,
        tip.dx - radius,
        center.dy,
      )
      ..arcToPoint(
        Offset(tip.dx + radius, center.dy),
        radius: Radius.circular(radius),
        clockwise: true,
      )
      ..cubicTo(
        tip.dx + radius,
        center.dy - radius * 0.2,
        tip.dx + radius * 1.15,
        tip.dy - radius * 0.8,
        tip.dx,
        tip.dy,
      )
      ..close();

    final holePath = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius * 0.40));

    canvas.drawPath(
      Path.combine(PathOperation.difference, pinPath, holePath),
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  void _paintRiyadhSkyline(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final baseY = h * 0.94;
    final skylineH = math.min(h * 0.12, 96.0);

    final skylineColor = isDark
        ? Colors.white.withValues(alpha: 0.05)
        : const Color(0xFF94A3B8).withValues(alpha: 0.18);
    final skylinePaint = Paint()
      ..color = skylineColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    void drawTower(
      double xFrac,
      double widthFrac,
      double heightFrac, {
      double slantTop = 0,
    }) {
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

    drawTower(0.08, 0.032, 0.34);
    drawTower(0.12, 0.038, 0.56, slantTop: 6);
    drawTower(0.17, 0.030, 0.42);
    drawTower(0.21, 0.036, 0.68, slantTop: -6);

    // Kingdom Centre Tower
    final kcX = w * 0.43;
    final kcW = math.max(w * 0.052, 20.0);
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

    drawTower(0.30, 0.032, 0.48);
    drawTower(0.35, 0.040, 0.62, slantTop: 7);
    drawTower(0.51, 0.030, 0.44);
    drawTower(0.56, 0.036, 0.54);

    // Al Faisaliyah Tower
    final afX = w * 0.65;
    final afW = math.max(w * 0.044, 16.0);
    final afH = skylineH * 0.90;
    final afPath = Path()
      ..moveTo(afX, baseY)
      ..lineTo(afX + afW * 0.5, baseY - afH)
      ..lineTo(afX + afW, baseY)
      ..close();
    canvas.drawPath(afPath, skylinePaint);
    canvas.drawCircle(
      Offset(afX + afW * 0.5, baseY - afH * 0.78),
      afW * 0.19,
      skylinePaint,
    );

    drawTower(0.73, 0.034, 0.58, slantTop: -6);
    drawTower(0.79, 0.030, 0.42);
    drawTower(0.84, 0.036, 0.50, slantTop: 5);
  }

  void _paintBottomLeftRibbon(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final ribbonW = math.min(w * 0.52, 320.0);
    final ribbonH = math.min(h * 0.095, 84.0);

    // Saudi Emerald Green (#006C35) top edge wave
    final emeraldPath = Path()
      ..moveTo(0, h - ribbonH)
      ..cubicTo(
        ribbonW * 0.34,
        h - ribbonH * 0.92,
        ribbonW * 0.70,
        h - ribbonH * 0.30,
        ribbonW * 1.06,
        h,
      )
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      emeraldPath,
      Paint()
        ..color = isDark ? _emeraldBright : _saudiEmerald
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Deep Navy (#0A2240) sweeping base wave
    final navyPath = Path()
      ..moveTo(0, h - ribbonH * 0.68)
      ..cubicTo(
        ribbonW * 0.32,
        h - ribbonH * 0.62,
        ribbonW * 0.66,
        h - ribbonH * 0.14,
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
  bool shouldRepaint(covariant _SaudiBackdropCanvasPainter oldDelegate) =>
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
