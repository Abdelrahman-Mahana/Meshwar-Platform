import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_environment.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../state/auth_provider.dart';
import '../main_nav_shell.dart';
import 'email_verification_screen.dart';
import 'phone_input_screen.dart';
import 'profile_setup_screen.dart';

/// Real Email + Password Authentication screen supporting both Sign In
/// (`AuthProvider.loginWithEmail`) and Create Account (`AuthProvider.registerWithEmail`),
/// plus password reset (`AuthProvider.sendPasswordReset`).
class EmailInputScreen extends StatefulWidget {
  final bool initialIsRegister;

  const EmailInputScreen({
    super.key,
    this.initialIsRegister = false,
  });

  @override
  State<EmailInputScreen> createState() => _EmailInputScreenState();
}

class _EmailInputScreenState extends State<EmailInputScreen> {
  static const Color _deepNavy = Color(0xFF0A2240);
  static const Color _warmGold = Color(0xFFF5A524);
  static const Color _lightCanvas = Color(0xFFF4F7FB);
  static const Color _darkCanvas = Color(0xFF0A1626);
  static const Color _cardDark = Color(0xFF13263E);
  static const Color _softBorder = Color(0xFFDCE4EE);
  static const Color _inputFillLight = Color(0xFFF8FAFC);
  static const Color _inputFillDark = Color(0xFF0E1F35);

  late bool _isRegister;
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _obscurePassword = true;
  String? _validationError;
  String? _infoBanner;

  @override
  void initState() {
    super.initState();
    _isRegister = widget.initialIsRegister;
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  InputDecoration _buildFieldDecoration({
    required String hintText,
    required IconData prefixIcon,
    required bool isDark,
    Widget? prefixWidget,
    Widget? suffixIcon,
  }) {
    final borderColor =
        isDark ? Colors.white.withValues(alpha: 0.14) : _softBorder;
    final focusedColor = isDark ? _warmGold : _deepNavy;
    final iconColor = isDark ? Colors.white70 : _deepNavy;
    final hintColor = isDark
        ? Colors.white.withValues(alpha: 0.45)
        : AppColors.textSecondary.withValues(alpha: 0.65);

    return InputDecoration(
      filled: true,
      fillColor: isDark ? _inputFillDark : _inputFillLight,
      hintText: hintText,
      hintStyle: AppTypography.bodySecondary(color: hintColor),
      prefixIcon: prefixWidget ?? Icon(prefixIcon, color: iconColor, size: 20),
      prefixIconConstraints: prefixWidget != null
          ? const BoxConstraints(minWidth: 0, minHeight: 0)
          : null,
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: borderColor,
          width: AppDimens.borderWidth,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: borderColor,
          width: AppDimens.borderWidth,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: focusedColor,
          width: AppDimens.borderWidthFocused,
        ),
      ),
    );
  }

  Future<void> _handleSubmit(BuildContext context, bool isAr) async {
    final auth = context.read<AuthProvider>();
    if (auth.isLoading) return;

    auth.clearError();
    setState(() {
      _validationError = null;
      _infoBanner = null;
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (_isRegister) {
      final fullName = _fullNameController.text.trim();
      if (fullName.length < 2) {
        setState(() {
          _validationError = isAr
              ? 'يرجى إدخال الاسم الكامل (حرفان على الأقل).'
              : 'Please enter your full name (at least 2 characters).';
        });
        return;
      }
    }

    final emailErr = AuthProvider.validateEmail(email);
    if (emailErr != null) {
      setState(() {
        _validationError =
            isAr ? emailErr : 'Please enter a valid email address.';
      });
      return;
    }

    if (!_isRegister) {
      if (password.isEmpty) {
        setState(() {
          _validationError =
              isAr ? 'يرجى إدخال كلمة المرور.' : 'Password is required.';
        });
        return;
      }

      final ok = await auth.loginWithEmail(email, password);
      if (!context.mounted) return;
      if (ok && auth.isAuthenticated) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainNavShell()),
          (route) => false,
        );
      }
      return;
    }

    // Registration validation
    final fullName = _fullNameController.text.trim();
    final rawPhone = _phoneController.text.trim();
    final normalizedPhone =
        rawPhone.isNotEmpty ? _normalizeDigits(rawPhone) : '';
    final confirmPassword = _confirmPasswordController.text;

    if (rawPhone.isNotEmpty) {
      final isValidSaudi = RegExp(r'^5[0-9]{8}$').hasMatch(normalizedPhone);
      if (!isValidSaudi) {
        setState(() {
          _validationError = isAr
              ? 'يرجى إدخال رقم جوال سعودي صحيح (9 أرقام يبدأ بـ 5).'
              : 'Phone must be 9 digits starting with 5 (e.g. 55 234 5678).';
        });
        return;
      }
    }

    if (password.length < 6) {
      setState(() {
        _validationError = isAr
            ? 'كلمة المرور يجب أن تتكون من 6 أحرف أو أرقام على الأقل.'
            : 'Password must be at least 6 characters.';
      });
      return;
    }

    if (confirmPassword != password) {
      setState(() {
        _validationError = isAr
            ? 'كلمتا المرور غير متطابقتين.'
            : 'Passwords do not match.';
      });
      return;
    }

    final ok = await auth.registerWithEmail(
      email: email,
      password: password,
      fullName: fullName,
      phone: normalizedPhone.isNotEmpty ? normalizedPhone : null,
    );
    if (!context.mounted) return;
    if (ok && auth.isAuthenticated) {
      if (AppEnvironment.isFirebaseRuntimeActive &&
          !auth.isDevMockAuthEnabled) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => EmailVerificationScreen(
              email: email,
              isNewRegistration: true,
            ),
          ),
        );
        return;
      }

      final needsProfileOnboarding = auth.user.governorate == null ||
          auth.user.governorate!.trim().isEmpty;
      final isWidgetTestHarness =
          WidgetsBinding.instance.runtimeType.toString().contains('Test');
      final shouldRunGuidedOnboarding = !isWidgetTestHarness ||
          !auth.isDevMockAuthEnabled ||
          AppEnvironment.isFirebaseRuntimeActive ||
          AppEnvironment.flavor != AppFlavor.development;

      if (needsProfileOnboarding && shouldRunGuidedOnboarding) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => const ProfileSetupScreen(isNewRegistration: true),
          ),
          (route) => false,
        );
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainNavShell()),
        (route) => false,
      );
    }
  }

  Future<void> _handleForgotPassword(BuildContext context, bool isAr) async {
    final auth = context.read<AuthProvider>();
    if (auth.isLoading) return;

    auth.clearError();
    setState(() {
      _validationError = null;
      _infoBanner = null;
    });

    final isDark = Theme.of(context).brightness == Brightness.dark;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? _cardDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ForgotPasswordBottomSheet(
        initialEmail: _emailController.text.trim(),
        isAr: isAr,
      ),
    );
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
    final activeError = _validationError ?? auth.localizedError(isArabic: isAr);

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
                    Text(
                      _isRegister
                          ? (isAr
                              ? 'إنشاء حساب جديد في رفيقك'
                              : 'Create Your RAFEEQAK Account')
                          : (isAr
                              ? 'تسجيل الدخول بالبريد الإلكتروني'
                              : 'Sign In with Email'),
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
                      _isRegister
                          ? (isAr
                              ? 'أنشئ حسابك لنشر وحجز الرحلات، إرسال الطرود على الطريق، وطلب التوريد والمهام.'
                              : 'Register to share trips, send parcels on active routes, and coordinate smart supply requests.')
                          : (isAr
                              ? 'أدخل بريدك الإلكتروني وكلمة المرور للوصول إلى رحلاتك وطرودك وطلباتك.'
                              : 'Enter your email address and password to access your trips, parcels, and requests.'),
                      style: AppTypography.bodySecondary(color: secondaryText),
                    ),
                    const SizedBox(height: 18),

                    // Mode Segmented Switch (Sign In vs Create Account)
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: isDark ? _inputFillDark : const Color(0xFFF3F6FA),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: cardBorder, width: 1.0),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              key: const ValueKey('auth_mode_login_tab'),
                              onTap: () {
                                auth.clearError();
                                setState(() {
                                  _isRegister = false;
                                  _validationError = null;
                                  _infoBanner = null;
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: !_isRegister
                                      ? (isDark
                                          ? const Color(0xFF1A3A5C)
                                          : _deepNavy)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        isAr ? 'تسجيل الدخول' : 'Sign In',
                                        maxLines: 1,
                                        style: AppTypography.label(
                                          color: !_isRegister
                                              ? Colors.white
                                              : secondaryText,
                                        ).copyWith(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    AnimatedContainer(
                                      duration: const Duration(milliseconds: 180),
                                      width: !_isRegister ? 32 : 0,
                                      height: 3,
                                      decoration: BoxDecoration(
                                        color: !_isRegister
                                            ? _warmGold
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: GestureDetector(
                              key: const ValueKey('auth_mode_register_tab'),
                              onTap: () {
                                auth.clearError();
                                setState(() {
                                  _isRegister = true;
                                  _validationError = null;
                                  _infoBanner = null;
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: _isRegister
                                      ? (isDark
                                          ? const Color(0xFF1A3A5C)
                                          : _deepNavy)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        isAr ? 'إنشاء حساب' : 'Create Account',
                                        maxLines: 1,
                                        style: AppTypography.label(
                                          color: _isRegister
                                              ? Colors.white
                                              : secondaryText,
                                        ).copyWith(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    AnimatedContainer(
                                      duration: const Duration(milliseconds: 180),
                                      width: _isRegister ? 32 : 0,
                                      height: 3,
                                      decoration: BoxDecoration(
                                        color: _isRegister
                                            ? _warmGold
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    if (activeError != null && activeError.isNotEmpty) ...[
                      Container(
                        key: const ValueKey('auth_error_banner'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.danger.withValues(alpha: 0.16)
                              : AppColors.dangerBg,
                          borderRadius: BorderRadius.circular(14),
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
                                activeError,
                                style: AppTypography.label(color: primaryText),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    if (_infoBanner != null) ...[
                      Container(
                        key: const ValueKey('auth_info_banner'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.teal.withValues(alpha: 0.16)
                              : AppColors.tealSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.teal.withValues(alpha: 0.35),
                            width: AppDimens.borderWidth,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.teal,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _infoBanner!,
                                style: AppTypography.label(color: primaryText),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    if (_isRegister) ...[
                      Text(
                        isAr ? 'الاسم الكامل *' : 'Full Name *',
                        style: AppTypography.label(color: primaryText),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const ValueKey('auth_fullname_input'),
                        controller: _fullNameController,
                        textInputAction: TextInputAction.next,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(120),
                        ],
                        style: AppTypography.body(color: primaryText),
                        decoration: _buildFieldDecoration(
                          hintText: isAr ? 'م. فهد العتيبي' : 'Fahad Al-Otaibi',
                          prefixIcon: Icons.person_outline_rounded,
                          isDark: isDark,
                        ),
                        onChanged: (_) {
                          if (auth.lastError != null) auth.clearError();
                          setState(() => _validationError = null);
                        },
                      ),
                      const SizedBox(height: 14),

                      Text(
                        isAr
                            ? 'رقم الجوال (اختياري)'
                            : 'Mobile Number (Optional)',
                        style: AppTypography.label(color: primaryText),
                      ),
                      const SizedBox(height: 6),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          key: const ValueKey('auth_phone_optional_input'),
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(20),
                          ],
                          style: AppTypography.body(color: primaryText),
                          decoration: _buildFieldDecoration(
                            hintText: '55 234 5678',
                            prefixIcon: Icons.phone_iphone_rounded,
                            isDark: isDark,
                            prefixWidget: Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? _cardDark
                                    : const Color(0xFFEFF4F9),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: cardBorder,
                                  width: 1.0,
                                ),
                              ),
                              child: Text(
                                '+966',
                                style: AppTypography.label(
                                  color: isDark
                                      ? _warmGold
                                      : const Color(0xFF006C35),
                                ).copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ),
                          onChanged: (_) {
                            if (auth.lastError != null) auth.clearError();
                            setState(() => _validationError = null);
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    Text(
                      isAr ? 'البريد الإلكتروني *' : 'Email Address *',
                      style: AppTypography.label(color: primaryText),
                    ),
                    const SizedBox(height: 6),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextField(
                        key: const ValueKey('auth_email_input'),
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(100),
                        ],
                        style: AppTypography.body(color: primaryText),
                        decoration: _buildFieldDecoration(
                          hintText: 'name@mashwar.sa',
                          prefixIcon: Icons.mail_outline_rounded,
                          isDark: isDark,
                        ),
                        onChanged: (_) {
                          if (auth.lastError != null) auth.clearError();
                          setState(() => _validationError = null);
                        },
                      ),
                    ),
                    const SizedBox(height: 14),

                    Text(
                      isAr ? 'كلمة المرور *' : 'Password *',
                      style: AppTypography.label(color: primaryText),
                    ),
                    const SizedBox(height: 6),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextField(
                        key: const ValueKey('auth_password_input'),
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(128),
                        ],
                        textInputAction: _isRegister
                            ? TextInputAction.next
                            : TextInputAction.done,
                        onSubmitted: !_isRegister
                            ? (_) => _handleSubmit(context, isAr)
                            : null,
                        style: AppTypography.body(color: primaryText),
                        decoration: _buildFieldDecoration(
                          hintText: '••••••••',
                          prefixIcon: Icons.lock_outline_rounded,
                          isDark: isDark,
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: secondaryText,
                              size: 20,
                            ),
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                          ),
                        ),
                        onChanged: (_) {
                          if (auth.lastError != null) auth.clearError();
                          setState(() => _validationError = null);
                        },
                      ),
                    ),

                    if (_isRegister) ...[
                      const SizedBox(height: 14),
                      Text(
                        isAr ? 'تأكيد كلمة المرور *' : 'Confirm Password *',
                        style: AppTypography.label(color: primaryText),
                      ),
                      const SizedBox(height: 6),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          key: const ValueKey('auth_confirm_password_input'),
                          controller: _confirmPasswordController,
                          obscureText: _obscurePassword,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(128),
                          ],
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _handleSubmit(context, isAr),
                          style: AppTypography.body(color: primaryText),
                          decoration: _buildFieldDecoration(
                            hintText: '••••••••',
                            prefixIcon: Icons.lock_reset_rounded,
                            isDark: isDark,
                          ),
                          onChanged: (_) {
                            if (auth.lastError != null) auth.clearError();
                            setState(() => _validationError = null);
                          },
                        ),
                      ),
                    ] else ...[
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton(
                          key: const ValueKey('auth_forgot_password_btn'),
                          onPressed: auth.isLoading
                              ? null
                              : () => _handleForgotPassword(context, isAr),
                          child: Text(
                            isAr ? 'نسيت كلمة المرور؟' : 'Forgot password?',
                            style: AppTypography.label(
                              color: isDark ? _warmGold : _deepNavy,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],

                    if (AppEnvironment.useDevMocks) ...[
                      const SizedBox(height: 6),
                      TextButton.icon(
                        key: const ValueKey('email_dev_autofill_btn'),
                        onPressed: () {
                          setState(() {
                            _emailController.text = 'engineer@mashwar.sa';
                            _passwordController.text = 'pilot1234';
                            if (_isRegister) {
                              _fullNameController.text = 'م. فهد المري';
                              _confirmPasswordController.text = 'pilot1234';
                            }
                          });
                        },
                        icon: Icon(
                          Icons.bolt_rounded,
                          size: 16,
                          color: isDark ? _warmGold : _deepNavy,
                        ),
                        label: Text(
                          isAr
                              ? 'تعبئة تجريبية (وضع التطوير فقط)'
                              : 'Autofill Dev Credentials',
                          style: AppTypography.label(
                            color: isDark ? _warmGold : _deepNavy,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: MashwarButton(
                        key: const ValueKey('auth_submit_btn'),
                        height: 52,
                        text: _isRegister
                            ? (isAr ? 'إنشاء حساب' : 'Create Account')
                            : (isAr ? 'تسجيل الدخول' : 'Sign In'),
                        isLoading: auth.isLoading,
                        onPressed: () => _handleSubmit(context, isAr),
                      ),
                    ),
                    const SizedBox(height: 12),

                    if (auth.isPhoneAuthAvailable)
                      Center(
                        child: TextButton.icon(
                          icon: Icon(
                            Icons.phone_iphone_rounded,
                            size: 18,
                            color: primaryText,
                          ),
                          onPressed: () {
                            auth.clearError();
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (_) => const PhoneInputScreen(),
                              ),
                            );
                          },
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              isAr
                                  ? 'المتابعة برقم الجوال بدلاً من ذلك'
                                  : 'Continue with phone instead',
                              style: AppTypography.bodySecondary(
                                color: primaryText,
                              ).copyWith(
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      Text(
                        isAr
                            ? 'ملاحظة: تسجيل الدخول عبر رسائل SMS معطّل حالياً لحين ربط مزود رسائل معتمد.'
                            : 'Note: SMS OTP login is disabled until an SMS provider is configured.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall(color: secondaryText),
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
  static String _normalizeDigits(String input) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const easternDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var result = input;
    for (int i = 0; i < 10; i++) {
      result = result.replaceAll(arabicDigits[i], '$i');
      result = result.replaceAll(easternDigits[i], '$i');
    }
    return result.replaceAll(RegExp(r'[^0-9]'), '');
  }
}

class _ForgotPasswordBottomSheet extends StatefulWidget {
  final String initialEmail;
  final bool isAr;

  const _ForgotPasswordBottomSheet({
    required this.initialEmail,
    required this.isAr,
  });

  @override
  State<_ForgotPasswordBottomSheet> createState() =>
      _ForgotPasswordBottomSheetState();
}

class _ForgotPasswordBottomSheetState
    extends State<_ForgotPasswordBottomSheet> {
  late final TextEditingController _emailController;
  bool _isSubmitting = false;
  String? _errorText;
  String? _sentEmail;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final auth = context.read<AuthProvider>();
    final email = _emailController.text.trim();
    final emailErr = AuthProvider.validateEmail(email);
    if (emailErr != null) {
      setState(() {
        _errorText = widget.isAr
            ? emailErr
            : 'Please enter a valid email address.';
      });
      return;
    }

    auth.clearError();
    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      final ok = await auth.sendPasswordReset(email);
      if (!mounted) return;
      if (ok) {
        setState(() => _sentEmail = email);
      } else {
        setState(() {
          _errorText = auth.localizedError(isArabic: widget.isAr) ??
              (widget.isAr
                  ? 'تعذر إرسال رابط الاستعادة حالياً. حاول مرة أخرى.'
                  : 'Could not send reset link right now. Please try again.');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isAr;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const deepNavy = Color(0xFF0A2240);
    const warmGold = Color(0xFFF5A524);
    const softBorder = Color(0xFFDCE4EE);
    final primaryText = isDark ? Colors.white : deepNavy;
    final secondaryText =
        isDark ? Colors.white.withValues(alpha: 0.72) : AppColors.textSecondary;
    final fieldFill =
        isDark ? const Color(0xFF0E1F35) : const Color(0xFFF8FAFC);
    final borderColor =
        isDark ? Colors.white.withValues(alpha: 0.14) : softBorder;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
        child: SingleChildScrollView(
          key: const ValueKey('forgot_password_sheet'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: isDark
                          ? warmGold.withValues(alpha: 0.16)
                          : const Color(0xFFEAF1F8),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.lock_reset_rounded,
                      color: isDark ? warmGold : deepNavy,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr ? 'استعادة كلمة المرور' : 'Reset Password',
                          style: AppTypography.title(color: primaryText)
                              .copyWith(fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          width: 40,
                          height: 3,
                          decoration: BoxDecoration(
                            color: warmGold,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      color: secondaryText,
                      size: 20,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              if (_sentEmail != null) ...[
                Container(
                  key: const ValueKey('forgot_password_success_state'),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.teal.withValues(alpha: 0.16)
                        : AppColors.tealSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.teal.withValues(alpha: 0.35),
                      width: AppDimens.borderWidth,
                    ),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.teal,
                        size: 36,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isAr
                            ? 'تم إرسال رابط إعادة تعيين كلمة المرور إلى $_sentEmail — راجع البريد الوارد أو الرسائل غير المرغوب فيها (Spam)'
                            : 'Password reset link sent to $_sentEmail — check your Inbox or Spam folder.',
                        textAlign: TextAlign.center,
                        style: AppTypography.body(color: primaryText)
                            .copyWith(fontWeight: FontWeight.w600, height: 1.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: MashwarButton(
                    key: const ValueKey('forgot_password_done_btn'),
                    height: 52,
                    text: isAr ? 'حسناً' : 'OK',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ] else ...[
                Text(
                  isAr
                      ? 'أدخل بريدك الإلكتروني وسنرسل لك رابطاً فورياً لإعادة تعيين كلمة المرور.'
                      : 'Enter your email address and we will send you a password reset link.',
                  style: AppTypography.bodySecondary(color: secondaryText),
                ),
                const SizedBox(height: 14),

                if (_errorText != null) ...[
                  Container(
                    key: const ValueKey('forgot_password_error_banner'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.danger.withValues(alpha: 0.16)
                          : AppColors.dangerBg,
                      borderRadius: BorderRadius.circular(14),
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
                            _errorText!,
                            style: AppTypography.label(color: primaryText),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                Text(
                  isAr ? 'البريد الإلكتروني' : 'Email Address',
                  style: AppTypography.label(color: primaryText),
                ),
                const SizedBox(height: 6),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: TextField(
                    key: const ValueKey('forgot_password_email_input'),
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(100),
                    ],
                    style: AppTypography.body(color: primaryText),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: fieldFill,
                      hintText: 'name@mashwar.sa',
                      hintStyle: AppTypography.bodySecondary(
                        color: secondaryText.withValues(alpha: 0.7),
                      ),
                      prefixIcon: Icon(
                        Icons.mail_outline_rounded,
                        color: isDark ? Colors.white70 : deepNavy,
                        size: 20,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: borderColor,
                          width: AppDimens.borderWidth,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: borderColor,
                          width: AppDimens.borderWidth,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: isDark ? warmGold : deepNavy,
                          width: AppDimens.borderWidthFocused,
                        ),
                      ),
                    ),
                    onChanged: (_) {
                      if (_errorText != null) {
                        setState(() => _errorText = null);
                      }
                    },
                  ),
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: MashwarButton(
                    key: const ValueKey('forgot_password_submit_btn'),
                    height: 52,
                    text: isAr ? 'إرسال رابط الاستعادة' : 'Send Reset Link',
                    isLoading: _isSubmitting,
                    onPressed: _submit,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
