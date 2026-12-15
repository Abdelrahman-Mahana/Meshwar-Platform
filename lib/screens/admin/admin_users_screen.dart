import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'widgets/admin_ui_kit.dart';

const List<(String, String, String, IconData)> _kCapabilitySpecs = [
  (
    'book_rides',
    'حجز الرحلات التشاركية',
    'Book Shared Rides',
    Icons.airline_seat_recline_normal_rounded,
  ),
  (
    'publish_rides',
    'نشر رحلات كسائق',
    'Publish Rides as Driver',
    Icons.directions_car_filled_rounded,
  ),
  (
    'send_parcels',
    'إرسال واستقبال الطرود',
    'Send & Receive Parcels',
    Icons.inventory_2_outlined,
  ),
  (
    'request_supply',
    'إنشاء وتلقي طلبات التوريد',
    'Create & Receive Supply Requests',
    Icons.construction_rounded,
  ),
  (
    'post_ads',
    'نشر إعلانات على اللوحة',
    'Post Ads on Board',
    Icons.campaign_outlined,
  ),
  (
    'voice_calls',
    'المكالمات الصوتية',
    'Voice Calls',
    Icons.call_rounded,
  ),
];

const List<String> _kSaudiCities = [
  'الرياض',
  'جدة',
  'الدمام',
  'مكة المكرمة',
  'المدينة المنورة',
  'الخبر',
  'أبها',
  'تبوك',
  'القصيم',
];

const List<String> _kUserRoles = [
  'راكب وسائق',
  'سائق ومزود',
  'سائق',
  'راكب',
];

bool _isUserVerified(AdminUserItem user) {
  final q = user.qidStatus.trim();
  if (q == 'الهوية موثقة' ||
      q == 'هوية + حساب أعمال' ||
      q == 'موثق' ||
      q == 'QID موثق' ||
      q == 'QID + حساب أعمال') {
    return true;
  }
  if (q.toLowerCase().contains('verified') &&
      !q.toLowerCase().contains('unverified')) {
    return true;
  }
  return q.contains('موثق') && !q.contains('غير');
}

bool _isDriverOrProvider(AdminUserItem user) {
  final r = user.role.toLowerCase();
  return user.role.contains('سائق') ||
      user.role.contains('مزود') ||
      r.contains('driver') ||
      r.contains('provider');
}

bool _isPassenger(AdminUserItem user) {
  final r = user.role.toLowerCase();
  return user.role.contains('راكب') || r.contains('passenger');
}

bool _isActiveStatus(String status) {
  final s = status.trim().toLowerCase();
  return status.trim() == 'نشط' || s == 'active';
}

bool _isSuspendedOrBanned(String status) {
  final s = status.trim().toLowerCase();
  return status.trim() == 'موقوف' ||
      status.trim() == 'محظور' ||
      s == 'suspended' ||
      s == 'banned';
}

int _enabledCapabilitiesCount(AdminUserItem user) {
  int count = 0;
  for (final spec in _kCapabilitySpecs) {
    if (user.capabilities[spec.$1] ?? true) {
      count++;
    }
  }
  return count;
}

String _localizeUserStatus(String status, bool isAr) {
  if (isAr) return status;
  switch (status.trim()) {
    case 'نشط':
      return 'Active';
    case 'موقوف':
      return 'Suspended';
    case 'محظور':
      return 'Banned';
    default:
      return status;
  }
}

String _localizeUserRole(String role, bool isAr) {
  if (isAr) return role;
  switch (role.trim()) {
    case 'راكب وسائق':
      return 'Passenger & Driver';
    case 'سائق ومزود':
      return 'Driver & Provider';
    case 'سائق':
      return 'Driver';
    case 'راكب':
      return 'Passenger';
    default:
      return role
          .replaceAll('راكب وسائق', 'Passenger & Driver')
          .replaceAll('سائق ومزود', 'Driver & Provider')
          .replaceAll('سائق', 'Driver')
          .replaceAll('راكب', 'Passenger');
  }
}

String _localizeQidStatus(String idStatus, bool isAr) {
  final trimmed = idStatus.trim();
  if (isAr) {
    if (trimmed == 'QID موثق') return 'الهوية موثقة';
    if (trimmed == 'QID + حساب أعمال') return 'هوية + حساب أعمال';
    return trimmed;
  }
  switch (trimmed) {
    case 'الهوية موثقة':
    case 'QID موثق':
      return 'Saudi ID / Iqama Verified';
    case 'هوية + حساب أعمال':
    case 'QID + حساب أعمال':
      return 'Saudi ID + Business';
    case 'قيد المراجعة':
      return 'Pending Review';
    case 'مرفوض':
      return 'Rejected';
    case 'غير موثق':
      return 'Unverified';
    default:
      return trimmed;
  }
}

void _copyValue(BuildContext context, String value, String message) {
  if (value.trim().isEmpty) return;
  Clipboard.setData(ClipboardData(text: value.trim()));
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 2),
    ),
  );
}

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedFilter = 'all'; // all, active, verified, driver, passenger, restricted

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openUserControlModal(
    BuildContext context,
    AdminUserItem user, {
    int initialTab = 0,
    int initialCommChannel = 0,
  }) {
    showDialog<void>(
      context: context,
      builder: (_) => _UserControlModal(
        userId: user.id,
        fallbackUser: user,
        initialTab: initialTab,
        initialCommChannel: initialCommChannel,
      ),
    );
  }

  Future<void> _openBulkBroadcastDialog(BuildContext context, bool isAr) async {
    final admin = context.read<AdminProvider>();
    final titleArCtrl = TextEditingController();
    final titleEnCtrl = TextEditingController();
    final bodyArCtrl = TextEditingController();
    final bodyEnCtrl = TextEditingController();
    String audience = 'all';
    bool sending = false;
    String? errorMsg;

    int countForAudience(String aud) {
      return admin.users.where((u) {
        switch (aud) {
          case 'drivers':
            return _isDriverOrProvider(u);
          case 'passengers':
            return _isPassenger(u);
          case 'verified':
            return _isUserVerified(u);
          case 'active':
            return _isActiveStatus(u.status);
          default:
            return true;
        }
      }).length;
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final t = AdminThemeTokens.of(ctx);
          final targetCount = countForAudience(audience);
          return AlertDialog(
            backgroundColor: t.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.campaign_rounded,
                    color: AppColors.navy,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isAr ? 'إرسال إشعار جماعي' : 'Bulk Broadcast Notification',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                        ),
                      ),
                      Text(
                        isAr
                            ? 'المستلمون المستهدفون: $targetCount مستخدم'
                            : 'Targeted recipients: $targetCount users',
                        style: TextStyle(
                          color: t.accentTeal,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isAr ? 'الفئة المستهدفة' : 'Target Audience',
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final item in const [
                          ('all', 'الكل', 'All'),
                          ('active', 'النشطون', 'Active'),
                          ('verified', 'الموثّقون', 'Verified'),
                          ('drivers', 'السائقون', 'Drivers'),
                          ('passengers', 'الركاب', 'Passengers'),
                        ])
                          Builder(
                            builder: (_) {
                              final isSelected = audience == item.$1;
                              return ChoiceChip(
                                label: Text(isAr ? item.$2 : item.$3),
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
                                onSelected: sending
                                    ? null
                                    : (_) => setDialogState(
                                          () => audience = item.$1,
                                        ),
                              );
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleArCtrl,
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: isAr ? 'عنوان الإشعار (عربي)' : 'Title (Arabic)',
                        filled: true,
                        fillColor: t.surfaceAlt,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: titleEnCtrl,
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: isAr ? 'عنوان الإشعار (إنجليزي)' : 'Title (English)',
                        filled: true,
                        fillColor: t.surfaceAlt,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: bodyArCtrl,
                      maxLines: 2,
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: isAr ? 'نص الإشعار (عربي)' : 'Message (Arabic)',
                        filled: true,
                        fillColor: t.surfaceAlt,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: bodyEnCtrl,
                      maxLines: 2,
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: isAr ? 'نص الإشعار (إنجليزي)' : 'Message (English)',
                        filled: true,
                        fillColor: t.surfaceAlt,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errorMsg!,
                        style: const TextStyle(
                          color: AppColors.coral,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: sending ? null : () => Navigator.of(ctx).pop(),
                child: Text(isAr ? 'إلغاء' : 'Cancel'),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  foregroundColor: AppColors.gold,
                ),
                icon: sending
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.gold,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 16),
                label: Text(
                  isAr ? 'إرسال الآن ($targetCount)' : 'Broadcast ($targetCount)',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                onPressed: sending
                    ? null
                    : () async {
                        final tAr = titleArCtrl.text.trim();
                        final tEn = titleEnCtrl.text.trim();
                        final bAr = bodyArCtrl.text.trim();
                        final bEn = bodyEnCtrl.text.trim();
                        if ((tAr.isEmpty && tEn.isEmpty) ||
                            (bAr.isEmpty && bEn.isEmpty)) {
                          setDialogState(() {
                            errorMsg = isAr
                                ? 'يرجى إدخال عنوان ونص الإشعار قبل الإرسال.'
                                : 'Please enter both title and message body.';
                          });
                          return;
                        }
                        setDialogState(() {
                          sending = true;
                          errorMsg = null;
                        });
                        final sentCount =
                            await admin.sendBulkBroadcastNotification(
                          audience: audience,
                          titleAr: tAr.isNotEmpty ? tAr : tEn,
                          titleEn: tEn.isNotEmpty ? tEn : tAr,
                          bodyAr: bAr.isNotEmpty ? bAr : bEn,
                          bodyEn: bEn.isNotEmpty ? bEn : bAr,
                        );
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.maybeOf(this.context)?.showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr
                                  ? 'تم إرسال الإشعار الجماعي بنجاح إلى $sentCount مستخدم'
                                  : 'Bulk broadcast delivered to $sentCount users',
                            ),
                            backgroundColor: AppColors.teal,
                          ),
                        );
                      },
              ),
            ],
          );
        },
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        titleArCtrl.dispose();
        titleEnCtrl.dispose();
        bodyArCtrl.dispose();
        bodyEnCtrl.dispose();
      });
    });
  }

  Widget _buildUserAvatar(AdminUserItem user, AdminThemeTokens t, bool isAr,
      {double radius = 18}) {
    final hasAvatar =
        user.avatarUrl != null && user.avatarUrl!.trim().startsWith('http');
    final isDriver = _isDriverOrProvider(user);
    return CircleAvatar(
      radius: radius,
      backgroundColor: isDriver ? AppColors.gold : t.surfaceMuted,
      backgroundImage: hasAvatar ? NetworkImage(user.avatarUrl!.trim()) : null,
      child: hasAvatar
          ? null
          : Text(
              user.fullName.isNotEmpty
                  ? user.fullName[0].toUpperCase()
                  : (isAr ? 'م' : 'U'),
              style: TextStyle(
                color: isDriver ? AppColors.navy : t.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: radius * 0.72,
              ),
            ),
    );
  }

  Widget _buildCapabilityPill(
    AdminUserItem user,
    AdminThemeTokens t,
    bool isAr,
  ) {
    final enabled = _enabledCapabilitiesCount(user);
    final total = _kCapabilitySpecs.length;
    final Color color = enabled == total
        ? t.accentTeal
        : (enabled == 0 ? AppColors.coral : AppColors.warning);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: t.isDark ? 0.18 : 0.11),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.tune_rounded, size: 12, color: color),
            const SizedBox(width: 4),
            Text(
              isAr ? '$enabled/$total صلاحيات' : '$enabled/$total Perms',
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);

    final allUsers = admin.users;
    final activeCount = allUsers.where((u) => _isActiveStatus(u.status)).length;
    final verifiedCount = allUsers.where(_isUserVerified).length;
    final driversCount = allUsers.where(_isDriverOrProvider).length;
    final restrictedCount =
        allUsers.where((u) => _isSuspendedOrBanned(u.status)).length;

    final filteredUsers = allUsers.where((u) {
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matches = u.fullName.toLowerCase().contains(q) ||
            u.rawPhone.toLowerCase().contains(q) ||
            u.maskedPhone.toLowerCase().contains(q) ||
            u.email.toLowerCase().contains(q) ||
            u.city.toLowerCase().contains(q);
        if (!matches) return false;
      }
      switch (_selectedFilter) {
        case 'active':
          return _isActiveStatus(u.status);
        case 'verified':
          return _isUserVerified(u);
        case 'driver':
          return _isDriverOrProvider(u);
        case 'passenger':
          return _isPassenger(u);
        case 'restricted':
          return _isSuspendedOrBanned(u.status);
        default:
          return true;
      }
    }).toList();

    final filterItems = [
      ('all', 'الكل (${allUsers.length})', 'All (${allUsers.length})'),
      ('active', 'نشط ($activeCount)', 'Active ($activeCount)'),
      ('verified', 'موثّق ($verifiedCount)', 'Verified ($verifiedCount)'),
      ('driver', 'سائق ($driversCount)', 'Driver ($driversCount)'),
      (
        'passenger',
        'راكب (${allUsers.where(_isPassenger).length})',
        'Passenger (${allUsers.where(_isPassenger).length})',
      ),
      (
        'restricted',
        'موقوف/محظور ($restrictedCount)',
        'Suspended/Banned ($restrictedCount)',
      ),
    ];

    return AdminPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Executive 5-KPI Strip
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final cols = w >= 1220
                  ? 5
                  : (w >= 780 ? 3 : (w >= 460 ? 2 : 1));
              final cardW = (w - (12 * (cols - 1))) / cols;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'إجمالي المستخدمين' : 'Total Users',
                      value: '${allUsers.length}',
                      deltaText: isAr ? 'مركز CRM المباشر' : 'Live CRM Directory',
                      accentColor: t.accentPrimary,
                      icon: Icons.people_alt_rounded,
                      onTap: () => setState(() => _selectedFilter = 'all'),
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'النشطون' : 'Active Users',
                      value: '$activeCount',
                      deltaText: isAr ? 'حسابات مفعّلة' : 'Active Accounts',
                      accentColor: t.accentTeal,
                      icon: Icons.check_circle_outline_rounded,
                      onTap: () => setState(() => _selectedFilter = 'active'),
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'الموثّقون' : 'Verified IDs',
                      value: '$verifiedCount',
                      deltaText: isAr ? 'هوية وطنية / إقامة' : 'Saudi ID / Iqama',
                      accentColor: AdminThemeTokens.saudiEmerald,
                      icon: Icons.verified_user_rounded,
                      onTap: () => setState(() => _selectedFilter = 'verified'),
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'السائقون والمزودون' : 'Drivers & Providers',
                      value: '$driversCount',
                      deltaText: isAr ? 'كباتن ومزودو خدمات' : 'Captains & Suppliers',
                      accentColor: AppColors.gold,
                      icon: Icons.directions_car_filled_rounded,
                      onTap: () => setState(() => _selectedFilter = 'driver'),
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'الموقوفون/المحظورون' : 'Suspended / Banned',
                      value: '$restrictedCount',
                      deltaText: isAr ? 'تحت المراجعة الأمنية' : 'Restricted Access',
                      accentColor: AppColors.coral,
                      icon: Icons.gpp_bad_rounded,
                      onTap: () =>
                          setState(() => _selectedFilter = 'restricted'),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // 2. Top Action Bar (Search + Bulk Broadcast CTA + Filter Pills)
          AdminSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 680;
                    final searchField = TextField(
                      controller: _searchController,
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                      onChanged: (val) =>
                          setState(() => _searchQuery = val.trim()),
                      decoration: InputDecoration(
                        hintText: isAr
                            ? 'بحث بالاسم، رقم الجوال، البريد الإلكتروني أو المدينة...'
                            : 'Search by name, phone, email or city...',
                        hintStyle: TextStyle(
                          color: t.textSecondary,
                          fontSize: 12.5,
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: t.accentPrimary,
                          size: 20,
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                tooltip: isAr ? 'مسح البحث' : 'Clear search',
                                icon: const Icon(Icons.close_rounded, size: 17),
                                onPressed: () => setState(() {
                                  _searchController.clear();
                                  _searchQuery = '';
                                }),
                              )
                            : null,
                        filled: true,
                        fillColor: t.surfaceAlt,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: t.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: t.border),
                        ),
                      ),
                    );

                    final broadcastBtn = ElevatedButton.icon(
                      key: const ValueKey('admin_users_bulk_broadcast_btn'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        foregroundColor: AppColors.gold,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 13,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(
                            color: AppColors.gold,
                            width: 1.2,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.campaign_rounded, size: 18),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          isAr ? 'إرسال إشعار جماعي' : 'Bulk Broadcast',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      onPressed: () => _openBulkBroadcastDialog(context, isAr),
                    );

                    if (isNarrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          searchField,
                          const SizedBox(height: 10),
                          broadcastBtn,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: searchField),
                        const SizedBox(width: 12),
                        broadcastBtn,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final f in filterItems)
                      Builder(
                        builder: (_) {
                          final isSelected = _selectedFilter == f.$1;
                          return ChoiceChip(
                            label: Text(isAr ? f.$2 : f.$3),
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
                            onSelected: (_) =>
                                setState(() => _selectedFilter = f.$1),
                          );
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3. Responsive Users Control & CRM Table / Cards
          AdminSectionCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminAdaptiveDataView<AdminUserItem>(
                  items: filteredUsers,
                  minTableWidth: 1180,
                  columns: [
                    DataColumn(
                      label: Text(isAr ? 'المستخدم والمدينة' : 'User & City'),
                    ),
                    DataColumn(
                      label: Text(isAr ? 'الجوال والبريد' : 'Phone & Email'),
                    ),
                    DataColumn(
                      label: Text(
                        isAr ? 'الدور والتوثيق والحالة' : 'Role, KYC & Status',
                      ),
                    ),
                    DataColumn(
                      label: Text(isAr ? 'الصلاحيات' : 'Capabilities'),
                    ),
                    DataColumn(
                      label: Text(isAr ? 'التحكم والتواصل' : 'Control & CRM'),
                    ),
                  ],
                  buildRow: (user) {
                    final bType = _isActiveStatus(user.status)
                        ? BadgeType.verified
                        : (user.status == 'موقوف'
                            ? BadgeType.pending
                            : BadgeType.rejected);
                    final isVerified = _isUserVerified(user);
                    final displayPhone = user.rawPhone.trim().isNotEmpty
                        ? user.rawPhone.trim()
                        : user.maskedPhone;
                    final displayEmail = user.email.trim();
                    final displayCity = user.city.trim().isNotEmpty
                        ? user.city.trim()
                        : (isAr ? 'الرياض' : 'Riyadh');

                    return DataRow(
                      cells: [
                        // User + City
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 210),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildUserAvatar(user, t, isAr, radius: 17),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user.fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: t.textPrimary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.location_on_outlined,
                                            size: 12,
                                            color: t.textSecondary,
                                          ),
                                          const SizedBox(width: 2),
                                          Expanded(
                                            child: Text(
                                              displayCity,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: t.textSecondary,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Real Phone + Email with 1-tap copy
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 250),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        displayPhone,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: t.textPrimary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(6),
                                      onTap: () => _copyValue(
                                        context,
                                        displayPhone,
                                        isAr
                                            ? 'تم نسخ رقم الجوال: $displayPhone'
                                            : 'Copied phone: $displayPhone',
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(3),
                                        child: Icon(
                                          Icons.copy_rounded,
                                          size: 13,
                                          color: t.accentPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        displayEmail.isNotEmpty
                                            ? displayEmail
                                            : '—',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: t.accentTeal,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    if (displayEmail.isNotEmpty) ...[
                                      const SizedBox(width: 4),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(6),
                                        onTap: () => _copyValue(
                                          context,
                                          displayEmail,
                                          isAr
                                              ? 'تم نسخ البريد: $displayEmail'
                                              : 'Copied email: $displayEmail',
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(3),
                                          child: Icon(
                                            Icons.copy_rounded,
                                            size: 12,
                                            color: t.accentTeal,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Role + Verification + Status
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 250),
                            child: Wrap(
                              spacing: 5,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: t.surfaceMuted,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    _localizeUserRole(user.role, isAr),
                                    style: TextStyle(
                                      color: t.textPrimary,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (isVerified
                                            ? AdminThemeTokens.saudiEmerald
                                            : t.textSecondary)
                                        .withValues(alpha: 0.13),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    isVerified
                                        ? (isAr ? 'موثّق' : 'Verified')
                                        : (isAr ? 'غير موثّق' : 'Unverified'),
                                    style: TextStyle(
                                      color: isVerified
                                          ? AdminThemeTokens.saudiEmerald
                                          : t.textSecondary,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                MashwarBadge(
                                  type: bType,
                                  customLabel:
                                      _localizeUserStatus(user.status, isAr),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Capabilities Summary Pill
                        DataCell(_buildCapabilityPill(user, t, isAr)),
                        // 1-Tap Action Buttons
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.navy,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 7,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                icon: const Icon(
                                  Icons.manage_accounts_rounded,
                                  size: 14,
                                ),
                                label: Text(
                                  isAr ? 'تحكم كامل' : 'Control',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onPressed: () =>
                                    _openUserControlModal(context, user),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                tooltip: isAr ? 'رسالة مباشرة' : 'Direct Message',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 17,
                                  color: t.accentPrimary,
                                ),
                                onPressed: () => _openUserControlModal(
                                  context,
                                  user,
                                  initialTab: 2,
                                  initialCommChannel: 0,
                                ),
                              ),
                              IconButton(
                                tooltip: isAr ? 'إشعار فوري' : 'Direct Notify',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.notifications_active_outlined,
                                  size: 17,
                                  color: AppColors.gold,
                                ),
                                onPressed: () => _openUserControlModal(
                                  context,
                                  user,
                                  initialTab: 2,
                                  initialCommChannel: 1,
                                ),
                              ),
                              IconButton(
                                tooltip: isAr ? 'بريد إلكتروني' : 'Direct Email',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  Icons.mail_outline_rounded,
                                  size: 17,
                                  color: t.accentTeal,
                                ),
                                onPressed: () => _openUserControlModal(
                                  context,
                                  user,
                                  initialTab: 2,
                                  initialCommChannel: 2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                  buildMobileCard: (ctx, user) {
                    final bType = _isActiveStatus(user.status)
                        ? BadgeType.verified
                        : (user.status == 'موقوف'
                            ? BadgeType.pending
                            : BadgeType.rejected);
                    final isVerified = _isUserVerified(user);
                    final displayPhone = user.rawPhone.trim().isNotEmpty
                        ? user.rawPhone.trim()
                        : user.maskedPhone;
                    final displayEmail = user.email.trim();
                    final displayCity = user.city.trim().isNotEmpty
                        ? user.city.trim()
                        : (isAr ? 'الرياض' : 'Riyadh');

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: t.surfaceAlt,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: t.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _buildUserAvatar(user, t, isAr, radius: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      user.fullName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: t.textPrimary,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '$displayCity · ${_localizeUserRole(user.role, isAr)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: t.textSecondary,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              MashwarBadge(
                                type: bType,
                                customLabel:
                                    _localizeUserStatus(user.status, isAr),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Badges Row
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: (isVerified
                                          ? AdminThemeTokens.saudiEmerald
                                          : t.textSecondary)
                                      .withValues(alpha: 0.13),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  _localizeQidStatus(user.qidStatus, isAr),
                                  style: TextStyle(
                                    color: isVerified
                                        ? AdminThemeTokens.saudiEmerald
                                        : t.textSecondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              _buildCapabilityPill(user, t, isAr),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.gold.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '${user.walletBalanceQar.toStringAsFixed(0)} ${isAr ? "ر.س" : "SAR"}',
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Real Phone + Email Copyable Box
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: t.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: t.border),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.phone_outlined,
                                      size: 14,
                                      color: t.accentPrimary,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        displayPhone,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: t.textPrimary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      onTap: () => _copyValue(
                                        context,
                                        displayPhone,
                                        isAr
                                            ? 'تم نسخ رقم الجوال'
                                            : 'Phone copied',
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: Icon(
                                          Icons.copy_rounded,
                                          size: 15,
                                          color: t.accentPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (displayEmail.isNotEmpty) ...[
                                  const Divider(height: 10),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.alternate_email_rounded,
                                        size: 14,
                                        color: t.accentTeal,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          displayEmail,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: t.accentTeal,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () => _copyValue(
                                          context,
                                          displayEmail,
                                          isAr
                                              ? 'تم نسخ البريد الإلكتروني'
                                              : 'Email copied',
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(4),
                                          child: Icon(
                                            Icons.copy_rounded,
                                            size: 15,
                                            color: t.accentTeal,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          // 1-Tap Action Buttons
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.navy,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.manage_accounts_rounded,
                                  size: 15,
                                ),
                                label: Text(
                                  isAr ? 'تحكم كامل' : 'Full Control',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onPressed: () =>
                                    _openUserControlModal(context, user),
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 14,
                                ),
                                label: Text(
                                  isAr ? 'رسالة' : 'Message',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                onPressed: () => _openUserControlModal(
                                  context,
                                  user,
                                  initialTab: 2,
                                  initialCommChannel: 0,
                                ),
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(
                                  Icons.notifications_active_outlined,
                                  size: 14,
                                ),
                                label: Text(
                                  isAr ? 'إشعار' : 'Notify',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                onPressed: () => _openUserControlModal(
                                  context,
                                  user,
                                  initialTab: 2,
                                  initialCommChannel: 1,
                                ),
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(
                                  Icons.mail_outline_rounded,
                                  size: 14,
                                ),
                                label: Text(
                                  isAr ? 'إيميل' : 'Email',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                onPressed: () => _openUserControlModal(
                                  context,
                                  user,
                                  initialTab: 2,
                                  initialCommChannel: 2,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: t.surfaceAlt,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: t.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.security_rounded,
                        color: t.accentTeal,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isAr
                              ? 'جميع تعديلات الصلاحيات والبيانات والتواصل المباشر مسجّلة في سجل التدقيق وفق نظام حماية البيانات الشخصية السعودي (PDPL).'
                              : 'All capability changes, profile updates, and direct communications are audit-logged under Saudi PDPL.',
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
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

/// 4-Tab User Control & CRM Modal (`لوحة تحكم المستخدم`)
class _UserControlModal extends StatefulWidget {
  final String userId;
  final AdminUserItem fallbackUser;
  final int initialTab;
  final int initialCommChannel;

  const _UserControlModal({
    required this.userId,
    required this.fallbackUser,
    this.initialTab = 0,
    this.initialCommChannel = 0,
  });

  @override
  State<_UserControlModal> createState() => _UserControlModalState();
}

class _UserControlModalState extends State<_UserControlModal>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Tab 1: Profile & Status
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _notesCtrl;
  late String _selectedRole;
  bool _savingProfile = false;
  bool _busyVerification = false;
  String? _pendingModerationMode; // 'suspend' | 'ban'
  final TextEditingController _moderationReasonCtrl = TextEditingController();
  String? _moderationError;
  final TextEditingController _walletDeltaCtrl = TextEditingController();
  final TextEditingController _walletReasonCtrl = TextEditingController();

  // Tab 2: Capabilities
  late Map<String, bool> _draftCapabilities;
  bool _savingCapabilities = false;

  // Tab 3: Direct Communication (0 = message, 1 = notification, 2 = email)
  late int _commChannel;
  final TextEditingController _msgCtrl = TextEditingController();
  bool _sendingMsg = false;

  final TextEditingController _notifTitleArCtrl = TextEditingController();
  final TextEditingController _notifTitleEnCtrl = TextEditingController();
  final TextEditingController _notifBodyArCtrl = TextEditingController();
  final TextEditingController _notifBodyEnCtrl = TextEditingController();
  bool _sendingNotif = false;

  late final TextEditingController _mailToCtrl;
  final TextEditingController _mailSubjectCtrl = TextEditingController();
  final TextEditingController _mailBodyCtrl = TextEditingController();
  bool _sendingMail = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 3),
    );
    _commChannel = widget.initialCommChannel.clamp(0, 2);

    final u = widget.fallbackUser;
    _nameCtrl = TextEditingController(text: u.fullName);
    _phoneCtrl = TextEditingController(
      text: u.rawPhone.trim().isNotEmpty ? u.rawPhone : u.maskedPhone,
    );
    _emailCtrl = TextEditingController(text: u.email);
    _cityCtrl = TextEditingController(
      text: u.city.trim().isNotEmpty ? u.city : 'الرياض',
    );
    _notesCtrl = TextEditingController(text: u.internalNotes ?? '');
    _selectedRole = _kUserRoles.contains(u.role) ? u.role : _kUserRoles.first;

    _draftCapabilities = {
      for (final spec in _kCapabilitySpecs)
        spec.$1: u.capabilities[spec.$1] ?? true,
    };

    _mailToCtrl = TextEditingController(text: u.email);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _cityCtrl.dispose();
    _notesCtrl.dispose();
    _moderationReasonCtrl.dispose();
    _walletDeltaCtrl.dispose();
    _walletReasonCtrl.dispose();
    _msgCtrl.dispose();
    _notifTitleArCtrl.dispose();
    _notifTitleEnCtrl.dispose();
    _notifBodyArCtrl.dispose();
    _notifBodyEnCtrl.dispose();
    _mailToCtrl.dispose();
    _mailSubjectCtrl.dispose();
    _mailBodyCtrl.dispose();
    super.dispose();
  }

  AdminUserItem _resolveLiveUser(AdminProvider admin) {
    for (final u in admin.users) {
      if (u.id == widget.userId) return u;
    }
    return widget.fallbackUser;
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.coral : AppColors.teal,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmVerifyOrRevoke({
    required AdminProvider admin,
    required AdminUserItem user,
    required bool verify,
    required bool isAr,
  }) async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final t = AdminThemeTokens.of(ctx);
        return AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          title: Text(
            verify
                ? (isAr ? 'تأكيد توثيق الحساب' : 'Confirm Account Verification')
                : (isAr ? 'تأكيد إلغاء التوثيق' : 'Confirm Revoke Verification'),
            style: TextStyle(
              color: t.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                verify
                    ? (isAr
                        ? 'سيتم اعتماد هوية "${user.fullName}" وتفعيل شارة التوثيق الرسمية.'
                        : 'Marks "${user.fullName}" as Saudi ID / Iqama verified.')
                    : (isAr
                        ? 'سيتم إلغاء شارة التوثيق لحساب "${user.fullName}" وإشعاره مباشرة.'
                        : 'Revokes Saudi ID / Iqama verification for "${user.fullName}".'),
                style: TextStyle(color: t.textSecondary, fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                style: TextStyle(color: t.textPrimary, fontSize: 13),
                decoration: InputDecoration(
                  labelText: verify
                      ? (isAr ? 'ملاحظة التدقيق (اختياري)' : 'Audit note (optional)')
                      : (isAr ? 'سبب إلغاء التوثيق' : 'Reason for revocation'),
                  filled: true,
                  fillColor: t.surfaceAlt,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: verify ? AppColors.teal : AppColors.coral,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                verify
                    ? (isAr ? 'توثيق الحساب' : 'Verify Account')
                    : (isAr ? 'إلغاء التوثيق' : 'Revoke Verification'),
              ),
            ),
          ],
        );
      },
    );

    final noteText = reasonCtrl.text.trim();
    WidgetsBinding.instance.addPostFrameCallback((_) => reasonCtrl.dispose());

    if (confirmed != true || !mounted) return;
    setState(() => _busyVerification = true);
    final ok = verify
        ? await admin.verifyUser(
            user.id,
            reason: noteText.isEmpty ? null : noteText,
          )
        : await admin.revokeUserVerification(
            user.id,
            reason: noteText.isEmpty ? null : noteText,
          );
    if (!mounted) return;
    setState(() => _busyVerification = false);

    if (ok) {
      _showSnack(
        verify
            ? (isAr ? 'تم توثيق الحساب بنجاح' : 'Account verified')
            : (isAr ? 'تم إلغاء توثيق الحساب' : 'Verification revoked'),
      );
    } else {
      _showSnack(
        admin.lastError ??
            (isAr ? 'تعذّر تحديث حالة التوثيق' : 'Failed to update verification'),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);
    final user = _resolveLiveUser(admin);
    final isVerified = _isUserVerified(user);
    final screenH = MediaQuery.sizeOf(context).height;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 740,
          maxHeight: screenH * 0.90,
        ),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: t.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.24),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Modal Executive Header
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 10),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.gold,
                    backgroundImage: (user.avatarUrl != null &&
                            user.avatarUrl!.trim().startsWith('http'))
                        ? NetworkImage(user.avatarUrl!.trim())
                        : null,
                    child: (user.avatarUrl != null &&
                            user.avatarUrl!.trim().startsWith('http'))
                        ? null
                        : Text(
                            user.fullName.isNotEmpty
                                ? user.fullName[0].toUpperCase()
                                : (isAr ? 'م' : 'U'),
                            style: const TextStyle(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr
                              ? 'لوحة تحكم المستخدم · ${user.fullName}'
                              : 'User Control Hub · ${user.fullName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.title(color: t.textPrimary)
                              .copyWith(fontSize: 15.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${user.city.isNotEmpty ? user.city : (isAr ? "الرياض" : "Riyadh")} · ${_localizeUserRole(user.role, isAr)} · ${_localizeQidStatus(user.qidStatus, isAr)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.label(color: t.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  MashwarBadge(
                    type: _isActiveStatus(user.status)
                        ? BadgeType.verified
                        : (user.status == 'موقوف'
                            ? BadgeType.pending
                            : BadgeType.rejected),
                    customLabel: _localizeUserStatus(user.status, isAr),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: isAr ? 'إغلاق' : 'Close',
                    icon: Icon(Icons.close_rounded, color: t.textPrimary),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // 4-Tab Bar
            Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: t.border),
                  bottom: BorderSide(color: t.border),
                ),
                color: t.surfaceAlt,
              ),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: t.accentPrimary,
                unselectedLabelColor: t.textSecondary,
                indicatorColor: AppColors.gold,
                indicatorWeight: 3,
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                ),
                tabs: [
                  Tab(
                    icon: const Icon(Icons.badge_outlined, size: 17),
                    text: isAr ? 'البيانات والحالة' : 'Profile & Status',
                  ),
                  Tab(
                    icon: const Icon(Icons.tune_rounded, size: 17),
                    text: isAr ? 'صلاحيات المستخدم' : 'Capabilities',
                  ),
                  Tab(
                    icon: const Icon(Icons.forum_outlined, size: 17),
                    text: isAr ? 'التواصل المباشر' : 'Direct Contact',
                  ),
                  Tab(
                    icon: const Icon(Icons.analytics_outlined, size: 17),
                    text: isAr ? 'النشاط والملفات' : 'Activity & Docs',
                  ),
                ],
              ),
            ),

            // Tab Views
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildTab1ProfileAndStatus(t, admin, user, isVerified, isAr),
                  _buildTab2Capabilities(t, admin, user, isAr),
                  _buildTab3DirectContact(t, admin, user, isAr),
                  _buildTab4ActivityAndDocs(t, admin, user, isVerified, isAr),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 1: Profile & Status
  // ---------------------------------------------------------------------------
  Widget _buildTab1ProfileAndStatus(
    AdminThemeTokens t,
    AdminProvider admin,
    AdminUserItem user,
    bool isVerified,
    bool isAr,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Editable Profile Section
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr
                      ? 'تعديل بيانات المستخدم الأساسية'
                      : 'Edit User Profile Details',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final twoCol = constraints.maxWidth >= 500;
                    final nameField = TextField(
                      controller: _nameCtrl,
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: isAr ? 'الاسم الكامل' : 'Full Name',
                        filled: true,
                        fillColor: t.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    );
                    final phoneField = TextField(
                      controller: _phoneCtrl,
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: isAr ? 'رقم الجوال' : 'Mobile Number',
                        filled: true,
                        fillColor: t.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    );
                    final emailField = TextField(
                      controller: _emailCtrl,
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: isAr ? 'البريد الإلكتروني' : 'Email',
                        filled: true,
                        fillColor: t.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    );
                    final roleDropdown = DropdownButtonFormField<String>(
                      initialValue: _selectedRole,
                      dropdownColor: t.surface,
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: isAr ? 'الدور' : 'Role',
                        filled: true,
                        fillColor: t.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      items: _kUserRoles
                          .map(
                            (r) => DropdownMenuItem(
                              value: r,
                              child: Text(_localizeUserRole(r, isAr)),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedRole = v);
                      },
                    );
                    if (twoCol) {
                      return Column(
                        children: [
                          Row(
                            children: [
                              Expanded(child: nameField),
                              const SizedBox(width: 10),
                              Expanded(child: phoneField),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(child: emailField),
                              const SizedBox(width: 10),
                              Expanded(child: roleDropdown),
                            ],
                          ),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        nameField,
                        const SizedBox(height: 10),
                        phoneField,
                        const SizedBox(height: 10),
                        emailField,
                        const SizedBox(height: 10),
                        roleDropdown,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _cityCtrl,
                  style: TextStyle(color: t.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: isAr ? 'المدينة (السعودية)' : 'City (KSA)',
                    filled: true,
                    fillColor: t.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final city in _kSaudiCities)
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor:
                            t.isDark ? t.surfaceAlt : Colors.white,
                        side: BorderSide(color: t.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        label: Text(
                          city,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: t.textPrimary,
                          ),
                        ),
                        onPressed: () =>
                            setState(() => _cityCtrl.text = city),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  style: TextStyle(color: t.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: isAr
                        ? 'ملاحظات داخلية للإدارة'
                        : 'Internal Admin Notes',
                    filled: true,
                    fillColor: t.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 11,
                      ),
                    ),
                    icon: _savingProfile
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_rounded, size: 16),
                    label: Text(
                      isAr ? 'حفظ تعديلات البيانات' : 'Save Profile Changes',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: _savingProfile
                        ? null
                        : () async {
                            setState(() => _savingProfile = true);
                            final ok = await admin.updateUserProfileAdmin(
                              userId: user.id,
                              fullName: _nameCtrl.text.trim(),
                              rawPhone: _phoneCtrl.text.trim(),
                              email: _emailCtrl.text.trim(),
                              city: _cityCtrl.text.trim(),
                              role: _selectedRole,
                              internalNotes: _notesCtrl.text.trim(),
                            );
                            if (!mounted) return;
                            setState(() => _savingProfile = false);
                            if (ok) {
                              if (_emailCtrl.text.trim().isNotEmpty) {
                                _mailToCtrl.text = _emailCtrl.text.trim();
                              }
                              _showSnack(
                                isAr
                                    ? 'تم تحديث بيانات المستخدم بنجاح'
                                    : 'User profile updated',
                              );
                            } else {
                              _showSnack(
                                admin.lastError ??
                                    (isAr
                                        ? 'تعذّر حفظ بيانات المستخدم'
                                        : 'Failed to update user profile'),
                                isError: true,
                              );
                            }
                          },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Quick Account Status & Verification Controls
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr
                      ? 'حالة الحساب والتوثيق الفوري'
                      : 'Account Status & Verification Actions',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 10),
                if (_pendingModerationMode != null) ...[
                  TextField(
                    controller: _moderationReasonCtrl,
                    maxLines: 2,
                    style: TextStyle(color: t.textPrimary, fontSize: 13),
                    onChanged: (_) {
                      if (_moderationError != null) {
                        setState(() => _moderationError = null);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: _pendingModerationMode == 'suspend'
                          ? (isAr
                              ? 'سبب الإيقاف المؤقت (إجباري)'
                              : 'Mandatory Suspension Reason')
                          : (isAr
                              ? 'سبب الحظر النهائي (إجباري)'
                              : 'Mandatory Ban Reason'),
                      errorText: _moderationError,
                      filled: true,
                      fillColor: t.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => setState(() {
                          _pendingModerationMode = null;
                          _moderationError = null;
                        }),
                        child: Text(isAr ? 'رجوع' : 'Cancel'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _pendingModerationMode == 'suspend'
                              ? AppColors.warning
                              : AppColors.coral,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () async {
                          final reason = _moderationReasonCtrl.text.trim();
                          if (reason.isEmpty) {
                            setState(() {
                              _moderationError = isAr
                                  ? 'يرجى إدخال السبب قبل التأكيد'
                                  : 'Please enter a reason';
                            });
                            return;
                          }
                          final mode = _pendingModerationMode;
                          final prevErr = admin.lastError;
                          if (mode == 'suspend') {
                            admin.suspendUser(user.id, reason);
                          } else {
                            admin.banUser(user.id, reason);
                          }
                          if (!admin.canSwitchRoleLocally) {
                            await Future<void>.delayed(
                              const Duration(milliseconds: 220),
                            );
                          }
                          if (!mounted) return;
                          final err = admin.lastError;
                          if (err != null && err != prevErr) {
                            setState(() => _moderationError = err);
                            return;
                          }
                          setState(() {
                            _pendingModerationMode = null;
                            _moderationReasonCtrl.clear();
                          });
                          _showSnack(
                            mode == 'suspend'
                                ? (isAr
                                    ? 'تم إيقاف الحساب مؤقتاً'
                                    : 'Account suspended')
                                : (isAr
                                    ? 'تم حظر الحساب نهائياً'
                                    : 'Account permanently banned'),
                          );
                        },
                        child: Text(
                          _pendingModerationMode == 'suspend'
                              ? (isAr ? 'تأكيد الإيقاف' : 'Confirm Suspend')
                              : (isAr ? 'تأكيد الحظر' : 'Confirm Ban'),
                        ),
                      ),
                    ],
                  ),
                ] else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (!isVerified)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AdminThemeTokens.saudiEmerald,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(
                            Icons.verified_user_rounded,
                            size: 16,
                          ),
                          onPressed: _busyVerification
                              ? null
                              : () => _confirmVerifyOrRevoke(
                                    admin: admin,
                                    user: user,
                                    verify: true,
                                    isAr: isAr,
                                  ),
                          label: Text(
                            isAr ? 'توثيق الهوية' : 'Verify ID',
                            style: const TextStyle(fontSize: 12),
                          ),
                        )
                      else
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.coral,
                            side: const BorderSide(color: AppColors.coral),
                          ),
                          icon: const Icon(
                            Icons.remove_moderator_outlined,
                            size: 16,
                          ),
                          onPressed: _busyVerification
                              ? null
                              : () => _confirmVerifyOrRevoke(
                                    admin: admin,
                                    user: user,
                                    verify: false,
                                    isAr: isAr,
                                  ),
                          label: Text(
                            isAr ? 'إلغاء التوثيق' : 'Revoke ID',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      if (_isSuspendedOrBanned(user.status))
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.teal,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.restart_alt_rounded, size: 16),
                          onPressed: () async {
                            admin.unbanUser(user.id);
                            if (!admin.canSwitchRoleLocally) {
                              await Future<void>.delayed(
                                const Duration(milliseconds: 220),
                              );
                            }
                            if (!mounted) return;
                            _showSnack(
                              isAr
                                  ? 'تم تفعيل الحساب بنجاح'
                                  : 'Account reactivated',
                            );
                          },
                          label: Text(
                            isAr ? 'تفعيل الحساب' : 'Activate Account',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      if (_isActiveStatus(user.status))
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.warning,
                            side: const BorderSide(color: AppColors.warning),
                          ),
                          icon: const Icon(
                            Icons.pause_circle_outline_rounded,
                            size: 16,
                          ),
                          onPressed: () => setState(
                            () => _pendingModerationMode = 'suspend',
                          ),
                          label: Text(
                            isAr ? 'إيقاف مؤقت' : 'Suspend',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      if (user.status != 'محظور')
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.coral,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.block_rounded, size: 16),
                          onPressed: () =>
                              setState(() => _pendingModerationMode = 'ban'),
                          label: Text(
                            isAr ? 'حظر نهائي' : 'Ban Account',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Wallet Reconciliation Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isAr
                            ? 'تسوية المحفظة (+ إيداع / - خصم)'
                            : 'Wallet Adjustment (+ Credit / - Debit)',
                        style: TextStyle(
                          color: t.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.gold.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${user.walletBalanceQar.toStringAsFixed(0)} ${isAr ? "ر.س" : "SAR"}',
                        style: TextStyle(
                          color: t.textPrimary,
                          fontWeight: FontWeight.w900,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 120,
                      child: TextField(
                        controller: _walletDeltaCtrl,
                        style: TextStyle(color: t.textPrimary, fontSize: 13),
                        keyboardType: const TextInputType.numberWithOptions(
                          signed: true,
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: isAr ? 'المبلغ ر.س' : 'SAR (+/-)',
                          hintText: '+50 / -25',
                          filled: true,
                          fillColor: t.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 240,
                      child: TextField(
                        controller: _walletReasonCtrl,
                        style: TextStyle(color: t.textPrimary, fontSize: 13),
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: isAr ? 'السبب' : 'Reason',
                          hintText: isAr ? 'تسوية إدارية' : 'Admin settlement',
                          filled: true,
                          fillColor: t.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.teal,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () async {
                        final delta =
                            double.tryParse(_walletDeltaCtrl.text.trim()) ?? 0;
                        if (delta == 0) {
                          _showSnack(
                            isAr
                                ? 'يرجى إدخال مبلغ صحيح غير صفري'
                                : 'Enter a valid non-zero amount',
                            isError: true,
                          );
                          return;
                        }
                        final reason = _walletReasonCtrl.text.trim().isNotEmpty
                            ? _walletReasonCtrl.text.trim()
                            : (isAr ? 'تسوية إدارية' : 'Admin adjustment');
                        final prevErr = admin.lastError;
                        admin.adjustUserWalletBalance(user.id, delta, reason);
                        if (!admin.canSwitchRoleLocally) {
                          await Future<void>.delayed(
                            const Duration(milliseconds: 220),
                          );
                        }
                        if (!mounted) return;
                        final err = admin.lastError;
                        if (err != null && err != prevErr) {
                          _showSnack(err, isError: true);
                        } else {
                          _walletDeltaCtrl.clear();
                          _walletReasonCtrl.clear();
                          _showSnack(
                            isAr
                                ? 'تم تحديث رصيد المحفظة بنجاح'
                                : 'Wallet balance updated',
                          );
                        }
                      },
                      child: Text(isAr ? 'تطبيق' : 'Apply'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 2: User Capabilities ("ماذا يستطيع المستخدم فعله؟")
  // ---------------------------------------------------------------------------
  Widget _buildTab2Capabilities(
    AdminThemeTokens t,
    AdminProvider admin,
    AdminUserItem user,
    bool isAr,
  ) {
    final enabledCount =
        _draftCapabilities.values.where((enabled) => enabled).length;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.border),
            ),
            child: Wrap(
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
                          ? 'ماذا يستطيع المستخدم فعله؟'
                          : 'What can this user do?',
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAr
                          ? '$enabledCount من ${_kCapabilitySpecs.length} صلاحيات مفعّلة حالياً'
                          : '$enabledCount of ${_kCapabilitySpecs.length} capabilities enabled',
                      style: TextStyle(
                        color: t.accentTeal,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    OutlinedButton(
                      onPressed: () => setState(() {
                        for (final spec in _kCapabilitySpecs) {
                          _draftCapabilities[spec.$1] = true;
                        }
                      }),
                      child: Text(
                        isAr ? 'تفعيل الكل' : 'Enable All',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.coral,
                        side: const BorderSide(color: AppColors.coral),
                      ),
                      onPressed: () => setState(() {
                        for (final spec in _kCapabilitySpecs) {
                          _draftCapabilities[spec.$1] = false;
                        }
                      }),
                      child: Text(
                        isAr ? 'تعطيل الكل' : 'Disable All',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: t.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.border),
            ),
            child: Column(
              children: [
                for (int i = 0; i < _kCapabilitySpecs.length; i++) ...[
                  SwitchListTile(
                    secondary: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: (_draftCapabilities[_kCapabilitySpecs[i].$1] ??
                                true)
                            ? t.accentTeal.withValues(alpha: 0.14)
                            : t.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        _kCapabilitySpecs[i].$4,
                        size: 18,
                        color: (_draftCapabilities[_kCapabilitySpecs[i].$1] ??
                                true)
                            ? t.accentTeal
                            : t.textSecondary,
                      ),
                    ),
                    title: Text(
                      isAr
                          ? _kCapabilitySpecs[i].$2
                          : _kCapabilitySpecs[i].$3,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    subtitle: Text(
                      (_draftCapabilities[_kCapabilitySpecs[i].$1] ?? true)
                          ? (isAr ? 'مسموح للمستخدم' : 'Allowed for this user')
                          : (isAr
                              ? 'مقيّد من قِبل الإدارة'
                              : 'Restricted by admin'),
                      style: TextStyle(
                        color: (_draftCapabilities[_kCapabilitySpecs[i].$1] ??
                                true)
                            ? t.accentTeal
                            : AppColors.coral,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    value: _draftCapabilities[_kCapabilitySpecs[i].$1] ?? true,
                    activeThumbColor: AppColors.teal,
                    onChanged: (val) => setState(() {
                      _draftCapabilities[_kCapabilitySpecs[i].$1] = val;
                    }),
                  ),
                  if (i < _kCapabilitySpecs.length - 1)
                    Divider(height: 1, color: t.border),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: AppColors.gold,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              icon: _savingCapabilities
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.gold,
                      ),
                    )
                  : const Icon(Icons.save_rounded, size: 17),
              label: Text(
                isAr ? 'حفظ صلاحيات المستخدم' : 'Save User Capabilities',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
              onPressed: _savingCapabilities
                  ? null
                  : () async {
                      setState(() => _savingCapabilities = true);
                      final ok = await admin.updateUserCapabilities(
                        user.id,
                        Map<String, bool>.from(_draftCapabilities),
                      );
                      if (!mounted) return;
                      setState(() => _savingCapabilities = false);
                      if (ok) {
                        _showSnack(
                          isAr
                              ? 'تم حفظ صلاحيات المستخدم وتطبيقها فوراً'
                              : 'User capabilities saved and applied',
                        );
                      } else {
                        _showSnack(
                          admin.lastError ??
                              (isAr
                                  ? 'تعذّر حفظ الصلاحيات'
                                  : 'Failed to save capabilities'),
                          isError: true,
                        );
                      }
                    },
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 3: Direct Communication (In-App Message · Push Notification · Email)
  // ---------------------------------------------------------------------------
  Widget _buildTab3DirectContact(
    AdminThemeTokens t,
    AdminProvider admin,
    AdminUserItem user,
    bool isAr,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Segmented Channel Switcher
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final ch in [
                (0, Icons.chat_bubble_outline_rounded, isAr ? 'رسالة داخل التطبيق' : 'In-App Message'),
                (1, Icons.notifications_active_outlined, isAr ? 'إشعار فوري' : 'Push Notification'),
                (2, Icons.mail_outline_rounded, isAr ? 'بريد إلكتروني' : 'Direct Email'),
              ])
                Builder(
                  builder: (_) {
                    final isSelected = _commChannel == ch.$1;
                    return ChoiceChip(
                      avatar: Icon(
                        ch.$2,
                        size: 16,
                        color: isSelected
                            ? (t.isDark
                                ? AdminThemeTokens.deepNavy
                                : AdminThemeTokens.warmGold)
                            : t.textSecondary,
                      ),
                      label: Text(ch.$3),
                      selected: isSelected,
                      selectedColor: t.isDark
                          ? AdminThemeTokens.warmGold
                          : AdminThemeTokens.deepNavy,
                      backgroundColor: t.isDark ? t.surfaceAlt : Colors.white,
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
                        fontWeight:
                            isSelected ? FontWeight.w800 : FontWeight.w600,
                        fontSize: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      onSelected: (_) => setState(() => _commChannel = ch.$1),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 14),

          if (_commChannel == 0) ...[
            // Direct In-App Message Composer
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: t.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isAr
                        ? 'إرسال رسالة مباشرة إلى محادثات ${user.fullName}'
                        : 'Send Direct In-App Message to ${user.fullName}',
                    style: TextStyle(
                      color: t.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isAr
                        ? 'تصل الرسالة مباشرة إلى تبويب الرسائل داخل التطبيق باسم "إدارة رفيقك".'
                        : 'Delivered live into the user\'s Messages tab from "RAFEEQAK Admin".',
                    style: TextStyle(color: t.textSecondary, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _msgCtrl,
                    maxLines: 4,
                    style: TextStyle(color: t.textPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: isAr ? 'نص الرسالة' : 'Message Text',
                      hintText: isAr
                          ? 'مرحباً، نود التواصل معك بخصوص حسابك في رفيقك...'
                          : 'Hello, reaching out regarding your RAFEEQAK account...',
                      filled: true,
                      fillColor: t.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        foregroundColor: Colors.white,
                      ),
                      icon: _sendingMsg
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded, size: 16),
                      label: Text(isAr ? 'إرسال الرسالة' : 'Send Message'),
                      onPressed: _sendingMsg
                          ? null
                          : () async {
                              final text = _msgCtrl.text.trim();
                              if (text.isEmpty) {
                                _showSnack(
                                  isAr
                                      ? 'يرجى كتابة نص الرسالة أولاً'
                                      : 'Please enter a message first',
                                  isError: true,
                                );
                                return;
                              }
                              setState(() => _sendingMsg = true);
                              final ok = await admin.sendDirectMessageToUser(
                                userId: user.id,
                                messageText: text,
                              );
                              if (!mounted) return;
                              setState(() => _sendingMsg = false);
                              if (ok) {
                                _msgCtrl.clear();
                                _showSnack(
                                  isAr
                                      ? 'تم إرسال الرسالة المباشرة بنجاح'
                                      : 'Direct message sent',
                                );
                              } else {
                                _showSnack(
                                  admin.lastError ??
                                      (isAr
                                          ? 'تعذّر إرسال الرسالة'
                                          : 'Failed to send message'),
                                  isError: true,
                                );
                              }
                            },
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_commChannel == 1) ...[
            // Direct Push Notification Composer
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: t.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isAr
                        ? 'إرسال إشعار فوري إلى ${user.fullName}'
                        : 'Send Push Notification to ${user.fullName}',
                    style: TextStyle(
                      color: t.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notifTitleArCtrl,
                    style: TextStyle(color: t.textPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      isDense: true,
                      labelText:
                          isAr ? 'عنوان الإشعار (عربي)' : 'Title (Arabic)',
                      filled: true,
                      fillColor: t.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _notifTitleEnCtrl,
                    style: TextStyle(color: t.textPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      isDense: true,
                      labelText:
                          isAr ? 'عنوان الإشعار (إنجليزي)' : 'Title (English)',
                      filled: true,
                      fillColor: t.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _notifBodyArCtrl,
                    maxLines: 2,
                    style: TextStyle(color: t.textPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      labelText:
                          isAr ? 'نص الإشعار (عربي)' : 'Message (Arabic)',
                      filled: true,
                      fillColor: t.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _notifBodyEnCtrl,
                    maxLines: 2,
                    style: TextStyle(color: t.textPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      labelText:
                          isAr ? 'نص الإشعار (إنجليزي)' : 'Message (English)',
                      filled: true,
                      fillColor: t.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        foregroundColor: AppColors.gold,
                      ),
                      icon: _sendingNotif
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.gold,
                              ),
                            )
                          : const Icon(
                              Icons.notifications_active_rounded,
                              size: 16,
                            ),
                      label: Text(
                        isAr ? 'إرسال الإشعار الفوري' : 'Send Notification',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      onPressed: _sendingNotif
                          ? null
                          : () async {
                              final tAr = _notifTitleArCtrl.text.trim();
                              final tEn = _notifTitleEnCtrl.text.trim();
                              final bAr = _notifBodyArCtrl.text.trim();
                              final bEn = _notifBodyEnCtrl.text.trim();
                              if ((tAr.isEmpty && tEn.isEmpty) ||
                                  (bAr.isEmpty && bEn.isEmpty)) {
                                _showSnack(
                                  isAr
                                      ? 'يرجى كتابة عنوان ونص الإشعار'
                                      : 'Please enter title and message body',
                                  isError: true,
                                );
                                return;
                              }
                              setState(() => _sendingNotif = true);
                              final ok = await admin.sendDirectUserNotification(
                                userId: user.id,
                                titleAr: tAr.isNotEmpty ? tAr : tEn,
                                titleEn: tEn.isNotEmpty ? tEn : tAr,
                                bodyAr: bAr.isNotEmpty ? bAr : bEn,
                                bodyEn: bEn.isNotEmpty ? bEn : bAr,
                              );
                              if (!mounted) return;
                              setState(() => _sendingNotif = false);
                              if (ok) {
                                _notifTitleArCtrl.clear();
                                _notifTitleEnCtrl.clear();
                                _notifBodyArCtrl.clear();
                                _notifBodyEnCtrl.clear();
                                _showSnack(
                                  isAr
                                      ? 'تم إرسال الإشعار الفوري بنجاح'
                                      : 'Push notification sent',
                                );
                              } else {
                                _showSnack(
                                  admin.lastError ??
                                      (isAr
                                          ? 'تعذّر إرسال الإشعار'
                                          : 'Failed to send notification'),
                                  isError: true,
                                );
                              }
                            },
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            // Direct Email Composer + mailto: Launcher
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: t.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isAr
                        ? 'إرسال بريد إلكتروني إلى ${user.fullName}'
                        : 'Send Direct Email to ${user.fullName}',
                    style: TextStyle(
                      color: t.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _mailToCtrl,
                    style: TextStyle(color: t.textPrimary, fontSize: 13),
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: isAr ? 'إلى (البريد الإلكتروني)' : 'To Email',
                      filled: true,
                      fillColor: t.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _mailSubjectCtrl,
                    style: TextStyle(color: t.textPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: isAr ? 'الموضوع' : 'Subject',
                      hintText: isAr
                          ? 'تحديث بخصوص حسابك في رفيقك'
                          : 'Update regarding your RAFEEQAK account',
                      filled: true,
                      fillColor: t.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _mailBodyCtrl,
                    maxLines: 4,
                    style: TextStyle(color: t.textPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: isAr ? 'محتوى البريد' : 'Email Body',
                      filled: true,
                      fillColor: t.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: Text(
                          isAr ? 'فتح في تطبيق البريد' : 'Open Mail Client',
                          style: const TextStyle(fontSize: 12),
                        ),
                        onPressed: () async {
                          final to = _mailToCtrl.text.trim();
                          if (to.isEmpty) {
                            _showSnack(
                              isAr
                                  ? 'يرجى إدخال البريد الإلكتروني أولاً'
                                  : 'Enter recipient email first',
                              isError: true,
                            );
                            return;
                          }
                          final subject = _mailSubjectCtrl.text.trim();
                          final body = _mailBodyCtrl.text.trim();
                          final uri = Uri(
                            scheme: 'mailto',
                            path: to,
                            queryParameters: {
                              if (subject.isNotEmpty) 'subject': subject,
                              if (body.isNotEmpty) 'body': body,
                            },
                          );
                          bool launched = false;
                          try {
                            launched = await launchUrl(uri);
                          } catch (_) {
                            launched = false;
                          }
                          if (!mounted) return;
                          if (!launched) {
                            _showSnack(
                              isAr
                                  ? 'تعذّر فتح تطبيق البريد الافتراضي.'
                                  : 'Unable to open default mail client.',
                              isError: true,
                            );
                          }
                        },
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.teal,
                          foregroundColor: Colors.white,
                        ),
                        icon: _sendingMail
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded, size: 16),
                        label: Text(
                          isAr ? 'إرسال وتسجيل البريد' : 'Queue & Send Email',
                        ),
                        onPressed: _sendingMail
                            ? null
                            : () async {
                                final to = _mailToCtrl.text.trim();
                                final subject = _mailSubjectCtrl.text.trim();
                                final body = _mailBodyCtrl.text.trim();
                                if (to.isEmpty ||
                                    subject.isEmpty ||
                                    body.isEmpty) {
                                  _showSnack(
                                    isAr
                                        ? 'يرجى تعبئة البريد والموضوع والمحتوى'
                                        : 'Please fill email, subject and body',
                                    isError: true,
                                  );
                                  return;
                                }
                                setState(() => _sendingMail = true);
                                final ok = await admin.sendDirectEmailToUser(
                                  userId: user.id,
                                  toEmail: to,
                                  subject: subject,
                                  body: body,
                                );
                                if (!mounted) return;
                                setState(() => _sendingMail = false);
                                if (ok) {
                                  _mailSubjectCtrl.clear();
                                  _mailBodyCtrl.clear();
                                  _showSnack(
                                    isAr
                                        ? 'تم إرسال البريد الإلكتروني وتسجيله بنجاح'
                                        : 'Direct email queued & logged',
                                  );
                                } else {
                                  _showSnack(
                                    admin.lastError ??
                                        (isAr
                                            ? 'تعذّر إرسال البريد الإلكتروني'
                                            : 'Failed to send email'),
                                    isError: true,
                                  );
                                }
                              },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 4: Activity, Strikes & ID Verification Documents
  // ---------------------------------------------------------------------------
  Widget _buildTab4ActivityAndDocs(
    AdminThemeTokens t,
    AdminProvider admin,
    AdminUserItem user,
    bool isVerified,
    bool isAr,
  ) {
    final stats = [
      (
        isAr ? 'الرحلات' : 'Rides',
        '${user.rideCount}',
        Icons.directions_car_filled_rounded,
        t.accentPrimary,
      ),
      (
        isAr ? 'الطرود' : 'Parcels',
        '${user.parcelsCount}',
        Icons.inventory_2_outlined,
        AppColors.gold,
      ),
      (
        isAr ? 'طلبات التوريد' : 'Supply Orders',
        '${user.workRequestsCount}',
        Icons.construction_rounded,
        t.accentTeal,
      ),
      (
        isAr ? 'إعلانات اللوحة' : 'Board Ads',
        '${user.boardAdsCount}',
        Icons.campaign_outlined,
        AdminThemeTokens.saudiEmerald,
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 4-Metric Activity Grid
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 520 ? 4 : 2;
              final tileW = (constraints.maxWidth - (10 * (cols - 1))) / cols;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final s in stats)
                    SizedBox(
                      width: tileW,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: t.surfaceAlt,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: t.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(s.$3, size: 18, color: s.$4),
                            const SizedBox(height: 8),
                            Text(
                              s.$2,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              s.$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          // Strikes & Account Timeline
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr ? 'سجل المخالفات والنشاط' : 'Strikes & Account Timeline',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 8),
                _infoRow(
                  t,
                  isAr ? 'تاريخ التسجيل' : 'Registered',
                  user.registeredDate,
                ),
                _infoRow(
                  t,
                  isAr ? 'آخر نشاط' : 'Last Active',
                  (user.lastActiveAt != null &&
                          user.lastActiveAt!.trim().isNotEmpty)
                      ? user.lastActiveAt!
                      : (isAr ? 'حديثاً' : 'Recently'),
                ),
                _infoRow(
                  t,
                  isAr ? 'عدد البلاغات / المخالفات' : 'Strikes Count',
                  '${user.strikesCount}',
                  valueColor:
                      user.strikesCount > 0 ? AppColors.coral : t.accentTeal,
                ),
                if (user.currentStrikeReason != null &&
                    user.currentStrikeReason!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.coral.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.coral.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      '${isAr ? "سبب آخر إجراء:" : "Latest Moderation Reason:"} ${user.currentStrikeReason!}',
                      style: const TextStyle(
                        color: AppColors.coral,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Saudi National ID / Iqama Documents Preview
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      isAr
                          ? 'مستندات الهوية الوطنية / الإقامة والتحقق'
                          : 'Saudi National ID / Iqama Documents',
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    if (!isVerified)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.teal,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                        ),
                        onPressed: _busyVerification
                            ? null
                            : () => _confirmVerifyOrRevoke(
                                  admin: admin,
                                  user: user,
                                  verify: true,
                                  isAr: isAr,
                                ),
                        icon: const Icon(Icons.verified_user_rounded, size: 15),
                        label: Text(
                          isAr ? 'توثيق الحساب' : 'Verify Account',
                          style: const TextStyle(fontSize: 12),
                        ),
                      )
                    else
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.coral,
                          side: const BorderSide(color: AppColors.coral),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                        ),
                        onPressed: _busyVerification
                            ? null
                            : () => _confirmVerifyOrRevoke(
                                  admin: admin,
                                  user: user,
                                  verify: false,
                                  isAr: isAr,
                                ),
                        icon: const Icon(
                          Icons.remove_moderator_outlined,
                          size: 15,
                        ),
                        label: Text(
                          isAr ? 'إلغاء التوثيق' : 'Revoke Verification',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    AdminDocumentThumbnailCard(
                      label: isAr ? 'الهوية - أمام' : 'Saudi ID / Iqama Front',
                      imageUrl: user.idFrontImage,
                      fallbackIcon: Icons.badge_outlined,
                      isAr: isAr,
                      width: 165,
                      height: 112,
                      subtitle: user.fullName,
                    ),
                    AdminDocumentThumbnailCard(
                      label: isAr ? 'الهوية - خلف' : 'Saudi ID / Iqama Back',
                      imageUrl: user.idBackImage,
                      fallbackIcon: Icons.qr_code_scanner_outlined,
                      isAr: isAr,
                      width: 165,
                      height: 112,
                      subtitle: user.fullName,
                    ),
                    AdminDocumentThumbnailCard(
                      label: isAr ? 'سيلفي التحقق' : 'Live Selfie',
                      imageUrl: user.selfieImage,
                      fallbackIcon: Icons.face_rounded,
                      isAr: isAr,
                      width: 165,
                      height: 112,
                      subtitle: user.fullName,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(
    AdminThemeTokens t,
    String label,
    String value, {
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(color: t.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: valueColor ?? t.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
