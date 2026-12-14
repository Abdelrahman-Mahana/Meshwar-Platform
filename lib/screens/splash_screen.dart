import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_colors.dart';
import '../core/constants/app_dimens.dart';
import '../core/constants/app_typography.dart';
import '../core/localization/app_strings.dart';
import '../core/widgets/brand_logo.dart';
import '../core/widgets/mashwar_animations.dart';
import '../state/auth_provider.dart';
import 'auth/welcome_screen.dart';
import 'main_nav_shell.dart';

const Color _kSaudiCanvasLight = Color(0xFFF4F7FB);
const Color _kSaudiCanvasDark = Color(0xFF0A1626);
const Color _kSaudiSurfaceLight = Color(0xFFFFFFFF);
const Color _kSaudiSurfaceDark = Color(0xFF13263E);
const Color _kSaudiNavy = Color(0xFF0A2240);
const Color _kSaudiGold = Color(0xFFF5A524);
const Color _kSaudiBorder = Color(0xFFDCE4EE);
const Color _kSaudiBorderDark = Color(0xFF233B59);

class SplashScreen extends StatefulWidget {
  final Duration splashDuration;
  final bool restoreSession;

  const SplashScreen({
    super.key,
    this.splashDuration = Duration.zero,
    this.restoreSession = true,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _navTimer;
  AuthProvider? _watchedAuth;
  bool _minSplashElapsed = false;
  bool _authCheckCompleted = false;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _navTimer = Timer(widget.splashDuration, () {
      _minSplashElapsed = true;
      _tryNavigate();
    });

    Future.microtask(_resolveAuthState);
  }

  Future<void> _resolveAuthState() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();

    if (!widget.restoreSession || auth.status == AuthStatus.authenticated) {
      _authCheckCompleted = true;
      _tryNavigate();
      return;
    }

    if (auth.isLoading) {
      _watchedAuth = auth;
      auth.addListener(_onWatchedAuthChanged);
      return;
    }

    if (auth.status == AuthStatus.unauthenticated) {
      await auth.restoreSession();
    }

    if (mounted) {
      _authCheckCompleted = true;
      _tryNavigate();
    }
  }

  void _onWatchedAuthChanged() {
    final auth = _watchedAuth;
    if (auth == null) return;
    if (!auth.isLoading) {
      auth.removeListener(_onWatchedAuthChanged);
      _watchedAuth = null;
      _authCheckCompleted = true;
      _tryNavigate();
    }
  }

  void _tryNavigate() {
    if (!mounted ||
        _hasNavigated ||
        !_minSplashElapsed ||
        !_authCheckCompleted) {
      return;
    }
    final auth = context.read<AuthProvider>();
    if (auth.isLoading) return;

    _hasNavigated = true;
    final destination = auth.status == AuthStatus.authenticated
        ? const MainNavShell()
        : const WelcomeScreen();
    Navigator.of(context).pushReplacement(
      MashwarPageRoute(builder: (_) => destination),
    );
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _watchedAuth?.removeListener(_onWatchedAuthChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _kSaudiCanvasDark : _kSaudiCanvasLight;
    final surfaceBg = isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight;
    final borderColor = isDark ? _kSaudiBorderDark : _kSaudiBorder;
    final secondaryText =
        isDark ? Colors.white.withValues(alpha: 0.72) : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: canvasBg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimens.space24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 20,
                  ),
                  decoration: BoxDecoration(
                    color: surfaceBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderColor, width: 1.0),
                    boxShadow: [
                      BoxShadow(
                        color: _kSaudiNavy.withValues(
                          alpha: isDark ? 0.22 : 0.05,
                        ),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: BrandLogo(
                    fontSize: 30,
                    showEnglish: false,
                    isLight: isDark,
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 124,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0.2, end: 1.0),
                      duration: widget.splashDuration == Duration.zero
                          ? const Duration(milliseconds: 240)
                          : widget.splashDuration,
                      curve: Curves.easeOutCubic,
                      builder: (context, progress, _) {
                        return LinearProgressIndicator(
                          value: progress,
                          minHeight: 3.0,
                          backgroundColor: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : borderColor,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            _kSaudiGold,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: AppDimens.space12),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    isAr ? 'جاري التحميل...' : 'Loading...',
                    style: AppTypography.bodySmall(color: secondaryText)
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: AppDimens.space32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
