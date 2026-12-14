import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/alert_banner.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../state/auth_provider.dart';
import '../main_nav_shell.dart';
import 'email_input_screen.dart';
import 'profile_setup_screen.dart';

/// Executive 6-digit OTP Verification Screen.
class OtpVerificationScreen extends StatefulWidget {
  final String? email;

  const OtpVerificationScreen({super.key, this.email});

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  static const Color _deepNavy = Color(0xFF0A2240);
  static const Color _warmGold = Color(0xFFF5A524);
  static const Color _lightCanvas = Color(0xFFF4F7FB);
  static const Color _darkCanvas = Color(0xFF0A1626);
  static const Color _cardDark = Color(0xFF13263E);
  static const Color _softBorder = Color(0xFFDCE4EE);
  static const Color _inputFillLight = Color(0xFFF8FAFC);
  static const Color _inputFillDark = Color(0xFF0E1F35);

  final TextEditingController _otpController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  String? _errorMessage;
  bool _isFocused = false;

  /// Normalizes Arabic-Indic numerals (٠-٩) and Eastern Arabic numerals to standard 0-9 digits.
  static String normalizeDigits(String input) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const easternDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var result = input;
    for (int i = 0; i < 10; i++) {
      result = result.replaceAll(arabicDigits[i], '$i');
      result = result.replaceAll(easternDigits[i], '$i');
    }
    return result.replaceAll(RegExp(r'[^0-9]'), '');
  }

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (mounted) {
        setState(() => _isFocused = _focusNode.hasFocus);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _otpController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onCodeChanged(String rawVal, bool isAr) {
    final normalized = normalizeDigits(rawVal);

    if (normalized != rawVal) {
      _otpController.value = TextEditingValue(
        text: normalized,
        selection: TextSelection.collapsed(offset: normalized.length),
      );
    }

    setState(() => _errorMessage = null);

    if (normalized.length == 6) {
      _focusNode.unfocus();
      _verify(isAr);
    }
  }

  Future<void> _verify(bool isAr) async {
    final auth = context.read<AuthProvider>();
    if (auth.isLoading || auth.isLocked) return;

    final code = _otpController.text.trim();
    if (code.length < 6) {
      setState(() {
        _errorMessage = isAr
            ? 'الرجاء إدخال الكود كاملاً (6 أرقام)'
            : 'Please enter full 6-digit code';
      });
      return;
    }

    final isEmailMode = widget.email != null && widget.email!.isNotEmpty;
    final success = isEmailMode
        ? await auth.verifyEmailOtp(code)
        : await auth.verifyOtp(code);
    if (success && mounted) {
      if (auth.isAuthenticated) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainNavShell()),
          (_) => false,
        );
      } else {
        Navigator.of(context).push(
          MashwarPageRoute(builder: (_) => const ProfileSetupScreen()),
        );
      }
    } else if (mounted) {
      final mappedMsg = auth.lastAuthException?.localizedMessage(isArabic: isAr);
      final isInvalidCode =
          auth.lastAuthException?.code == 'invalid-verification-code';
      setState(() {
        if (mappedMsg != null && !isInvalidCode) {
          _errorMessage = mappedMsg;
        } else {
          _errorMessage = isAr
              ? 'الكود غير صحيح. المتبقي ${auth.otpAttemptsLeft} محاولات'
              : 'Invalid code. ${auth.otpAttemptsLeft} attempts remaining';
        }
      });
    }
  }

  Future<void> _handleResend(
    AuthProvider auth,
    bool isEmailMode,
    bool isAr,
  ) async {
    if (auth.isLoading) return;
    setState(() => _errorMessage = null);

    final ok = isEmailMode
        ? await auth.sendEmailOtp(widget.email!)
        : await auth.sendOtp(auth.phoneNumber);
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _errorMessage = auth.localizedError(isArabic: isAr) ??
            (isAr
                ? 'تعذّر إعادة إرسال الرمز حالياً.'
                : 'Unable to resend verification code right now.');
      });
    }
  }

  String _formatMaskedPhone(String? raw) {
    if (raw == null || raw.isEmpty) return '+966 5523 ****';
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 9) {
      final prefix = digits.substring(0, 4);
      return '+966 $prefix *****';
    }
    if (digits.length == 8) {
      final prefix = digits.substring(0, 4);
      return '+966 $prefix ****';
    }
    if (digits.length >= 10) {
      final prefix = digits.substring(0, 4);
      final suffix = digits.substring(digits.length - 4);
      return '$prefix *** $suffix';
    }
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isAr = context.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasColor = isDark ? _darkCanvas : _lightCanvas;
    final cardColor = isDark ? _cardDark : Colors.white;
    final cardBorder =
        isDark ? Colors.white.withValues(alpha: 0.12) : _softBorder;
    final primaryText = isDark ? Colors.white : _deepNavy;
    final secondaryText =
        isDark ? Colors.white.withValues(alpha: 0.72) : AppColors.textSecondary;
    final isEmailMode = widget.email != null && widget.email!.isNotEmpty;
    final targetDestination =
        isEmailMode ? widget.email! : _formatMaskedPhone(auth.phoneNumber);

    return Scaffold(
      backgroundColor: canvasColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 60,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: BrandLogo(fontSize: 20, isLight: isDark),
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(start: 14),
          child: Center(
            child: Material(
              color: cardColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: cardBorder, width: 1.0),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  context.read<AuthProvider>().clearError();
                  Navigator.of(context).maybePop();
                },
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: primaryText,
                    size: 18,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
              child: MashwarFadeSlideIn(
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: cardBorder, width: 1.0),
                    boxShadow: [
                      BoxShadow(
                        color: isDark
                            ? Colors.black.withValues(alpha: 0.30)
                            : _deepNavy.withValues(alpha: 0.06),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildStepIndicator(
                        currentStep: 2,
                        totalSteps: 4,
                        stepTitle: isAr ? 'رمز التحقق الآمن' : 'Security Code',
                        isAr: isAr,
                        isDark: isDark,
                        primaryText: primaryText,
                        secondaryText: secondaryText,
                      ),
                      const SizedBox(height: 18),

                      Text(
                        isAr ? 'أدخل رمز التحقق' : 'Enter Code',
                        style: AppTypography.largeTitle(color: primaryText)
                            .copyWith(fontSize: 22, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Container(
                          width: 40,
                          height: 3,
                          decoration: BoxDecoration(
                            color: _warmGold,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      _buildDestinationSubtitle(
                        targetDestination,
                        isAr,
                        isDark: isDark,
                        primaryText: primaryText,
                        secondaryText: secondaryText,
                      ),
                      const SizedBox(height: 20),

                      if (_errorMessage != null) ...[
                        AlertBanner(
                          message: _errorMessage!,
                          type: AlertBannerType.danger,
                        ),
                        const SizedBox(height: 14),
                      ],

                      if (auth.isLocked) ...[
                        AlertBanner(
                          message: isAr
                              ? 'تم إيقاف المحاولات مؤقتاً لتكرار الخطأ. جرّب بعد 15 دقيقة'
                              : 'Attempts temporarily locked. Try after 15 mins',
                          type: AlertBannerType.danger,
                        ),
                        const SizedBox(height: 14),
                      ],

                      _buildOtpInputStack(isAr, isDark: isDark),
                      const SizedBox(height: 16),

                      _buildResendSection(
                        auth,
                        isEmailMode,
                        isAr,
                        primaryText: primaryText,
                        secondaryText: secondaryText,
                      ),

                      const SizedBox(height: 22),

                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: MashwarButton(
                          height: 52,
                          text: isAr ? 'تأكيد' : 'Confirm',
                          isLoading: auth.isLoading,
                          onPressed: auth.isLocked ? null : () => _verify(isAr),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton.icon(
                          key: const ValueKey('otp_switch_to_email_btn'),
                          icon: Icon(
                            Icons.mail_outline_rounded,
                            size: 17,
                            color: primaryText,
                          ),
                          onPressed: () {
                            auth.clearError();
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (_) => const EmailInputScreen(
                                  initialIsRegister: false,
                                ),
                              ),
                            );
                          },
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              isAr
                                  ? 'المتابعة بالبريد الإلكتروني وكلمة المرور'
                                  : 'Sign in with Email & Password instead',
                              style: AppTypography.label(color: primaryText)
                                  .copyWith(
                                decoration: TextDecoration.underline,
                                fontWeight: FontWeight.w700,
                              ),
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
      ),
    );
  }

  Widget _buildStepIndicator({
    required int currentStep,
    required int totalSteps,
    required String stepTitle,
    required bool isAr,
    required bool isDark,
    required Color primaryText,
    required Color secondaryText,
  }) {
    final trackColor =
        isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE7EEF6);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  stepTitle,
                  style: AppTypography.label(color: primaryText).copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              isAr
                  ? 'الخطوة $currentStep من $totalSteps'
                  : 'Step $currentStep of $totalSteps',
              style: AppTypography.label(color: secondaryText).copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: List.generate(totalSteps, (index) {
            final isActive = index < currentStep;
            return Expanded(
              child: Container(
                height: 4,
                margin: EdgeInsetsDirectional.only(
                  end: index < totalSteps - 1 ? 6 : 0,
                ),
                decoration: BoxDecoration(
                  color: isActive ? _warmGold : trackColor,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildDestinationSubtitle(
    String targetDestination,
    bool isAr, {
    required bool isDark,
    required Color primaryText,
    required Color secondaryText,
  }) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          isAr ? 'أرسلنا رمزاً من 6 أرقام إلى ' : 'We sent a 6-digit code to ',
          style: AppTypography.bodySecondary(color: secondaryText),
        ),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            targetDestination,
            style: AppTypography.bodySecondary(color: primaryText)
                .copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () {
            context.read<AuthProvider>().clearError();
            Navigator.of(context).maybePop();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Text(
              isAr ? 'تغيير' : 'Edit',
              style: AppTypography.label(
                color: isDark ? _warmGold : _deepNavy,
              ).copyWith(
                decoration: TextDecoration.underline,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOtpInputStack(bool isAr, {required bool isDark}) {
    return Stack(
      alignment: Alignment.center,
      children: [
        IgnorePointer(
          child: ExcludeSemantics(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                children: List.generate(6, (index) {
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: index < 5 ? 6 : 0),
                      child: _buildVisualCell(index, isDark: isDark),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: Opacity(
            opacity: 0.01,
            child: TextField(
              controller: _otpController,
              focusNode: _focusNode,
              keyboardType: TextInputType.number,
              maxLength: 6,
              cursorColor: Colors.transparent,
              showCursor: false,
              style: const TextStyle(color: Colors.transparent, fontSize: 16),
              enableInteractiveSelection: true,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹]')),
              ],
              decoration: const InputDecoration(
                counterText: '',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.zero,
              ),
              onChanged: (val) => _onCodeChanged(val, isAr),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResendSection(
    AuthProvider auth,
    bool isEmailMode,
    bool isAr, {
    required Color primaryText,
    required Color secondaryText,
  }) {
    return Center(
      child: auth.resendCountdown > 0
          ? FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 16,
                    color: secondaryText,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isAr
                        ? 'إعادة إرسال الرمز بعد 00:${auth.resendCountdown.toString().padLeft(2, "0")}'
                        : 'Resend code in 00:${auth.resendCountdown.toString().padLeft(2, "0")}',
                    style: AppTypography.bodySecondary(color: secondaryText),
                  ),
                ],
              ),
            )
          : TextButton.icon(
              icon: Icon(
                Icons.refresh_rounded,
                size: 18,
                color: primaryText,
              ),
              onPressed: () => _handleResend(auth, isEmailMode, isAr),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  isAr ? 'إعادة إرسال الرمز' : 'Resend Code',
                  style: AppTypography.body(color: primaryText)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
    );
  }

  Widget _buildVisualCell(int index, {required bool isDark}) {
    final code = _otpController.text;
    final hasChar = index < code.length;
    final char = hasChar ? code[index] : '';
    final isCurrentActive =
        _isFocused && (index == code.length || (index == 5 && code.length == 6));
    final hasError = _errorMessage != null;
    final activeBorder = isDark ? _warmGold : _deepNavy;
    final idleBorder =
        isDark ? Colors.white.withValues(alpha: 0.14) : _softBorder;
    final digitColor = hasError
        ? AppColors.danger
        : (isDark ? Colors.white : _deepNavy);

    Color borderColor;
    double borderWidth;
    Color bgColor;

    if (hasError) {
      borderColor = AppColors.danger;
      borderWidth = AppDimens.borderWidthError;
      bgColor = isDark
          ? AppColors.danger.withValues(alpha: 0.16)
          : AppColors.dangerBg;
    } else if (isCurrentActive) {
      borderColor = activeBorder;
      borderWidth = AppDimens.borderWidthFocused;
      bgColor = isDark ? _cardDark : Colors.white;
    } else if (hasChar) {
      borderColor = activeBorder;
      borderWidth = AppDimens.borderWidth;
      bgColor = isDark ? _cardDark : Colors.white;
    } else {
      borderColor = idleBorder;
      borderWidth = AppDimens.borderWidth;
      bgColor = isDark ? _inputFillDark : _inputFillLight;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      constraints: const BoxConstraints(minHeight: 56, maxWidth: 48),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      alignment: Alignment.center,
      child: Text(
        char,
        textAlign: TextAlign.center,
        style: AppTypography.title(color: digitColor).copyWith(
          fontSize: 21,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
