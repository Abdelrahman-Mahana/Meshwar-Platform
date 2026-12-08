import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'widgets/admin_ui_kit.dart';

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

Future<void> _showDirectNotificationDialog(
  BuildContext context,
  AdminUserItem user,
  bool isAr,
) async {
  final admin = context.read<AdminProvider>();
  final titleArCtrl = TextEditingController();
  final titleEnCtrl = TextEditingController();
  final bodyArCtrl = TextEditingController();
  final bodyEnCtrl = TextEditingController();
  bool sending = false;
  String? errorMsg;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final t = AdminThemeTokens.of(ctx);
        return AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isAr
                ? 'إرسال إشعار مباشر · ${user.fullName}'
                : 'Send Direct Notification · ${user.fullName}',
            style: TextStyle(
              color: t.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: titleArCtrl,
                    decoration: InputDecoration(
                      labelText: isAr ? 'عنوان الإشعار (عربي)' : 'Title (Arabic)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleEnCtrl,
                    decoration: InputDecoration(
                      labelText:
                          isAr ? 'عنوان الإشعار (إنجليزي)' : 'Title (English)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: bodyArCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: isAr ? 'نص الإشعار (عربي)' : 'Message (Arabic)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: bodyEnCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText:
                          isAr ? 'نص الإشعار (إنجليزي)' : 'Message (English)',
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
                foregroundColor: Colors.white,
              ),
              icon: sending
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 16),
              label: Text(isAr ? 'إرسال الإشعار' : 'Send Notification'),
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
                              ? 'يرجى كتابة عنوان ونص الإشعار (بالعربية أو الإنجليزية على الأقل).'
                              : 'Please enter at least one title and message body.';
                        });
                        return;
                      }
                      setDialogState(() {
                        sending = true;
                        errorMsg = null;
                      });
                      final ok = await admin.sendDirectUserNotification(
                        userId: user.id,
                        titleAr: tAr.isNotEmpty ? tAr : tEn,
                        titleEn: tEn.isNotEmpty ? tEn : tAr,
                        bodyAr: bAr.isNotEmpty ? bAr : bEn,
                        bodyEn: bEn.isNotEmpty ? bEn : bAr,
                      );
                      if (!ctx.mounted) return;
                      if (ok) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr
                                  ? 'تم إرسال الإشعار المباشر إلى ${user.fullName}'
                                  : 'Direct notification sent to ${user.fullName}',
                            ),
                            backgroundColor: AppColors.teal,
                          ),
                        );
                      } else {
                        setDialogState(() {
                          sending = false;
                          errorMsg = admin.lastError ??
                              (isAr
                                  ? 'تعذّر إرسال الإشعار المباشر.'
                                  : 'Failed to send direct notification.');
                        });
                      }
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

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedRoleFilter = 'all';
  String _selectedStatusFilter = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showUserDetail(BuildContext context, AdminUserItem user) {
    showDialog(
      context: context,
      builder: (_) => _UserDetailModal(user: user),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);

    final filteredUsers = admin.users.where((u) {
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        if (!u.fullName.toLowerCase().contains(q) &&
            !u.rawPhone.contains(q) &&
            !u.maskedPhone.contains(q)) {
          return false;
        }
      }
      if (_selectedRoleFilter == 'driver' &&
          !u.role.contains('سائق') &&
          !u.role.toLowerCase().contains('driver')) {
        return false;
      }
      if (_selectedRoleFilter == 'passenger' &&
          !u.role.contains('راكب') &&
          !u.role.toLowerCase().contains('passenger')) {
        return false;
      }
      if (_selectedStatusFilter == 'active' &&
          u.status != 'نشط' &&
          u.status.toLowerCase() != 'active') {
        return false;
      }
      if (_selectedStatusFilter == 'suspended' &&
          u.status != 'موقوف' &&
          u.status.toLowerCase() != 'suspended') {
        return false;
      }
      if (_selectedStatusFilter == 'banned' &&
          u.status != 'محظور' &&
          u.status.toLowerCase() != 'banned') {
        return false;
      }
      return true;
    }).toList();

    const roleFilters = [
      ('all', 'الكل', 'All'),
      ('driver', 'سائق', 'Driver'),
      ('passenger', 'راكب', 'Passenger'),
    ];
    const statusFilters = [
      ('all', 'الكل', 'All'),
      ('active', 'نشط', 'Active'),
      ('suspended', 'موقوف', 'Suspended'),
      ('banned', 'محظور', 'Banned'),
    ];

    return AdminPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _searchController,
                  style: TextStyle(color: t.textPrimary),
                  onChanged: (val) => setState(() => _searchQuery = val.trim()),
                  decoration: InputDecoration(
                    hintText: isAr
                        ? 'بحث بالاسم أو رقم الجوال...'
                        : 'Search by name or mobile number...',
                    hintStyle: TextStyle(color: t.textSecondary, fontSize: 13),
                    prefixIcon: Icon(Icons.search_rounded, color: t.accentPrimary),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            tooltip: isAr ? 'مسح البحث' : 'Clear search',
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () => setState(() {
                              _searchController.clear();
                              _searchQuery = '';
                            }),
                          )
                        : null,
                    filled: true,
                    fillColor: t.surfaceAlt,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: t.border),
                    ),
                    enabledBorder: OutlineInputBorder(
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
                    Text(
                      isAr ? 'تصفية:' : 'Filters:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: t.textPrimary,
                      ),
                    ),
                    for (final r in roleFilters)
                      ChoiceChip(
                        label: Text(isAr ? r.$2 : r.$3),
                        selected: _selectedRoleFilter == r.$1,
                        onSelected: (_) =>
                            setState(() => _selectedRoleFilter = r.$1),
                      ),
                    const SizedBox(width: 4),
                    for (final s in statusFilters)
                      ChoiceChip(
                        label: Text(isAr ? s.$2 : s.$3),
                        selected: _selectedStatusFilter == s.$1,
                        onSelected: (_) =>
                            setState(() => _selectedStatusFilter = s.$1),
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
                AdminAdaptiveDataView<AdminUserItem>(
                  items: filteredUsers,
                  minTableWidth: 920,
                  columns: [
                    DataColumn(label: Text(isAr ? 'الاسم والهوية الوطنية / الإقامة' : 'User & Saudi ID / Iqama')),
                    DataColumn(label: Text(isAr ? 'الجوال' : 'Phone')),
                    DataColumn(label: Text(isAr ? 'الدور' : 'Role')),
                    DataColumn(label: Text(isAr ? 'المحفظة' : 'Wallet')),
                    DataColumn(label: Text(isAr ? 'الحالة' : 'Status')),
                    DataColumn(label: Text(isAr ? 'الإجراء' : 'Action')),
                  ],
                  buildRow: (user) {
                    final bType = user.status == 'نشط'
                        ? BadgeType.verified
                        : (user.status == 'موقوف'
                            ? BadgeType.pending
                            : BadgeType.rejected);
                    final isVerified = _isUserVerified(user);
                    return DataRow(
                      cells: [
                        DataCell(
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 15,
                                backgroundColor: user.role.contains('سائق')
                                    ? AppColors.gold
                                    : t.surfaceMuted,
                                child: Text(
                                  user.fullName.isNotEmpty
                                      ? user.fullName[0]
                                      : (isAr ? 'ع' : 'U'),
                                  style: TextStyle(
                                    color: user.role.contains('سائق')
                                        ? AppColors.navy
                                        : t.textPrimary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.fullName,
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    _localizeQidStatus(user.qidStatus, isAr),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: isVerified
                                          ? t.accentTeal
                                          : t.textSecondary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        DataCell(
                          Text(
                            user.maskedPhone,
                            style: const TextStyle(letterSpacing: 1.0),
                          ),
                        ),
                        DataCell(
                          Text(
                            _localizeUserRole(user.role, isAr),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            '${user.walletBalanceQar.toStringAsFixed(0)} ${isAr ? "ر.س" : "SAR"}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        DataCell(
                          MashwarBadge(
                            type: bType,
                            customLabel: _localizeUserStatus(user.status, isAr),
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: isAr
                                    ? 'إرسال إشعار مباشر'
                                    : 'Send Direct Notification',
                                icon: Icon(
                                  Icons.notifications_active_outlined,
                                  size: 18,
                                  color: t.accentPrimary,
                                ),
                                onPressed: () => _showDirectNotificationDialog(
                                  context,
                                  user,
                                  isAr,
                                ),
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(
                                  Icons.manage_accounts_outlined,
                                  size: 15,
                                ),
                                label: Text(
                                  isAr ? 'عرض وتعديل' : 'Manage',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                onPressed: () => _showUserDetail(context, user),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                  buildMobileCard: (ctx, user) {
                    final bType = user.status == 'نشط'
                        ? BadgeType.verified
                        : (user.status == 'موقوف'
                            ? BadgeType.pending
                            : BadgeType.rejected);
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
                                  user.fullName,
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              MashwarBadge(
                                type: bType,
                                customLabel: _localizeUserStatus(user.status, isAr),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_localizeUserRole(user.role, isAr)} · ${_localizeQidStatus(user.qidStatus, isAr)} · ${user.maskedPhone} · ${user.walletBalanceQar.toStringAsFixed(0)} ${isAr ? "ر.س" : "SAR"}',
                            style: TextStyle(color: t.textSecondary, fontSize: 12),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.end,
                            children: [
                              OutlinedButton.icon(
                                icon: const Icon(
                                  Icons.notifications_active_outlined,
                                  size: 15,
                                ),
                                onPressed: () => _showDirectNotificationDialog(
                                  context,
                                  user,
                                  isAr,
                                ),
                                label: Text(
                                  isAr ? 'إشعار مباشر' : 'Notify',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                              ),
                              OutlinedButton(
                                onPressed: () => _showUserDetail(context, user),
                                child: Text(
                                  isAr ? 'إدارة الحساب والمحفظة' : 'Manage & Wallet',
                                  style: const TextStyle(fontSize: 12),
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
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: t.surfaceAlt,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: t.border),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.security_rounded, color: t.accentTeal, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isAr
                              ? 'الأرقام مخفية جزئياً لحماية الخصوصية بموجب نظام حماية البيانات الشخصية السعودي (PDPL).'
                              : 'Phone numbers partially masked under Saudi Personal Data Protection Law (PDPL).',
                          style: TextStyle(color: t.textSecondary, fontSize: 11),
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

class _UserDetailModal extends StatefulWidget {
  final AdminUserItem user;
  const _UserDetailModal({required this.user});

  @override
  State<_UserDetailModal> createState() => _UserDetailModalState();
}

class _UserDetailModalState extends State<_UserDetailModal> {
  String? _pendingModerationMode; // 'suspend' | 'ban'
  bool _busyVerification = false;
  final TextEditingController _moderationReasonController = TextEditingController();
  final TextEditingController _walletDeltaController = TextEditingController();
  final TextEditingController _walletReasonController = TextEditingController();
  String? _moderationError;

  @override
  void dispose() {
    _moderationReasonController.dispose();
    _walletDeltaController.dispose();
    _walletReasonController.dispose();
    super.dispose();
  }

  Future<void> _confirmVerifyOrRevoke({
    required BuildContext context,
    required AdminProvider admin,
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
                        ? 'سيتم اعتماد هوية "${widget.user.fullName}" وتفعيل شارة التوثيق الرسمية في التطبيق مباشرةً.'
                        : 'This marks "${widget.user.fullName}" as Saudi ID / Iqama verified across the platform.')
                    : (isAr
                        ? 'سيتم إلغاء شارة التوثيق لحساب "${widget.user.fullName}" وإشعار المستخدم مباشرةً.'
                        : 'This revokes Saudi ID / Iqama verification for "${widget.user.fullName}" and notifies them immediately.'),
                style: TextStyle(color: t.textSecondary, fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: verify
                      ? (isAr ? 'ملاحظة التدقيق (اختياري)' : 'Audit note (optional)')
                      : (isAr ? 'سبب إلغاء التوثيق' : 'Reason for revoking verification'),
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
            widget.user.id,
            reason: noteText.isEmpty ? null : noteText,
          )
        : await admin.revokeUserVerification(
            widget.user.id,
            reason: noteText.isEmpty ? null : noteText,
          );
    if (!mounted) return;
    setState(() => _busyVerification = false);

    final messenger = ScaffoldMessenger.maybeOf(this.context);
    if (ok) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            verify
                ? (isAr
                    ? 'تم توثيق الحساب بنجاح وإرسال إشعار للمستخدم'
                    : 'Account verified & user notified')
                : (isAr
                    ? 'تم إلغاء توثيق الحساب وإشعار المستخدم'
                    : 'Verification revoked & user notified'),
          ),
          backgroundColor: AppColors.teal,
        ),
      );
    } else {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            admin.lastError ??
                (isAr
                    ? 'تعذّر تحديث حالة التوثيق في قاعدة البيانات'
                    : 'Failed to update verification status in Firestore'),
          ),
          backgroundColor: AppColors.coral,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);
    final isVerified = _isUserVerified(widget.user);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 620),
        padding: const EdgeInsets.all(AppDimens.space20),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(AppDimens.radiusCard),
          border: Border.all(color: t.border),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 20),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.gold,
                    child: Text(
                      widget.user.fullName.isNotEmpty
                          ? widget.user.fullName[0]
                          : (isAr ? 'ع' : 'U'),
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.user.fullName,
                          style: AppTypography.title(color: t.textPrimary)
                              .copyWith(fontSize: 16),
                        ),
                        Text(
                          '${_localizeUserRole(widget.user.role, isAr)} · ${_localizeQidStatus(widget.user.qidStatus, isAr)}',
                          style: AppTypography.label(color: t.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  MashwarBadge(
                    type: widget.user.status == 'نشط'
                        ? BadgeType.verified
                        : (widget.user.status == 'موقوف'
                            ? BadgeType.pending
                            : BadgeType.rejected),
                    customLabel: _localizeUserStatus(widget.user.status, isAr),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: isAr ? 'إغلاق' : 'Close',
                    icon: Icon(Icons.close_rounded, color: t.textPrimary),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 22),
              _row(t, isAr ? 'رقم الجوال' : 'Phone', widget.user.maskedPhone),
              _row(
                t,
                isAr ? 'رصيد المحفظة' : 'Wallet',
                '${widget.user.walletBalanceQar.toStringAsFixed(0)} ${isAr ? "ر.س" : "SAR"}',
              ),
              _row(t, isAr ? 'الرحلات' : 'Trips', '${widget.user.rideCount}'),
              _row(t, isAr ? 'البلاغات' : 'Strikes', '${widget.user.strikesCount}'),
              if (widget.user.currentStrikeReason != null &&
                  widget.user.currentStrikeReason!.trim().isNotEmpty)
                _row(
                  t,
                  isAr ? 'سبب الإجراء / الملاحظة' : 'Status Reason',
                  widget.user.currentStrikeReason!,
                ),

              const SizedBox(height: 14),
              // Inline Saudi National ID / Iqama Document Preview + Verification Action
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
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
                              ? 'مستندات الهوية الوطنية / الإقامة (10 أرقام) والتحقق'
                              : 'Saudi National ID / Iqama (10-digit) & Verification',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                            color: t.textPrimary,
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
                                      context: context,
                                      admin: admin,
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
                                      context: context,
                                      admin: admin,
                                      verify: false,
                                      isAr: isAr,
                                    ),
                            icon: const Icon(Icons.remove_moderator_outlined, size: 15),
                            label: Text(
                              isAr ? 'إلغاء التوثيق' : 'Revoke Verification',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        AdminDocumentThumbnailCard(
                          label: isAr ? 'الهوية - أمام' : 'Saudi ID / Iqama Front',
                          imageUrl: widget.user.idFrontImage,
                          fallbackIcon: Icons.badge_outlined,
                          isAr: isAr,
                          width: 155,
                          height: 112,
                          subtitle: widget.user.fullName,
                        ),
                        AdminDocumentThumbnailCard(
                          label: isAr ? 'الهوية - خلف' : 'Saudi ID / Iqama Back',
                          imageUrl: widget.user.idBackImage,
                          fallbackIcon: Icons.qr_code_scanner_outlined,
                          isAr: isAr,
                          width: 155,
                          height: 112,
                          subtitle: widget.user.fullName,
                        ),
                        AdminDocumentThumbnailCard(
                          label: isAr ? 'سيلفي التحقق' : 'Live Selfie',
                          imageUrl: widget.user.selfieImage,
                          fallbackIcon: Icons.face_rounded,
                          isAr: isAr,
                          width: 155,
                          height: 112,
                          subtitle: widget.user.fullName,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),
              // Wallet Reconciliation Widget
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: t.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr
                          ? 'تسوية / شحن رصيد المحفظة (موجب للإيداع، سالب للخصم)'
                          : 'Wallet Reconciliation (+ credit / - deduction, Audit Logged)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        SizedBox(
                          width: 108,
                          child: TextField(
                            controller: _walletDeltaController,
                            keyboardType: const TextInputType.numberWithOptions(
                              signed: true,
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: isAr ? 'المبلغ ر.س' : 'SAR (+/-)',
                              hintText: '-25 / 50',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _walletReasonController,
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: isAr ? 'السبب' : 'Reason',
                              hintText: isAr
                                  ? 'مثال: تسوية أو خصم إداري'
                                  : 'e.g. Settlement adjustment',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.teal,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () async {
                            final delta =
                                double.tryParse(_walletDeltaController.text.trim()) ?? 0;
                            if (delta == 0) {
                              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isAr
                                        ? 'يرجى إدخال مبلغ صحيح غير صفري'
                                        : 'Enter a valid non-zero amount',
                                  ),
                                  backgroundColor: AppColors.coral,
                                ),
                              );
                              return;
                            }
                            final reason =
                                _walletReasonController.text.trim().isNotEmpty
                                    ? _walletReasonController.text.trim()
                                    : (isAr ? 'تسوية إدارية' : 'Admin adjustment');
                            final prevErr = admin.lastError;
                            admin.adjustUserWalletBalance(widget.user.id, delta, reason);
                            if (!admin.canSwitchRoleLocally) {
                              await Future<void>.delayed(
                                const Duration(milliseconds: 220),
                              );
                            }
                            if (!context.mounted) return;
                            final err = admin.lastError;
                            if (err != null && err != prevErr) {
                              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                                SnackBar(
                                  content: Text(err),
                                  backgroundColor: AppColors.coral,
                                ),
                              );
                            } else {
                              _walletDeltaController.clear();
                              _walletReasonController.clear();
                              setState(() {});
                              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isAr
                                        ? 'تم تحديث رصيد المحفظة وتسجيل القيد'
                                        : 'Wallet balance updated & logged',
                                  ),
                                  backgroundColor: AppColors.teal,
                                ),
                              );
                            }
                          },
                          child: Text(
                            isAr ? 'تطبيق' : 'Apply',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),
              // Direct Notification Button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.notifications_active_outlined, size: 17),
                  label: Text(
                    isAr ? 'إرسال إشعار مباشر' : 'Send Direct Notification',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                  onPressed: () =>
                      _showDirectNotificationDialog(context, widget.user, isAr),
                ),
              ),

              const SizedBox(height: 14),
              // Account Status Controls: Separate Suspend vs Permanent Ban vs Reactivate
              if (_pendingModerationMode != null) ...[
                TextField(
                  controller: _moderationReasonController,
                  maxLines: 2,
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
                            : 'Mandatory Permanent Ban Reason'),
                    errorText: _moderationError,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => setState(() {
                        _pendingModerationMode = null;
                        _moderationError = null;
                      }),
                      child: Text(isAr ? 'رجوع' : 'Cancel'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _pendingModerationMode == 'suspend'
                            ? AppColors.warning
                            : AppColors.coral,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () async {
                        final reason = _moderationReasonController.text.trim();
                        if (reason.isEmpty) {
                          setState(() {
                            _moderationError = isAr
                                ? 'يرجى إدخال السبب قبل التأكيد'
                                : 'Please enter a mandatory reason';
                          });
                          return;
                        }
                        final mode = _pendingModerationMode;
                        final prevErr = admin.lastError;
                        if (mode == 'suspend') {
                          admin.suspendUser(widget.user.id, reason);
                        } else {
                          admin.banUser(widget.user.id, reason);
                        }
                        if (!admin.canSwitchRoleLocally) {
                          await Future<void>.delayed(
                            const Duration(milliseconds: 220),
                          );
                        }
                        if (!context.mounted) return;
                        final err = admin.lastError;
                        if (err != null && err != prevErr) {
                          setState(() => _moderationError = err);
                          return;
                        }
                        Navigator.of(context).pop();
                      },
                      child: Text(
                        _pendingModerationMode == 'suspend'
                            ? (isAr ? 'تأكيد الإيقاف المؤقت' : 'Confirm Suspend')
                            : (isAr ? 'تأكيد الحظر النهائي' : 'Confirm Permanent Ban'),
                      ),
                    ),
                  ],
                ),
              ] else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (widget.user.status == 'موقوف' ||
                        widget.user.status == 'محظور')
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.teal,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.restart_alt_rounded, size: 16),
                        onPressed: () async {
                          final prevErr = admin.lastError;
                          admin.unbanUser(widget.user.id);
                          if (!admin.canSwitchRoleLocally) {
                            await Future<void>.delayed(
                              const Duration(milliseconds: 220),
                            );
                          }
                          if (!context.mounted) return;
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
                          Navigator.of(context).pop();
                        },
                        label: Text(isAr ? 'تفعيل الحساب' : 'Reactivate Account'),
                      ),
                    if (widget.user.status == 'نشط')
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.warning,
                          side: const BorderSide(color: AppColors.warning),
                        ),
                        icon: const Icon(Icons.pause_circle_outline_rounded, size: 16),
                        onPressed: () =>
                            setState(() => _pendingModerationMode = 'suspend'),
                        label: Text(isAr ? 'إيقاف مؤقت' : 'Suspend'),
                      ),
                    if (widget.user.status != 'محظور')
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.coral,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.block_rounded, size: 16),
                        onPressed: () =>
                            setState(() => _pendingModerationMode = 'ban'),
                        label: Text(isAr ? 'حظر نهائي' : 'Permanent Ban'),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(AdminThemeTokens t, String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: TextStyle(color: t.textSecondary, fontSize: 13)),
          Flexible(
            child: Text(
              v,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: t.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
