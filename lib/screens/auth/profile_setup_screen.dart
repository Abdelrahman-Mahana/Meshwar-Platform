import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../data/models/user_model.dart';
import '../../state/auth_provider.dart';
import '../../state/settings_provider.dart';
import '../main_nav_shell.dart';
import '../permissions/location_permission_screen.dart';

/// Executive Profile Setup screen with clean typography, warm welcome onboarding,
/// and zero hardcoded personal defaults.
class ProfileSetupScreen extends StatefulWidget {
  final bool isNewRegistration;

  const ProfileSetupScreen({
    super.key,
    this.isNewRegistration = false,
  });

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  static const Color _deepNavy = Color(0xFF0A2240);
  static const Color _warmGold = Color(0xFFF5A524);
  static const Color _lightCanvas = Color(0xFFF4F7FB);
  static const Color _darkCanvas = Color(0xFF0A1626);
  static const Color _cardDark = Color(0xFF13263E);
  static const Color _softBorder = Color(0xFFDCE4EE);
  static const Color _inputFillLight = Color(0xFFF8FAFC);
  static const Color _inputFillDark = Color(0xFF0E1F35);

  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emergencyNameController =
      TextEditingController();
  final TextEditingController _emergencyPhoneController =
      TextEditingController();

  static const String _otherGovValue = '__other_gov__';

  UserGender _selectedGender = UserGender.preferNotToSay;
  String _selectedGovernorate = 'منطقة الرياض';
  final TextEditingController _customGovController = TextEditingController();
  String? _customGovError;
  String? _selectedAvatarUrl;

  bool _isEmergencyExpanded = true;
  String? _firstNameError;
  String? _lastNameError;
  String? _emailError;
  String? _phoneError;
  String? _emergencyPhoneError;
  String? _submitError;
  bool _isSaving = false;

  final List<String> _governoratesAr = const [
    'منطقة الرياض',
    'منطقة مكة المكرمة',
    'المنطقة الشرقية',
    'منطقة المدينة المنورة',
    'منطقة القصيم',
    'منطقة عسير',
    'منطقة تبوك',
    'منطقة حائل',
    'منطقة جازان',
    'منطقة نجران',
    'منطقة الباحة',
    'منطقة الجوف',
    'منطقة الحدود أبهاية',
  ];

  final List<String> _governoratesEn = const [
    'Riyadh Region',
    'Makkah Region',
    'Eastern Province',
    'Madinah Region',
    'Qassim Region',
    'Asir Region',
    'Tabuk Region',
    'Hail Region',
    'Jazan Region',
    'Najran Region',
    'Al-Baha Region',
    'Al-Jouf Region',
    'Northern Borders Region',
  ];

  static String _normalizeSaudiLocalDigits(String raw) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const easternDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var result = raw.trim();
    for (int i = 0; i < 10; i++) {
      result = result.replaceAll(arabicDigits[i], '$i');
      result = result.replaceAll(easternDigits[i], '$i');
    }
    result = result.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (result.startsWith('+966')) {
      result = result.substring(4);
    } else if (result.startsWith('00966')) {
      result = result.substring(5);
    } else if (result.length == 12 && result.startsWith('966')) {
      result = result.substring(3);
    } else if (result.length == 10 && result.startsWith('05')) {
      result = result.substring(1);
    }
    return result.replaceAll(RegExp(r'[^0-9]'), '');
  }

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    final user = auth.user;

    final hydratedAvatar = user.avatarUrl?.trim();
    _selectedAvatarUrl =
        (hydratedAvatar != null && hydratedAvatar.isNotEmpty)
            ? hydratedAvatar
            : null;
    _selectedGender = user.gender;

    final hydratedEmail = (user.email != null && user.email!.trim().isNotEmpty)
        ? user.email!.trim()
        : (auth.email?.trim() ?? '');
    if (hydratedEmail.isNotEmpty) {
      _emailController.text = hydratedEmail;
    }

    final hydratedName = user.fullName.trim();
    if (hydratedName.isNotEmpty) {
      final parts = hydratedName.split(RegExp(r'\s+'));
      if (parts.isNotEmpty) {
        _firstNameController.text = parts.first;
        if (parts.length > 1) {
          _lastNameController.text = parts.sublist(1).join(' ');
        }
      }
    }

    final hydratedPhone = user.phone.trim().isNotEmpty
        ? user.phone.trim()
        : auth.phoneNumber.trim();
    if (hydratedPhone.isNotEmpty) {
      _phoneController.text = _normalizeSaudiLocalDigits(hydratedPhone);
    }

    final hydratedGov = user.governorate?.trim() ?? '';
    if (hydratedGov.isNotEmpty) {
      if (_governoratesAr.contains(hydratedGov) ||
          _governoratesEn.contains(hydratedGov)) {
        _selectedGovernorate = hydratedGov;
      } else {
        _selectedGovernorate = _otherGovValue;
        _customGovController.text = hydratedGov;
      }
    }

    final hydratedEmergencyName = user.emergencyContactName?.trim() ?? '';
    if (hydratedEmergencyName.isNotEmpty) {
      _emergencyNameController.text = hydratedEmergencyName;
    }
    final hydratedEmergencyPhone = user.emergencyContactPhone?.trim() ?? '';
    if (hydratedEmergencyPhone.isNotEmpty) {
      _emergencyPhoneController.text =
          _normalizeSaudiLocalDigits(hydratedEmergencyPhone);
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _emergencyNameController.dispose();
    _emergencyPhoneController.dispose();
    _customGovController.dispose();
    super.dispose();
  }

  Future<void> _handleSave(bool isAr) async {
    if (_isSaving) return;

    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final email = _emailController.text.trim();
    final rawPhone = _phoneController.text.trim();
    final normalizedPhone =
        rawPhone.isNotEmpty ? _normalizeSaudiLocalDigits(rawPhone) : '';
    final emergencyName = _emergencyNameController.text.trim();
    final rawEmergencyPhone = _emergencyPhoneController.text.trim();
    final normalizedEmergencyPhone = rawEmergencyPhone.isNotEmpty
        ? _normalizeSaudiLocalDigits(rawEmergencyPhone)
        : '';

    bool hasError = false;

    if (firstName.length < 2) {
      _firstNameError =
          isAr ? 'أدخل الاسم الأول بشكل صحيح' : 'Please enter your first name';
      hasError = true;
    } else {
      _firstNameError = null;
    }

    if (lastName.length < 2) {
      _lastNameError =
          isAr ? 'أدخل اسم العائلة بشكل صحيح' : 'Please enter your last name';
      hasError = true;
    } else {
      _lastNameError = null;
    }

    if (email.isNotEmpty && AuthProvider.validateEmail(email) != null) {
      _emailError = isAr
          ? 'أدخل بريد إلكتروني صحيح'
          : 'Please enter a valid email address';
      hasError = true;
    } else {
      _emailError = null;
    }

    if (rawPhone.isNotEmpty &&
        !RegExp(r'^5[0-9]{8}$').hasMatch(normalizedPhone)) {
      _phoneError = isAr
          ? 'الرقم يجب أن يتكون من 9 أرقام ويبدأ بـ 5'
          : 'Mobile number must be 9 digits starting with 5';
      hasError = true;
    } else {
      _phoneError = null;
    }

    if (rawEmergencyPhone.isNotEmpty &&
        !RegExp(r'^5[0-9]{8}$').hasMatch(normalizedEmergencyPhone)) {
      _emergencyPhoneError = isAr
          ? 'رقم الطوارئ يجب أن يتكون من 9 أرقام ويبدأ بـ 5'
          : 'Emergency number must be 9 digits starting with 5';
      hasError = true;
    } else {
      _emergencyPhoneError = null;
    }

    if (_selectedGovernorate == _otherGovValue &&
        _customGovController.text.trim().length < 2) {
      _customGovError = isAr
          ? 'أدخل اسم المنطقة أو البلدية المخصصة'
          : 'Please enter your custom municipality or area';
      hasError = true;
    } else {
      _customGovError = null;
    }

    setState(() => _submitError = null);
    if (hasError) return;

    setState(() => _isSaving = true);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted) return;

    final govList = isAr ? _governoratesAr : _governoratesEn;
    final fullName = '$firstName $lastName'.trim();
    final resolvedGov = _selectedGovernorate == _otherGovValue &&
            _customGovController.text.trim().isNotEmpty
        ? _customGovController.text.trim()
        : (govList.contains(_selectedGovernorate)
            ? _selectedGovernorate
            : govList.first);

    final auth = context.read<AuthProvider>();
    auth.clearError();
    final resolvedEmail = email.isNotEmpty
        ? email
        : (auth.user.email?.trim().isNotEmpty == true
            ? auth.user.email!.trim()
            : auth.email?.trim());
    final resolvedAvatar = (_selectedAvatarUrl != null &&
            _selectedAvatarUrl!.trim().isNotEmpty)
        ? _selectedAvatarUrl!.trim()
        : (auth.user.avatarUrl?.trim().isNotEmpty == true
            ? auth.user.avatarUrl!.trim()
            : null);
    auth.saveProfile(
      fullName: fullName,
      gender: _selectedGender,
      phone: normalizedPhone.isNotEmpty ? normalizedPhone : null,
      governorate: resolvedGov,
      email: (resolvedEmail != null && resolvedEmail.isNotEmpty)
          ? resolvedEmail
          : null,
      emergencyContactName: emergencyName.isNotEmpty ? emergencyName : null,
      emergencyContactPhone: normalizedEmergencyPhone.isNotEmpty
          ? normalizedEmergencyPhone
          : null,
      avatarUrl: resolvedAvatar,
    );

    setState(() => _isSaving = false);
    if (auth.lastError != null && !auth.isAuthenticated) {
      setState(() {
        _submitError = auth.localizedError(isArabic: isAr);
      });
      return;
    }

    Navigator.of(context).pushAndRemoveUntil(
      MashwarPageRoute(builder: (_) => const LocationPermissionScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final auth = context.watch<AuthProvider>();
    final isAr = settings.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasColor = isDark ? _darkCanvas : _lightCanvas;
    final cardColor = isDark ? _cardDark : Colors.white;
    final cardBorder =
        isDark ? Colors.white.withValues(alpha: 0.12) : _softBorder;
    final primaryText = isDark ? Colors.white : _deepNavy;
    final secondaryText =
        isDark ? Colors.white.withValues(alpha: 0.72) : AppColors.textSecondary;
    final govList = isAr ? _governoratesAr : _governoratesEn;

    final previewFullName =
        '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}'
            .trim();
    final welcomeFirstName = _firstNameController.text.trim().isNotEmpty
        ? _firstNameController.text.trim()
        : (auth.user.fullName.trim().isNotEmpty
            ? auth.user.fullName.trim().split(RegExp(r'\s+')).first
            : '');
    final showSkipBtn =
        widget.isNewRegistration && auth.user.fullName.trim().length >= 2;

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
                onTap: () => Navigator.of(context).maybePop(),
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
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildStepIndicator(
                              currentStep: 3,
                              totalSteps: 4,
                              stepTitle: isAr
                                  ? 'إعداد الملف الشخصي'
                                  : 'Profile Setup',
                              isAr: isAr,
                              isDark: isDark,
                              primaryText: primaryText,
                              secondaryText: secondaryText,
                            ),
                            const SizedBox(height: 16),

                            // Warm Executive Welcome Banner
                            Container(
                              key: const ValueKey(
                                'profile_setup_welcome_banner',
                              ),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? _warmGold.withValues(alpha: 0.12)
                                    : const Color(0xFFF3F7FC),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: cardBorder,
                                  width: AppDimens.borderWidth,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: isDark ? _cardDark : Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _warmGold.withValues(alpha: 0.45),
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.verified_user_rounded,
                                      color: isDark ? _warmGold : _deepNavy,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          welcomeFirstName.isNotEmpty
                                              ? (isAr
                                                  ? 'أهلاً بك في رفيقك، $welcomeFirstName!'
                                                  : 'Welcome to RAFEEQAK, $welcomeFirstName!')
                                              : (isAr
                                                  ? 'أهلاً بك في رفيقك!'
                                                  : 'Welcome to RAFEEQAK!'),
                                          style: AppTypography.title(
                                            color: primaryText,
                                          ).copyWith(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          isAr
                                              ? 'أكمل بياناتك الأساسية الآن لحفظ ملفك الشخصي بأمان، وتسهيل مطابقة الرحلات والطرود والتوريد وحماية رحلاتك.'
                                              : 'Complete your essential details now to save your profile securely, match trips, parcels & supply faster, and protect your journeys.',
                                          style: AppTypography.bodySecondary(
                                            color: secondaryText,
                                          ).copyWith(
                                            fontSize: 12.5,
                                            height: 1.4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),

                            Text(
                              isAr ? 'ما اسمك؟' : "What's your name?",
                              style: AppTypography.largeTitle(
                                color: primaryText,
                              ).copyWith(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: 40,
                              height: 3,
                              decoration: BoxDecoration(
                                color: _warmGold,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              isAr
                                  ? 'أدخل بياناتك كما تظهر في الهوية الوطنية أو الإقامة لتسهيل طلب الخدمات والمشاوير وتوثيق الضمان بين الطرفين.'
                                  : 'Enter your name as shown on your National ID or Iqama so service providers and requesters can verify you safely.',
                              style: AppTypography.bodySecondary(
                                color: secondaryText,
                              ),
                            ),

                            if (_submitError != null) ...[
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.danger.withValues(alpha: 0.16)
                                      : AppColors.dangerBg,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.danger
                                        .withValues(alpha: 0.35),
                                    width: AppDimens.borderWidth,
                                  ),
                                ),
                                child: Text(
                                  _submitError!,
                                  style: AppTypography.label(
                                    color: primaryText,
                                  ),
                                ),
                              ),
                            ],

                            const SizedBox(height: 20),

                            Center(
                              child: Column(
                                children: [
                                  MashwarUserAvatar(
                                    key: const ValueKey(
                                      'profile_setup_avatar_btn',
                                    ),
                                    avatarUrl: _selectedAvatarUrl,
                                    fullName: previewFullName.isNotEmpty
                                        ? previewFullName
                                        : (isAr ? 'عضو رفيقك' : 'Member'),
                                    size: 84,
                                    borderWidth: 2,
                                    borderColor: _warmGold.withValues(
                                      alpha: 0.65,
                                    ),
                                    showCameraBadge: true,
                                    onTap: () {
                                      showMashwarAvatarPickerSheet(
                                        context,
                                        currentAvatarUrl: _selectedAvatarUrl,
                                        fullName: previewFullName,
                                        onAvatarSelected: (picked) {
                                          setState(
                                            () => _selectedAvatarUrl = picked,
                                          );
                                        },
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    (_selectedAvatarUrl != null &&
                                            _selectedAvatarUrl!
                                                .trim()
                                                .isNotEmpty)
                                        ? (auth.authMethod == 'google' &&
                                                _selectedAvatarUrl!.trim() ==
                                                    auth.user.avatarUrl?.trim()
                                            ? (isAr
                                                ? 'تم استيراد صورتك من حساب جوجل · اضغط للتغيير'
                                                : 'Imported from your Google account · Tap to change')
                                            : (isAr
                                                ? 'اضغط لتغيير صورتك الشخصية'
                                                : 'Tap to change your profile photo'))
                                        : (isAr
                                            ? 'اضغط لإضافة صورتك الشخصية (اختياري)'
                                            : 'Tap to add your profile photo (optional)'),
                                    textAlign: TextAlign.center,
                                    style: AppTypography.label(
                                      color: secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 20),

                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _buildExecutiveInputField(
                                    fieldKey: const ValueKey(
                                      'profile_setup_first_name_input',
                                    ),
                                    label: isAr ? 'الاسم الأول' : 'First name',
                                    controller: _firstNameController,
                                    hint: isAr ? 'مثال: سالم' : 'e.g. Salem',
                                    errorText: _firstNameError,
                                    isDark: isDark,
                                    primaryText: primaryText,
                                    secondaryText: secondaryText,
                                    onChanged: (_) {
                                      setState(() {
                                        _firstNameError = null;
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildExecutiveInputField(
                                    fieldKey: const ValueKey(
                                      'profile_setup_last_name_input',
                                    ),
                                    label: isAr ? 'اسم العائلة' : 'Last name',
                                    controller: _lastNameController,
                                    hint: isAr
                                        ? 'مثال: القحطاني'
                                        : 'e.g. Al-Qahtani',
                                    errorText: _lastNameError,
                                    isDark: isDark,
                                    primaryText: primaryText,
                                    secondaryText: secondaryText,
                                    onChanged: (_) {
                                      setState(() {
                                        _lastNameError = null;
                                      });
                                    },
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),

                            // Saudi Mobile Number (+966)
                            _buildSaudiPhoneField(
                              fieldKey: const ValueKey(
                                'profile_setup_phone_input',
                              ),
                              label: isAr
                                  ? 'رقم الجوال السعودي (+966)'
                                  : 'Saudi Mobile Number (+966)',
                              controller: _phoneController,
                              hint: '55 234 5678',
                              errorText: _phoneError,
                              helperText: isAr
                                  ? 'يُستخدم للتنسيق المباشر مع السائق أو طالب الخدمة وتأكيد أكواد التسليم OTP.'
                                  : 'Used for direct driver/requester coordination & secure OTP handovers.',
                              isDark: isDark,
                              primaryText: primaryText,
                              secondaryText: secondaryText,
                              onChanged: (_) {
                                if (_phoneError != null) {
                                  setState(() => _phoneError = null);
                                }
                              },
                            ),

                            const SizedBox(height: 16),

                            _buildExecutiveInputField(
                              fieldKey: const ValueKey(
                                'profile_setup_email_input',
                              ),
                              label: isAr
                                  ? 'البريد الإلكتروني'
                                  : 'Email address',
                              controller: _emailController,
                              hint: 'name@example.com',
                              keyboardType: TextInputType.emailAddress,
                              forceLtr: true,
                              errorText: _emailError,
                              helperText: isAr
                                  ? 'لإرسال إيصالات وفواتير المشاوير وتأمين استعادة الحساب'
                                  : 'For sending trip receipts and securing account recovery',
                              isDark: isDark,
                              primaryText: primaryText,
                              secondaryText: secondaryText,
                              onChanged: (_) {
                                if (_emailError != null) {
                                  setState(() => _emailError = null);
                                }
                              },
                            ),

                            const SizedBox(height: 16),

                            Text(
                              isAr
                                  ? 'البلدية / المنطقة'
                                  : 'Municipality / Area',
                              style: AppTypography.label(color: primaryText),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? _inputFillDark
                                    : _inputFillLight,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: cardBorder,
                                  width: AppDimens.borderWidth,
                                ),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  key: const ValueKey(
                                    'profile_setup_gov_dropdown',
                                  ),
                                  value: _selectedGovernorate == _otherGovValue
                                      ? _otherGovValue
                                      : (govList.contains(_selectedGovernorate)
                                          ? _selectedGovernorate
                                          : govList.first),
                                  isExpanded: true,
                                  icon: Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    color: primaryText,
                                  ),
                                  style:
                                      AppTypography.body(color: primaryText),
                                  dropdownColor: cardColor,
                                  items: [
                                    ...govList.map((gov) {
                                      return DropdownMenuItem(
                                        value: gov,
                                        child: Text(gov),
                                      );
                                    }),
                                    DropdownMenuItem(
                                      value: _otherGovValue,
                                      child: Text(
                                        isAr
                                            ? 'أخرى (حدد منطقتك بنفسك)'
                                            : 'Other (Specify Area)',
                                        style: AppTypography.body(
                                          color: primaryText,
                                        ).copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() {
                                        _selectedGovernorate = val;
                                        _customGovError = null;
                                      });
                                    }
                                  },
                                ),
                              ),
                            ),
                            if (_selectedGovernorate == _otherGovValue) ...[
                              const SizedBox(height: 12),
                              _buildExecutiveInputField(
                                label: isAr
                                    ? 'اكتب اسم المنطقة أو المدينة *'
                                    : 'Specify Custom Area / City *',
                                controller: _customGovController,
                                hint: isAr
                                    ? 'مثال: العليا، كافد، الدرعية...'
                                    : 'e.g. Olaya, KAFD, Diriyah...',
                                errorText: _customGovError,
                                isDark: isDark,
                                primaryText: primaryText,
                                secondaryText: secondaryText,
                                onChanged: (_) {
                                  if (_customGovError != null) {
                                    setState(() => _customGovError = null);
                                  }
                                },
                              ),
                            ],

                            const SizedBox(height: 16),

                            Text(
                              isAr ? 'النوع' : 'Gender',
                              style: AppTypography.label(color: primaryText),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildGenderPill(
                                    label: isAr ? 'ذكر' : 'Male',
                                    isSelected:
                                        _selectedGender == UserGender.male,
                                    isDark: isDark,
                                    onTap: () => setState(
                                      () => _selectedGender = UserGender.male,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildGenderPill(
                                    label: isAr ? 'أنثى' : 'Female',
                                    isSelected:
                                        _selectedGender == UserGender.female,
                                    isDark: isDark,
                                    onTap: () => setState(
                                      () => _selectedGender = UserGender.female,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _buildGenderPill(
                                    label: isAr ? 'أفضّل عدم الذكر' : 'Other',
                                    isSelected: _selectedGender ==
                                        UserGender.preferNotToSay,
                                    isDark: isDark,
                                    onTap: () => setState(
                                      () => _selectedGender =
                                          UserGender.preferNotToSay,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 20),

                            // Emergency Contact (Optional — Recommended for Safety SOS)
                            Container(
                              decoration: BoxDecoration(
                                color: isDark
                                    ? _inputFillDark
                                    : _inputFillLight,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: cardBorder,
                                  width: AppDimens.borderWidth,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () => setState(
                                      () => _isEmergencyExpanded =
                                          !_isEmergencyExpanded,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 12,
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? AppColors.teal
                                                      .withValues(alpha: 0.16)
                                                  : AppColors.tealSurface,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: const Icon(
                                              Icons.health_and_safety_outlined,
                                              color: AppColors.teal,
                                              size: 18,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  isAr
                                                      ? 'جهة اتصال الطوارئ (موصى به للأمان)'
                                                      : 'Emergency Contact (Recommended for Safety SOS)',
                                                  style: AppTypography.label(
                                                    color: primaryText,
                                                  ).copyWith(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                                Text(
                                                  isAr
                                                      ? 'اختياري · لمشاركة مسار رحلتك مع قريب أو زميل موثوق'
                                                      : 'Optional · Share live trip routes with a trusted contact',
                                                  style:
                                                      AppTypography.bodySmall(
                                                    color: secondaryText,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Icon(
                                            _isEmergencyExpanded
                                                ? Icons
                                                    .keyboard_arrow_up_rounded
                                                : Icons
                                                    .keyboard_arrow_down_rounded,
                                            color: secondaryText,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (_isEmergencyExpanded) ...[
                                    Divider(height: 1, color: cardBorder),
                                    Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          _buildExecutiveInputField(
                                            fieldKey: const ValueKey(
                                              'profile_setup_emergency_name_input',
                                            ),
                                            label: isAr
                                                ? 'اسم جهة اتصال الطوارئ'
                                                : 'Emergency Contact Name',
                                            controller:
                                                _emergencyNameController,
                                            hint: isAr
                                                ? 'مثال: ناصر القحطاني (الوالد / الأخ)'
                                                : 'e.g. Nasser Al-Qahtani (Family)',
                                            isDark: isDark,
                                            primaryText: primaryText,
                                            secondaryText: secondaryText,
                                          ),
                                          const SizedBox(height: 12),
                                          _buildSaudiPhoneField(
                                            fieldKey: const ValueKey(
                                              'profile_setup_emergency_phone_input',
                                            ),
                                            label: isAr
                                                ? 'رقم جوال الطوارئ (+966)'
                                                : 'Emergency Mobile (+966)',
                                            controller:
                                                _emergencyPhoneController,
                                            hint: '55 998 8776',
                                            errorText: _emergencyPhoneError,
                                            isDark: isDark,
                                            primaryText: primaryText,
                                            secondaryText: secondaryText,
                                            onChanged: (_) {
                                              if (_emergencyPhoneError !=
                                                  null) {
                                                setState(
                                                  () => _emergencyPhoneError =
                                                      null,
                                                );
                                              }
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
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

            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                color: cardColor,
                border: Border(
                  top: BorderSide(
                    color: cardBorder,
                    width: AppDimens.borderWidth,
                  ),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: MashwarButton(
                            key: const ValueKey('profile_setup_save_btn'),
                            height: 52,
                            text: widget.isNewRegistration
                                ? (isAr
                                    ? 'حفظ بياناتي والمتابعة'
                                    : 'Save My Data & Continue')
                                : (isAr ? 'متابعة' : 'Continue'),
                            isLoading: _isSaving,
                            onPressed: () => _handleSave(isAr),
                          ),
                        ),
                        if (showSkipBtn) ...[
                          const SizedBox(height: 6),
                          TextButton(
                            key: const ValueKey('profile_setup_skip_btn'),
                            onPressed: _isSaving
                                ? null
                                : () {
                                    Navigator.of(context).pushAndRemoveUntil(
                                      MashwarPageRoute(
                                        builder: (_) => const MainNavShell(),
                                      ),
                                      (route) => false,
                                    );
                                  },
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                isAr
                                    ? 'تخطي الآن والدخول للتطبيق'
                                    : 'Skip for now & enter app',
                                style: AppTypography.label(
                                  color: secondaryText,
                                ).copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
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

  Widget _buildSaudiPhoneField({
    required Key fieldKey,
    required String label,
    required TextEditingController controller,
    required String hint,
    required bool isDark,
    required Color primaryText,
    required Color secondaryText,
    String? errorText,
    String? helperText,
    ValueChanged<String>? onChanged,
  }) {
    final bool hasError = errorText != null && errorText.isNotEmpty;
    final borderColor =
        isDark ? Colors.white.withValues(alpha: 0.14) : _softBorder;
    final focusedColor = isDark ? _warmGold : _deepNavy;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.label(color: primaryText),
        ),
        const SizedBox(height: 6),
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            key: fieldKey,
            controller: controller,
            keyboardType: TextInputType.phone,
            onChanged: onChanged,
            style: AppTypography.body(color: primaryText),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: AppTypography.bodySecondary(
                color: secondaryText.withValues(alpha: 0.65),
              ),
              prefixIcon: Container(
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark ? _cardDark : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: borderColor,
                    width: AppDimens.borderWidth,
                  ),
                ),
                child: Text(
                  '+966',
                  style: AppTypography.label(
                    color: isDark ? _warmGold : const Color(0xFF006C35),
                  ).copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              prefixIconConstraints:
                  const BoxConstraints(minWidth: 0, minHeight: 0),
              filled: true,
              fillColor: isDark ? _inputFillDark : _inputFillLight,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 15,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: hasError ? AppColors.danger : borderColor,
                  width: hasError
                      ? AppDimens.borderWidthError
                      : AppDimens.borderWidth,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: hasError ? AppColors.danger : borderColor,
                  width: hasError
                      ? AppDimens.borderWidthError
                      : AppDimens.borderWidth,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: hasError ? AppColors.danger : focusedColor,
                  width: AppDimens.borderWidthFocused,
                ),
              ),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 4),
          Text(
            errorText,
            style: AppTypography.bodySmall(color: AppColors.danger),
          ),
        ] else if (helperText != null) ...[
          const SizedBox(height: 4),
          Text(
            helperText,
            style: AppTypography.bodySmall(color: secondaryText),
          ),
        ],
      ],
    );
  }

  Widget _buildExecutiveInputField({
    Key? fieldKey,
    required String label,
    required TextEditingController controller,
    required bool isDark,
    required Color primaryText,
    required Color secondaryText,
    String? hint,
    String? errorText,
    String? helperText,
    TextInputType? keyboardType,
    bool forceLtr = false,
    ValueChanged<String>? onChanged,
  }) {
    final bool hasError = errorText != null && errorText.isNotEmpty;
    final borderColor =
        isDark ? Colors.white.withValues(alpha: 0.14) : _softBorder;
    final focusedColor = isDark ? _warmGold : _deepNavy;

    final field = TextField(
      key: fieldKey,
      controller: controller,
      keyboardType: keyboardType,
      onChanged: onChanged,
      style: AppTypography.body(color: primaryText),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppTypography.bodySecondary(
          color: secondaryText.withValues(alpha: 0.65),
        ),
        filled: true,
        fillColor: isDark ? _inputFillDark : _inputFillLight,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: hasError ? AppColors.danger : borderColor,
            width: hasError
                ? AppDimens.borderWidthError
                : AppDimens.borderWidth,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: hasError ? AppColors.danger : borderColor,
            width: hasError
                ? AppDimens.borderWidthError
                : AppDimens.borderWidth,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: hasError ? AppColors.danger : focusedColor,
            width: AppDimens.borderWidthFocused,
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.label(color: primaryText),
        ),
        const SizedBox(height: 6),
        if (forceLtr)
          Directionality(textDirection: TextDirection.ltr, child: field)
        else
          field,
        if (hasError) ...[
          const SizedBox(height: 4),
          Text(
            errorText,
            style: AppTypography.bodySmall(color: AppColors.danger),
          ),
        ] else if (helperText != null) ...[
          const SizedBox(height: 4),
          Text(
            helperText,
            style: AppTypography.bodySmall(color: secondaryText),
          ),
        ],
      ],
    );
  }

  Widget _buildGenderPill({
    required String label,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final activeBg = isDark ? const Color(0xFF1A3A5C) : _deepNavy;
    final inactiveBg = isDark ? _inputFillDark : _inputFillLight;
    final inactiveBorder =
        isDark ? Colors.white.withValues(alpha: 0.14) : _softBorder;
    final inactiveText = isDark ? Colors.white70 : _deepNavy;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints:
              const BoxConstraints(minHeight: AppDimens.minTouchTarget),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? activeBg : inactiveBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? (isDark ? _warmGold : _deepNavy)
                  : inactiveBorder,
              width: isSelected ? 1.4 : AppDimens.borderWidth,
            ),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: AppTypography.label(
                  color: isSelected ? Colors.white : inactiveText,
                ).copyWith(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
