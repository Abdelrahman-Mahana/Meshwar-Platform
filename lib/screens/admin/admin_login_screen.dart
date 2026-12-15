import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../admin_main.dart';
import '../../core/config/app_environment.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_embedded_google_map.dart';
import '../../data/services/google_maps_service.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'admin_shell.dart';
import 'widgets/admin_ui_kit.dart';

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _passwordFocusNode = FocusNode();
  bool _hasError = false;
  String? _validationError;
  int _remainingAttempts = 5;
  DateTime? _lockoutUntil;
  bool _isLoading = false;
  bool _obscurePassword = true;

  bool get _isLockedOut =>
      _lockoutUntil != null && DateTime.now().isBefore(_lockoutUntil!);

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (_isLoading) return;
    final isAr = context.read<SettingsProvider>().isArabic;
    if (_isLockedOut) {
      setState(() {
        _validationError = null;
        _hasError = true;
      });
      return;
    }
    if (_lockoutUntil != null && !DateTime.now().isBefore(_lockoutUntil!)) {
      _lockoutUntil = null;
      _remainingAttempts = 5;
    }

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      final msg = email.isEmpty && password.isEmpty
          ? (isAr
              ? 'يرجى إدخال البريد الإلكتروني وكلمة المرور.'
              : 'Please enter your admin email and password.')
          : (email.isEmpty
              ? (isAr
                  ? 'يرجى إدخال البريد الإلكتروني الإداري.'
                  : 'Please enter your admin email address.')
              : (isAr
                  ? 'يرجى إدخال كلمة المرور.'
                  : 'Please enter your password.'));
      setState(() {
        _isLoading = false;
        _validationError = msg;
        _hasError = true;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _validationError = null;
      _hasError = false;
    });

    final admin = context.read<AdminProvider>();
    final bool ok;
    if (AppEnvironment.useDevMocks && admin.isDevMockMode) {
      ok = admin.login(email, password);
    } else {
      ok = await admin.signInStaffWithFirebase(email, password);
    }

    if (!mounted) return;

    if (ok) {
      setState(() {
        _isLoading = false;
        _remainingAttempts = 5;
        _lockoutUntil = null;
      });
      final insideShell =
          context.findAncestorWidgetOfExactType<AdminShell>() != null;
      final insideAdminApp =
          context.findAncestorWidgetOfExactType<MashwarAdminWebApp>() != null;
      if (!insideShell && !insideAdminApp) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const AdminShell()),
        );
      }
    } else {
      setState(() {
        _isLoading = false;
        _hasError = true;
        if (_remainingAttempts > 0) {
          _remainingAttempts--;
        }
        if (_remainingAttempts == 0) {
          _lockoutUntil = DateTime.now().add(const Duration(seconds: 30));
        }
      });
    }
  }

  void _fillDemoRole(AdminRole role) {
    if (!AppEnvironment.useDevMocks) return;
    setState(() {
      _emailController.text = 'dev-staff@mashwar.sa';
      _passwordController.text = 'dev-mock-only';
      _validationError = null;
      _hasError = false;
    });
    context.read<AdminProvider>().setActiveRole(role);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final isAr = settings.isArabic;
    final t = AdminThemeTokens.of(context);

    return Scaffold(
      backgroundColor: t.scaffoldBg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 960) {
              return Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AdminThemeTokens.deepNavy,
                            AdminThemeTokens.deepNavyDark,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      padding: const EdgeInsets.all(36),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      AdminThemeTokens.warmGold,
                                      Color(0xFFE08D0B),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(
                                  child: Text(
                                    isAr ? 'م' : 'M',
                                    style: AppTypography.brandLogo(
                                      size: 22,
                                      color: AdminThemeTokens.deepNavy,
                                    ).copyWith(fontWeight: FontWeight.w900),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  isAr ? 'رفيقك السعودية · قيادة العمليات' : 'RAFEEQAK KSA · Operations Command',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.title(color: Colors.white)
                                      .copyWith(fontSize: 18, fontWeight: FontWeight.w800),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AdminThemeTokens.saudiEmerald.withValues(alpha: 0.30),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AdminThemeTokens.saudiEmeraldBright.withValues(alpha: 0.65),
                                  ),
                                ),
                                child: Text(
                                  isAr ? 'السعودية · v2.5.0' : 'KSA · v2.5.0',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AdminThemeTokens.saudiEmeraldBright,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            isAr
                                ? 'تابع عمليات المملكة في مكان واحد: الرحلات التشاركية، الطرود بين المدن، التوريد الميداني، مراجعة الهوية الوطنية / الإقامة، ورسائل admin.mashwar.sa.'
                                : 'Command KSA daily operations from one workspace: shared trips, intercity parcels, worksite supply, Saudi National ID / Iqama KYC, and admin.mashwar.sa inquiries.',
                            style: AppTypography.body(color: const Color(0xFFCBD5E1))
                                .copyWith(fontSize: 14, height: 1.55),
                          ),
                          const SizedBox(height: 20),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: const BorderRadius.all(Radius.circular(18)),
                              child: LayoutBuilder(
                                builder: (context, mapBox) {
                                  return MashwarEmbeddedGoogleMap(
                                    key: const ValueKey('admin_login_live_map'),
                                    origin: 'الرياض',
                                    destination: 'جدة',
                                    vehicleMode: MashwarMapVehicleMode.supply,
                                    stylePreset: MashwarMapStylePreset.night,
                                    showTraffic: true,
                                    height: mapBox.maxHeight.clamp(220.0, 520.0),
                                    borderRadius: 18,
                                  );
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              _securityChip(Icons.verified_user_rounded, isAr ? 'الهوية الوطنية / الإقامة (10 أرقام)' : 'Saudi National ID / Iqama (10-digit)'),
                              _securityChip(Icons.spatial_audio_off_rounded, isAr ? 'WebRTC وتتبع الضيوف /track/' : 'WebRTC Voice & /track/ Sync'),
                              _securityChip(Icons.cloud_done_rounded, isAr ? 'صلاحيات 5 أدوار · عزل الأسرار' : '5-Role RBAC · Secrets Isolation'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 5,
                    child: _buildFormCard(context, settings, isAr),
                  ),
                ],
              );
            }
            return _buildFormCard(context, settings, isAr);
          },
        ),
      ),
    );
  }

  Widget _securityChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AdminThemeTokens.warmGold),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.label(color: Colors.white)
                  .copyWith(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard(BuildContext context, SettingsProvider settings, bool isAr) {
    final t = AdminThemeTokens.of(context);
    final screenW = MediaQuery.sizeOf(context).width;
    final cardPadding = screenW < 420 ? 18.0 : AppDimens.space24;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(screenW < 420 ? 14 : AppDimens.space24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Container(
            padding: EdgeInsets.all(cardPadding),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: t.border),
              boxShadow: [
                BoxShadow(
                  color: AdminThemeTokens.deepNavy.withValues(alpha: t.isDark ? 0.30 : 0.06),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [AdminThemeTokens.warmGold, Color(0xFFE08D0B)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Center(
                            child: Text(
                              isAr ? 'م' : 'M',
                              style: AppTypography.brandLogo(
                                size: 20,
                                color: AdminThemeTokens.deepNavy,
                              ).copyWith(fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: AdminThemeTokens.deepNavy.withValues(alpha: t.isDark ? 0.45 : 0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: t.isDark
                                  ? AdminThemeTokens.warmGold.withValues(alpha: 0.35)
                                  : AdminThemeTokens.deepNavy.withValues(alpha: 0.16),
                            ),
                          ),
                          child: Text(
                            'KSA · v2.5.0',
                            style: AppTypography.label(
                              color: t.isDark ? AdminThemeTokens.warmGold : AdminThemeTokens.deepNavy,
                            ).copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                    ActionChip(
                      backgroundColor: t.surfaceAlt,
                      side: BorderSide(color: t.border, width: 0.8),
                      avatar: Icon(Icons.language_rounded, size: 16, color: t.accentSaudiEmerald),
                      label: Text(
                        isAr ? 'English' : 'العربية',
                        style: AppTypography.label(color: t.textPrimary)
                            .copyWith(fontWeight: FontWeight.w700, fontSize: 11),
                      ),
                      onPressed: settings.toggleLanguage,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    isAr ? 'تسجيل دخول فريق الإدارة' : 'Operations Team Sign In',
                    maxLines: 1,
                    style: AppTypography.title(color: t.textPrimary)
                        .copyWith(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isAr ? 'رفيقك السعودية · إدارة الرحلات والطرود والتوريد' : 'RAFEEQAK KSA · Trips, Parcels & Supply Ops',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label(color: t.textSecondary),
                ),
                if (AppEnvironment.useDevMocks) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.goldSurface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.developer_mode_rounded,
                              size: 16,
                              color: AppColors.warning,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                isAr
                                    ? 'وضع التطوير التجريبي (DEV MOCK ONLY)'
                                    : 'DEV MOCK MODE ONLY — Not active in production',
                                style: AppTypography.label(
                                  color: AppColors.navy,
                                ).copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _roleChip(
                              AdminRole.superAdmin,
                              Icons.shield_rounded,
                              isAr ? 'مشرف أول' : 'Super Admin',
                              AppColors.navy,
                            ),
                            _roleChip(
                              AdminRole.reviewAdmin,
                              Icons.verified_user_rounded,
                              isAr ? 'مراجعة الهوية' : 'KYC Reviewer',
                              AppColors.teal,
                            ),
                            _roleChip(
                              AdminRole.supportAdmin,
                              Icons.support_agent_rounded,
                              isAr ? 'الدعم والنزاعات' : 'Support',
                              const Color(0xFFD97706),
                            ),
                            _roleChip(
                              AdminRole.financeAdmin,
                              Icons.account_balance_wallet_rounded,
                              isAr ? 'مالية وضمان' : 'Escrow',
                              AdminThemeTokens.saudiEmerald,
                            ),
                            _roleChip(
                              AdminRole.devopsAdmin,
                              Icons.terminal_rounded,
                              'DevOps / SRE',
                              const Color(0xFF4338CA),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (_hasError) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.dangerBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _validationError ??
                                (_isLockedOut
                                    ? (isAr
                                        ? 'تم تجاوز الحد المسموح من المحاولات. يرجى الانتظار 30 ثانية ثم إعادة المحاولة.'
                                        : 'Too many failed attempts. Please wait 30 seconds before trying again.')
                                    : (context.watch<AdminProvider>().authError ??
                                        (isAr
                                            ? 'بيانات الدخول غير صحيحة أو الحساب غير مخوّل. باقي $_remainingAttempts محاولات'
                                            : 'Invalid credentials or inactive staff access. $_remainingAttempts attempts remaining'))),
                            style: AppTypography.label(color: AppColors.danger).copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                Text(isAr ? 'البريد الإلكتروني الإداري' : 'Admin Email', style: AppTypography.label(color: t.textPrimary).copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  key: const ValueKey('admin_login_email_input'),
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  textDirection: TextDirection.ltr,
                  onChanged: (_) {
                    if (_validationError != null) {
                      setState(() {
                        _validationError = null;
                        _hasError = false;
                      });
                    }
                  },
                  onSubmitted: (_) => _passwordFocusNode.requestFocus(),
                  style: AppTypography.body(color: t.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'staff@mashwar.sa',
                    hintStyle: AppTypography.bodySecondary(
                      color: t.textSecondary.withValues(alpha: 0.72),
                    ),
                    prefixIcon: Icon(Icons.email_outlined, color: t.accentPrimary),
                    filled: true,
                    fillColor: t.surfaceAlt,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppDimens.radiusField)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppDimens.radiusField),
                      borderSide: BorderSide(color: t.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppDimens.radiusField),
                      borderSide: BorderSide(color: t.accentPrimary, width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(isAr ? 'كلمة المرور' : 'Password', style: AppTypography.label(color: t.textPrimary).copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  key: const ValueKey('admin_login_password_input'),
                  controller: _passwordController,
                  focusNode: _passwordFocusNode,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  textDirection: TextDirection.ltr,
                  onChanged: (_) {
                    if (_validationError != null) {
                      setState(() {
                        _validationError = null;
                        _hasError = false;
                      });
                    }
                  },
                  onSubmitted: (_) => _handleLogin(),
                  style: AppTypography.body(color: t.textPrimary),
                  decoration: InputDecoration(
                    hintText: '••••••••',
                    hintStyle: AppTypography.bodySecondary(
                      color: t.textSecondary.withValues(alpha: 0.72),
                    ),
                    prefixIcon: Icon(Icons.lock_outline_rounded, color: t.accentPrimary),
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword
                          ? (isAr ? 'إظهار كلمة المرور' : 'Show password')
                          : (isAr ? 'إخفاء كلمة المرور' : 'Hide password'),
                      icon: Icon(_obscurePassword ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 20),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    filled: true,
                    fillColor: t.surfaceAlt,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppDimens.radiusField)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppDimens.radiusField),
                      borderSide: BorderSide(color: t.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppDimens.radiusField),
                      borderSide: BorderSide(color: t.accentPrimary, width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                MashwarButton(
                  text: _isLoading
                      ? (isAr ? 'جاري التحقق من الصلاحيات...' : 'Checking access...')
                      : (isAr ? 'دخول لوحة الإدارة' : 'Sign in to Admin Portal'),
                  isLoading: _isLoading,
                  onPressed: _handleLogin,
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton.icon(
                    onPressed: () async {
                      try {
                        await launchUrl(
                          Uri.base.resolve('/landing/'),
                          webOnlyWindowName: '_blank',
                        );
                      } catch (_) {}
                    },
                    icon: Icon(Icons.public_rounded, size: 16, color: t.accentPrimary),
                    label: Text(
                      isAr ? 'صفحة رفيقك التعريفية' : 'Public Landing Page',
                      style: AppTypography.bodySecondary(color: t.accentPrimary)
                          .copyWith(fontWeight: FontWeight.w600, fontSize: 12.5),
                    ),
                  ),
                ),
                if (Navigator.of(context).canPop()) ...[
                  const SizedBox(height: 4),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        isAr ? 'الرجوع لتطبيق رفيقك' : 'Back to RAFEEQAK App',
                        style: AppTypography.bodySecondary(color: t.accentPrimary)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Divider(height: 1, color: t.border.withValues(alpha: 0.7)),
                const SizedBox(height: 10),
                Text(
                  isAr
                      ? 'بوابة رفيقك التنفيذية · v2.5.0 · مصادقة Firebase محمية بـ 5 أدوار'
                      : 'RAFEEQAK Command Portal · v2.5.0 · 5-Role RBAC & Firebase Auth',
                  textAlign: TextAlign.center,
                  style: AppTypography.label(color: t.textSecondary).copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _roleChip(AdminRole role, IconData icon, String label, Color color) {
    final activeRole = context.watch<AdminProvider>().activeRole;
    final isSel = activeRole == role;
    return ActionChip(
      backgroundColor: isSel ? color.withValues(alpha: 0.14) : const Color(0xFFF8FAFC),
      side: BorderSide(color: isSel ? color : const Color(0xFFCBD5E1), width: isSel ? 1.4 : 0.8),
      avatar: Icon(icon, size: 14, color: color),
      label: Text(
        label,
        style: AppTypography.label(color: color)
            .copyWith(fontSize: 11, fontWeight: FontWeight.w700),
      ),
      onPressed: () => _fillDemoRole(role),
    );
  }
}
