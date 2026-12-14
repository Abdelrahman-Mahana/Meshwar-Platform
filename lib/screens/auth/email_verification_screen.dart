import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../state/auth_provider.dart';
import '../main_nav_shell.dart';
import 'profile_setup_screen.dart';

/// Executive Saudi post-signup Email Verification screen shown after
/// live Firebase registration (`AuthProvider.registerWithEmail`).
class EmailVerificationScreen extends StatefulWidget {
  final String email;
  final bool isNewRegistration;

  const EmailVerificationScreen({
    super.key,
    required this.email,
    this.isNewRegistration = true,
  });

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  static const int _resendCooldownDuration = 60;
  static const Duration _autoPollInterval = Duration(seconds: 4);

  Timer? _pollTimer;
  Timer? _cooldownTimer;

  int _cooldownSeconds = 0;
  bool _isChecking = false;
  bool _isResending = false;
  bool _navigated = false;
  String? _gentleNotice;
  String? _successBanner;
  String? _errorBanner;

  @override
  void initState() {
    super.initState();
    final isWidgetTestHarness =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!isWidgetTestHarness) {
      _pollTimer = Timer.periodic(_autoPollInterval, (_) {
        unawaited(_pollVerificationSilently());
      });
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _navigateIntoApp(AuthProvider auth) {
    if (_navigated || !mounted) return;
    _navigated = true;
    _pollTimer?.cancel();
    _cooldownTimer?.cancel();

    final Widget destination = auth.needsProfileSetup
        ? ProfileSetupScreen(isNewRegistration: widget.isNewRegistration)
        : const MainNavShell();

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => destination),
      (route) => false,
    );
  }

  Future<void> _pollVerificationSilently() async {
    if (!mounted || _navigated || _isChecking || _isResending) return;
    final auth = context.read<AuthProvider>();
    if (auth.isLoading) return;

    _isChecking = true;
    try {
      final verified = await auth.checkEmailVerified();
      if (!mounted || _navigated) return;
      if (verified) {
        _navigateIntoApp(auth);
      }
    } finally {
      _isChecking = false;
    }
  }

  Future<void> _handleCheckVerified(bool isAr) async {
    if (_isChecking || _navigated) return;
    final auth = context.read<AuthProvider>();
    if (auth.isLoading) return;

    auth.clearError();
    setState(() {
      _isChecking = true;
      _gentleNotice = null;
      _successBanner = null;
      _errorBanner = null;
    });

    try {
      final verified = await auth.checkEmailVerified();
      if (!mounted || _navigated) return;
      if (verified) {
        _navigateIntoApp(auth);
        return;
      }

      final providerErr = auth.localizedError(isArabic: isAr);
      setState(() {
        if (providerErr != null && providerErr.isNotEmpty) {
          _errorBanner = providerErr;
        } else {
          _gentleNotice = isAr
              ? 'لم يتم تأكيد الرابط بعد — افتح الرسالة في بريدك واضغط رابط التفعيل ثم حاول مرة أخرى.'
              : 'Your email is not verified yet — open the message in your inbox, tap the verification link, and try again.';
        }
      });
    } finally {
      if (mounted) {
        setState(() => _isChecking = false);
      }
    }
  }

  void _startResendCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = _resendCooldownDuration);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds--);
      }
    });
  }

  Future<void> _handleResendVerification(bool isAr) async {
    if (_cooldownSeconds > 0 || _isResending || _navigated) return;
    final auth = context.read<AuthProvider>();
    if (auth.isLoading) return;

    auth.clearError();
    setState(() {
      _isResending = true;
      _gentleNotice = null;
      _successBanner = null;
      _errorBanner = null;
    });

    try {
      final ok = await auth.sendEmailVerification();
      if (!mounted) return;
      if (ok) {
        _startResendCooldown();
        setState(() {
          _successBanner = isAr
              ? 'تم إعادة إرسال رسالة التأكيد إلى ${widget.email}.'
              : 'Verification email resent to ${widget.email}.';
        });
      } else {
        setState(() {
          _errorBanner = auth.localizedError(isArabic: isAr) ??
              (isAr
                  ? 'تعذر إعادة إرسال رسالة التأكيد حالياً. حاول مرة أخرى.'
                  : 'Could not resend verification email right now. Please try again.');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isAr = context.isArabic;

    final resendLabel = _cooldownSeconds > 0
        ? (isAr
            ? 'إعادة إرسال رسالة التأكيد ($_cooldownSeconds ث)'
            : 'Resend Verification Email (${_cooldownSeconds}s)')
        : (isAr
            ? 'إعادة إرسال رسالة التأكيد'
            : 'Resend Verification Email');

    return Scaffold(
      backgroundColor: context.mwPage,
      appBar: AppBar(
        backgroundColor: context.mwCard,
        elevation: 0,
        toolbarHeight: 48,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.slateBorder),
        ),
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.navy,
            size: 20,
          ),
          onPressed: () {
            context.read<AuthProvider>().clearError();
            Navigator.of(context).maybePop();
          },
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.space20,
                vertical: AppDimens.space16,
              ),
              child: Container(
                padding: const EdgeInsets.all(AppDimens.space24),
                decoration: BoxDecoration(
                  color: context.mwCard,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.slateBorder,
                    width: AppDimens.borderWidth,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: BrandLogo(fontSize: 22)),
                    const SizedBox(height: 20),
                    Center(
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: AppColors.tealSurface,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.teal.withValues(alpha: 0.28),
                            width: 1.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.mark_email_read_outlined,
                          color: AppColors.teal,
                          size: 36,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      isAr ? 'تأكيد البريد الإلكتروني' : 'Verify Your Email',
                      textAlign: TextAlign.center,
                      style: AppTypography.largeTitle(color: context.mwText).copyWith(fontSize: 22),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isAr
                          ? 'أرسلنا رسالة تأكيد إلى ${widget.email}. افتح بريدك (أو الرسائل غير المرغوب فيها Spam) واضغط رابط التفعيل ثم اضغط الزر أدناه للدخول مباشرة.'
                          : 'We sent a verification email to ${widget.email}. Open your inbox (or Spam folder), tap the verification link, then tap the button below to continue.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySecondary(color: context.mwText).copyWith(
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (_gentleNotice != null) ...[
                      Container(
                        key: const ValueKey('email_verify_notice_banner'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.warningBg,
                          borderRadius:
                              BorderRadius.circular(AppDimens.radiusAlert),
                          border: Border.all(
                            color: AppColors.warning.withValues(alpha: 0.35),
                            width: AppDimens.borderWidth,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              color: AppColors.warning,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _gentleNotice!,
                                style: AppTypography.label(
                                  color: AppColors.navy,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    if (_successBanner != null) ...[
                      Container(
                        key: const ValueKey('email_verify_success_banner'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.tealSurface,
                          borderRadius:
                              BorderRadius.circular(AppDimens.radiusAlert),
                          border: Border.all(
                            color: AppColors.teal.withValues(alpha: 0.35),
                            width: AppDimens.borderWidth,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.teal,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _successBanner!,
                                style: AppTypography.label(
                                  color: AppColors.navy,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    if (_errorBanner != null) ...[
                      Container(
                        key: const ValueKey('email_verify_error_banner'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.dangerBg,
                          borderRadius:
                              BorderRadius.circular(AppDimens.radiusAlert),
                          border: Border.all(
                            color: AppColors.danger.withValues(alpha: 0.4),
                            width: AppDimens.borderWidth,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.danger,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorBanner!,
                                style: AppTypography.label(
                                  color: AppColors.navy,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    const SizedBox(height: 4),
                    MashwarButton(
                      key: const ValueKey('email_verify_check_btn'),
                      text: isAr
                          ? 'تم التفعيل — دخول الآن'
                          : "I've Verified — Continue",
                      isLoading: _isChecking || (auth.isLoading && !_isResending),
                      onPressed: () => _handleCheckVerified(isAr),
                    ),
                    const SizedBox(height: 12),
                    MashwarButton(
                      key: const ValueKey('email_verify_resend_btn'),
                      text: resendLabel,
                      variant: MashwarButtonVariant.secondary,
                      isLoading: _isResending,
                      onPressed: _cooldownSeconds > 0
                          ? null
                          : () => _handleResendVerification(isAr),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        key: const ValueKey('email_verify_change_email_btn'),
                        onPressed: () {
                          context.read<AuthProvider>().clearError();
                          Navigator.of(context).maybePop();
                        },
                        child: Text(
                          isAr
                              ? 'تعديل البريد الإلكتروني'
                              : 'Change Email Address',
                          style: AppTypography.bodySecondary(
                            color: AppColors.navy,
                          ).copyWith(
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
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
}
