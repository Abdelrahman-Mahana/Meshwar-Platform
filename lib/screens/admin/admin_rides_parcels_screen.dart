import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../data/models/admin_platform_models.dart';
import '../../data/models/board_ad_model.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'widgets/admin_ui_kit.dart';

class AdminRidesParcelsScreen extends StatefulWidget {
  const AdminRidesParcelsScreen({super.key});

  @override
  State<AdminRidesParcelsScreen> createState() =>
      _AdminRidesParcelsScreenState();
}

class _AdminRidesParcelsScreenState extends State<AdminRidesParcelsScreen> {
  static const List<String> _validRideStatuses = [
    'منشورة',
    'مكتملة الحجز',
    'ملغاة',
    'جارية',
  ];

  static const List<String> _validParcelStatuses = [
    'قيد الانتظار',
    'في الطريق',
    'تم التسليم',
    'متنازع عليه',
    'ملغى',
  ];

  int _selectedSubTab =
      0; // 0: رحلات, 1: حجوزات, 2: طرود, 3: لوحة الخدمات, 4: حسابات B2B
  String _selectedGov = 'all';
  String _selectedStatus = 'all';
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showSnack(BuildContext context, String msg, {bool isError = false}) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.coral : AppColors.teal,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _localizeOrderStatus(String raw, bool isAr) {
    final trimmed = raw.trim();
    if (isAr) {
      if (trimmed.toLowerCase() == 'active') return 'نشط';
      if (trimmed.toLowerCase() == 'paused' ||
          trimmed.toLowerCase() == 'suspended') {
        return 'معلّق';
      }
      return raw;
    }
    switch (trimmed) {
      case 'منشورة':
        return 'Published';
      case 'مكتملة الحجز':
        return 'Fully Booked';
      case 'ملغاة':
      case 'ملغى':
        return 'Cancelled';
      case 'جارية':
        return 'In Progress';
      case 'مؤكد':
        return 'Confirmed';
      case 'قيد الانتظار':
        return 'Pending';
      case 'مكتمل':
        return 'Completed';
      case 'في الطريق':
        return 'In Transit';
      case 'تم التسليم':
        return 'Delivered';
      case 'متنازع عليه':
        return 'Disputed';
      default:
        return raw;
    }
  }

  String _localizeBoardStatus(BoardAdStatus status, bool isAr) {
    switch (status) {
      case BoardAdStatus.active:
        return isAr ? 'نشط' : 'Active';
      case BoardAdStatus.offerSent:
        return isAr ? 'عرض مرسل' : 'Offer Sent';
      case BoardAdStatus.matched:
        return isAr ? 'متطابق' : 'Matched';
      case BoardAdStatus.completed:
        return isAr ? 'مكتمل' : 'Completed';
      case BoardAdStatus.expired:
        return isAr ? 'منتهي' : 'Expired';
      case BoardAdStatus.cancelled:
        return isAr ? 'ملغي' : 'Cancelled';
    }
  }

  BadgeType _boardStatusBadgeType(BoardAdStatus status) {
    switch (status) {
      case BoardAdStatus.active:
      case BoardAdStatus.completed:
        return BadgeType.verified;
      case BoardAdStatus.matched:
        return BadgeType.confirmed;
      case BoardAdStatus.offerSent:
        return BadgeType.pending;
      case BoardAdStatus.expired:
      case BoardAdStatus.cancelled:
        return BadgeType.rejected;
    }
  }

  Future<void> _confirmAndRunModeration({
    required BuildContext context,
    required bool isAr,
    required String title,
    required String subtitle,
    required String confirmLabel,
    required Color confirmColor,
    required Future<bool> Function(String reason) action,
    required String successMessage,
  }) async {
    final admin = context.read<AdminProvider>();
    final reasonCtrl = TextEditingController();
    bool running = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final t = AdminThemeTokens.of(ctx);
          return AlertDialog(
            backgroundColor: t.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(
              title,
              style: TextStyle(
                color: t.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            content: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    subtitle,
                    style: TextStyle(color: t.textSecondary, fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: reasonCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: isAr
                          ? 'سبب الإجراء (يُسجّل في سجل التدقيق)'
                          : 'Moderation reason (recorded in audit log)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorMsg!,
                      style: const TextStyle(
                        color: AppColors.coral,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: running ? null : () => Navigator.of(ctx).pop(),
                child: Text(isAr ? 'تراجع' : 'Back'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: confirmColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: running
                    ? null
                    : () async {
                        setDialogState(() {
                          running = true;
                          errorMsg = null;
                        });
                        final ok = await action(reasonCtrl.text.trim());
                        if (!ctx.mounted) return;
                        if (ok) {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            SnackBar(
                              content: Text(successMessage),
                              backgroundColor: AppColors.teal,
                            ),
                          );
                        } else {
                          setDialogState(() {
                            running = false;
                            errorMsg = admin.lastError ??
                                (isAr
                                    ? 'تعذّر تنفيذ الإجراء في قاعدة البيانات.'
                                    : 'Failed to persist moderation action.');
                          });
                        }
                      },
                child: Text(confirmLabel),
              ),
            ],
          );
        },
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        reasonCtrl.dispose();
      });
    });
  }

  void _showRideDetail(BuildContext context, AdminRideItem item, bool isAr) {
    final admin = context.read<AdminProvider>();
    String targetStatus = _validRideStatuses.contains(item.status)
        ? item.status
        : _validRideStatuses.first;
    final reasonController = TextEditingController(
      text: item.statusOverrideReason ?? '',
    );

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final t = AdminThemeTokens.of(context);
          return AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusCard),
          ),
          title: Text(
            '${item.id} · ${item.route}',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: t.textPrimary,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${isAr ? "السائق:" : "Driver:"} ${item.driver}'),
                Text('${isAr ? "الموعد:" : "Time:"} ${item.time}'),
                Text('${isAr ? "المقاعد:" : "Seats:"} ${item.seats}'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: targetStatus,
                  decoration: InputDecoration(
                    labelText: isAr ? 'الحالة' : 'Status',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  items: _validRideStatuses
                      .map(
                        (st) => DropdownMenuItem(
                          value: st,
                          child: Text(_localizeOrderStatus(st, isAr)),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => targetStatus = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'سبب التعديل اليدوي (إجباري)'
                        : 'Override Reason (Mandatory)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: AppColors.coral),
              icon: const Icon(Icons.delete_outline_rounded, size: 17),
              label: Text(isAr ? 'حذف الرحلة' : 'Delete Ride'),
              onPressed: () {
                Navigator.of(ctx).pop();
                _confirmAndRunModeration(
                  context: this.context,
                  isAr: isAr,
                  title: isAr
                      ? 'تأكيد حذف الرحلة ${item.id}'
                      : 'Confirm Delete Ride ${item.id}',
                  subtitle: isAr
                      ? 'سيتم حذف الرحلة (${item.route}) نهائياً من قاعدة البيانات وتسجيل العملية في سجل التدقيق.'
                      : 'This permanently deletes ride (${item.route}) from Firestore and logs an audit entry.',
                  confirmLabel: isAr ? 'حذف نهائي' : 'Delete Ride',
                  confirmColor: AppColors.coral,
                  action: (reason) => admin.deleteRide(item.id, reason: reason),
                  successMessage: isAr
                      ? 'تم حذف الرحلة نهائياً'
                      : 'Ride permanently deleted',
                );
              },
            ),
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
                final reason = reasonController.text.trim();
                if (reason.isEmpty) {
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    SnackBar(
                      content: Text(
                        isAr
                            ? 'يرجى إدخال سبب التعديل اليدوي'
                            : 'Please enter an override reason',
                      ),
                      backgroundColor: AppColors.coral,
                    ),
                  );
                  return;
                }
                final prevErr = admin.lastError;
                admin.manualUpdateRideStatus(item.id, targetStatus, reason);
                if (!admin.canSwitchRoleLocally) {
                  await Future<void>.delayed(const Duration(milliseconds: 220));
                }
                if (!ctx.mounted) return;
                final err = admin.lastError;
                if (err != null && err != prevErr) {
                  ScaffoldMessenger.maybeOf(this.context)?.showSnackBar(
                    SnackBar(
                      content: Text(err),
                      backgroundColor: AppColors.coral,
                    ),
                  );
                  return;
                }
                Navigator.of(ctx).pop();
                ScaffoldMessenger.maybeOf(this.context)?.showSnackBar(
                  SnackBar(
                    content: Text(
                      isAr
                          ? 'تم تحديث حالة الرحلة بنجاح'
                          : 'Ride status updated successfully',
                    ),
                    backgroundColor: AppColors.teal,
                  ),
                );
              },
              child: Text(isAr ? 'تأكيد التعديل' : 'Save Override'),
            ),
          ],
        );
        },
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        reasonController.dispose();
      });
    });
  }

  void _showAddB2BDialog(BuildContext context, bool isAr) {
    final admin = context.read<AdminProvider>();
    final nameArCtrl = TextEditingController();
    final nameEnCtrl = TextEditingController();
    final sectorCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final creditCtrl = TextEditingController(text: '10000');

    showDialog(
      context: context,
      builder: (ctx) {
        final t = AdminThemeTokens.of(ctx);
        return AlertDialog(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          isAr
              ? 'إضافة حساب أعمال (Mashwar Business)'
              : 'Add Mashwar Business B2B Account',
          style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameArCtrl,
                  decoration: InputDecoration(
                    labelText: isAr ? 'اسم الشركة (عربي)' : 'Company (Arabic)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameEnCtrl,
                  decoration: InputDecoration(
                    labelText:
                        isAr ? 'اسم الشركة (إنجليزي)' : 'Company (English)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: sectorCtrl,
                  decoration: InputDecoration(
                    labelText: isAr ? 'القطاع' : 'Sector',
                    hintText: isAr ? 'مقاولات وتوريد' : 'Contracting & Supply',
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
                        controller: phoneCtrl,
                        decoration: InputDecoration(
                          labelText: isAr ? 'الهاتف' : 'Phone',
                          hintText: '+966 5X XXX XXXX',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: creditCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText:
                              isAr ? 'الحد الائتماني ر.س' : 'Credit Limit (SAR)',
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
            onPressed: () {
              if (nameArCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  SnackBar(
                    content: Text(
                      isAr
                          ? 'يرجى إدخال اسم الشركة'
                          : 'Please enter company name',
                    ),
                    backgroundColor: AppColors.coral,
                  ),
                );
                return;
              }
              final sector = sectorCtrl.text.trim().isNotEmpty
                  ? sectorCtrl.text.trim()
                  : (isAr ? 'مقاولات وتوريد' : 'Contracting & Supply');
              admin.addB2BAccount(
                AdminB2BAccountItem(
                  id: 'b2b_${DateTime.now().millisecondsSinceEpoch}',
                  companyAr: nameArCtrl.text.trim(),
                  companyEn: nameEnCtrl.text.trim().isEmpty
                      ? nameArCtrl.text.trim()
                      : nameEnCtrl.text.trim(),
                  sectorAr: sector,
                  sectorEn: sector,
                  municipalityAr: 'الرياض ← جدة',
                  municipalityEn: 'Riyadh ↔ Jeddah',
                  monthlyRuns: 20,
                  creditLimitQar: int.tryParse(creditCtrl.text.trim()) ?? 10000,
                  contactPhone: phoneCtrl.text.trim(),
                ),
              );
              Navigator.of(ctx).pop();
              _showSnack(
                context,
                isAr
                    ? 'تم تسجيل حساب الأعمال بنجاح'
                    : 'B2B client account created',
              );
            },
            child: Text(isAr ? 'تسجيل الشركة' : 'Create B2B'),
          ),
        ],
      );
      },
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        nameArCtrl.dispose();
        nameEnCtrl.dispose();
        sectorCtrl.dispose();
        phoneCtrl.dispose();
        creditCtrl.dispose();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);

    return AdminPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Container(
                        decoration: BoxDecoration(
                          color: t.surfaceMuted,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: t.border),
                        ),
                        padding: const EdgeInsets.all(3),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _segment(
                              isAr
                                  ? 'رحلات (${admin.rides.length})'
                                  : 'Rides (${admin.rides.length})',
                              0,
                              t,
                            ),
                            _segment(
                              isAr
                                  ? 'حجوزات (${admin.bookings.length})'
                                  : 'Bookings (${admin.bookings.length})',
                              1,
                              t,
                            ),
                            _segment(
                              isAr
                                  ? 'طرود (${admin.parcels.length})'
                                  : 'Parcels (${admin.parcels.length})',
                              2,
                              t,
                            ),
                            _segment(
                              isAr
                                  ? 'اللوحة (${admin.boardAds.length})'
                                  : 'Board (${admin.boardAds.length})',
                              3,
                              t,
                            ),
                            _segment(
                              isAr
                                  ? 'أعمال B2B (${admin.b2bAccounts.length})'
                                  : 'B2B (${admin.b2bAccounts.length})',
                              4,
                              t,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_selectedSubTab == 4)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AdminThemeTokens.saudiEmerald,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.add_business_rounded, size: 17),
                        label: Text(isAr ? 'إضافة شركة B2B' : 'Add B2B Client'),
                        onPressed: () => _showAddB2BDialog(context, isAr),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) =>
                            setState(() => _searchQuery = v.trim()),
                        style: TextStyle(color: t.textPrimary, fontSize: 13),
                        decoration: InputDecoration(
                          isDense: true,
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            size: 18,
                            color: t.accentPrimary,
                          ),
                          hintText: isAr
                              ? 'ابحث بالمعرف، المسار، السائق، أو الشركة...'
                              : 'Search ID, route, driver, passenger, or company...',
                          hintStyle:
                              TextStyle(color: t.textSecondary, fontSize: 12),
                          filled: true,
                          fillColor: t.surfaceAlt,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: t.border),
                          ),
                        ),
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (_selectedSubTab < 3)
                          _dropdownFilter(
                            label: isAr ? 'المنطقة' : 'Region',
                            value: _selectedGov,
                            items: const [
                              ('all', 'الكل', 'All'),
                              ('الرياض', 'الرياض', 'Riyadh'),
                              ('جدة', 'جدة', 'Jeddah'),
                              ('الدمام', 'الدمام', 'Dammam'),
                              ('الخبر', 'الخبر', 'Al Khobar'),
                              ('مكة المكرمة', 'مكة المكرمة', 'Makkah'),
                              ('المدينة المنورة', 'المدينة المنورة', 'Madinah'),
                              ('الجبيل', 'الجبيل', 'Jubail'),
                              ('القصيم', 'القصيم', 'Qassim'),
                              ('الطائف', 'الطائف', 'Taif'),
                              ('أبها', 'أبها', 'Abha'),
                              ('نيوم / تبوك', 'نيوم / تبوك', 'NEOM / Tabuk'),
                            ],
                            isAr: isAr,
                            t: t,
                            onChanged: (v) => setState(() => _selectedGov = v),
                          ),
                        if (_selectedSubTab == 0)
                          _dropdownFilter(
                            label: isAr ? 'الحالة' : 'Status',
                            value: _selectedStatus,
                            items: const [
                              ('all', 'الكل', 'All'),
                              ('منشورة', 'منشورة', 'Published'),
                              ('مكتملة الحجز', 'مكتملة الحجز', 'Fully Booked'),
                              ('ملغاة', 'ملغاة', 'Cancelled'),
                              ('جارية', 'جارية', 'In Progress'),
                            ],
                            isAr: isAr,
                            t: t,
                            onChanged: (v) =>
                                setState(() => _selectedStatus = v),
                          ),
                        if (_selectedSubTab == 1)
                          _dropdownFilter(
                            label: isAr ? 'الحالة' : 'Status',
                            value: _selectedStatus,
                            items: const [
                              ('all', 'الكل', 'All'),
                              ('مؤكد', 'مؤكد', 'Confirmed'),
                              ('قيد الانتظار', 'قيد الانتظار', 'Pending'),
                              ('مكتمل', 'مكتمل', 'Completed'),
                              ('ملغى', 'ملغى', 'Cancelled'),
                            ],
                            isAr: isAr,
                            t: t,
                            onChanged: (v) =>
                                setState(() => _selectedStatus = v),
                          ),
                        if (_selectedSubTab == 2)
                          _dropdownFilter(
                            label: isAr ? 'الحالة' : 'Status',
                            value: _selectedStatus,
                            items: const [
                              ('all', 'الكل', 'All'),
                              ('قيد الانتظار', 'قيد الانتظار', 'Pending'),
                              ('في الطريق', 'في الطريق', 'In Transit'),
                              ('تم التسليم', 'تم التسليم', 'Delivered'),
                              ('متنازع عليه', 'متنازع عليه', 'Disputed'),
                              ('ملغى', 'ملغى', 'Cancelled'),
                            ],
                            isAr: isAr,
                            t: t,
                            onChanged: (v) =>
                                setState(() => _selectedStatus = v),
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AdminSectionCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_selectedSubTab == 0)
                  _buildRidesView(context, admin, isAr, t),
                if (_selectedSubTab == 1)
                  _buildBookingsView(context, admin, isAr, t),
                if (_selectedSubTab == 2)
                  _buildParcelsView(context, admin, isAr, t),
                if (_selectedSubTab == 3)
                  _buildBoardAdsView(context, admin, isAr, t),
                if (_selectedSubTab == 4)
                  _buildB2BView(context, admin, isAr, t),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRidesView(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
    AdminThemeTokens t,
  ) {
    final q = _searchQuery.toLowerCase();
    final filtered = admin.rides.where((r) {
      if (_selectedGov != 'all' && r.governorate != _selectedGov) return false;
      if (_selectedStatus != 'all' && r.status != _selectedStatus) return false;
      if (q.isNotEmpty) {
        return r.id.toLowerCase().contains(q) ||
            r.driver.toLowerCase().contains(q) ||
            r.route.toLowerCase().contains(q) ||
            r.governorate.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return AdminAdaptiveDataView<AdminRideItem>(
      items: filtered,
      minTableWidth: 860,
      columns: [
        DataColumn(label: Text(isAr ? 'الرقم' : 'ID')),
        DataColumn(label: Text(isAr ? 'السائق' : 'Driver')),
        DataColumn(label: Text(isAr ? 'المسار' : 'Route')),
        DataColumn(label: Text(isAr ? 'الموعد' : 'Time')),
        DataColumn(label: Text(isAr ? 'المقاعد' : 'Seats')),
        DataColumn(label: Text(isAr ? 'الحالة' : 'Status')),
        DataColumn(label: Text(isAr ? 'تحكم' : 'Action')),
      ],
      buildRow: (ride) {
        final bType = ride.status == 'ملغاة'
            ? BadgeType.rejected
            : (ride.status == 'مكتملة الحجز' || ride.status == 'جارية'
                ? BadgeType.pending
                : BadgeType.verified);
        return DataRow(
          cells: [
            DataCell(
              Text(
                ride.id,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            DataCell(Text(ride.driver)),
            DataCell(Text(ride.route)),
            DataCell(Text(ride.time)),
            DataCell(
              Text(
                ride.seats,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            DataCell(
              MashwarBadge(
                type: bType,
                customLabel: _localizeOrderStatus(ride.status, isAr),
              ),
            ),
            DataCell(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.textPrimary,
                      side: BorderSide(color: t.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => _showRideDetail(context, ride, isAr),
                    child: Text(
                      isAr ? 'تعديل' : 'Override',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: isAr ? 'حذف الرحلة' : 'Delete Ride',
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: AppColors.coral,
                    ),
                    onPressed: () => _confirmAndRunModeration(
                      context: context,
                      isAr: isAr,
                      title: isAr
                          ? 'تأكيد حذف الرحلة ${ride.id}'
                          : 'Confirm Delete Ride ${ride.id}',
                      subtitle: isAr
                          ? 'سيتم حذف الرحلة (${ride.route}) نهائياً من قاعدة البيانات.'
                          : 'This permanently deletes ride (${ride.route}) from Firestore.',
                      confirmLabel: isAr ? 'حذف الرحلة' : 'Delete Ride',
                      confirmColor: AppColors.coral,
                      action: (reason) =>
                          admin.deleteRide(ride.id, reason: reason),
                      successMessage: isAr
                          ? 'تم حذف الرحلة بنجاح'
                          : 'Ride deleted successfully',
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
      buildMobileCard: (ctx, r) => _mobileOrderCard(
        t: t,
        id: r.id,
        title: r.route,
        subtitle: '${r.driver} · ${r.time} · ${r.seats}',
        status: _localizeOrderStatus(r.status, isAr),
        actionLabel: isAr ? 'تعديل الحالة' : 'Override',
        onAction: () => _showRideDetail(context, r, isAr),
        secondaryDangerLabel: isAr ? 'حذف' : 'Delete',
        onSecondaryDanger: () => _confirmAndRunModeration(
          context: context,
          isAr: isAr,
          title: isAr
              ? 'تأكيد حذف الرحلة ${r.id}'
              : 'Confirm Delete Ride ${r.id}',
          subtitle: isAr
              ? 'سيتم حذف الرحلة (${r.route}) نهائياً من قاعدة البيانات.'
              : 'This permanently deletes ride (${r.route}) from Firestore.',
          confirmLabel: isAr ? 'حذف الرحلة' : 'Delete Ride',
          confirmColor: AppColors.coral,
          action: (reason) => admin.deleteRide(r.id, reason: reason),
          successMessage:
              isAr ? 'تم حذف الرحلة بنجاح' : 'Ride deleted successfully',
        ),
      ),
    );
  }

  Widget _buildBookingsView(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
    AdminThemeTokens t,
  ) {
    final q = _searchQuery.toLowerCase();
    final filtered = admin.bookings.where((b) {
      if (_selectedGov != 'all' && b.governorate != _selectedGov) return false;
      if (_selectedStatus != 'all' && b.status != _selectedStatus) return false;
      if (q.isNotEmpty) {
        return b.id.toLowerCase().contains(q) ||
            b.passenger.toLowerCase().contains(q) ||
            b.driver.toLowerCase().contains(q) ||
            b.route.toLowerCase().contains(q);
      }
      return true;
    }).toList();
    return AdminAdaptiveDataView<AdminBookingItem>(
      items: filtered,
      minTableWidth: 880,
      columns: [
        DataColumn(label: Text(isAr ? 'الرقم' : 'ID')),
        DataColumn(label: Text(isAr ? 'الراكب' : 'Passenger')),
        DataColumn(label: Text(isAr ? 'السائق' : 'Driver')),
        DataColumn(label: Text(isAr ? 'المسار' : 'Route')),
        DataColumn(label: Text(isAr ? 'المبلغ' : 'Fare')),
        DataColumn(label: Text(isAr ? 'الحالة' : 'Status')),
        DataColumn(label: Text(isAr ? 'تحكم' : 'Action')),
      ],
      buildRow: (b) {
        final isCancelled = b.status == 'ملغى' ||
            b.status == 'ملغاة' ||
            b.status.toLowerCase() == 'cancelled';
        final bType = b.status == 'مؤكد' || b.status == 'مكتمل'
            ? BadgeType.verified
            : (isCancelled ? BadgeType.rejected : BadgeType.pending);
        return DataRow(
          cells: [
            DataCell(
              Text(
                b.id,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            DataCell(Text(b.passenger)),
            DataCell(Text(b.driver)),
            DataCell(Text(b.route)),
            DataCell(
              Text(
                '${b.fare.toStringAsFixed(0)} ${isAr ? "ر.س" : "SAR"}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            DataCell(
              MashwarBadge(
                type: bType,
                customLabel: _localizeOrderStatus(b.status, isAr),
              ),
            ),
            DataCell(
              isCancelled
                  ? Text(
                      isAr ? 'ملغى' : 'Cancelled',
                      style: TextStyle(color: t.textSecondary, fontSize: 12),
                    )
                  : OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.coral,
                        side: const BorderSide(color: AppColors.coral),
                      ),
                      icon: const Icon(Icons.cancel_outlined, size: 15),
                      label: Text(
                        isAr ? 'إلغاء الحجز' : 'Cancel Booking',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      onPressed: () => _confirmAndRunModeration(
                        context: context,
                        isAr: isAr,
                        title: isAr
                            ? 'تأكيد إلغاء الحجز ${b.id}'
                            : 'Confirm Cancel Booking ${b.id}',
                        subtitle: isAr
                            ? 'سيتم إلغاء حجز الراكب (${b.passenger}) على مسار (${b.route}) وإشعار الطرفين.'
                            : 'Cancels booking for (${b.passenger}) on (${b.route}) and notifies both parties.',
                        confirmLabel: isAr ? 'إلغاء الحجز' : 'Cancel Booking',
                        confirmColor: AppColors.coral,
                        action: (reason) =>
                            admin.cancelBooking(b.id, reason: reason),
                        successMessage: isAr
                            ? 'تم إلغاء الحجز وإشعار الأطراف'
                            : 'Booking cancelled & parties notified',
                      ),
                    ),
            ),
          ],
        );
      },
      buildMobileCard: (ctx, b) {
        final isCancelled = b.status == 'ملغى' ||
            b.status == 'ملغاة' ||
            b.status.toLowerCase() == 'cancelled';
        return _mobileOrderCard(
          t: t,
          id: b.id,
          title: b.route,
          subtitle:
              '${b.passenger} -> ${b.driver} · ${b.fare.toStringAsFixed(0)} ${isAr ? "ر.س" : "SAR"}',
          status: _localizeOrderStatus(b.status, isAr),
          secondaryDangerLabel:
              isCancelled ? null : (isAr ? 'إلغاء الحجز' : 'Cancel Booking'),
          onSecondaryDanger: isCancelled
              ? null
              : () => _confirmAndRunModeration(
                    context: context,
                    isAr: isAr,
                    title: isAr
                        ? 'تأكيد إلغاء الحجز ${b.id}'
                        : 'Confirm Cancel Booking ${b.id}',
                    subtitle: isAr
                        ? 'سيتم إلغاء حجز الراكب (${b.passenger}) وإشعار الطرفين.'
                        : 'Cancels booking for (${b.passenger}) and notifies both parties.',
                    confirmLabel: isAr ? 'إلغاء الحجز' : 'Cancel Booking',
                    confirmColor: AppColors.coral,
                    action: (reason) =>
                        admin.cancelBooking(b.id, reason: reason),
                    successMessage: isAr
                        ? 'تم إلغاء الحجز وإشعار الأطراف'
                        : 'Booking cancelled & parties notified',
                  ),
        );
      },
    );
  }

  Widget _buildParcelsView(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
    AdminThemeTokens t,
  ) {
    final q = _searchQuery.toLowerCase();
    final filtered = admin.parcels.where((p) {
      if (_selectedGov != 'all' && p.governorate != _selectedGov) return false;
      if (_selectedStatus != 'all' && p.status != _selectedStatus) return false;
      if (q.isNotEmpty) {
        return p.id.toLowerCase().contains(q) ||
            p.sender.toLowerCase().contains(q) ||
            p.receiver.toLowerCase().contains(q) ||
            p.route.toLowerCase().contains(q) ||
            p.pin.toLowerCase().contains(q);
      }
      return true;
    }).toList();
    return AdminAdaptiveDataView<AdminParcelItem>(
      items: filtered,
      minTableWidth: 960,
      columns: [
        DataColumn(label: Text(isAr ? 'الرقم' : 'ID')),
        DataColumn(label: Text(isAr ? 'المرسل / المستلم' : 'Parties')),
        DataColumn(label: Text(isAr ? 'المسار' : 'Route')),
        DataColumn(label: Text(isAr ? 'الأجر' : 'Fee')),
        const DataColumn(label: Text('OTP')),
        DataColumn(label: Text(isAr ? 'الحالة' : 'Status')),
        DataColumn(label: Text(isAr ? 'تحكم' : 'Action')),
      ],
      buildRow: (p) {
        final isCancelledOrDisputed = p.status == 'متنازع عليه' ||
            p.status == 'ملغى' ||
            p.status == 'ملغاة';
        return DataRow(
          cells: [
            DataCell(
              Text(
                p.id,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            DataCell(Text('${p.sender} -> ${p.receiver}')),
            DataCell(Text(p.route)),
            DataCell(
              Text(
                '${p.fee.toStringAsFixed(0)} ${isAr ? "ر.س" : "SAR"}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            DataCell(
              Text(
                p.pin,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.bold,
                  color: t.accentTeal,
                ),
              ),
            ),
            DataCell(
              MashwarBadge(
                type: p.status == 'تم التسليم'
                    ? BadgeType.verified
                    : (isCancelledOrDisputed
                        ? BadgeType.rejected
                        : BadgeType.pending),
                customLabel: _localizeOrderStatus(p.status, isAr),
              ),
            ),
            DataCell(
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    tooltip:
                        isAr ? 'إدارة حالة الطرد' : 'Moderate parcel status',
                    onPressed: () =>
                        _showParcelModerationDialog(context, admin, p, isAr, t),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: AppColors.coral,
                    ),
                    tooltip: isAr ? 'حذف الطرد' : 'Delete Parcel',
                    onPressed: () => _confirmAndRunModeration(
                      context: context,
                      isAr: isAr,
                      title: isAr
                          ? 'تأكيد حذف الطرد ${p.id}'
                          : 'Confirm Delete Parcel ${p.id}',
                      subtitle: isAr
                          ? 'سيتم حذف سجل الطرد (${p.route}) نهائياً من قاعدة البيانات.'
                          : 'This permanently deletes parcel (${p.route}) from Firestore.',
                      confirmLabel: isAr ? 'حذف الطرد' : 'Delete Parcel',
                      confirmColor: AppColors.coral,
                      action: (reason) =>
                          admin.deleteParcel(p.id, reason: reason),
                      successMessage: isAr
                          ? 'تم حذف الطرد بنجاح'
                          : 'Parcel deleted successfully',
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
      buildMobileCard: (ctx, p) => _mobileOrderCard(
        t: t,
        id: p.id,
        title: '${p.route} (${p.item})',
        subtitle: '${p.sender} -> ${p.receiver} · OTP: ${p.pin}',
        status: _localizeOrderStatus(p.status, isAr),
        actionLabel: isAr ? 'تحكم بالحالة' : 'Moderate',
        onAction: () => _showParcelModerationDialog(ctx, admin, p, isAr, t),
        secondaryDangerLabel: isAr ? 'حذف' : 'Delete',
        onSecondaryDanger: () => _confirmAndRunModeration(
          context: context,
          isAr: isAr,
          title: isAr
              ? 'تأكيد حذف الطرد ${p.id}'
              : 'Confirm Delete Parcel ${p.id}',
          subtitle: isAr
              ? 'سيتم حذف سجل الطرد (${p.route}) نهائياً من قاعدة البيانات.'
              : 'This permanently deletes parcel (${p.route}) from Firestore.',
          confirmLabel: isAr ? 'حذف الطرد' : 'Delete Parcel',
          confirmColor: AppColors.coral,
          action: (reason) => admin.deleteParcel(p.id, reason: reason),
          successMessage:
              isAr ? 'تم حذف الطرد بنجاح' : 'Parcel deleted successfully',
        ),
      ),
    );
  }

  void _showParcelModerationDialog(
    BuildContext context,
    AdminProvider admin,
    AdminParcelItem parcel,
    bool isAr,
    AdminThemeTokens t,
  ) {
    final reasonCtrl = TextEditingController();
    final normalizedCurrent =
        parcel.status == 'ملغاة' ? 'ملغى' : parcel.status;
    String targetStatus = _validParcelStatuses.contains(normalizedCurrent)
        ? normalizedCurrent
        : 'في الطريق';

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: t.surface,
          title: Text(
            isAr ? 'إدارة الطرد ${parcel.id}' : 'Moderate Parcel ${parcel.id}',
            style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${parcel.route} · ${parcel.sender} -> ${parcel.receiver}',
                style: TextStyle(color: t.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: targetStatus,
                decoration: InputDecoration(
                  labelText: isAr ? 'الحالة الجديدة' : 'New status',
                  border: const OutlineInputBorder(),
                ),
                items: [
                  DropdownMenuItem(
                    value: 'قيد الانتظار',
                    child: Text(isAr ? 'قيد الانتظار' : 'Pending'),
                  ),
                  DropdownMenuItem(
                    value: 'في الطريق',
                    child: Text(isAr ? 'في الطريق' : 'In Transit'),
                  ),
                  DropdownMenuItem(
                    value: 'تم التسليم',
                    child: Text(isAr ? 'تم التسليم' : 'Delivered'),
                  ),
                  DropdownMenuItem(
                    value: 'متنازع عليه',
                    child: Text(isAr ? 'متنازع عليه' : 'Disputed'),
                  ),
                  DropdownMenuItem(
                    value: 'ملغى',
                    child: Text(isAr ? 'ملغى' : 'Cancelled'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => targetStatus = v);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: isAr
                      ? 'سبب التعديل / ملاحظة التدقيق'
                      : 'Moderation reason / audit note',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: AppColors.coral),
              icon: const Icon(Icons.delete_outline_rounded, size: 17),
              label: Text(isAr ? 'حذف الطرد' : 'Delete'),
              onPressed: () {
                Navigator.of(ctx).pop();
                _confirmAndRunModeration(
                  context: context,
                  isAr: isAr,
                  title: isAr
                      ? 'تأكيد حذف الطرد ${parcel.id}'
                      : 'Confirm Delete Parcel ${parcel.id}',
                  subtitle: isAr
                      ? 'سيتم حذف الطرد (${parcel.route}) نهائياً من قاعدة البيانات.'
                      : 'This permanently deletes parcel (${parcel.route}) from Firestore.',
                  confirmLabel: isAr ? 'حذف نهائي' : 'Delete Parcel',
                  confirmColor: AppColors.coral,
                  action: (reason) =>
                      admin.deleteParcel(parcel.id, reason: reason),
                  successMessage: isAr
                      ? 'تم حذف الطرد نهائياً'
                      : 'Parcel permanently deleted',
                );
              },
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final reason = reasonCtrl.text.trim().isEmpty
                    ? (isAr
                        ? 'تحديث تشغيلي من لوحة الإدارة'
                        : 'Operational admin status update')
                    : reasonCtrl.text.trim();
                final prevErr = admin.lastError;
                admin.moderateParcelStatus(parcel.id, targetStatus, reason);
                if (!admin.canSwitchRoleLocally) {
                  await Future<void>.delayed(const Duration(milliseconds: 220));
                }
                if (!ctx.mounted) return;
                final err = admin.lastError;
                if (err != null && err != prevErr) {
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    SnackBar(
                      content: Text(err),
                      backgroundColor: AppColors.coral,
                    ),
                  );
                  return;
                }
                Navigator.of(ctx).pop();
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  SnackBar(
                    content: Text(
                      isAr
                          ? 'تم تحديث حالة الطرد وإرسال إشعار'
                          : 'Parcel status updated & notification sent',
                    ),
                    backgroundColor: AppColors.teal,
                  ),
                );
              },
              child: Text(isAr ? 'تأكيد' : 'Confirm'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        reasonCtrl.dispose();
      });
    });
  }

  Widget _buildBoardAdsView(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
    AdminThemeTokens t,
  ) {
    final q = _searchQuery.toLowerCase();
    final filtered = admin.boardAds.where((ad) {
      if (q.isEmpty) return true;
      return ad.id.toLowerCase().contains(q) ||
          ad.authorName.toLowerCase().contains(q) ||
          ad.route.toLowerCase().contains(q) ||
          ad.typeTitle(isAr).toLowerCase().contains(q);
    }).toList();
    return AdminAdaptiveDataView<BoardAdModel>(
      items: filtered,
      minTableWidth: 940,
      columns: [
        DataColumn(label: Text(isAr ? 'الخدمة' : 'Service')),
        DataColumn(label: Text(isAr ? 'الناشر' : 'Author')),
        DataColumn(label: Text(isAr ? 'المسار' : 'Route')),
        DataColumn(label: Text(isAr ? 'الأتعاب' : 'Fee')),
        DataColumn(label: Text(isAr ? 'الحالة' : 'Status')),
        DataColumn(label: Text(isAr ? 'رقابة' : 'Moderate')),
      ],
      buildRow: (ad) => DataRow(
        cells: [
          DataCell(
            Text(
              ad.typeTitle(isAr),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
          DataCell(Text(ad.authorName)),
          DataCell(Text(ad.route)),
          DataCell(
            Text(
              '${ad.priceOrBudget} ${isAr ? "ر.س" : "SAR"}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          DataCell(
            MashwarBadge(
              type: _boardStatusBadgeType(ad.status),
              customLabel: _localizeBoardStatus(ad.status, isAr),
            ),
          ),
          DataCell(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: t.textPrimary,
                    side: BorderSide(color: t.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () {
                    final next = ad.status == BoardAdStatus.active
                        ? BoardAdStatus.expired
                        : BoardAdStatus.active;
                    admin.moderateBoardAd(
                      ad.id,
                      next,
                      isAr ? 'إجراء إداري من اللوحة' : 'Admin board action',
                    );
                    _showSnack(
                      context,
                      next == BoardAdStatus.active
                          ? (isAr ? 'تم تفعيل الإعلان' : 'Board ad activated')
                          : (isAr ? 'تم إيقاف الإعلان' : 'Board ad paused'),
                    );
                  },
                  child: Text(
                    ad.status == BoardAdStatus.active
                        ? (isAr ? 'إيقاف' : 'Pause')
                        : (isAr ? 'تفعيل' : 'Activate'),
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
                if (ad.status != BoardAdStatus.cancelled) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: isAr ? 'إلغاء الإعلان' : 'Cancel Board Ad',
                    icon: const Icon(
                      Icons.cancel_outlined,
                      size: 18,
                      color: AppColors.warning,
                    ),
                    onPressed: () => _confirmAndRunModeration(
                      context: context,
                      isAr: isAr,
                      title: isAr
                          ? 'تأكيد إلغاء إعلان اللوحة'
                          : 'Confirm Cancel Board Ad',
                      subtitle: isAr
                          ? 'سيتم إلغاء إعلان "${ad.authorName}" (${ad.route}) وإشعار الناشر.'
                          : 'Cancels "${ad.authorName}" board ad (${ad.route}) and notifies author.',
                      confirmLabel: isAr ? 'إلغاء الإعلان' : 'Cancel Ad',
                      confirmColor: AppColors.warning,
                      action: (reason) =>
                          admin.cancelBoardAd(ad.id, reason: reason),
                      successMessage: isAr
                          ? 'تم إلغاء الإعلان بنجاح'
                          : 'Board ad cancelled',
                    ),
                  ),
                ],
                IconButton(
                  tooltip: isAr ? 'حذف الإعلان' : 'Delete Board Ad',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: AppColors.coral,
                  ),
                  onPressed: () => _confirmAndRunModeration(
                    context: context,
                    isAr: isAr,
                    title: isAr
                        ? 'تأكيد حذف إعلان اللوحة'
                        : 'Confirm Delete Board Ad',
                    subtitle: isAr
                        ? 'سيتم حذف الإعلان (${ad.route}) نهائياً من قاعدة البيانات.'
                        : 'Permanently deletes board ad (${ad.route}) from Firestore.',
                    confirmLabel: isAr ? 'حذف الإعلان' : 'Delete Ad',
                    confirmColor: AppColors.coral,
                    action: (reason) =>
                        admin.deleteBoardAd(ad.id, reason: reason),
                    successMessage: isAr
                        ? 'تم حذف الإعلان نهائياً'
                        : 'Board ad deleted',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      buildMobileCard: (ctx, ad) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _mobileOrderCard(
            t: t,
            id: ad.typeTitle(isAr),
            title: ad.route,
            subtitle:
                '${ad.authorName} · ${ad.priceOrBudget} ${isAr ? "ر.س" : "SAR"}',
            status: _localizeBoardStatus(ad.status, isAr),
            actionLabel: ad.status == BoardAdStatus.active
                ? (isAr ? 'إيقاف' : 'Pause')
                : (isAr ? 'تفعيل' : 'Activate'),
            onAction: () {
              final next = ad.status == BoardAdStatus.active
                  ? BoardAdStatus.expired
                  : BoardAdStatus.active;
              admin.moderateBoardAd(
                ad.id,
                next,
                isAr ? 'إجراء إداري من اللوحة' : 'Admin board action',
              );
              _showSnack(
                context,
                next == BoardAdStatus.active
                    ? (isAr ? 'تم تفعيل الإعلان' : 'Board ad activated')
                    : (isAr ? 'تم إيقاف الإعلان' : 'Board ad paused'),
              );
            },
            secondaryDangerLabel: isAr ? 'حذف' : 'Delete',
            onSecondaryDanger: () => _confirmAndRunModeration(
              context: context,
              isAr: isAr,
              title:
                  isAr ? 'تأكيد حذف إعلان اللوحة' : 'Confirm Delete Board Ad',
              subtitle: isAr
                  ? 'سيتم حذف الإعلان (${ad.route}) نهائياً من قاعدة البيانات.'
                  : 'Permanently deletes board ad (${ad.route}) from Firestore.',
              confirmLabel: isAr ? 'حذف الإعلان' : 'Delete Ad',
              confirmColor: AppColors.coral,
              action: (reason) => admin.deleteBoardAd(ad.id, reason: reason),
              successMessage:
                  isAr ? 'تم حذف الإعلان نهائياً' : 'Board ad deleted',
            ),
          ),
          if (ad.status != BoardAdStatus.cancelled)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.warning),
                icon: const Icon(Icons.cancel_outlined, size: 15),
                label: Text(
                  isAr ? 'إلغاء الإعلان' : 'Cancel Ad',
                  style: const TextStyle(fontSize: 11.5),
                ),
                onPressed: () => _confirmAndRunModeration(
                  context: context,
                  isAr: isAr,
                  title: isAr
                      ? 'تأكيد إلغاء إعلان اللوحة'
                      : 'Confirm Cancel Board Ad',
                  subtitle: isAr
                      ? 'سيتم إلغاء إعلان "${ad.authorName}" (${ad.route}) وإشعار الناشر.'
                      : 'Cancels "${ad.authorName}" board ad (${ad.route}) and notifies author.',
                  confirmLabel: isAr ? 'إلغاء الإعلان' : 'Cancel Ad',
                  confirmColor: AppColors.warning,
                  action: (reason) =>
                      admin.cancelBoardAd(ad.id, reason: reason),
                  successMessage:
                      isAr ? 'تم إلغاء الإعلان بنجاح' : 'Board ad cancelled',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildB2BView(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
    AdminThemeTokens t,
  ) {
    final q = _searchQuery.toLowerCase();
    final filtered = admin.b2bAccounts.where((b) {
      if (q.isEmpty) return true;
      return b.id.toLowerCase().contains(q) ||
          b.companyAr.toLowerCase().contains(q) ||
          b.companyEn.toLowerCase().contains(q) ||
          b.sectorAr.toLowerCase().contains(q) ||
          b.sectorEn.toLowerCase().contains(q);
    }).toList();
    return AdminAdaptiveDataView<AdminB2BAccountItem>(
      items: filtered,
      minTableWidth: 840,
      columns: [
        DataColumn(label: Text(isAr ? 'الشركة' : 'Company')),
        DataColumn(label: Text(isAr ? 'القطاع' : 'Sector')),
        DataColumn(label: Text(isAr ? 'الممر الأساسي' : 'Primary Corridor')),
        DataColumn(label: Text(isAr ? 'عمليات/شهر' : 'Monthly Runs')),
        DataColumn(label: Text(isAr ? 'الحد الائتماني' : 'Credit Cap')),
        DataColumn(label: Text(isAr ? 'التحكم' : 'Status')),
      ],
      buildRow: (b) => DataRow(
        cells: [
          DataCell(
            Text(
              isAr ? b.companyAr : b.companyEn,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          DataCell(
            Text(
              isAr ? b.sectorAr : b.sectorEn,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          DataCell(
            Text(
              isAr ? b.municipalityAr : b.municipalityEn,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          DataCell(Text('${b.monthlyRuns}')),
          DataCell(
            Text(
              '${b.creditLimitQar} ${isAr ? "ر.س" : "SAR"}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          DataCell(
            Switch(
              value: b.status == 'active',
              activeThumbColor: t.accentTeal,
              onChanged: (v) {
                admin.toggleB2BAccountStatus(b.id);
                _showSnack(
                  context,
                  isAr
                      ? '${b.companyAr}: ${v ? "تم التفعيل" : "تم التعليق"}'
                      : '${b.companyEn}: ${v ? "Activated" : "Suspended"}',
                );
              },
            ),
          ),
        ],
      ),
      buildMobileCard: (ctx, b) => _mobileOrderCard(
        t: t,
        id: b.id,
        title: isAr ? b.companyAr : b.companyEn,
        subtitle:
            '${isAr ? b.sectorAr : b.sectorEn} · ${b.creditLimitQar} ${isAr ? "ر.س" : "SAR"}',
        status: _localizeOrderStatus(b.status, isAr),
        actionLabel: b.status == 'active'
            ? (isAr ? 'تعليق' : 'Suspend')
            : (isAr ? 'تفعيل' : 'Activate'),
        onAction: () {
          final willActivate = b.status != 'active';
          admin.toggleB2BAccountStatus(b.id);
          _showSnack(
            context,
            isAr
                ? '${b.companyAr}: ${willActivate ? "تم التفعيل" : "تم التعليق"}'
                : '${b.companyEn}: ${willActivate ? "Activated" : "Suspended"}',
          );
        },
      ),
    );
  }

  Widget _mobileOrderCard({
    required AdminThemeTokens t,
    required String id,
    required String title,
    required String subtitle,
    required String status,
    String? actionLabel,
    VoidCallback? onAction,
    String? secondaryDangerLabel,
    VoidCallback? onSecondaryDanger,
  }) {
    return Container(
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
                  id,
                  style: TextStyle(
                    color: t.accentPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              Text(
                status,
                style: TextStyle(
                  color: t.accentTeal,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              color: t.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(color: t.textSecondary, fontSize: 11),
          ),
          if ((actionLabel != null && onAction != null) ||
              (secondaryDangerLabel != null && onSecondaryDanger != null)) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.end,
              children: [
                if (secondaryDangerLabel != null && onSecondaryDanger != null)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.coral,
                      side: const BorderSide(color: AppColors.coral),
                    ),
                    onPressed: onSecondaryDanger,
                    child: Text(
                      secondaryDangerLabel,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                if (actionLabel != null && onAction != null)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.textPrimary,
                      side: BorderSide(color: t.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: onAction,
                    child: Text(
                      actionLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _dropdownFilter({
    required String label,
    required String value,
    required List<(String key, String ar, String en)> items,
    required bool isAr,
    required AdminThemeTokens t,
    required ValueChanged<String> onChanged,
  }) {
    final safeValue = items.any((item) => item.$1 == value)
        ? value
        : items.first.$1;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: safeValue,
          dropdownColor: t.surface,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: t.textPrimary,
          ),
          items: items
              .map(
                (item) => DropdownMenuItem(
                  value: item.$1,
                  child: Text('$label: ${isAr ? item.$2 : item.$3}'),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }

  Widget _segment(String title, int index, AdminThemeTokens t) {
    final isSel = _selectedSubTab == index;
    return GestureDetector(
      onTap: () => setState(() {
        _selectedSubTab = index;
        _selectedStatus = 'all';
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSel
              ? (t.isDark
                  ? AdminThemeTokens.warmGold
                  : AdminThemeTokens.deepNavy)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
            color: isSel
                ? (t.isDark ? AdminThemeTokens.deepNavy : Colors.white)
                : t.textPrimary,
          ),
        ),
      ),
    );
  }
}
