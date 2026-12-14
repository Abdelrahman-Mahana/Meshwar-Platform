import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../data/models/admin_platform_models.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'widgets/admin_ui_kit.dart';

class _MasterFeatureSpec {
  final String key;
  final String nameAr;
  final String nameEn;
  final String descAr;
  final String descEn;
  final IconData icon;
  final Color color;

  const _MasterFeatureSpec({
    required this.key,
    required this.nameAr,
    required this.nameEn,
    required this.descAr,
    required this.descEn,
    required this.icon,
    required this.color,
  });
}

class _CorePricingSpec {
  final String key;
  final String nameAr;
  final String nameEn;
  final String unitAr;
  final String unitEn;
  final String defaultValue;
  final String descAr;
  final String descEn;
  final IconData icon;
  final Color color;

  const _CorePricingSpec({
    required this.key,
    required this.nameAr,
    required this.nameEn,
    required this.unitAr,
    required this.unitEn,
    required this.defaultValue,
    required this.descAr,
    required this.descEn,
    required this.icon,
    required this.color,
  });
}

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  static const List<_MasterFeatureSpec> _masterFeatures = [
    _MasterFeatureSpec(
      key: 'feature_rides',
      nameAr: 'الرحلات التشاركية',
      nameEn: 'Carpool Rides',
      descAr: 'تمكين نشر وحجز مقاعد الرحلات بين المدن السعودية',
      descEn: 'Enable intercity carpool publishing and seat booking',
      icon: Icons.directions_car_rounded,
      color: AdminThemeTokens.saudiEmerald,
    ),
    _MasterFeatureSpec(
      key: 'feature_parcels',
      nameAr: 'الطرود عبر المسافرين',
      nameEn: 'Traveler Parcels',
      descAr: 'إرسال الطرود والأمانات مع المسافرين بكود OTP',
      descEn: 'Send packages with verified travelers using OTP handover',
      icon: Icons.inventory_2_rounded,
      color: AppColors.teal,
    ),
    _MasterFeatureSpec(
      key: 'feature_worksite_tasks',
      nameAr: 'التوريد والمهام',
      nameEn: 'Worksite Supply & Tasks',
      descAr: 'طلبات توريد المواقع الميدانية والمهام والإنابة',
      descEn: 'Field supply deliveries, errands, and contractor tasks',
      icon: Icons.engineering_rounded,
      color: AppColors.gold,
    ),
    _MasterFeatureSpec(
      key: 'feature_voice_calls',
      nameAr: 'المكالمات الصوتية',
      nameEn: 'Voice Calls',
      descAr: 'التواصل الصوتي المباشر بين العميل ومزود الخدمة',
      descEn: 'In-app voice calling between requester and provider',
      icon: Icons.call_rounded,
      color: AppColors.info,
    ),
    _MasterFeatureSpec(
      key: 'feature_google_auth',
      nameAr: 'التسجيل بحساب جوجل',
      nameEn: 'Google Sign-In',
      descAr: 'إتاحة الدخول السريع عبر حساب Google للمستخدمين',
      descEn: 'Allow one-tap sign-in via Google accounts',
      icon: Icons.login_rounded,
      color: AppColors.navy,
    ),
    _MasterFeatureSpec(
      key: 'feature_board_ads',
      nameAr: 'لوحة الإعلانات',
      nameEn: 'Services Board',
      descAr: 'نشر الطلبات المفتوحة وتلقي العروض على لوحة مشوار',
      descEn: 'Open request board and competitive provider offers',
      icon: Icons.campaign_rounded,
      color: AppColors.coral,
    ),
  ];

  static const List<_CorePricingSpec> _corePricingSpecs = [
    _CorePricingSpec(
      key: 'platform_commission_pct',
      nameAr: 'نسبة العمولة %',
      nameEn: 'Platform Commission %',
      unitAr: '%',
      unitEn: '%',
      defaultValue: '15',
      descAr: 'النسبة التشغيلية المعتمدة على الخدمات والرحلات',
      descEn: 'Standard platform take rate across rides & services',
      icon: Icons.percent_rounded,
      color: AppColors.gold,
    ),
    _CorePricingSpec(
      key: 'min_seat_price_sar',
      nameAr: 'الحد الأدنى للمقعد ر.س',
      nameEn: 'Min Seat Price (SAR)',
      unitAr: 'ر.س',
      unitEn: 'SAR',
      defaultValue: '25',
      descAr: 'أدنى تسعيرة مسموح بها لحجز المقعد في الرحلات',
      descEn: 'Minimum allowed fare per seat on intercity rides',
      icon: Icons.airline_seat_recline_normal_rounded,
      color: AdminThemeTokens.saudiEmerald,
    ),
    _CorePricingSpec(
      key: 'delivery_base_fee_sar',
      nameAr: 'رسوم التوصيل ر.س',
      nameEn: 'Delivery Fee (SAR)',
      unitAr: 'ر.س',
      unitEn: 'SAR',
      defaultValue: '18',
      descAr: 'الرسوم الأساسية لتوصيل الطرود والمهام داخل المملكة',
      descEn: 'Base delivery fee for parcels and tasks across KSA',
      icon: Icons.local_shipping_rounded,
      color: AppColors.teal,
    ),
  ];

  final TextEditingController _bannerArCtrl = TextEditingController();
  final TextEditingController _bannerEnCtrl = TextEditingController();
  final TextEditingController _paramSearchCtrl = TextEditingController();
  final Map<String, TextEditingController> _pricingCtrls = {};
  bool _controllersSeeded = false;
  String _paramSearch = '';

  @override
  void dispose() {
    _bannerArCtrl.dispose();
    _bannerEnCtrl.dispose();
    _paramSearchCtrl.dispose();
    for (final c in _pricingCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _showFeedback(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.coral : AppColors.teal,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  bool _isFeatureEnabled(AdminProvider admin, String key) {
    for (final f in admin.featureFlags) {
      if (f.key == key) return f.isEnabled;
    }
    return true;
  }

  void _toggleMasterFeature(
    BuildContext context,
    AdminProvider admin,
    _MasterFeatureSpec spec,
    bool isAr,
  ) {
    final existingIdx = admin.featureFlags.indexWhere((f) => f.key == spec.key);
    final nextVal = !_isFeatureEnabled(admin, spec.key);
    if (existingIdx != -1) {
      admin.toggleFeatureFlag(spec.key);
    } else {
      admin.addFeatureFlag(
        AdminFeatureFlag(
          key: spec.key,
          nameAr: spec.nameAr,
          nameEn: spec.nameEn,
          descriptionAr: spec.descAr,
          descriptionEn: spec.descEn,
          category: 'operations',
          isEnabled: nextVal,
          rolloutPct: nextVal ? 100 : 0,
          environment: admin.activeEnvironment,
          updatedAt: isAr ? 'الآن' : 'Just now',
        ),
      );
    }
    _showFeedback(
      context,
      isAr
          ? '${spec.nameAr}: ${nextVal ? "تم التفعيل" : "تم الإيقاف"}'
          : '${spec.nameEn}: ${nextVal ? "Enabled" : "Disabled"}',
    );
  }

  void _toggleMaintenanceMode(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
  ) {
    final idx =
        admin.featureFlags.indexWhere((f) => f.key == 'maintenance_mode');
    final nextVal = !admin.isMaintenanceMode;
    if (idx != -1) {
      admin.toggleFeatureFlag('maintenance_mode');
    } else {
      admin.addFeatureFlag(
        AdminFeatureFlag(
          key: 'maintenance_mode',
          nameAr: 'وضع الصيانة العام',
          nameEn: 'Global Maintenance Mode',
          descriptionAr:
              'يوقف إنشاء الطلبات الجديدة مؤقتاً أثناء الصيانة الطارئة مع إبقاء التتبع.',
          descriptionEn:
              'Emergency kill-switch pausing new orders while keeping active tracking live.',
          category: 'infra',
          isEnabled: nextVal,
          rolloutPct: nextVal ? 100 : 0,
          environment: admin.activeEnvironment,
          isKillSwitch: true,
          updatedAt: isAr ? 'الآن' : 'Just now',
        ),
      );
    }
    _showFeedback(
      context,
      isAr
          ? (nextVal
              ? 'تم تفعيل وضع الصيانة العام للتطبيق'
              : 'تم إيقاف وضع الصيانة وعودة التطبيق للعمل')
          : (nextVal
              ? 'Global Maintenance Mode enabled'
              : 'Maintenance Mode disabled — app is live'),
      isError: nextVal,
    );
  }

  String _currentPricingValue(AdminProvider admin, _CorePricingSpec spec) {
    for (final s in admin.settingsList) {
      if (s.key == spec.key) return s.value;
    }
    return spec.defaultValue;
  }

  Future<void> _savePricingSpec(
    BuildContext context,
    AdminProvider admin,
    _CorePricingSpec spec,
    bool isAr,
  ) async {
    final raw = _pricingCtrls[spec.key]?.text.trim() ?? '';
    final parsed = double.tryParse(raw);
    if (raw.isEmpty || parsed == null || parsed < 0) {
      _showFeedback(
        context,
        isAr
            ? 'يرجى إدخال قيمة رقمية صحيحة لـ ${spec.nameAr}'
            : 'Please enter a valid number for ${spec.nameEn}',
        isError: true,
      );
      return;
    }
    final prevErr = admin.lastError;
    final exists = admin.settingsList.any((s) => s.key == spec.key);
    if (exists) {
      admin.updateSetting(spec.key, raw);
    } else {
      admin.addSystemSetting(
        AdminSystemSetting(
          key: spec.key,
          nameAr: spec.nameAr,
          nameEn: spec.nameEn,
          value: raw,
          unitAr: spec.unitAr,
          unitEn: spec.unitEn,
          descriptionAr: spec.descAr,
          descriptionEn: spec.descEn,
          category: 'pricing',
        ),
      );
    }
    if (!admin.canSwitchRoleLocally) {
      await Future<void>.delayed(const Duration(milliseconds: 220));
    }
    if (!context.mounted) return;
    final err = admin.lastError;
    if (err != null && err != prevErr) {
      _showFeedback(context, err, isError: true);
      return;
    }
    _showFeedback(
      context,
      isAr
          ? 'تم حفظ ${spec.nameAr}: $raw ${spec.unitAr}'
          : 'Saved ${spec.nameEn}: $raw ${spec.unitEn}',
    );
  }

  void _editSetting(
    BuildContext context,
    AdminSystemSetting setting,
    bool isAr,
  ) {
    final controller = TextEditingController(text: setting.value);
    final admin = context.read<AdminProvider>();

    showDialog(
      context: context,
      builder: (ctx) {
        final t = AdminThemeTokens.of(ctx);
        return AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusCard),
          ),
          title: Text(
            isAr ? 'تعديل معامل التشغيل' : 'Edit Platform Parameter',
            style: TextStyle(
              color: t.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr ? setting.nameAr : setting.nameEn,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isAr ? setting.descriptionAr : setting.descriptionEn,
                  style: TextStyle(fontSize: 12, color: t.textSecondary),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(color: t.textPrimary),
                  decoration: InputDecoration(
                    suffixText: isAr ? setting.unitAr : setting.unitEn,
                    filled: true,
                    fillColor: t.surfaceAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isAr ? 'رجوع' : 'Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final val = controller.text.trim();
                if (val.isEmpty) return;
                final prevErr = admin.lastError;
                admin.updateSetting(setting.key, val);
                if (_pricingCtrls.containsKey(setting.key)) {
                  _pricingCtrls[setting.key]!.text = val;
                }
                if (!admin.canSwitchRoleLocally) {
                  await Future<void>.delayed(const Duration(milliseconds: 220));
                }
                if (!ctx.mounted) return;
                final err = admin.lastError;
                Navigator.of(ctx).pop();
                if (!context.mounted) return;
                if (err != null && err != prevErr) {
                  _showFeedback(context, err, isError: true);
                } else {
                  _showFeedback(
                    context,
                    isAr
                        ? 'تم تحديث ${setting.nameAr} إلى $val'
                        : 'Updated ${setting.nameEn} to $val',
                  );
                }
              },
              child: Text(isAr ? 'تأكيد' : 'Confirm'),
            ),
          ],
        );
      },
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.dispose();
      });
    });
  }

  void _openAddSettingDialog(BuildContext context, bool isAr) {
    final admin = context.read<AdminProvider>();
    final keyCtrl = TextEditingController();
    final nameArCtrl = TextEditingController();
    final nameEnCtrl = TextEditingController();
    final valCtrl = TextEditingController();
    final unitCtrl = TextEditingController(text: isAr ? 'ر.س' : 'SAR');

    showDialog(
      context: context,
      builder: (ctx) {
        final t = AdminThemeTokens.of(ctx);
        return AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            isAr ? 'إضافة معامل نظام جديد' : 'Add Custom System Setting',
            style: TextStyle(
              color: t.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: keyCtrl,
                    style: TextStyle(color: t.textPrimary),
                    decoration: InputDecoration(
                      labelText: isAr
                          ? 'المفتاح البرمجي (مثل: max_escrow_sar)'
                          : 'Key (e.g. max_escrow_sar)',
                      filled: true,
                      fillColor: t.surfaceAlt,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameArCtrl,
                    style: TextStyle(color: t.textPrimary),
                    decoration: InputDecoration(
                      labelText: isAr ? 'الاسم بالعربية' : 'Arabic Name',
                      filled: true,
                      fillColor: t.surfaceAlt,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameEnCtrl,
                    style: TextStyle(color: t.textPrimary),
                    decoration: InputDecoration(
                      labelText: isAr ? 'الاسم بالإنجليزية' : 'English Name',
                      filled: true,
                      fillColor: t.surfaceAlt,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: valCtrl,
                          style: TextStyle(color: t.textPrimary),
                          decoration: InputDecoration(
                            labelText: isAr ? 'القيمة' : 'Value',
                            filled: true,
                            fillColor: t.surfaceAlt,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: unitCtrl,
                          style: TextStyle(color: t.textPrimary),
                          decoration: InputDecoration(
                            labelText: isAr ? 'الوحدة' : 'Unit',
                            filled: true,
                            fillColor: t.surfaceAlt,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final k = keyCtrl.text.trim();
                if (k.isEmpty || valCtrl.text.trim().isEmpty) {
                  _showFeedback(
                    context,
                    isAr
                        ? 'يرجى إدخال المفتاح البرمجي والقيمة'
                        : 'Please enter both key and value',
                    isError: true,
                  );
                  return;
                }
                final prevErr = admin.lastError;
                admin.addSystemSetting(
                  AdminSystemSetting(
                    key: k,
                    nameAr: nameArCtrl.text.trim().isEmpty
                        ? k
                        : nameArCtrl.text.trim(),
                    nameEn: nameEnCtrl.text.trim().isEmpty
                        ? k
                        : nameEnCtrl.text.trim(),
                    value: valCtrl.text.trim(),
                    unitAr: unitCtrl.text.trim(),
                    unitEn: unitCtrl.text.trim(),
                    descriptionAr: 'معامل تحكم مضاف عبر الإعدادات الديناميكية',
                    descriptionEn:
                        'Dynamically provisioned configuration parameter',
                  ),
                );
                if (!admin.canSwitchRoleLocally) {
                  await Future<void>.delayed(const Duration(milliseconds: 220));
                }
                if (!ctx.mounted) return;
                final err = admin.lastError;
                Navigator.of(ctx).pop();
                if (!context.mounted) return;
                if (err != null && err != prevErr) {
                  _showFeedback(context, err, isError: true);
                  return;
                }
                _showFeedback(
                  context,
                  isAr
                      ? 'تم حفظ المعامل الجديد بنجاح'
                      : 'New parameter saved & synced',
                );
              },
              child: Text(isAr ? 'حفظ المعامل' : 'Save Parameter'),
            ),
          ],
        );
      },
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        keyCtrl.dispose();
        nameArCtrl.dispose();
        nameEnCtrl.dispose();
        valCtrl.dispose();
        unitCtrl.dispose();
      });
    });
  }

  String _severityLabel(String sev, bool isAr) {
    switch (sev) {
      case 'warning':
        return isAr ? 'تنبيه' : 'WARNING';
      case 'urgent':
        return isAr ? 'عاجل' : 'URGENT';
      default:
        return isAr ? 'معلومات' : 'INFO';
    }
  }

  Color _severityColor(String sev) {
    switch (sev) {
      case 'warning':
        return AppColors.gold;
      case 'urgent':
        return AppColors.coral;
      default:
        return AppColors.info;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);

    if (!_controllersSeeded) {
      _bannerArCtrl.text = admin.broadcastBanner.messageAr;
      _bannerEnCtrl.text = admin.broadcastBanner.messageEn;
      for (final spec in _corePricingSpecs) {
        _pricingCtrls[spec.key] =
            TextEditingController(text: _currentPricingValue(admin, spec));
      }
      _controllersSeeded = true;
    }

    final banner = admin.broadcastBanner;
    final isMaint = admin.isMaintenanceMode;
    final activeFeatureCount = _masterFeatures
        .where((spec) => _isFeatureEnabled(admin, spec.key))
        .length;
    final normSeverity = AdminBroadcastBanner.normalizeSeverity(banner.severity);
    final sevColor = _severityColor(normSeverity);

    final filteredSettings = admin.settingsList.where((s) {
      if (_paramSearch.isEmpty) return true;
      final q = _paramSearch.toLowerCase();
      return s.key.toLowerCase().contains(q) ||
          s.nameAr.toLowerCase().contains(q) ||
          s.nameEn.toLowerCase().contains(q) ||
          s.descriptionAr.toLowerCase().contains(q) ||
          s.descriptionEn.toLowerCase().contains(q);
    }).toList();

    return AdminPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. App Master Control Center Header & Maintenance Mode Switch
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isMaint
                  ? AppColors.coral.withValues(alpha: t.isDark ? 0.18 : 0.08)
                  : t.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isMaint ? AppColors.coral : t.border,
                width: isMaint ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: (isMaint
                                      ? AppColors.coral
                                      : AdminThemeTokens.saudiEmerald)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              isMaint
                                  ? Icons.construction_rounded
                                  : Icons.shield_rounded,
                              color: isMaint
                                  ? AppColors.coral
                                  : AdminThemeTokens.saudiEmerald,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAr
                                      ? 'مركز التحكم العام لتطبيق مشوار (السعودية)'
                                      : 'MASHWAR KSA App Master Control Center',
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  isAr
                                      ? 'وضع الصيانة العام · التحكم الفوري بالميزات، شريط الإعلانات، والتسعير عبر المملكة'
                                      : 'Global Maintenance Mode · Live feature switches, announcement banner & pricing controls',
                                  style: TextStyle(
                                    color: t.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isMaint
                            ? AppColors.coral.withValues(alpha: 0.16)
                            : t.surfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isMaint ? AppColors.coral : t.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr ? 'وضع الصيانة العام' : 'Maintenance Mode',
                                style: TextStyle(
                                  color: isMaint
                                      ? AppColors.coral
                                      : t.textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                isMaint
                                    ? (isAr
                                        ? 'التطبيق في وضع الصيانة الآن'
                                        : 'Orders paused globally')
                                    : (isAr
                                        ? 'التطبيق يعمل بشكل طبيعي'
                                        : 'All systems operational'),
                                style: TextStyle(
                                  color: isMaint
                                      ? AppColors.coral
                                      : t.accentTeal,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Switch(
                            value: isMaint,
                            activeThumbColor: AppColors.coral,
                            onChanged: (_) =>
                                _toggleMaintenanceMode(context, admin, isAr),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. Feature Flags Master Switchboard (6 Core Modules)
          AdminSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr
                              ? 'التحكم الفوري بوحدات وميزات التطبيق (Feature Flags)'
                              : 'App Feature Flags & Module Controls',
                          style: TextStyle(
                            color: t.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isAr
                              ? 'فعّل أو أوقف أي وحدة في تطبيق المستخدمين فوراً مع تسجيل تلقائي في سجل التدقيق'
                              : 'Enable or pause consumer app modules live with instant audit logging',
                          style: TextStyle(color: t.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AdminThemeTokens.saudiEmerald
                            .withValues(alpha: t.isDark ? 0.2 : 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        isAr
                            ? '$activeFeatureCount / ${_masterFeatures.length} ميزة نشطة'
                            : '$activeFeatureCount / ${_masterFeatures.length} Active',
                        style: TextStyle(
                          color: t.accentSaudiEmerald,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    final cols = w >= 1060 ? 3 : (w >= 620 ? 2 : 1);
                    final cardW = (w - (12 * (cols - 1))) / cols;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: _masterFeatures.map((spec) {
                        final enabled = _isFeatureEnabled(admin, spec.key);
                        return SizedBox(
                          width: cardW,
                          child: Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: t.surfaceAlt,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: enabled
                                    ? spec.color.withValues(alpha: 0.45)
                                    : t.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: spec.color.withValues(
                                      alpha: t.isDark ? 0.2 : 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    spec.icon,
                                    color: spec.color,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isAr ? spec.nameAr : spec.nameEn,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: t.textPrimary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        isAr ? spec.descAr : spec.descEn,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: t.textSecondary,
                                          fontSize: 11,
                                          height: 1.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Switch(
                                  value: enabled,
                                  activeThumbColor:
                                      AdminThemeTokens.saudiEmerald,
                                  onChanged: (_) => _toggleMasterFeature(
                                    context,
                                    admin,
                                    spec,
                                    isAr,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3. Global In-App Announcement Banner
          AdminSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr
                                ? 'شريط الإعلان العام داخل التطبيق'
                                : 'Global In-App Announcement Banner',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isAr
                                ? 'يظهر مباشرةً أعلى الشاشة الرئيسية لكل المستخدمين في المملكة (عربي + إنجليزي + مستوى الأهمية)'
                                : 'Displays instantly at the top of the MASHWAR KSA Home screen',
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          banner.isEnabled
                              ? (isAr ? 'مفعّل' : 'Active')
                              : (isAr ? 'متوقف' : 'Hidden'),
                          style: TextStyle(
                            color: banner.isEnabled
                                ? t.accentTeal
                                : t.textSecondary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Switch(
                          value: banner.isEnabled,
                          activeThumbColor: AdminThemeTokens.saudiEmerald,
                          onChanged: (v) {
                            admin.updateBroadcastBanner(
                              banner.copyWith(
                                isEnabled: v,
                                messageAr: _bannerArCtrl.text.trim(),
                                messageEn: _bannerEnCtrl.text.trim(),
                              ),
                            );
                            _showFeedback(
                              context,
                              isAr
                                  ? (v
                                      ? 'تم تفعيل شريط الإعلان العام'
                                      : 'تم إخفاء شريط الإعلان العام')
                                  : (v
                                      ? 'Announcement banner enabled'
                                      : 'Announcement banner hidden'),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Live Preview Strip
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: sevColor.withValues(alpha: t.isDark ? 0.2 : 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: sevColor.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.campaign_rounded, color: sevColor, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isAr
                              ? (_bannerArCtrl.text.trim().isEmpty
                                  ? 'معاينة شريط الإعلان العام داخل التطبيق...'
                                  : _bannerArCtrl.text.trim())
                              : (_bannerEnCtrl.text.trim().isEmpty
                                  ? 'Live preview of the in-app announcement banner...'
                                  : _bannerEnCtrl.text.trim()),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bannerArCtrl,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(color: t.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'رسالة الإعلان بالعربية'
                        : 'Arabic Announcement Message',
                    filled: true,
                    fillColor: t.surfaceAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: t.border),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bannerEnCtrl,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(color: t.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'رسالة الإعلان بالإنجليزية'
                        : 'English Announcement Message',
                    filled: true,
                    fillColor: t.surfaceAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: t.border),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final sev in ['info', 'warning', 'urgent'])
                      Builder(
                        builder: (_) {
                          final isSelected = normSeverity == sev;
                          return ChoiceChip(
                            label: Text(_severityLabel(sev, isAr)),
                            selected: isSelected,
                            selectedColor: t.isDark
                                ? AdminThemeTokens.warmGold
                                : AdminThemeTokens.deepNavy,
                            backgroundColor:
                                t.isDark ? t.surfaceAlt : Colors.white,
                            checkmarkColor: t.isDark
                                ? AdminThemeTokens.deepNavy
                                : AdminThemeTokens.warmGold,
                            side: BorderSide(
                              color: isSelected
                                  ? (t.isDark
                                      ? AdminThemeTokens.warmGold
                                      : AdminThemeTokens.deepNavy)
                                  : t.border,
                            ),
                            labelStyle: TextStyle(
                              color: isSelected
                                  ? (t.isDark
                                      ? AdminThemeTokens.deepNavy
                                      : Colors.white)
                                  : t.textPrimary,
                              fontWeight: isSelected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              fontSize: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            onSelected: (_) {
                              admin.updateBroadcastBanner(
                                banner.copyWith(
                                  severity:
                                      AdminBroadcastBanner.normalizeSeverity(sev),
                                  messageAr: _bannerArCtrl.text.trim(),
                                  messageEn: _bannerEnCtrl.text.trim(),
                                ),
                              );
                              _showFeedback(
                                context,
                                isAr
                                    ? 'تم تحديث مستوى الإعلان إلى: ${_severityLabel(sev, true)}'
                                    : 'Banner severity set to ${sev.toUpperCase()}',
                              );
                            },
                          );
                        },
                      ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: t.isDark
                            ? AdminThemeTokens.warmGold
                            : AdminThemeTokens.deepNavy,
                        foregroundColor: t.isDark
                            ? AdminThemeTokens.deepNavy
                            : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.campaign_rounded, size: 17),
                      label: Text(isAr ? 'بث وتحديث النص' : 'Push Banner'),
                      onPressed: () async {
                        final prevErr = admin.lastError;
                        admin.updateBroadcastBanner(
                          banner.copyWith(
                            isEnabled: true,
                            severity: normSeverity,
                            messageAr: _bannerArCtrl.text.trim(),
                            messageEn: _bannerEnCtrl.text.trim(),
                          ),
                        );
                        if (!admin.canSwitchRoleLocally) {
                          await Future<void>.delayed(
                            const Duration(milliseconds: 220),
                          );
                        }
                        if (!context.mounted) return;
                        final err = admin.lastError;
                        if (err != null && err != prevErr) {
                          _showFeedback(context, err, isError: true);
                          return;
                        }
                        _showFeedback(
                          context,
                          isAr
                              ? 'تم تفعيل شريط البث على التطبيق مباشرة'
                              : 'Live banner pushed to client app',
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 4. Platform Pricing & Commission Thresholds
          AdminSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr
                      ? 'التسعير والعمولات الأساسية للمنصة (ر.س)'
                      : 'Platform Pricing & Commission Thresholds (SAR)',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isAr
                      ? 'اضبط نسبة العمولة، الحد الأدنى للمقعد، ورسوم التوصيل مع حفظ ومزامنة فورية'
                      : 'Tune commission rate, minimum seat fare, and delivery fees with instant sync',
                  style: TextStyle(color: t.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    final cols = w >= 980 ? 3 : (w >= 620 ? 2 : 1);
                    final cardW = (w - (12 * (cols - 1))) / cols;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: _corePricingSpecs.map((spec) {
                        final ctrl = _pricingCtrls[spec.key]!;
                        return SizedBox(
                          width: cardW,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: t.surfaceAlt,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: t.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: spec.color.withValues(
                                          alpha: t.isDark ? 0.2 : 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      child: Icon(
                                        spec.icon,
                                        color: spec.color,
                                        size: 18,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        isAr ? spec.nameAr : spec.nameEn,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: t.textPrimary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isAr ? spec.descAr : spec.descEn,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: t.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: ctrl,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                        style: TextStyle(
                                          color: t.textPrimary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          suffixText: isAr
                                              ? spec.unitAr
                                              : spec.unitEn,
                                          filled: true,
                                          fillColor: t.surface,
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            AdminThemeTokens.saudiEmerald,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 12,
                                        ),
                                      ),
                                      onPressed: () => _savePricingSpec(
                                        context,
                                        admin,
                                        spec,
                                        isAr,
                                      ),
                                      child: Text(
                                        isAr ? 'حفظ' : 'Save',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 5. All System Parameters Table
          AdminSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      isAr
                          ? 'معاملات التشغيل وقواعد المطابقة والضمان'
                          : 'Operational Thresholds & Matching Parameters',
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 240),
                          child: TextField(
                            controller: _paramSearchCtrl,
                            onChanged: (v) =>
                                setState(() => _paramSearch = v.trim()),
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: 12.5,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 17,
                              ),
                              hintText: isAr
                                  ? 'بحث في المعاملات...'
                                  : 'Filter parameters...',
                              filled: true,
                              fillColor: t.surfaceAlt,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(color: t.border),
                              ),
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: Text(
                            isAr ? 'إضافة معامل جديد' : 'Add Parameter',
                          ),
                          onPressed: () =>
                              _openAddSettingDialog(context, isAr),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                AdminAdaptiveDataView<AdminSystemSetting>(
                  items: filteredSettings,
                  minTableWidth: 820,
                  columns: [
                    DataColumn(label: Text(isAr ? 'الإعداد' : 'Parameter')),
                    DataColumn(label: Text(isAr ? 'القيمة' : 'Value')),
                    DataColumn(label: Text(isAr ? 'الوصف' : 'Description')),
                    DataColumn(label: Text(isAr ? 'تعديل' : 'Edit')),
                  ],
                  buildRow: (setting) => DataRow(
                    cells: [
                      DataCell(
                        Text(
                          isAr ? setting.nameAr : setting.nameEn,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: t.surfaceMuted,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: t.border),
                          ),
                          child: Text(
                            '${setting.value} ${isAr ? setting.unitAr : setting.unitEn}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: t.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 320),
                          child: Text(
                            isAr
                                ? setting.descriptionAr
                                : setting.descriptionEn,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      DataCell(
                        IconButton(
                          tooltip: isAr ? 'تعديل' : 'Edit',
                          icon: Icon(
                            Icons.edit_outlined,
                            color: t.accentTeal,
                            size: 20,
                          ),
                          onPressed: () => _editSetting(context, setting, isAr),
                        ),
                      ),
                    ],
                  ),
                  buildMobileCard: (ctx, setting) => Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: t.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: t.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                isAr ? setting.nameAr : setting.nameEn,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${setting.value} ${isAr ? setting.unitAr : setting.unitEn}',
                              style: TextStyle(
                                color: t.accentTeal,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isAr ? setting.descriptionAr : setting.descriptionEn,
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton(
                            onPressed: () =>
                                _editSetting(context, setting, isAr),
                            child: Text(isAr ? 'تعديل القيمة' : 'Edit'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
