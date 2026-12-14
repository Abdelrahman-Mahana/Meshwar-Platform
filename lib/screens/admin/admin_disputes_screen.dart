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

class AdminDisputesScreen extends StatefulWidget {
  const AdminDisputesScreen({super.key});

  @override
  State<AdminDisputesScreen> createState() => _AdminDisputesScreenState();
}

class _AdminDisputesScreenState extends State<AdminDisputesScreen> {
  String _selectedStatus = 'all';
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

  Future<void> _confirmBulkAssign({
    required BuildContext context,
    required AdminProvider admin,
    required bool isAr,
    required List<AdminDisputeItem> selected,
  }) async {
    final activeStaff = admin.staff.where((s) => s.isActive).toList();
    final customCtrl = TextEditingController(
      text: activeStaff.isEmpty ? (admin.staffName ?? '') : '',
    );
    String selectedStaff = activeStaff.isNotEmpty ? activeStaff.first.name : '';

    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final dt = AdminThemeTokens.of(ctx);
          return AlertDialog(
            backgroundColor: dt.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            title: Text(
              isAr
                  ? 'تعيين ${selected.length} بلاغ لموظف مختص'
                  : 'Assign ${selected.length} Disputes to Staff',
              style: TextStyle(
                color: dt.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (activeStaff.isNotEmpty)
                      RadioGroup<String>(
                        groupValue: selectedStaff,
                        onChanged: (v) {
                          if (v != null) {
                            setDialogState(() => selectedStaff = v);
                          }
                        },
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final member in activeStaff)
                              RadioListTile<String>(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                value: member.name,
                                title: Text(
                                  member.name,
                                  style: TextStyle(
                                    color: dt.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                subtitle: Text(
                                  '${isAr ? member.roleTitleAr : member.roleTitleEn} · ${member.email}',
                                  style: TextStyle(
                                    color: dt.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      )
                    else
                      TextField(
                        controller: customCtrl,
                        decoration: InputDecoration(
                          labelText:
                              isAr ? 'اسم الموظف المسؤول' : 'Assignee Name',
                          hintText:
                              isAr ? 'مشرف الدعم والتحكيم' : 'Support Lead',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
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
                  final resolved = activeStaff.isNotEmpty
                      ? selectedStaff.trim()
                      : (customCtrl.text.trim().isNotEmpty
                          ? customCtrl.text.trim()
                          : (isAr ? 'مدير الدعم' : 'Support Lead'));
                  Navigator.of(ctx).pop(resolved);
                },
                child: Text(isAr ? 'تأكيد التعيين' : 'Confirm Assign'),
              ),
            ],
          );
        },
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) => customCtrl.dispose());
    if (chosen == null || chosen.isEmpty || !context.mounted) return;

    setState(() => _bulkRunning = true);
    for (final d in selected) {
      admin.assignDispute(d.id, chosen);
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
              ? 'تم تعيين ${selected.length} بلاغ إلى: $chosen'
              : 'Assigned ${selected.length} disputes to: $chosen',
        ),
        backgroundColor: AppColors.teal,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmBulkResolve({
    required BuildContext context,
    required AdminProvider admin,
    required bool isAr,
    required List<AdminDisputeItem> selected,
  }) async {
    const decisions = <(String ar, String en)>[
      ('تحذير السائق', 'Warn Driver'),
      ('إيقاف مؤقت', 'Temporary Suspension'),
      ('رفض البلاغ', 'Dismiss Report'),
      ('حل وتعويض', 'Resolve & Compensate'),
    ];
    String chosenDecision = 'حل وتعويض';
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
                  ? 'تأكيد حسم ${selected.length} بلاغ'
                  : 'Confirm Resolve ${selected.length} Disputes',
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
                          ? 'اختر قرار التحكيم الجماعي لتطبيقه على البلاغات المحددة:'
                          : 'Choose the arbitration decision to apply to selected disputes:',
                      style: TextStyle(color: dt.textSecondary, fontSize: 12.5),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: decisions.map((d) {
                        final sel = chosenDecision == d.$1;
                        return ChoiceChip(
                          label: Text(isAr ? d.$1 : d.$2),
                          selected: sel,
                          selectedColor: dt.isDark
                              ? AdminThemeTokens.warmGold
                              : AdminThemeTokens.deepNavy,
                          backgroundColor:
                              dt.isDark ? dt.surfaceAlt : Colors.white,
                          checkmarkColor: dt.isDark
                              ? AdminThemeTokens.deepNavy
                              : AdminThemeTokens.warmGold,
                          labelStyle: TextStyle(
                            color: sel
                                ? (dt.isDark
                                    ? AdminThemeTokens.deepNavy
                                    : Colors.white)
                                : dt.textPrimary,
                            fontWeight:
                                sel ? FontWeight.w800 : FontWeight.w600,
                            fontSize: 12,
                          ),
                          onSelected: (_) =>
                              setDialogState(() => chosenDecision = d.$1),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: noteCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'ملاحظة القرار الجماعي'
                            : 'Bulk decision note',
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
                  backgroundColor: AdminThemeTokens.saudiEmerald,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(isAr ? 'حسم المحدد' : 'Resolve Selected'),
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
    for (final d in selected) {
      admin.resolveDispute(d.id, chosenDecision, note);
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
              ? 'تم حسم ${selected.length} بلاغ ونشر القرار بنجاح'
              : 'Resolved ${selected.length} disputes & published decisions',
        ),
        backgroundColor: AppColors.teal,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openDisputeDetails(BuildContext context, AdminDisputeItem dispute) {
    showDialog(
      context: context,
      builder: (_) => _DisputeDetailModal(dispute: dispute),
    );
  }

  String _localizeDisputeStatus(String raw, bool isAr) {
    if (isAr) return raw;
    switch (raw.trim()) {
      case 'مفتوح':
        return 'Open';
      case 'قيد المراجعة':
        return 'Under Review';
      case 'محلول':
        return 'Resolved';
      default:
        return raw;
    }
  }

  String _localizeDisputeType(String raw, bool isAr) {
    if (isAr) {
      if (raw.trim().toLowerCase() == 'worksite_supply') return 'توريد ميداني';
      return raw;
    }
    switch (raw.trim()) {
      case 'طرد':
        return 'Parcel';
      case 'رحلة':
        return 'Ride';
      case 'مستخدم':
        return 'User';
      case 'ضمان':
        return 'Escrow';
      case 'worksite_supply':
        return 'Worksite Supply';
      default:
        return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);

    final underReviewCount = admin.disputes
        .where(
          (d) =>
              d.status == 'قيد المراجعة' ||
              d.status.toLowerCase() == 'underreview' ||
              d.status.toLowerCase() == 'under_review',
        )
        .length;
    final effectiveStatus =
        (_selectedStatus == 'under_review' && underReviewCount == 0)
            ? 'all'
            : _selectedStatus;

    final q = _searchQuery.toLowerCase();
    final filteredDisputes = admin.disputes.where((d) {
      bool statusOk = true;
      if (effectiveStatus == 'sos') {
        statusOk = d.isSosPriority;
      } else if (effectiveStatus == 'open') {
        statusOk = d.status == 'مفتوح' || d.status.toLowerCase() == 'open';
      } else if (effectiveStatus == 'under_review') {
        statusOk = d.status == 'قيد المراجعة' ||
            d.status.toLowerCase() == 'underreview' ||
            d.status.toLowerCase() == 'under_review';
      } else if (effectiveStatus == 'resolved') {
        statusOk = d.status == 'محلول' || d.status.toLowerCase() == 'resolved';
      }
      if (!statusOk) return false;
      if (q.isEmpty) return true;
      return d.id.toLowerCase().contains(q) ||
          d.category.toLowerCase().contains(q) ||
          d.complainantName.toLowerCase().contains(q) ||
          d.againstName.toLowerCase().contains(q) ||
          d.parcelOrRideDetails.toLowerCase().contains(q) ||
          (d.linkedEscrowId ?? '').toLowerCase().contains(q);
    }).toList();

    final selectedDisputes =
        admin.disputes.where((d) => _selectedIds.contains(d.id)).toList();
    final selectedCount = selectedDisputes.length;
    final visibleIds = filteredDisputes.map((d) => d.id).toList();
    final selectedVisible = visibleIds.where(_selectedIds.contains).length;
    final bool? headerCheckValue = visibleIds.isEmpty
        ? false
        : (selectedVisible == 0
            ? false
            : (selectedVisible == visibleIds.length ? true : null));
    final selectedBg = _selectedRowBg(t);

    const statusFilters = [
      ('all', 'الكل', 'All'),
      ('sos', 'SOS 911', 'SOS 911'),
      ('open', 'مفتوح', 'Open'),
      ('under_review', 'قيد المراجعة', 'Under Review'),
      ('resolved', 'محلول', 'Resolved'),
    ];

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
                      key: const ValueKey<String>('disputes_selection_toolbar'),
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
                                    : () => _confirmBulkResolve(
                                          context: context,
                                          admin: admin,
                                          isAr: isAr,
                                          selected: selectedDisputes,
                                        ),
                                icon: const Icon(Icons.gavel_rounded, size: 15),
                                label: Text(
                                  isAr ? 'حسم المحدد' : 'Resolve Selected',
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
                                onPressed: _bulkRunning
                                    ? null
                                    : () => _confirmBulkAssign(
                                          context: context,
                                          admin: admin,
                                          isAr: isAr,
                                          selected: selectedDisputes,
                                        ),
                                icon: const Icon(
                                  Icons.person_pin_rounded,
                                  size: 15,
                                ),
                                label: Text(
                                  isAr ? 'تعيين المحدد' : 'Assign Selected',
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
                                    'ID,Category,Complainant,Against,Status,Assignee,Ref\n',
                                  );
                                  for (final d in selectedDisputes) {
                                    buf.writeln([
                                      _csvEscape(d.id),
                                      _csvEscape(d.category),
                                      _csvEscape(d.complainantName),
                                      _csvEscape(d.againstName),
                                      _csvEscape(
                                        _localizeDisputeStatus(d.status, isAr),
                                      ),
                                      _csvEscape(d.assignedTo ?? ''),
                                      _csvEscape(d.linkedEscrowId ?? ''),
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
                                            ? 'تم نسخ ملخص $selectedCount بلاغ بصيغة CSV'
                                            : 'Copied CSV summary for $selectedCount disputes',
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
                      key: const ValueKey<String>('disputes_normal_toolbar'),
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
                                  ? 'ابحث برقم البلاغ، الفئة، أو المبلّغ...'
                                  : 'Search dispute ID, category, or party...',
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
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            for (final s in statusFilters)
                              Builder(
                                builder: (_) {
                                  final isUnderReview = s.$1 == 'under_review';
                                  final isDisabled =
                                      isUnderReview && underReviewCount == 0;
                                  final isSelected =
                                      !isDisabled && effectiveStatus == s.$1;
                                  final baseLabel = isAr ? s.$2 : s.$3;
                                  final chipLabel = isUnderReview &&
                                          underReviewCount > 0
                                      ? '$baseLabel ($underReviewCount)'
                                      : baseLabel;
                                  final chip = ChoiceChip(
                                    label: Text(chipLabel),
                                    selected: isSelected,
                                    selectedColor: t.isDark
                                        ? AdminThemeTokens.warmGold
                                        : AdminThemeTokens.deepNavy,
                                    backgroundColor:
                                        t.isDark ? t.surfaceAlt : Colors.white,
                                    disabledColor: t.isDark
                                        ? const Color(0xFF132438)
                                        : const Color(0xFFF1F5F9),
                                    checkmarkColor: t.isDark
                                        ? AdminThemeTokens.deepNavy
                                        : AdminThemeTokens.warmGold,
                                    side: BorderSide(
                                      color: isDisabled
                                          ? t.border.withValues(alpha: 0.55)
                                          : (isSelected
                                              ? (t.isDark
                                                  ? AdminThemeTokens.warmGold
                                                  : AdminThemeTokens.deepNavy)
                                              : t.border),
                                    ),
                                    labelStyle: TextStyle(
                                      color: isDisabled
                                          ? t.textSecondary
                                              .withValues(alpha: 0.55)
                                          : (isSelected
                                              ? (t.isDark
                                                  ? AdminThemeTokens.deepNavy
                                                  : Colors.white)
                                              : t.textPrimary),
                                      fontWeight: isSelected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    onSelected: isDisabled
                                        ? null
                                        : (_) => setState(
                                              () => _selectedStatus = s.$1,
                                            ),
                                  );
                                  if (isDisabled) {
                                    return Tooltip(
                                      message: isAr
                                          ? 'لا توجد بلاغات قيد المراجعة حالياً'
                                          : 'No disputes currently under review',
                                      child: chip,
                                    );
                                  }
                                  return chip;
                                },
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
            child: AdminAdaptiveDataView<AdminDisputeItem>(
              items: filteredDisputes,
              minTableWidth: 930,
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
                DataColumn(label: Text(isAr ? 'الرقم' : 'ID')),
                DataColumn(
                  label: Text(
                    isAr ? 'الأولوية / التسوية' : 'Priority / Settlement',
                  ),
                ),
                DataColumn(label: Text(isAr ? 'الفئة' : 'Category')),
                DataColumn(label: Text(isAr ? 'المُبلِّغ' : 'Complainant')),
                DataColumn(label: Text(isAr ? 'الحالة' : 'Status')),
                DataColumn(label: Text(isAr ? 'المسؤول' : 'Assignee')),
                DataColumn(label: Text(isAr ? 'الإجراء' : 'Action')),
              ],
              buildRow: (d) {
                final isSelected = _selectedIds.contains(d.id);
                final bType = d.status == 'مفتوح'
                    ? BadgeType.rejected
                    : (d.status == 'قيد المراجعة'
                        ? BadgeType.pending
                        : BadgeType.verified);
                return DataRow(
                  color:
                      isSelected ? WidgetStateProperty.all(selectedBg) : null,
                  cells: [
                    DataCell(
                      Checkbox(
                        value: isSelected,
                        onChanged: (checked) {
                          setState(() {
                            if (checked == true) {
                              _selectedIds.add(d.id);
                            } else {
                              _selectedIds.remove(d.id);
                            }
                          });
                        },
                      ),
                    ),
                    DataCell(
                      Text(
                        d.id,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    DataCell(
                      Wrap(
                        spacing: 4,
                        children: [
                          if (d.isSosPriority)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.coral,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'SOS 911',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          if (d.linkedEscrowId != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.teal.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                d.linkedEscrowId!,
                                style: TextStyle(
                                  color: t.accentTeal,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          if (!d.isSosPriority && d.linkedEscrowId == null)
                            Text(_localizeDisputeType(d.type, isAr)),
                        ],
                      ),
                    ),
                    DataCell(
                      Text(
                        d.category,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    DataCell(Text(d.complainantName)),
                    DataCell(
                      MashwarBadge(
                        type: bType,
                        customLabel: _localizeDisputeStatus(d.status, isAr),
                      ),
                    ),
                    DataCell(Text(d.assignedTo ?? '—')),
                    DataCell(
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: d.status == 'مفتوح'
                              ? AppColors.navy
                              : t.surfaceMuted,
                          foregroundColor: d.status == 'مفتوح'
                              ? Colors.white
                              : t.textPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () => _openDisputeDetails(context, d),
                        child: Text(
                          d.status == 'مفتوح'
                              ? (isAr ? 'حسم' : 'Resolve')
                              : (isAr ? 'عرض' : 'View'),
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
              buildMobileCard: (ctx, d) {
                final isSelected = _selectedIds.contains(d.id);
                final bType = d.status == 'مفتوح'
                    ? BadgeType.rejected
                    : (d.status == 'قيد المراجعة'
                        ? BadgeType.pending
                        : BadgeType.verified);
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isSelected ? selectedBg : t.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: d.isSosPriority
                          ? AppColors.coral
                          : (isSelected ? _selectedBorderColor(t) : t.border),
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
                                  _selectedIds.add(d.id);
                                } else {
                                  _selectedIds.remove(d.id);
                                }
                              });
                            },
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${d.id} · ${d.category}',
                              style: TextStyle(
                                color: t.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          MashwarBadge(
                            type: bType,
                            customLabel: _localizeDisputeStatus(d.status, isAr),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${d.complainantName} -> ${d.againstName}',
                        style: TextStyle(color: t.textSecondary, fontSize: 12),
                      ),
                      if (d.linkedEscrowId != null)
                        Text(
                          isAr
                              ? 'مرجع التسوية: ${d.linkedEscrowId}'
                              : 'Settlement Ref: ${d.linkedEscrowId}',
                          style: TextStyle(
                            color: t.accentTeal,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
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
                          onPressed: () => _openDisputeDetails(context, d),
                          child: Text(
                            isAr ? 'فتح التحكيم' : 'Open Arbitration',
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
}

class _DisputeDetailModal extends StatefulWidget {
  final AdminDisputeItem dispute;
  const _DisputeDetailModal({required this.dispute});

  @override
  State<_DisputeDetailModal> createState() => _DisputeDetailModalState();
}

class _DisputeDetailModalState extends State<_DisputeDetailModal> {
  static const List<(String ar, String en)> _decisions = [
    ('تحذير السائق', 'Warn Driver'),
    ('إيقاف مؤقت', 'Temporary Suspension'),
    ('رفض البلاغ', 'Dismiss Report'),
    ('حل وتعويض', 'Resolve & Compensate'),
  ];

  String _selectedDecision = 'حل وتعويض';
  final TextEditingController _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _showAssignStaffDialog(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
  ) async {
    final activeStaff = admin.staff.where((s) => s.isActive).toList();
    final customCtrl = TextEditingController(
      text: activeStaff.isEmpty ? (admin.staffName ?? '') : '',
    );
    String selectedStaff = activeStaff.isNotEmpty
        ? (widget.dispute.assignedTo != null &&
                activeStaff.any((s) => s.name == widget.dispute.assignedTo)
            ? widget.dispute.assignedTo!
            : activeStaff.first.name)
        : '';

    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final t = AdminThemeTokens.of(ctx);
          return AlertDialog(
            backgroundColor: t.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            title: Text(
              isAr
                  ? 'تعيين البلاغ لموظف مختص'
                  : 'Assign Dispute to Staff Member',
              style: TextStyle(
                color: t.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (activeStaff.isNotEmpty) ...[
                      RadioGroup<String>(
                        groupValue: selectedStaff,
                        onChanged: (v) {
                          if (v != null) {
                            setDialogState(() => selectedStaff = v);
                          }
                        },
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final member in activeStaff)
                              RadioListTile<String>(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                value: member.name,
                                title: Text(
                                  member.name,
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                subtitle: Text(
                                  '${isAr ? member.roleTitleAr : member.roleTitleEn} · ${member.email}',
                                  style: TextStyle(
                                    color: t.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ] else
                      TextField(
                        controller: customCtrl,
                        decoration: InputDecoration(
                          labelText: isAr ? 'اسم الموظف المسؤول' : 'Assignee Name',
                          hintText: isAr ? 'مشرف الدعم والتحكيم' : 'Support Lead',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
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
                  final resolved = activeStaff.isNotEmpty
                      ? selectedStaff.trim()
                      : (customCtrl.text.trim().isNotEmpty
                          ? customCtrl.text.trim()
                          : (isAr ? 'مدير الدعم' : 'Support Lead'));
                  Navigator.of(ctx).pop(resolved);
                },
                child: Text(isAr ? 'تأكيد التعيين' : 'Assign'),
              ),
            ],
          );
        },
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) => customCtrl.dispose());

    if (chosen == null || chosen.isEmpty || !context.mounted) return;
    final prevErr = admin.lastError;
    admin.assignDispute(widget.dispute.id, chosen);
    if (!admin.canSwitchRoleLocally) {
      await Future<void>.delayed(const Duration(milliseconds: 220));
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
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          isAr ? 'تم تعيين البلاغ إلى: $chosen' : 'Dispute assigned to: $chosen',
        ),
        backgroundColor: AppColors.teal,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);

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
                  Expanded(
                    child: Text(
                      '${widget.dispute.id}: ${widget.dispute.category}',
                      style: AppTypography.title(color: t.textPrimary)
                          .copyWith(fontSize: 18),
                    ),
                  ),
                  IconButton(
                    tooltip: isAr ? 'إغلاق' : 'Close',
                    icon: Icon(Icons.close_rounded, color: t.textPrimary),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 18),
              _row(
                t,
                isAr ? 'المُبلِّغ' : 'Complainant',
                widget.dispute.complainantName,
              ),
              _row(
                t,
                isAr ? 'الطرف المشكو' : 'Against',
                widget.dispute.againstName,
              ),
              _row(
                t,
                isAr ? 'الموظف المعيّن' : 'Assigned Staff',
                widget.dispute.assignedTo ?? (isAr ? 'غير معيّن بعد' : 'Unassigned'),
              ),
              _row(
                t,
                isAr ? 'التفاصيل' : 'Details',
                widget.dispute.parcelOrRideDetails,
              ),
              if (widget.dispute.linkedEscrowId != null)
                _row(
                  t,
                  isAr ? 'المرجع المرتبط' : 'Linked Reference',
                  widget.dispute.linkedEscrowId!,
                ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.surfaceAlt,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: t.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: widget.dispute.timeline
                      .map(
                        (step) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            '• $step',
                            style: TextStyle(fontSize: 12, color: t.textPrimary),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _decisions.map((decision) {
                  final isSel = _selectedDecision == decision.$1;
                  return ChoiceChip(
                    label: Text(isAr ? decision.$1 : decision.$2),
                    selected: isSel,
                    selectedColor: t.isDark
                        ? AdminThemeTokens.warmGold
                        : AdminThemeTokens.deepNavy,
                    backgroundColor: t.isDark ? t.surfaceAlt : Colors.white,
                    checkmarkColor: t.isDark
                        ? AdminThemeTokens.deepNavy
                        : AdminThemeTokens.warmGold,
                    side: BorderSide(
                      color: isSel
                          ? (t.isDark
                              ? AdminThemeTokens.warmGold
                              : AdminThemeTokens.deepNavy)
                          : t.border,
                    ),
                    labelStyle: TextStyle(
                      color: isSel
                          ? (t.isDark
                              ? AdminThemeTokens.deepNavy
                              : Colors.white)
                          : t.textPrimary,
                      fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                      fontSize: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    onSelected: (_) =>
                        setState(() => _selectedDecision = decision.$1),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _noteController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: isAr ? 'ملاحظة القرار' : 'Decision Note',
                  hintText: isAr
                      ? 'اكتب تفاصيل القرار والمراجعة الموثّقة...'
                      : 'Enter documented arbitration notes...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: MashwarButton(
                      text: isAr ? 'حفظ القرار ونشره' : 'Save & Publish',
                      onPressed: () async {
                        final prevErr = admin.lastError;
                        admin.resolveDispute(
                          widget.dispute.id,
                          _selectedDecision,
                          _noteController.text.trim(),
                        );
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
                        final messenger = ScaffoldMessenger.maybeOf(context);
                        Navigator.of(context).pop();
                        messenger?.showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr
                                  ? 'تم حسم البلاغ ونشر القرار بنجاح'
                                  : 'Dispute resolved & decision published',
                            ),
                            backgroundColor: AppColors.teal,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.person_pin_rounded, size: 16),
                    onPressed: () =>
                        _showAssignStaffDialog(context, admin, isAr),
                    label: Text(isAr ? 'تعيين لموظف' : 'Assign'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(AdminThemeTokens t, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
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
      ),
    );
  }
}
