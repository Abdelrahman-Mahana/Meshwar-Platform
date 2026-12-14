import 'package:flutter/material.dart';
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

    final q = _searchQuery.toLowerCase();
    final filteredDisputes = admin.disputes.where((d) {
      bool statusOk = true;
      if (_selectedStatus == 'sos') {
        statusOk = d.isSosPriority;
      } else if (_selectedStatus == 'open') {
        statusOk = d.status == 'مفتوح' || d.status.toLowerCase() == 'open';
      } else if (_selectedStatus == 'under_review') {
        statusOk = d.status == 'قيد المراجعة' ||
            d.status.toLowerCase() == 'underreview' ||
            d.status.toLowerCase() == 'under_review';
      } else if (_selectedStatus == 'resolved') {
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
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 300),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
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
                      hintStyle: TextStyle(color: t.textSecondary, fontSize: 12),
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
                          final isSelected = _selectedStatus == s.$1;
                          return ChoiceChip(
                            label: Text(isAr ? s.$2 : s.$3),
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
                                setState(() => _selectedStatus = s.$1),
                          );
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AdminSectionCard(
            padding: const EdgeInsets.all(14),
            child: AdminAdaptiveDataView<AdminDisputeItem>(
              items: filteredDisputes,
              minTableWidth: 880,
              columns: [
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
                final bType = d.status == 'مفتوح'
                    ? BadgeType.rejected
                    : (d.status == 'قيد المراجعة'
                        ? BadgeType.pending
                        : BadgeType.verified);
                return DataRow(
                  cells: [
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
                final bType = d.status == 'مفتوح'
                    ? BadgeType.rejected
                    : (d.status == 'قيد المراجعة'
                        ? BadgeType.pending
                        : BadgeType.verified);
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: d.isSosPriority ? AppColors.coral : t.border,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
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
            content: SizedBox(
              width: 420,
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
