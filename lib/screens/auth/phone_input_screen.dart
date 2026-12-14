import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_environment.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../state/auth_provider.dart';
import 'email_input_screen.dart';
import 'otp_verification_screen.dart';

/// Executive Phone Number input screen for +966 SMS OTP verification.
class PhoneInputScreen extends StatefulWidget {
  const PhoneInputScreen({super.key});

  @override
  State<PhoneInputScreen> createState() => _PhoneInputScreenState();
}

class _PhoneInputScreenState extends State<PhoneInputScreen> {
  static const Color _deepNavy = Color(0xFF0A2240);
  static const Color _warmGold = Color(0xFFF5A524);
  static const Color _lightCanvas = Color(0xFFF4F7FB);
  static const Color _darkCanvas = Color(0xFF0A1626);
  static const Color _cardDark = Color(0xFF13263E);
  static const Color _softBorder = Color(0xFFDCE4EE);
  static const Color _inputFillLight = Color(0xFFF8FAFC);
  static const Color _inputFillDark = Color(0xFF0E1F35);

  final TextEditingController _phoneController = TextEditingController(
    text: (AppEnvironment.isFirebaseRuntimeActive && !AppEnvironment.useDevMocks)
        ? ''
        : '552345678',
  );
  final FocusNode _focusNode = FocusNode();
  String? _errorText;
  bool _isFocused = false;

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
      if (mounted) setState(() => _isFocused = _focusNode.hasFocus);
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit(bool isAr) async {
    final auth = context.read<AuthProvider>();
    if (auth.isLoading) return;

    final phone = normalizeDigits(_phoneController.text.trim());
    if (phone != _phoneController.text) {
      _phoneController.value = TextEditingValue(
        text: phone,
        selection: TextSelection.collapsed(offset: phone.length),
      );
    }

    final bool isValidSaudi = RegExp(r'^5[0-9]{8}$').hasMatch(phone);
    if (!isValidSaudi) {
      setState(() {
        _errorText = isAr
            ? 'يرجى إدخال رقم جوال سعودي صحيح (9 أرقام يبدأ بـ 5)'
            : 'Phone must be 9 digits starting with 5 (e.g. 55 234 5678)';
      });
      return;
    }

    setState(() {
      _errorText = null;
    });

    final success = await auth.sendOtp(phone);
    if (!mounted) return;
    if (success) {
      Navigator.of(context).push(
        MashwarPageRoute(builder: (_) => const OtpVerificationScreen()),
      );
    } else {
      setState(() {
        _errorText = auth.localizedError(isArabic: isAr) ??
            (isAr
                ? 'تعذّر إرسال رمز التحقق عبر SMS. يرجى المحاولة بالبريد الإلكتروني وكلمة المرور.'
                : 'Unable to send SMS verification code. Please sign in with Email & Password.');
      });
    }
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
    final hasError = _errorText != null && _errorText!.isNotEmpty;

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
                child: Tooltip(
                  message: isAr ? 'رجوع' : 'Back',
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
                        currentStep: 1,
                        totalSteps: 4,
                        stepTitle:
                            isAr ? 'تأكيد الجوال' : 'Phone Verification',
                        isAr: isAr,
                        isDark: isDark,
                        primaryText: primaryText,
                        secondaryText: secondaryText,
                      ),
                      const SizedBox(height: 18),

                      Text(
                        isAr ? 'أدخل رقم جوالك' : 'Enter your mobile number',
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
                      Text(
                        isAr
                            ? 'سنرسل لك رمز تحقق عبر رسالة SMS'
                            : 'We will send you a verification code via SMS',
                        style:
                            AppTypography.bodySecondary(color: secondaryText),
                      ),
                      const SizedBox(height: 20),

                      Text(
                        isAr ? 'رقم الجوال' : 'Mobile Phone Number',
                        style: AppTypography.label(color: primaryText),
                      ),
                      const SizedBox(height: 8),

                      _buildPhoneInputField(
                        hasError: hasError,
                        isAr: isAr,
                        isDark: isDark,
                        primaryText: primaryText,
                        secondaryText: secondaryText,
                      ),
                      const SizedBox(height: 12),

                      _buildHelperOrError(
                        context: context,
                        auth: auth,
                        hasError: hasError,
                        isAr: isAr,
                        isDark: isDark,
                        primaryText: primaryText,
                        secondaryText: secondaryText,
                      ),

                      const SizedBox(height: 24),

                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: MashwarButton(
                          height: 52,
                          text: isAr ? 'إرسال الرمز' : 'Send Code',
                          isLoading: auth.isLoading,
                          onPressed: () => _handleSubmit(isAr),
                        ),
                      ),
                      const SizedBox(height: 12),

                      Center(
                        child: TextButton.icon(
                          icon: Icon(
                            Icons.mail_outline_rounded,
                            size: 18,
                            color: primaryText,
                          ),
                          onPressed: () {
                            context.read<AuthProvider>().clearError();
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (_) => const EmailInputScreen(),
                              ),
                            );
                          },
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              isAr
                                  ? 'المتابعة بالبريد الإلكتروني بدلاً من ذلك'
                                  : 'Continue with email instead',
                              style: AppTypography.bodySecondary(
                                color: primaryText,
                              ).copyWith(
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.underline,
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

  Widget _buildPhoneInputField({
    required bool hasError,
    required bool isAr,
    required bool isDark,
    required Color primaryText,
    required Color secondaryText,
  }) {
    final defaultBorder =
        isDark ? Colors.white.withValues(alpha: 0.14) : _softBorder;
    final focusedColor = isDark ? _warmGold : _deepNavy;
    final borderColor = hasError
        ? AppColors.danger
        : (_isFocused ? focusedColor : defaultBorder);
    final borderWidth = hasError
        ? AppDimens.borderWidthError
        : (_isFocused ? AppDimens.borderWidthFocused : AppDimens.borderWidth);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      constraints: const BoxConstraints(minHeight: 56),
      decoration: BoxDecoration(
        color: isDark ? _inputFillDark : _inputFillLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor,
          width: borderWidth,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isDark ? _cardDark : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: defaultBorder,
                  width: AppDimens.borderWidth,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'SA',
                    style: AppTypography.label(
                      color: isDark ? _warmGold : const Color(0xFF006C35),
                    ).copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '+966',
                    style: AppTypography.body(color: primaryText)
                        .copyWith(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ],
              ),
            ),

            Container(
              height: 22,
              width: 1,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              color: defaultBorder,
            ),

            Expanded(
              child: TextField(
                controller: _phoneController,
                focusNode: _focusNode,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                maxLength: 9,
                onSubmitted: (_) => _handleSubmit(isAr),
                style: AppTypography.body(color: primaryText).copyWith(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: '55 234 5678',
                  hintStyle: AppTypography.bodySecondary(
                    color: secondaryText.withValues(alpha: 0.65),
                  ).copyWith(letterSpacing: 1.0),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹]')),
                ],
                onChanged: (val) {
                  final normalized = normalizeDigits(val);
                  if (normalized != val) {
                    _phoneController.value = TextEditingValue(
                      text: normalized,
                      selection: TextSelection.collapsed(
                        offset: normalized.length,
                      ),
                    );
                  }
                  final authProvider = context.read<AuthProvider>();
                  if (authProvider.lastError != null) {
                    authProvider.clearError();
                  }
                  setState(() => _errorText = null);
                },
              ),
            ),

            if (_phoneController.text.isNotEmpty)
              IconButton(
                icon: Icon(
                  Icons.cancel_rounded,
                  color: secondaryText,
                  size: 20,
                ),
                onPressed: () {
                  final authProvider = context.read<AuthProvider>();
                  if (authProvider.lastError != null) {
                    authProvider.clearError();
                  }
                  setState(() {
                    _phoneController.clear();
                    _errorText = null;
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHelperOrError({
    required BuildContext context,
    required AuthProvider auth,
    required bool hasError,
    required bool isAr,
    required bool isDark,
    required Color primaryText,
    required Color secondaryText,
  }) {
    if (hasError) {
      return Container(
        key: const ValueKey('phone_auth_error_banner'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.danger.withValues(alpha: 0.16)
              : AppColors.dangerBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.danger.withValues(alpha: 0.35),
            width: AppDimens.borderWidth,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                    _errorText!,
                    style: AppTypography.label(color: primaryText),
                  ),
                ),
              ],
            ),
            if (auth.shouldSuggestEmailFallback) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: MashwarButton(
                  key: const ValueKey('phone_fallback_email_btn'),
                  height: 44,
                  variant: MashwarButtonVariant.secondary,
                  text: isAr
                      ? 'الدخول بالبريد الإلكتروني وكلمة المرور'
                      : 'Sign In with Email & Password',
                  icon: const Icon(
                    Icons.mail_outline_rounded,
                    size: 16,
                    color: _deepNavy,
                  ),
                  onPressed: () {
                    context.read<AuthProvider>().clearError();
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) =>
                            const EmailInputScreen(initialIsRegister: false),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      );
    }
    return Row(
      children: [
        Icon(
          Icons.info_outline_rounded,
          color: secondaryText,
          size: 15,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            isAr
                ? 'رقم جوال سعودي (STC / Mobily / Zain) يبدأ بـ 5 (9 أرقام)'
                : 'Saudi mobile (STC / Mobily / Zain) starting with 5 (9 digits)',
            style: AppTypography.bodySmall(color: secondaryText),
          ),
        ),
      ],
    );
  }
}
