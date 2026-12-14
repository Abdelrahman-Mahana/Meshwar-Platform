import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'widgets/admin_ui_kit.dart';

class AdminDriverVerificationsScreen extends StatefulWidget {
  const AdminDriverVerificationsScreen({super.key});

  @override
  State<AdminDriverVerificationsScreen> createState() =>
      _AdminDriverVerificationsScreenState();
}

class _AdminDriverVerificationsScreenState
    extends State<AdminDriverVerificationsScreen> {
  String _selectedTab = 'pending'; // 'all', 'pending', 'rejected', 'approved'
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  final Set<String> _selectedIds = <String>{};
  bool _bulkRunning = false;

  Color _selectedRowBg(AdminThemeTokens t) =>
      t.isDark ? const Color(0xFF1B3048) : const Color(0xFFF1F5F9);

  Color _selectedBorderColor(AdminThemeTokens t) =>
      t.isDark ? const Color(0xFF334E6E) : const Color(0xFFCBD5E1);

  String _csvEscape(String value) {
    final clean = value.replaceAll('\r', ' ').replaceAll('\n', ' ').trim();
    if (clean.contains(',') || clean.contains('"')) {
      return '"${clean.replaceAll('"', '""')}"';
    }
    return clean;
  }

  Future<void> _confirmBulkApprove({
    required BuildContext context,
    required AdminProvider admin,
    required bool isAr,
    required List<AdminDriverVerificationRequest> selected,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final dt = AdminThemeTokens.of(ctx);
        return AlertDialog(
          backgroundColor: dt.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            isAr
                ? 'تأكيد قبول ${selected.length} سائق'
                : 'Confirm Approve ${selected.length} Drivers',
            style: TextStyle(
              color: dt.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              isAr
                  ? 'سيتم اعتماد طلبات توثيق السائقين المحددين وإرسال إشعار لكل سائق.'
                  : 'Selected driver verification requests will be approved and each driver notified.',
              style: TextStyle(color: dt.textSecondary, fontSize: 12.5),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AdminThemeTokens.saudiEmerald,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(isAr ? 'اعتماد المحدد' : 'Approve Selected'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    setState(() => _bulkRunning = true);
    for (final req in selected) {
      admin.acceptDriver(req.id);
    }
    if (!admin.canSwitchRoleLocally) {
      await Future<void>.delayed(const Duration(milliseconds: 220));
    }
    if (!mounted) return;
    setState(() {
      _bulkRunning = false;
      _selectedIds.clear();
    });
    ScaffoldMessenger.maybeOf(this.context)?.showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم قبول ${selected.length} طلب توثيق بنجاح'
              : 'Approved ${selected.length} driver verification requests',
        ),
        backgroundColor: AppColors.teal,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmBulkReject({
    required BuildContext context,
    required AdminProvider admin,
    required bool isAr,
    required List<AdminDriverVerificationRequest> selected,
  }) async {
    const reasons = <(String ar, String en)>[
      ('صورة غير واضحة', 'Blurry Document'),
      ('مستند منتهي', 'Expired Document'),
      ('بيانات غير مطابقة', 'Mismatched Info'),
      ('أخرى', 'Other'),
    ];
    String chosenReason = reasons.first.$1;
    final noteCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final dt = AdminThemeTokens.of(ctx);
          return AlertDialog(
            backgroundColor: dt.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(
              isAr
                  ? 'تأكيد رفض ${selected.length} طلب توثيق'
                  : 'Confirm Reject ${selected.length} Requests',
              style: TextStyle(
                color: dt.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isAr
                          ? 'اختر سبب الرفض الجماعي الذي سيصل للسائقين:'
                          : 'Choose the bulk rejection reason sent to drivers:',
                      style: TextStyle(color: dt.textSecondary, fontSize: 12.5),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: reasons.map((r) {
                        final sel = chosenReason == r.$1;
                        return ChoiceChip(
                          label: Text(isAr ? r.$1 : r.$2),
                          selected: sel,
                          selectedColor: AppColors.coral,
                          backgroundColor:
                              dt.isDark ? dt.surfaceAlt : Colors.white,
                          checkmarkColor: Colors.white,
                          labelStyle: TextStyle(
                            color: sel ? Colors.white : dt.textPrimary,
                            fontWeight:
                                sel ? FontWeight.w800 : FontWeight.w600,
                            fontSize: 12,
                          ),
                          onSelected: (_) =>
                              setDialogState(() => chosenReason = r.$1),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: noteCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'ملاحظة إضافية للسائقين (اختياري)'
                            : 'Additional note to drivers (optional)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(isAr ? 'إلغاء' : 'Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.coral,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(isAr ? 'تأكيد الرفض' : 'Confirm Reject'),
              ),
            ],
          );
        },
      ),
    );

    final note = noteCtrl.text.trim();
    WidgetsBinding.instance.addPostFrameCallback((_) => noteCtrl.dispose());

    if (confirmed != true || !context.mounted) return;
    setState(() => _bulkRunning = true);
    for (final req in selected) {
      admin.rejectDriver(req.id, chosenReason, note);
    }
    if (!admin.canSwitchRoleLocally) {
      await Future<void>.delayed(const Duration(milliseconds: 220));
    }
    if (!mounted) return;
    setState(() {
      _bulkRunning = false;
      _selectedIds.clear();
    });
    ScaffoldMessenger.maybeOf(this.context)?.showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم رفض ${selected.length} طلب توثيق وإبلاغ السائقين'
              : 'Rejected ${selected.length} driver verification requests',
        ),
        backgroundColor: AppColors.navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showReviewDialog(
    BuildContext context,
    AdminDriverVerificationRequest req,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DriverReviewModal(req: req),
    );
  }

  String _localizeReqStatus(String status, bool isAr) {
    if (isAr) return status;
    switch (status.trim()) {
      case 'قيد المراجعة':
        return 'Pending';
      case 'مرفوضة':
        return 'Rejected';
      case 'مقبولة':
        return 'Approved';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);

    final pendingCount =
        admin.driverRequests.where((r) => r.status == 'قيد المراجعة').length;
    final rejectedCount =
        admin.driverRequests.where((r) => r.status == 'مرفوضة').length;
    final approvedCount =
        admin.driverRequests.where((r) => r.status == 'مقبولة').length;
    final effectiveTab =
        (_selectedTab == 'pending' && pendingCount == 0) ? 'all' : _selectedTab;

    final q = _searchQuery.toLowerCase();
    final filteredList = admin.driverRequests.where((r) {
      final matchesTab = effectiveTab == 'all' ||
          (effectiveTab == 'pending' && r.status == 'قيد المراجعة') ||
          (effectiveTab == 'rejected' && r.status == 'مرفوضة') ||
          (effectiveTab == 'approved' && r.status == 'مقبولة');
      if (!matchesTab) return false;
      if (q.isEmpty) return true;
      return r.driverName.toLowerCase().contains(q) ||
          r.qidMasked.toLowerCase().contains(q) ||
          r.governorate.toLowerCase().contains(q) ||
          r.carModel.toLowerCase().contains(q) ||
          r.carPlate.toLowerCase().contains(q);
    }).toList();

    final selectedRequests = admin.driverRequests
        .where((r) => _selectedIds.contains(r.id))
        .toList();
    final selectedCount = selectedRequests.length;
    final visibleIds = filteredList.map((r) => r.id).toList();
    final selectedVisible = visibleIds.where(_selectedIds.contains).length;
    final bool? headerCheckValue = visibleIds.isEmpty
        ? false
        : (selectedVisible == 0
            ? false
            : (selectedVisible == visibleIds.length ? true : null));
    final selectedBg = _selectedRowBg(t);

    return AdminPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: selectedCount > 0
                  ? Container(
                      key: const ValueKey<String>('driver_selection_toolbar'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: selectedBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _selectedBorderColor(t)),
                      ),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: t.isDark
                                      ? AdminThemeTokens.warmGold
                                      : AdminThemeTokens.deepNavy,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.check_box_rounded,
                                      size: 14,
                                      color: t.isDark
                                          ? AdminThemeTokens.deepNavy
                                          : Colors.white,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      isAr
                                          ? 'تم تحديد $selectedCount عنصر'
                                          : '$selectedCount selected',
                                      style: TextStyle(
                                        color: t.isDark
                                            ? AdminThemeTokens.deepNavy
                                            : Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: t.textSecondary,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                ),
                                onPressed: _bulkRunning
                                    ? null
                                    : () =>
                                        setState(() => _selectedIds.clear()),
                                icon: const Icon(Icons.close_rounded, size: 15),
                                label: Text(
                                  isAr ? 'إلغاء التحديد' : 'Clear Selection',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor:
                                      AdminThemeTokens.saudiEmerald,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: _bulkRunning
                                    ? null
                                    : () => _confirmBulkApprove(
                                          context: context,
                                          admin: admin,
                                          isAr: isAr,
                                          selected: selectedRequests,
                                        ),
                                icon: const Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 15,
                                ),
                                label: Text(
                                  isAr ? 'اعتماد المحدد' : 'Approve Selected',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.coral,
                                  side:
                                      const BorderSide(color: AppColors.coral),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: _bulkRunning
                                    ? null
                                    : () => _confirmBulkReject(
                                          context: context,
                                          admin: admin,
                                          isAr: isAr,
                                          selected: selectedRequests,
                                        ),
                                icon: const Icon(
                                  Icons.cancel_outlined,
                                  size: 15,
                                ),
                                label: Text(
                                  isAr ? 'رفض المحدد' : 'Reject Selected',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: t.textPrimary,
                                  side: BorderSide(color: t.border),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: () {
                                  final buf = StringBuffer(
                                    'ID,Driver,NationalID,Region,Vehicle,Plate,Status\n',
                                  );
                                  for (final r in selectedRequests) {
                                    buf.writeln([
                                      _csvEscape(r.id),
                                      _csvEscape(r.driverName),
                                      _csvEscape(r.qidMasked),
                                      _csvEscape(r.governorate),
                                      _csvEscape(r.carModel),
                                      _csvEscape(r.carPlate),
                                      _csvEscape(
                                          _localizeReqStatus(r.status, isAr)),
                                    ].join(','));
                                  }
                                  Clipboard.setData(
                                    ClipboardData(text: buf.toString()),
                                  );
                                  ScaffoldMessenger.maybeOf(context)
                                      ?.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        isAr
                                            ? 'تم نسخ ملخص $selectedCount سائق بصيغة CSV'
                                            : 'Copied CSV summary for $selectedCount drivers',
                                      ),
                                      backgroundColor: AppColors.teal,
                                      behavior: SnackBarBehavior.floating,
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                },
                                icon:
                                    const Icon(Icons.copy_all_rounded, size: 15),
                                label: Text(
                                  isAr ? 'نسخ الملخص' : 'Copy Summary',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                  : Wrap(
                      key: const ValueKey<String>('driver_normal_toolbar'),
                      spacing: 12,
                      runSpacing: 10,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 300),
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
                                  ? 'ابحث بالاسم، الهوية، المنطقة، أو المركبة...'
                                  : 'Search driver, ID, region, or vehicle...',
                              hintStyle: TextStyle(
                                  color: t.textSecondary, fontSize: 12),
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
                          children: [
                            _buildFilterTab(
                              label: isAr
                                  ? 'الكل (${admin.driverRequests.length})'
                                  : 'All (${admin.driverRequests.length})',
                              isSelected: effectiveTab == 'all',
                              t: t,
                              onTap: () =>
                                  setState(() => _selectedTab = 'all'),
                            ),
                            _buildFilterTab(
                              label: pendingCount > 0
                                  ? (isAr
                                      ? 'قيد المراجعة ($pendingCount)'
                                      : 'Under Review ($pendingCount)')
                                  : (isAr ? 'قيد المراجعة' : 'Under Review'),
                              isSelected: effectiveTab == 'pending' &&
                                  pendingCount > 0,
                              isDisabled: pendingCount == 0,
                              disabledTooltip: isAr
                                  ? 'لا توجد طلبات توثيق قيد المراجعة حالياً'
                                  : 'No driver verifications currently under review',
                              t: t,
                              onTap: pendingCount == 0
                                  ? null
                                  : () =>
                                      setState(() => _selectedTab = 'pending'),
                            ),
                            _buildFilterTab(
                              label: isAr
                                  ? 'مرفوضة ($rejectedCount)'
                                  : 'Rejected ($rejectedCount)',
                              isSelected: effectiveTab == 'rejected',
                              t: t,
                              onTap: () =>
                                  setState(() => _selectedTab = 'rejected'),
                            ),
                            _buildFilterTab(
                              label: isAr
                                  ? 'مقبولة ($approvedCount)'
                                  : 'Approved ($approvedCount)',
                              isSelected: effectiveTab == 'approved',
                              t: t,
                              onTap: () =>
                                  setState(() => _selectedTab = 'approved'),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
          AdminSectionCard(
            padding: const EdgeInsets.all(14),
            child: filteredList.isEmpty
                ? _buildEmptyState(isAr, t)
                : AdminAdaptiveDataView<AdminDriverVerificationRequest>(
                    items: filteredList,
                    minTableWidth: 910,
                    columns: [
                      DataColumn(
                        label: Checkbox(
                          tristate: true,
                          value: headerCheckValue,
                          onChanged: visibleIds.isEmpty
                              ? null
                              : (_) {
                                  setState(() {
                                    if (selectedVisible == visibleIds.length) {
                                      _selectedIds.removeAll(visibleIds);
                                    } else {
                                      _selectedIds.addAll(visibleIds);
                                    }
                                  });
                                },
                        ),
                      ),
                      DataColumn(label: Text(isAr ? 'السائق' : 'Driver')),
                      DataColumn(
                        label: Text(
                          isAr ? 'الهوية / الإقامة' : 'Saudi ID / Iqama',
                        ),
                      ),
                      DataColumn(label: Text(isAr ? 'المنطقة' : 'Region')),
                      DataColumn(label: Text(isAr ? 'المركبة' : 'Vehicle')),
                      DataColumn(label: Text(isAr ? 'المدة' : 'Wait')),
                      DataColumn(label: Text(isAr ? 'الحالة' : 'Status')),
                      DataColumn(label: Text(isAr ? 'الإجراء' : 'Action')),
                    ],
                    buildRow: (req) {
                      final isSelected = _selectedIds.contains(req.id);
                      final bType = req.status == 'مقبولة'
                          ? BadgeType.verified
                          : (req.status == 'مرفوضة'
                              ? BadgeType.rejected
                              : BadgeType.pending);
                      return DataRow(
                        color: isSelected
                            ? WidgetStateProperty.all(selectedBg)
                            : null,
                        cells: [
                          DataCell(
                            Checkbox(
                              value: isSelected,
                              onChanged: (checked) {
                                setState(() {
                                  if (checked == true) {
                                    _selectedIds.add(req.id);
                                  } else {
                                    _selectedIds.remove(req.id);
                                  }
                                });
                              },
                            ),
                          ),
                          DataCell(
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 15,
                                  backgroundColor: AppColors.gold,
                                  child: Text(
                                    req.driverName.isNotEmpty
                                        ? req.driverName[0]
                                        : (isAr ? 'س' : 'D'),
                                    style: const TextStyle(
                                      color: AppColors.navy,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    req.driverName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DataCell(
                            Text(
                              req.qidMasked,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                              ),
                            ),
                          ),
                          DataCell(Text(req.governorate)),
                          DataCell(
                            Text(
                              req.carModel,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          DataCell(
                            Text(
                              req.durationText,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          DataCell(
                            MashwarBadge(
                              type: bType,
                              customLabel: _localizeReqStatus(req.status, isAr),
                            ),
                          ),
                          DataCell(
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.navy,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: () => _showReviewDialog(context, req),
                              child: Text(
                                isAr ? 'مراجعة' : 'Review',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                    buildMobileCard: (ctx, req) {
                      final isSelected = _selectedIds.contains(req.id);
                      final bType = req.status == 'مقبولة'
                          ? BadgeType.verified
                          : (req.status == 'مرفوضة'
                              ? BadgeType.rejected
                              : BadgeType.pending);
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSelected ? selectedBg : t.surfaceAlt,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color:
                                isSelected ? _selectedBorderColor(t) : t.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Checkbox(
                                  visualDensity: VisualDensity.compact,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  value: isSelected,
                                  onChanged: (checked) {
                                    setState(() {
                                      if (checked == true) {
                                        _selectedIds.add(req.id);
                                      } else {
                                        _selectedIds.remove(req.id);
                                      }
                                    });
                                  },
                                ),
                                const SizedBox(width: 4),
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: AppColors.gold,
                                  child: Text(
                                    req.driverName.isNotEmpty
                                        ? req.driverName[0]
                                        : (isAr ? 'س' : 'D'),
                                    style: const TextStyle(
                                      color: AppColors.navy,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        req.driverName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: t.textPrimary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        '${req.governorate} · ${isAr ? 'الهوية' : 'ID'} ${req.qidMasked}',
                                        style: TextStyle(
                                          color: t.textSecondary,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                MashwarBadge(
                                  type: bType,
                                  customLabel: _localizeReqStatus(req.status, isAr),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${req.carModel} · ${req.carPlate}',
                              style: TextStyle(
                                color: t.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.navy,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => _showReviewDialog(context, req),
                                child: Text(
                                  isAr ? 'فحص المستندات' : 'Inspect KYC',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTab({
    required String label,
    required bool isSelected,
    required AdminThemeTokens t,
    required VoidCallback? onTap,
    bool isDisabled = false,
    String? disabledTooltip,
  }) {
    final activeBg =
        t.isDark ? AdminThemeTokens.warmGold : AdminThemeTokens.deepNavy;
    final activeFg = t.isDark ? AdminThemeTokens.deepNavy : Colors.white;
    final pill = GestureDetector(
      onTap: isDisabled ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isDisabled
              ? (t.isDark ? const Color(0xFF132438) : const Color(0xFFF1F5F9))
              : (isSelected ? activeBg : t.surface),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDisabled
                ? t.border.withValues(alpha: 0.55)
                : (isSelected ? activeBg : t.border),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isDisabled
                ? t.textSecondary.withValues(alpha: 0.55)
                : (isSelected ? activeFg : t.textPrimary),
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            fontSize: 12.5,
          ),
        ),
      ),
    );
    if (isDisabled && disabledTooltip != null) {
      return Tooltip(message: disabledTooltip, child: pill);
    }
    return pill;
  }

  Widget _buildEmptyState(bool isAr, AdminThemeTokens t) {
    return Container(
      padding: const EdgeInsets.all(40),
      alignment: Alignment.center,
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: const BoxDecoration(
              color: AppColors.tealSurface,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_rounded, color: AppColors.teal, size: 32),
          ),
          const SizedBox(height: 14),
          Text(
            isAr ? 'لا توجد طلبات بانتظار المراجعة' : 'No Pending Requests',
            style: TextStyle(
              color: t.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isAr
                ? 'تمت مراجعة جميع الطلبات وهي جاهزة.'
                : 'All driver requests have been processed.',
            style: TextStyle(color: t.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _DriverReviewModal extends StatefulWidget {
  final AdminDriverVerificationRequest req;
  const _DriverReviewModal({required this.req});

  @override
  State<_DriverReviewModal> createState() => _DriverReviewModalState();
}

class _DriverReviewModalState extends State<_DriverReviewModal> {
  static const List<(String ar, String en)> _rejectReasons = [
    ('صورة غير واضحة', 'Blurry Document'),
    ('مستند منتهي', 'Expired Document'),
    ('بيانات غير مطابقة', 'Mismatched Info'),
    ('أخرى', 'Other'),
  ];

  bool _isRejecting = false;
  bool _submitting = false;
  String _rejectReason = 'صورة غير واضحة';
  String? _submitError;
  final TextEditingController _rejectMsgController = TextEditingController();

  @override
  void dispose() {
    _rejectMsgController.dispose();
    super.dispose();
  }

  Future<void> _handleDecision({
    required AdminProvider admin,
    required bool approve,
    required bool isAr,
  }) async {
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    final prevErr = admin.lastError;
    if (approve) {
      admin.acceptDriver(widget.req.id);
    } else {
      admin.rejectDriver(
        widget.req.id,
        _rejectReason,
        _rejectMsgController.text.trim(),
      );
    }

    if (!admin.canSwitchRoleLocally) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    if (!mounted) return;

    final err = admin.lastError;
    if (err != null && err != prevErr) {
      setState(() {
        _submitting = false;
        _submitError = err;
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: AppColors.coral,
        ),
      );
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          approve
              ? (isAr
                  ? 'تم قبول توثيق السائق وإرسال إشعار'
                  : 'Driver verification approved & notified')
              : (isAr
                  ? 'تم رفض طلب التوثيق وإبلاغ السائق بالسبب'
                  : 'Driver verification rejected & notified'),
        ),
        backgroundColor: approve ? AppColors.teal : AppColors.navy,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);
    final r = widget.req;

    final uploadedCount = [
      r.idFrontImage,
      r.idBackImage,
      r.selfieImage,
      r.licenseFrontImage,
      r.licenseBackImage,
      r.carFrontImage,
    ].where((url) => url != null && url.trim().isNotEmpty).length;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 760),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(AppDimens.radiusCard),
          border: Border.all(color: t.border),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 20),
          ],
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimens.space20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (r.status == 'مقبولة')
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.tealSurface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.teal),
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
                          isAr
                              ? 'تم قبول السائق. وصله إشعار'
                              : 'Driver approved. Notification sent.',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.teal,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isAr ? 'مراجعة: ${r.driverName}' : 'Review: ${r.driverName}',
                      style: AppTypography.title(color: t.textPrimary)
                          .copyWith(fontSize: 18),
                    ),
                  ),
                  IconButton(
                    tooltip: isAr ? 'إغلاق' : 'Close',
                    icon: Icon(Icons.close_rounded, color: t.textPrimary),
                    onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      isAr
                          ? 'المستندات المرفوعة (اضغط على الصورة للتكبير)'
                          : 'Uploaded KYC Documents (Tap thumbnail to zoom)',
                      style: AppTypography.label(color: t.textPrimary)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    isAr ? '$uploadedCount / 6 مرفوعة' : '$uploadedCount / 6 uploaded',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: uploadedCount > 0 ? t.accentTeal : AppColors.coral,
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
                    imageUrl: r.idFrontImage,
                    fallbackIcon: Icons.badge_outlined,
                    isAr: isAr,
                    width: 158,
                    height: 120,
                    showCopyButton: true,
                    subtitle: '${r.driverName} · ${isAr ? 'الهوية' : 'ID'} ${r.qidMasked}',
                  ),
                  AdminDocumentThumbnailCard(
                    label: isAr ? 'الهوية - خلف' : 'Saudi ID / Iqama Back',
                    imageUrl: r.idBackImage,
                    fallbackIcon: Icons.qr_code_scanner_outlined,
                    isAr: isAr,
                    width: 158,
                    height: 120,
                    showCopyButton: true,
                    subtitle: '${r.driverName} · ${isAr ? 'الهوية' : 'ID'} ${r.qidMasked}',
                  ),
                  AdminDocumentThumbnailCard(
                    label: isAr ? 'سيلفي التحقق' : 'Live Selfie',
                    imageUrl: r.selfieImage,
                    fallbackIcon: Icons.face_rounded,
                    isAr: isAr,
                    width: 158,
                    height: 120,
                    showCopyButton: true,
                    subtitle: r.driverName,
                  ),
                  AdminDocumentThumbnailCard(
                    label: isAr ? 'رخصة القيادة - أمام' : 'Driving License Front',
                    imageUrl: r.licenseFrontImage,
                    fallbackIcon: Icons.card_membership_outlined,
                    isAr: isAr,
                    width: 158,
                    height: 120,
                    showCopyButton: true,
                    subtitle: '${r.driverName} · ${r.licenseExpiryDate}',
                  ),
                  AdminDocumentThumbnailCard(
                    label: isAr ? 'رخصة القيادة - خلف' : 'Driving License Back',
                    imageUrl: r.licenseBackImage,
                    fallbackIcon: Icons.credit_card_rounded,
                    isAr: isAr,
                    width: 158,
                    height: 120,
                    showCopyButton: true,
                    subtitle: '${r.driverName} · ${r.licenseExpiryDate}',
                  ),
                  AdminDocumentThumbnailCard(
                    label: isAr ? 'صورة المركبة' : 'Vehicle Photo',
                    imageUrl: r.carFrontImage,
                    fallbackIcon: Icons.directions_car_filled_outlined,
                    isAr: isAr,
                    width: 158,
                    height: 120,
                    showCopyButton: true,
                    subtitle: '${r.carModel} · ${r.carPlate}',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: t.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: t.border),
                ),
                child: Column(
                  children: [
                    _detail(t, isAr ? 'الاسم' : 'Driver Name', r.driverName),
                    const Divider(height: 14),
                    _detail(t, isAr ? 'الهوية الوطنية / الإقامة (10 أرقام)' : 'Saudi National ID / Iqama (10-digit)', r.qidMasked),
                    const Divider(height: 14),
                    _detail(t, isAr ? 'المنطقة' : 'Region', r.governorate),
                    const Divider(height: 14),
                    _detail(t, isAr ? 'السيارة' : 'Vehicle', r.carModel),
                    const Divider(height: 14),
                    _detail(t, isAr ? 'اللوحة' : 'Plate', r.carPlate),
                    const Divider(height: 14),
                    _detail(
                      t,
                      isAr ? 'انتهاء الرخصة' : 'Expiry',
                      r.licenseExpiryDate,
                    ),
                  ],
                ),
              ),
              if (_submitError != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.coral.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.coral),
                  ),
                  child: Text(
                    _submitError!,
                    style: const TextStyle(
                      color: AppColors.coral,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (_isRejecting) ...[
                Text(
                  isAr ? 'سبب الرفض' : 'Rejection Reason',
                  style: AppTypography.label(color: t.textPrimary)
                      .copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: _rejectReasons.map((reason) {
                    final isSel = _rejectReason == reason.$1;
                    return ChoiceChip(
                      label: Text(isAr ? reason.$1 : reason.$2),
                      selected: isSel,
                      selectedColor: AppColors.coral,
                      backgroundColor: t.isDark ? t.surfaceAlt : Colors.white,
                      checkmarkColor: Colors.white,
                      side: BorderSide(
                        color: isSel ? AppColors.coral : t.border,
                      ),
                      labelStyle: TextStyle(
                        color: isSel ? Colors.white : t.textPrimary,
                        fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                        fontSize: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      onSelected: (_) => setState(() => _rejectReason = reason.$1),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _rejectMsgController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isAr ? 'رسالة للسائق' : 'Message to driver',
                    hintText: isAr
                        ? 'مثال: صورة الرخصة غير واضحة، يرجى إعادة التصوير'
                        : 'e.g. License photo is blurry, please re-upload',
                    filled: true,
                    fillColor: t.surfaceAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _submitting
                          ? null
                          : () => setState(() => _isRejecting = false),
                      child: Text(isAr ? 'رجوع' : 'Back'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.coral,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _submitting
                          ? null
                          : () => _handleDecision(
                                admin: admin,
                                approve: false,
                                isAr: isAr,
                              ),
                      child: Text(isAr ? 'تأكيد الرفض' : 'Confirm Rejection'),
                    ),
                  ],
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(
                      child: MashwarButton(
                        text: isAr ? 'قبول' : 'Approve',
                        onPressed: _submitting
                            ? null
                            : () => _handleDecision(
                                  admin: admin,
                                  approve: true,
                                  isAr: isAr,
                                ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: MashwarButton(
                        text: isAr ? 'رفض' : 'Reject',
                        variant: MashwarButtonVariant.danger,
                        onPressed: _submitting
                            ? null
                            : () => setState(() => _isRejecting = true),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _detail(AdminThemeTokens t, String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: t.textSecondary, fontSize: 13)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: t.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
