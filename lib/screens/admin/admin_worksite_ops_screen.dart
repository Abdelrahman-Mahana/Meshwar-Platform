import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../data/models/worksite_models.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'widgets/admin_ui_kit.dart';

final RegExp _saudiIdRegex = RegExp(r'^[12]\d{9}$');

class AdminWorksiteOpsScreen extends StatefulWidget {
  const AdminWorksiteOpsScreen({super.key});

  @override
  State<AdminWorksiteOpsScreen> createState() => _AdminWorksiteOpsScreenState();
}

class _AdminWorksiteOpsScreenState extends State<AdminWorksiteOpsScreen> {
  int _activeTab = 0; // 0: Providers KYC, 1: Worksite Requests & Payments, 2: Audit Trail

  final TextEditingController _providerSearchCtrl = TextEditingController();
  String _providerStatusFilter = 'all';
  final Set<String> _selectedProviderIds = <String>{};

  final TextEditingController _requestSearchCtrl = TextEditingController();
  String _requestFilter = 'all';
  final Set<String> _selectedRequestIds = <String>{};

  final TextEditingController _auditSearchCtrl = TextEditingController();
  bool _auditWorksiteOnly = false;
  bool _bulkRunning = false;

  @override
  void dispose() {
    _providerSearchCtrl.dispose();
    _requestSearchCtrl.dispose();
    _auditSearchCtrl.dispose();
    super.dispose();
  }

  void _copyValue(BuildContext context, String value, String message) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  BadgeType _providerBadgeType(ProviderApprovalStatus status) {
    switch (status) {
      case ProviderApprovalStatus.approved:
        return BadgeType.verified;
      case ProviderApprovalStatus.pending:
        return BadgeType.pending;
      case ProviderApprovalStatus.rejected:
        return BadgeType.rejected;
      case ProviderApprovalStatus.suspended:
        return BadgeType.suspended;
    }
  }

  Color _paymentStatusColor(PaymentSettlementStatus status) {
    switch (status) {
      case PaymentSettlementStatus.verifiedSettled:
        return AppColors.teal;
      case PaymentSettlementStatus.transferProofSubmitted:
        return AppColors.gold;
      case PaymentSettlementStatus.disputed:
        return AppColors.coral;
      case PaymentSettlementStatus.unpaid:
        return AppColors.textSecondary;
    }
  }

  Color _requestStatusColor(WorkRequestStatus status) {
    switch (status) {
      case WorkRequestStatus.completed:
        return AppColors.teal;
      case WorkRequestStatus.disputed:
      case WorkRequestStatus.cancelled:
        return AppColors.coral;
      case WorkRequestStatus.deliveredPendingConfirmation:
        return AppColors.gold;
      default:
        return AppColors.info;
    }
  }

  void _openProviderReviewModal(
    BuildContext context,
    AdminWorksiteProviderRecord record,
    bool isAr,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ProviderKycReviewDialog(record: record, isAr: isAr),
    );
  }

  void _openWorkRequestModal(
    BuildContext context,
    WorkRequest req,
    bool isAr,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _WorkRequestModerationDialog(request: req, isAr: isAr),
    );
  }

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

  Widget _buildSelectionToolbar({
    required AdminThemeTokens t,
    required bool isAr,
    required int selectedCount,
    required VoidCallback onClear,
    required List<Widget> actions,
  }) {
    return Container(
      key: const ValueKey<String>('selection_toolbar'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _selectedRowBg(t),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
                      color:
                          t.isDark ? AdminThemeTokens.deepNavy : Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isAr
                          ? 'تم تحديد $selectedCount عنصر'
                          : '$selectedCount selected',
                      style: TextStyle(
                        color:
                            t.isDark ? AdminThemeTokens.deepNavy : Colors.white,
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                onPressed: _bulkRunning ? null : onClear,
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
            children: actions,
          ),
        ],
      ),
    );
  }

  Future<void> _confirmBulkProviderAction({
    required BuildContext context,
    required AdminProvider admin,
    required bool isAr,
    required List<AdminWorksiteProviderRecord> selectedRecords,
    required ProviderApprovalStatus decision,
  }) async {
    final requiresReason = decision == ProviderApprovalStatus.suspended;
    final reasonCtrl = TextEditingController();
    String? errorText;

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
              decision == ProviderApprovalStatus.approved
                  ? (isAr
                      ? 'تأكيد اعتماد ${selectedRecords.length} مزود'
                      : 'Confirm Approve ${selectedRecords.length} Providers')
                  : (isAr
                      ? 'تأكيد تعليق ${selectedRecords.length} مزود'
                      : 'Confirm Suspend ${selectedRecords.length} Providers'),
              style: TextStyle(
                color: dt.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    decision == ProviderApprovalStatus.approved
                        ? (isAr
                            ? 'سيتم اعتماد المزودين المحددين وتسجيل كل عملية في سجل التدقيق.'
                            : 'Selected providers will be approved and recorded in the audit log.')
                        : (isAr
                            ? 'سيتم تعليق المزودين المحددين وإيقاف إتاحتهم للتوريد مع تسجيل السبب في سجل التدقيق.'
                            : 'Selected providers will be suspended and unavailable for supply orders.'),
                    style: TextStyle(color: dt.textSecondary, fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: reasonCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: requiresReason
                          ? (isAr
                              ? 'سبب التعليق (إلزامي)'
                              : 'Suspension reason (mandatory)')
                          : (isAr
                              ? 'ملاحظة الاعتماد (اختياري)'
                              : 'Approval note (optional)'),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorText!,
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
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(isAr ? 'إلغاء' : 'Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: decision == ProviderApprovalStatus.approved
                      ? AdminThemeTokens.saudiEmerald
                      : AppColors.warning,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  if (requiresReason && reasonCtrl.text.trim().isEmpty) {
                    setDialogState(() {
                      errorText = isAr
                          ? 'يرجى كتابة سبب التعليق.'
                          : 'Please enter a suspension reason.';
                    });
                    return;
                  }
                  Navigator.of(ctx).pop(true);
                },
                child: Text(
                  decision == ProviderApprovalStatus.approved
                      ? (isAr ? 'اعتماد المحدد' : 'Approve Selected')
                      : (isAr ? 'تعليق المحدد' : 'Suspend Selected'),
                ),
              ),
            ],
          );
        },
      ),
    );

    final reason = reasonCtrl.text.trim();
    WidgetsBinding.instance.addPostFrameCallback((_) => reasonCtrl.dispose());

    if (confirmed != true || !context.mounted) return;

    setState(() => _bulkRunning = true);
    int successCount = 0;
    int failCount = 0;
    for (final rec in selectedRecords) {
      final ok = await admin.reviewWorksiteProvider(
        userId: rec.profile.userId,
        decision: decision,
        reason: reason.isEmpty ? null : reason,
      );
      if (ok) {
        successCount++;
      } else {
        failCount++;
      }
    }

    if (!mounted) return;
    setState(() {
      _bulkRunning = false;
      _selectedProviderIds.clear();
    });
    ScaffoldMessenger.maybeOf(this.context)?.showSnackBar(
      SnackBar(
        content: Text(
          decision == ProviderApprovalStatus.approved
              ? (isAr
                  ? 'تم اعتماد $successCount مزود${failCount > 0 ? ' (تعذر $failCount)' : ''}'
                  : 'Approved $successCount providers${failCount > 0 ? ' ($failCount failed)' : ''}')
              : (isAr
                  ? 'تم تعليق $successCount مزود${failCount > 0 ? ' (تعذر $failCount)' : ''}'
                  : 'Suspended $successCount providers${failCount > 0 ? ' ($failCount failed)' : ''}'),
        ),
        backgroundColor: failCount > 0 && successCount == 0
            ? AppColors.coral
            : AppColors.teal,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmBulkVerifyTransfers({
    required BuildContext context,
    required AdminProvider admin,
    required bool isAr,
    required List<WorkRequest> selectedRequests,
  }) async {
    final eligible = selectedRequests
        .where(
          (r) =>
              r.paymentSettlementStatus ==
              PaymentSettlementStatus.transferProofSubmitted,
        )
        .toList();
    if (eligible.isEmpty) return;

    final missingRefCount = eligible
        .where(
          (r) => r.paymentReference == null || r.paymentReference!.trim().isEmpty,
        )
        .length;
    final fallbackRefCtrl = TextEditingController();
    String? errorText;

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
                  ? 'تأكيد اعتماد التحويل لـ ${eligible.length} طلب'
                  : 'Confirm Verify Transfer for ${eligible.length} Orders',
              style: TextStyle(
                color: dt.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isAr
                        ? 'سيتم توثيق السداد البنكي (verified_settled) للطلبات المؤهلة التي تحتوي على إيصال تحويل مرفق (${eligible.length} من أصل ${selectedRequests.length} محدد).'
                        : 'Eligible orders with submitted transfer proof (${eligible.length} of ${selectedRequests.length} selected) will be marked verified_settled.',
                    style: TextStyle(color: dt.textSecondary, fontSize: 12.5),
                  ),
                  if (missingRefCount > 0) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: fallbackRefCtrl,
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'مرجع بنكي احتياطي للطلبات بدون مرجع ($missingRefCount)'
                            : 'Fallback bank ref for orders missing ref ($missingRefCount)',
                        hintText: 'SARIE-BATCH-2026',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                  if (errorText != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorText!,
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
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(isAr ? 'إلغاء' : 'Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.teal,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  if (missingRefCount > 0 &&
                      fallbackRefCtrl.text.trim().isEmpty) {
                    setDialogState(() {
                      errorText = isAr
                          ? 'يرجى إدخال مرجع بنكي للطلبات التي لا تحتوي على مرجع.'
                          : 'Please enter a fallback bank reference.';
                    });
                    return;
                  }
                  Navigator.of(ctx).pop(true);
                },
                child: Text(isAr ? 'اعتماد التحويل' : 'Verify Transfers'),
              ),
            ],
          );
        },
      ),
    );

    final fallbackRef = fallbackRefCtrl.text.trim();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => fallbackRefCtrl.dispose());

    if (confirmed != true || !context.mounted) return;

    setState(() => _bulkRunning = true);
    int successCount = 0;
    int failCount = 0;
    for (final req in eligible) {
      final ref = (req.paymentReference != null &&
              req.paymentReference!.trim().isNotEmpty)
          ? req.paymentReference!.trim()
          : fallbackRef;
      final ok = await admin.verifyWorksitePaymentSettlement(
        requestId: req.id,
        transactionReference: ref,
      );
      if (ok) {
        successCount++;
      } else {
        failCount++;
      }
    }

    if (!mounted) return;
    setState(() {
      _bulkRunning = false;
      _selectedRequestIds.clear();
    });
    ScaffoldMessenger.maybeOf(this.context)?.showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم اعتماد التحويل لـ $successCount طلب${failCount > 0 ? ' (تعذر $failCount)' : ''}'
              : 'Verified $successCount transfers${failCount > 0 ? ' ($failCount failed)' : ''}',
        ),
        backgroundColor: failCount > 0 && successCount == 0
            ? AppColors.coral
            : AppColors.teal,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);

    final pendingProviders = admin.pendingVerificationsCount;
    final pendingProofs = admin.pendingPaymentProofsCount;
    final disputedCount = admin.disputedWorksiteRequestsCount;
    final activeRequests = admin.worksiteRequests
        .where((r) => !WorkRequestStatusMachine.isTerminal(r.status))
        .length;

    return AdminPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionCard(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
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
                            ? 'عمليات التوريد الميداني ومزودو المواقع (السعودية)'
                            : 'KSA Worksite Supply Ops & Provider KYC',
                        style: TextStyle(
                          color: t.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isAr
                            ? '${Firebase.apps.isNotEmpty ? 'متصل بالسجلات الحية' : (admin.isDevMockMode ? 'وضع المعاينة المحلية' : 'بانتظار الجلسة السحابية')} · مراجعة الهوية الوطنية / الإقامة (10 أرقام) والتحويلات'
                            : '${Firebase.apps.isNotEmpty ? 'Live Cloud Connected' : (admin.isDevMockMode ? 'Local Preview Queue' : 'Cloud Session Required')} · Saudi National ID / Iqama (10-digit) & Settlement Ops',
                        style: TextStyle(color: t.textSecondary, fontSize: 12),
                      ),
                      if (admin.worksiteSyncStatus != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          admin.worksiteSyncStatus!,
                          style: TextStyle(
                            color: t.accentTeal,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.teal,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: admin.isSyncingWorksiteOps
                      ? null
                      : () async {
                          await admin.syncWorksiteOpsFromFirestore();
                          if (!context.mounted) return;
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            SnackBar(
                              content: Text(
                                admin.worksiteSyncStatus ??
                                    (isAr
                                        ? 'تمت مزامنة سجلات التوريد بنجاح'
                                        : 'Worksite ops records synced'),
                              ),
                              backgroundColor: AppColors.teal,
                              behavior: SnackBarBehavior.floating,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                  icon: admin.isSyncingWorksiteOps
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.cloud_sync_rounded, size: 17),
                  label: Text(
                    isAr ? 'مزامنة السجلات الحية' : 'Sync Live Records',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // KPI Strip
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final cols = w >= 1100 ? 4 : (w >= 620 ? 2 : 1);
              final cardW = (w - (14 * (cols - 1))) / cols;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'توثيقات الهوية المعلقة' : 'Pending Saudi ID / Iqama Reviews',
                      value: '$pendingProviders',
                      deltaText: isAr
                          ? 'من أصل ${admin.worksiteProviders.length} مزود'
                          : 'of ${admin.worksiteProviders.length} providers',
                      accentColor: AppColors.gold,
                      icon: Icons.badge_rounded,
                      onTap: () => setState(() => _activeTab = 0),
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'طلبات التوريد النشطة' : 'Active Work Requests',
                      value: '$activeRequests',
                      deltaText: isAr
                          ? 'إجمالي ${admin.worksiteRequests.length} طلب'
                          : '${admin.worksiteRequests.length} total requests',
                      accentColor: t.accentPrimary,
                      icon: Icons.engineering_rounded,
                      onTap: () => setState(() => _activeTab = 1),
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr
                          ? 'تحويلات بانتظار التحقق'
                          : 'Transfers Pending Check',
                      value: '$pendingProofs',
                      deltaText: isAr ? 'إيصال تحويل مرفق' : 'Transfer Proof Attached',
                      accentColor: t.accentTeal,
                      icon: Icons.receipt_long_rounded,
                      onTap: () => setState(() => _activeTab = 1),
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'طلبات متنازع عليها' : 'Disputed Requests',
                      value: '$disputedCount',
                      deltaText: isAr ? 'تتطلب حسم إداري' : 'Admin Arbitration',
                      accentColor: AppColors.coral,
                      icon: Icons.gavel_rounded,
                      onTap: () => setState(() => _activeTab = 1),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Sub-Tabs Bar (A: Providers KYC, B: Requests & Payments, C: Audit Trail)
          AdminSectionCard(
            padding: const EdgeInsets.all(10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildTabButton(
                  index: 0,
                  icon: Icons.verified_user_rounded,
                  label: isAr
                      ? 'توثيق واعتماد المزودين ($pendingProviders)'
                      : 'Provider Verifications ($pendingProviders)',
                  t: t,
                ),
                _buildTabButton(
                  index: 1,
                  icon: Icons.local_shipping_rounded,
                  label: isAr
                      ? 'طلبات التوريد والتحويلات (${admin.worksiteRequests.length})'
                      : 'Requests & Payments (${admin.worksiteRequests.length})',
                  t: t,
                ),
                _buildTabButton(
                  index: 2,
                  icon: Icons.policy_rounded,
                  label: isAr
                      ? 'سجل التدقيق المميز (${admin.auditLogs.length})'
                      : 'Privileged Audit Trail (${admin.auditLogs.length})',
                  t: t,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (_activeTab == 0)
            _buildProvidersTab(context, admin, isAr, t)
          else if (_activeTab == 1)
            _buildRequestsTab(context, admin, isAr, t)
          else
            _buildAuditTab(context, admin, isAr, t),
        ],
      ),
    );
  }

  Widget _buildTabButton({
    required int index,
    required IconData icon,
    required String label,
    required AdminThemeTokens t,
  }) {
    final isSel = _activeTab == index;
    final selBg = t.isDark ? AdminThemeTokens.warmGold : AdminThemeTokens.deepNavy;
    final selFg = t.isDark ? AdminThemeTokens.deepNavy : Colors.white;
    final selIcon = t.isDark ? AdminThemeTokens.deepNavy : AdminThemeTokens.warmGold;
    return Material(
      color: isSel ? selBg : (t.isDark ? t.surfaceAlt : Colors.white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: isSel ? selBg : t.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _activeTab = index),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSel ? selIcon : t.textSecondary,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSel ? selFg : t.textPrimary,
                    fontSize: 12.5,
                    fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProvidersTab(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
    AdminThemeTokens t,
  ) {
    final pendingCount = admin.worksiteProviders
        .where((rec) => rec.profile.approvalStatus == ProviderApprovalStatus.pending)
        .length;
    final effectiveFilter =
        (_providerStatusFilter == 'pending' && pendingCount == 0)
            ? 'all'
            : _providerStatusFilter;

    final q = _providerSearchCtrl.text.trim().toLowerCase();
    final filtered = admin.worksiteProviders.where((rec) {
      final p = rec.profile;
      if (effectiveFilter != 'all' &&
          p.approvalStatus.value != effectiveFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return p.fullName.toLowerCase().contains(q) ||
          (p.qidNumber ?? '').toLowerCase().contains(q) ||
          p.phone.toLowerCase().contains(q) ||
          (p.vehiclePlate ?? '').toLowerCase().contains(q);
    }).toList();

    final selectedRecords = admin.worksiteProviders
        .where((r) => _selectedProviderIds.contains(r.profile.userId))
        .toList();
    final selectedCount = selectedRecords.length;
    final visibleIds = filtered.map((r) => r.profile.userId).toList();
    final selectedVisibleCount =
        visibleIds.where(_selectedProviderIds.contains).length;
    final bool? headerCheckState = visibleIds.isEmpty
        ? false
        : (selectedVisibleCount == 0
            ? false
            : (selectedVisibleCount == visibleIds.length ? true : null));
    final selectedBg = _selectedRowBg(t);

    return AdminSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: selectedCount > 0
                ? _buildSelectionToolbar(
                    t: t,
                    isAr: isAr,
                    selectedCount: selectedCount,
                    onClear: () => setState(() => _selectedProviderIds.clear()),
                    actions: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AdminThemeTokens.saudiEmerald,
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
                            : () => _confirmBulkProviderAction(
                                  context: context,
                                  admin: admin,
                                  isAr: isAr,
                                  selectedRecords: selectedRecords,
                                  decision: ProviderApprovalStatus.approved,
                                ),
                        icon: const Icon(Icons.check_circle_outline_rounded,
                            size: 15),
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
                          foregroundColor: AppColors.warning,
                          side: const BorderSide(color: AppColors.warning),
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
                            : () => _confirmBulkProviderAction(
                                  context: context,
                                  admin: admin,
                                  isAr: isAr,
                                  selectedRecords: selectedRecords,
                                  decision: ProviderApprovalStatus.suspended,
                                ),
                        icon: const Icon(Icons.pause_circle_outline_rounded,
                            size: 15),
                        label: Text(
                          isAr ? 'تعليق المحدد' : 'Suspend Selected',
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
                          final buffer = StringBuffer(
                            'UID,Name,Phone,NationalID,Vehicle,Plate,Status\n',
                          );
                          for (final rec in selectedRecords) {
                            final p = rec.profile;
                            buffer.writeln([
                              _csvEscape(p.userId),
                              _csvEscape(p.fullName),
                              _csvEscape(p.phone),
                              _csvEscape(p.qidNumber ?? ''),
                              _csvEscape(p.vehicleType ?? ''),
                              _csvEscape(p.vehiclePlate ?? ''),
                              _csvEscape(p.approvalStatus.value),
                            ].join(','));
                          }
                          _copyValue(
                            context,
                            buffer.toString(),
                            isAr
                                ? 'تم نسخ ملخص $selectedCount مزود بصيغة CSV'
                                : 'Copied CSV summary for $selectedCount providers',
                          );
                        },
                        icon: const Icon(Icons.copy_all_rounded, size: 15),
                        label: Text(
                          isAr ? 'نسخ الملخص' : 'Copy Summary',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  )
                : Wrap(
                    key: const ValueKey<String>('providers_normal_toolbar'),
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: TextField(
                          controller: _providerSearchCtrl,
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(color: t.textPrimary, fontSize: 13),
                          decoration: InputDecoration(
                            isDense: true,
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              size: 18,
                              color: t.textSecondary,
                            ),
                            hintText: isAr
                                ? 'ابحث بالاسم أو الهوية / الإقامة أو اللوحة (أ ب ج 4829)'
                                : 'Search name, Saudi ID / Iqama, phone, plate',
                            hintStyle:
                                TextStyle(color: t.textSecondary, fontSize: 12),
                            filled: true,
                            fillColor: t.surfaceAlt,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: t.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide:
                                  BorderSide(color: t.accentPrimary, width: 1.5),
                            ),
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
                        children: [
                          for (final st in [
                            {'k': 'all', 'ar': 'الكل', 'en': 'All'},
                            {
                              'k': 'pending',
                              'ar': 'قيد المراجعة',
                              'en': 'Under Review'
                            },
                            {'k': 'approved', 'ar': 'معتمد', 'en': 'Approved'},
                            {'k': 'rejected', 'ar': 'مرفوض', 'en': 'Rejected'},
                            {
                              'k': 'suspended',
                              'ar': 'موقوف',
                              'en': 'Suspended'
                            },
                          ])
                            Builder(
                              builder: (_) {
                                final isPendingChip = st['k'] == 'pending';
                                final isDisabled =
                                    isPendingChip && pendingCount == 0;
                                final isSelected =
                                    !isDisabled && effectiveFilter == st['k'];
                                final baseLabel =
                                    isAr ? st['ar']! : st['en']!;
                                final chipLabel =
                                    isPendingChip && pendingCount > 0
                                        ? '$baseLabel ($pendingCount)'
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
                                            () =>
                                                _providerStatusFilter = st['k']!,
                                          ),
                                );
                                if (isDisabled) {
                                  return Tooltip(
                                    message: isAr
                                        ? 'لا توجد طلبات مزودين قيد المراجعة حالياً'
                                        : 'No providers currently under review',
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
          const SizedBox(height: 12),
          AdminAdaptiveDataView<AdminWorksiteProviderRecord>(
            items: filtered,
            minTableWidth: 850,
            columns: [
              DataColumn(
                label: Checkbox(
                  tristate: true,
                  value: headerCheckState,
                  onChanged: visibleIds.isEmpty
                      ? null
                      : (_) {
                          setState(() {
                            if (selectedVisibleCount == visibleIds.length) {
                              _selectedProviderIds.removeAll(visibleIds);
                            } else {
                              _selectedProviderIds.addAll(visibleIds);
                            }
                          });
                        },
                ),
              ),
              DataColumn(label: Text(isAr ? 'المزود' : 'Provider')),
              DataColumn(
                  label: Text(isAr ? 'الهوية / الإقامة' : 'Saudi ID / Iqama')),
              DataColumn(
                  label: Text(isAr ? 'المركبة والمناطق' : 'Vehicle & Areas')),
              DataColumn(label: Text(isAr ? 'المستندات' : 'Docs')),
              DataColumn(label: Text(isAr ? 'الحالة' : 'Status')),
              DataColumn(label: Text(isAr ? 'إجراء' : 'Action')),
            ],
            buildRow: (rec) {
              final p = rec.profile;
              final isSelected = _selectedProviderIds.contains(p.userId);
              final qidValid =
                  _saudiIdRegex.hasMatch((p.qidNumber ?? '').trim());
              final docCount = [
                p.qidFrontUrl,
                p.qidBackUrl,
                p.selfieUrl,
                rec.vehicleLicenseUrl,
              ].where((u) => u != null && u.trim().isNotEmpty).length;

              return DataRow(
                color: isSelected ? WidgetStateProperty.all(selectedBg) : null,
                cells: [
                  DataCell(
                    Checkbox(
                      value: isSelected,
                      onChanged: (checked) {
                        setState(() {
                          if (checked == true) {
                            _selectedProviderIds.add(p.userId);
                          } else {
                            _selectedProviderIds.remove(p.userId);
                          }
                        });
                      },
                    ),
                  ),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 150),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            p.phone,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                TextStyle(color: t.textSecondary, fontSize: 10.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          p.qidNumber ?? '—',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w700,
                            fontSize: 11.5,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          qidValid
                              ? Icons.check_circle_rounded
                              : Icons.error_outline_rounded,
                          size: 14,
                          color: qidValid ? t.accentTeal : AppColors.coral,
                        ),
                      ],
                    ),
                  ),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 165),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${p.vehicleType ?? '—'} · ${p.vehiclePlate ?? '—'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          Text(
                            p.serviceMunicipalities.isEmpty
                                ? '—'
                                : p.serviceMunicipalities.join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: t.textSecondary, fontSize: 10.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                  DataCell(
                    Text(
                      '$docCount/4',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: docCount >= 3 ? t.accentTeal : AppColors.warning,
                      ),
                    ),
                  ),
                  DataCell(
                    MashwarBadge(
                      type: _providerBadgeType(p.approvalStatus),
                      customLabel: p.approvalStatus.label(isArabic: isAr),
                    ),
                  ),
                  DataCell(
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: t.isDark
                            ? AdminThemeTokens.warmGold
                            : AdminThemeTokens.deepNavy,
                        foregroundColor: t.isDark
                            ? AdminThemeTokens.deepNavy
                            : Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () =>
                          _openProviderReviewModal(context, rec, isAr),
                      icon: const Icon(Icons.fact_check_rounded, size: 14),
                      label: Text(
                        isAr ? 'مراجعة' : 'Review KYC',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
            buildMobileCard: (ctx, rec) {
              final p = rec.profile;
              final isSelected = _selectedProviderIds.contains(p.userId);
              final qidValid =
                  _saudiIdRegex.hasMatch((p.qidNumber ?? '').trim());
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isSelected ? selectedBg : t.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? _selectedBorderColor(t) : t.border,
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
                                _selectedProviderIds.add(p.userId);
                              } else {
                                _selectedProviderIds.remove(p.userId);
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            p.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        MashwarBadge(
                          type: _providerBadgeType(p.approvalStatus),
                          customLabel: p.approvalStatus.label(isArabic: isAr),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${isAr ? 'الهوية / الإقامة' : 'ID / Iqama'}: ${p.qidNumber ?? '—'} ${qidValid ? '✓' : '(!)'} · ${p.phone}',
                      style: TextStyle(
                        color: qidValid ? t.textSecondary : AppColors.coral,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${p.vehicleType ?? '—'} · ${p.vehiclePlate ?? '—'}',
                      style: TextStyle(color: t.textSecondary, fontSize: 11.5),
                    ),
                    if (p.rejectionReason != null &&
                        p.rejectionReason!.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        p.rejectionReason!,
                        style: const TextStyle(
                          color: AppColors.coral,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton.icon(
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
                        onPressed: () =>
                            _openProviderReviewModal(context, rec, isAr),
                        icon: const Icon(Icons.fact_check_rounded, size: 15),
                        label: Text(
                          isAr
                              ? 'مراجعة الهوية والمستندات'
                              : 'Inspect Saudi ID & Decide',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRequestsTab(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
    AdminThemeTokens t,
  ) {
    final pendingReviewCount = admin.worksiteRequests
        .where(
          (r) =>
              r.paymentSettlementStatus ==
              PaymentSettlementStatus.transferProofSubmitted,
        )
        .length;
    final effectiveFilter =
        (_requestFilter == 'proof_pending' && pendingReviewCount == 0)
            ? 'all'
            : _requestFilter;

    final q = _requestSearchCtrl.text.trim().toLowerCase();
    final filtered = admin.worksiteRequests.where((r) {
      if (effectiveFilter == 'proof_pending' &&
          r.paymentSettlementStatus !=
              PaymentSettlementStatus.transferProofSubmitted) {
        return false;
      } else if (effectiveFilter == 'disputed' &&
          r.status != WorkRequestStatus.disputed) {
        return false;
      } else if (effectiveFilter == 'completed' &&
          r.status != WorkRequestStatus.completed) {
        return false;
      } else if (effectiveFilter == 'active' &&
          WorkRequestStatusMachine.isTerminal(r.status)) {
        return false;
      }
      if (q.isEmpty) return true;
      return r.id.toLowerCase().contains(q) ||
          r.title.toLowerCase().contains(q) ||
          r.requesterName.toLowerCase().contains(q) ||
          r.municipality.toLowerCase().contains(q) ||
          (r.paymentReference ?? '').toLowerCase().contains(q);
    }).toList();

    final selectedRequests = admin.worksiteRequests
        .where((r) => _selectedRequestIds.contains(r.id))
        .toList();
    final selectedCount = selectedRequests.length;
    final eligibleTransferCount = selectedRequests
        .where(
          (r) =>
              r.paymentSettlementStatus ==
              PaymentSettlementStatus.transferProofSubmitted,
        )
        .length;
    final visibleIds = filtered.map((r) => r.id).toList();
    final selectedVisibleCount =
        visibleIds.where(_selectedRequestIds.contains).length;
    final bool? headerCheckState = visibleIds.isEmpty
        ? false
        : (selectedVisibleCount == 0
            ? false
            : (selectedVisibleCount == visibleIds.length ? true : null));
    final selectedBg = _selectedRowBg(t);

    return AdminSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: selectedCount > 0
                ? _buildSelectionToolbar(
                    t: t,
                    isAr: isAr,
                    selectedCount: selectedCount,
                    onClear: () => setState(() => _selectedRequestIds.clear()),
                    actions: [
                      Tooltip(
                        message: eligibleTransferCount == 0
                            ? (isAr
                                ? 'لا توجد طلبات محددة تحتوي على إيصال تحويل بانتظار الاعتماد'
                                : 'No selected orders have transfer proof pending verification')
                            : (isAr
                                ? 'اعتماد التحويل لـ $eligibleTransferCount طلب مؤهل'
                                : 'Verify transfer for $eligibleTransferCount eligible orders'),
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.teal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed:
                              (_bulkRunning || eligibleTransferCount == 0)
                                  ? null
                                  : () => _confirmBulkVerifyTransfers(
                                        context: context,
                                        admin: admin,
                                        isAr: isAr,
                                        selectedRequests: selectedRequests,
                                      ),
                          icon: const Icon(Icons.verified_rounded, size: 15),
                          label: Text(
                            eligibleTransferCount > 0
                                ? (isAr
                                    ? 'اعتماد التحويل للمحدد ($eligibleTransferCount)'
                                    : 'Verify Transfers ($eligibleTransferCount)')
                                : (isAr
                                    ? 'اعتماد التحويل للمحدد'
                                    : 'Verify Transfers'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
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
                          final buffer = StringBuffer(
                            'ID,Title,Municipality,Requester,Provider,Total,Status,PaymentStatus,Reference\n',
                          );
                          for (final req in selectedRequests) {
                            buffer.writeln([
                              _csvEscape(req.id),
                              _csvEscape(req.title),
                              _csvEscape(req.municipality),
                              _csvEscape(req.requesterName),
                              _csvEscape(req.assignedProviderName ?? ''),
                              _csvEscape(
                                  req.effectiveTotalMinor.format(isArabic: isAr)),
                              _csvEscape(req.status.value),
                              _csvEscape(req.paymentSettlementStatus.value),
                              _csvEscape(req.paymentReference ?? ''),
                            ].join(','));
                          }
                          _copyValue(
                            context,
                            buffer.toString(),
                            isAr
                                ? 'تم نسخ ملخص $selectedCount طلب بصيغة CSV'
                                : 'Copied CSV summary for $selectedCount orders',
                          );
                        },
                        icon: const Icon(Icons.copy_all_rounded, size: 15),
                        label: Text(
                          isAr ? 'نسخ الملخص' : 'Copy Summary',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  )
                : Wrap(
                    key: const ValueKey<String>('requests_normal_toolbar'),
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: TextField(
                          controller: _requestSearchCtrl,
                          onChanged: (_) => setState(() {}),
                          style: TextStyle(color: t.textPrimary, fontSize: 13),
                          decoration: InputDecoration(
                            isDense: true,
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              size: 18,
                              color: t.textSecondary,
                            ),
                            hintText: isAr
                                ? 'ابحث بالمعرف، العنوان، المنطقة، أو المرجع'
                                : 'Search ID, title, region, or tx ref',
                            hintStyle:
                                TextStyle(color: t.textSecondary, fontSize: 12),
                            filled: true,
                            fillColor: t.surfaceAlt,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: t.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide:
                                  BorderSide(color: t.accentPrimary, width: 1.5),
                            ),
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
                        children: [
                          for (final f in [
                            {'k': 'all', 'ar': 'الكل', 'en': 'All'},
                            {
                              'k': 'proof_pending',
                              'ar': 'قيد المراجعة',
                              'en': 'Under Review'
                            },
                            {
                              'k': 'disputed',
                              'ar': 'متنازع عليه',
                              'en': 'Disputed'
                            },
                            {'k': 'active', 'ar': 'نشط', 'en': 'Active'},
                            {'k': 'completed', 'ar': 'مكتمل', 'en': 'Completed'},
                          ])
                            Builder(
                              builder: (_) {
                                final isUnderReviewChip =
                                    f['k'] == 'proof_pending';
                                final isDisabled = isUnderReviewChip &&
                                    pendingReviewCount == 0;
                                final isSelected =
                                    !isDisabled && effectiveFilter == f['k'];
                                final baseLabel = isAr ? f['ar']! : f['en']!;
                                final chipLabel = isUnderReviewChip &&
                                        pendingReviewCount > 0
                                    ? '$baseLabel ($pendingReviewCount)'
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
                                            () => _requestFilter = f['k']!,
                                          ),
                                );
                                if (isDisabled) {
                                  return Tooltip(
                                    message: isAr
                                        ? 'لا توجد تحويلات أو طلبات قيد المراجعة حالياً'
                                        : 'No transfers or orders currently under review',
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
          const SizedBox(height: 12),
          AdminAdaptiveDataView<WorkRequest>(
            items: filtered,
            minTableWidth: 870,
            columns: [
              DataColumn(
                label: Checkbox(
                  tristate: true,
                  value: headerCheckState,
                  onChanged: visibleIds.isEmpty
                      ? null
                      : (_) {
                          setState(() {
                            if (selectedVisibleCount == visibleIds.length) {
                              _selectedRequestIds.removeAll(visibleIds);
                            } else {
                              _selectedRequestIds.addAll(visibleIds);
                            }
                          });
                        },
                ),
              ),
              DataColumn(label: Text(isAr ? 'الطلب والموقع' : 'Request & Site')),
              DataColumn(label: Text(isAr ? 'الأطراف' : 'Parties')),
              DataColumn(label: Text(isAr ? 'الإجمالي' : 'Total')),
              DataColumn(label: Text(isAr ? 'الحالة' : 'Status')),
              DataColumn(label: Text(isAr ? 'السداد' : 'Payment')),
              DataColumn(label: Text(isAr ? 'إدارة' : 'Action')),
            ],
            buildRow: (req) {
              final isSelected = _selectedRequestIds.contains(req.id);
              final stColor = _requestStatusColor(req.status);
              final payColor = _paymentStatusColor(req.paymentSettlementStatus);
              return DataRow(
                color: isSelected ? WidgetStateProperty.all(selectedBg) : null,
                cells: [
                  DataCell(
                    Checkbox(
                      value: isSelected,
                      onChanged: (checked) {
                        setState(() {
                          if (checked == true) {
                            _selectedRequestIds.add(req.id);
                          } else {
                            _selectedRequestIds.remove(req.id);
                          }
                        });
                      },
                    ),
                  ),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${req.id} · ${req.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            req.municipality,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: t.textSecondary, fontSize: 10.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 145),
                      child: Text(
                        '${req.requesterName}\n→ ${req.assignedProviderName ?? (isAr ? 'بانتظار عرض' : 'Unassigned')}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                  DataCell(
                    Text(
                      req.effectiveTotalMinor.format(isArabic: isAr),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: t.textPrimary,
                      ),
                    ),
                  ),
                  DataCell(
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: stColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        req.status.label(isArabic: isAr),
                        style: TextStyle(
                          color: stColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  DataCell(
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: payColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            req.paymentSettlementStatus.label(isArabic: isAr),
                            style: TextStyle(
                              color: payColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (req.paymentReference != null &&
                            req.paymentReference!.isNotEmpty)
                          Text(
                            req.paymentReference!,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                  DataCell(
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: t.textPrimary,
                        side: BorderSide(color: t.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => _openWorkRequestModal(context, req, isAr),
                      icon: const Icon(Icons.receipt_long_rounded, size: 14),
                      label: Text(
                        isAr ? 'مراجعة / سداد' : 'Inspect',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
            buildMobileCard: (ctx, req) {
              final isSelected = _selectedRequestIds.contains(req.id);
              final stColor = _requestStatusColor(req.status);
              final payColor = _paymentStatusColor(req.paymentSettlementStatus);
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isSelected ? selectedBg : t.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: req.status == WorkRequestStatus.disputed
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
                                _selectedRequestIds.add(req.id);
                              } else {
                                _selectedRequestIds.remove(req.id);
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            req.id,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w800,
                              color: t.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: stColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            req.status.label(isArabic: isAr),
                            style: TextStyle(
                              color: stColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      req.title,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${req.municipality} · ${req.effectiveTotalMinor.format(isArabic: isAr)}',
                      style: TextStyle(color: t.textSecondary, fontSize: 11.5),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: payColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            req.paymentSettlementStatus.label(isArabic: isAr),
                            style: TextStyle(
                              color: payColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (req.paymentReference != null &&
                            req.paymentReference!.isNotEmpty)
                          Text(
                            'Ref: ${req.paymentReference}',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton.icon(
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
                        onPressed: () =>
                            _openWorkRequestModal(context, req, isAr),
                        icon: const Icon(Icons.receipt_long_rounded, size: 15),
                        label: Text(
                          isAr ? 'مراجعة الطلب والسداد' : 'Moderate & Verify',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAuditTab(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
    AdminThemeTokens t,
  ) {
    final q = _auditSearchCtrl.text.trim().toLowerCase();
    final filtered = admin.auditLogs.where((log) {
      if (_auditWorksiteOnly) {
        final combined = '${log.action} ${log.target}'.toLowerCase();
        if (!combined.contains('provider_profiles') &&
            !combined.contains('work_requests') &&
            !combined.contains('admin_staff') &&
            !combined.contains('provider_review') &&
            !combined.contains('payment') &&
            !combined.contains('moderate_')) {
          return false;
        }
      }
      if (q.isEmpty) return true;
      return log.actor.toLowerCase().contains(q) ||
          log.action.toLowerCase().contains(q) ||
          log.target.toLowerCase().contains(q) ||
          log.beforeAfter.toLowerCase().contains(q);
    }).toList();

    return AdminSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 280),
                child: TextField(
                  controller: _auditSearchCtrl,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(color: t.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: t.textSecondary,
                    ),
                    hintText: isAr
                        ? 'بحث في سجل التدقيق المميز...'
                        : 'Search privileged audit trail...',
                    hintStyle: TextStyle(color: t.textSecondary, fontSize: 12),
                    filled: true,
                    fillColor: t.surfaceAlt,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: t.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: t.accentPrimary, width: 1.5),
                    ),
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
                  FilterChip(
                    label: Text(
                      isAr ? 'عمليات التوريد والمصادقة فقط' : 'Worksite & Auth Only',
                    ),
                    selected: _auditWorksiteOnly,
                    selectedColor: t.isDark
                        ? AdminThemeTokens.warmGold
                        : AdminThemeTokens.deepNavy,
                    backgroundColor: t.isDark ? t.surfaceAlt : Colors.white,
                    checkmarkColor: t.isDark
                        ? AdminThemeTokens.deepNavy
                        : AdminThemeTokens.warmGold,
                    side: BorderSide(
                      color: _auditWorksiteOnly
                          ? (t.isDark
                              ? AdminThemeTokens.warmGold
                              : AdminThemeTokens.deepNavy)
                          : t.border,
                    ),
                    labelStyle: TextStyle(
                      color: _auditWorksiteOnly
                          ? (t.isDark
                              ? AdminThemeTokens.deepNavy
                              : Colors.white)
                          : t.textPrimary,
                      fontWeight: _auditWorksiteOnly
                          ? FontWeight.w800
                          : FontWeight.w600,
                      fontSize: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    onSelected: (v) => setState(() => _auditWorksiteOnly = v),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.textPrimary,
                      side: BorderSide(color: t.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () {
                      final payload = const JsonEncoder.withIndent('  ')
                          .convert(filtered.map((e) => e.toJson()).toList());
                      _copyValue(
                        context,
                        payload,
                        isAr
                            ? 'تم تصدير ${filtered.length} سجل تدقيق بصيغة JSON'
                            : 'Exported ${filtered.length} audit logs as JSON',
                      );
                    },
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: Text(
                      isAr ? 'تصدير JSON' : 'Export JSON',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          AdminAdaptiveDataView<AdminAuditLogEntry>(
            items: filtered,
            minTableWidth: 880,
            columns: [
              DataColumn(label: Text(isAr ? 'الوقت' : 'Time')),
              DataColumn(label: Text(isAr ? 'المنفذ الإداري' : 'Actor')),
              DataColumn(label: Text(isAr ? 'الإجراء' : 'Action')),
              DataColumn(label: Text(isAr ? 'الهدف' : 'Target')),
              DataColumn(label: Text(isAr ? 'التغيير' : 'Before -> After')),
            ],
            buildRow: (log) => DataRow(
              cells: [
                DataCell(Text(log.time, style: const TextStyle(fontSize: 11.5))),
                DataCell(Text(log.actor, style: const TextStyle(fontSize: 12))),
                DataCell(
                  Text(
                    log.action,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
                DataCell(
                  Text(
                    log.target,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
                  ),
                ),
                DataCell(
                  Text(
                    log.beforeAfter,
                    style: TextStyle(
                      color: t.accentTeal,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            buildMobileCard: (ctx, log) => Container(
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
                          log.action,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Text(
                        log.time,
                        style: TextStyle(color: t.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${log.actor} · ${log.target}',
                    style: TextStyle(color: t.textSecondary, fontSize: 11),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    log.beforeAfter,
                    style: TextStyle(
                      color: t.accentTeal,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProviderKycReviewDialog extends StatefulWidget {
  final AdminWorksiteProviderRecord record;
  final bool isAr;

  const _ProviderKycReviewDialog({
    required this.record,
    required this.isAr,
  });

  @override
  State<_ProviderKycReviewDialog> createState() =>
      _ProviderKycReviewDialogState();
}

class _ProviderKycReviewDialogState extends State<_ProviderKycReviewDialog> {
  final TextEditingController _reasonCtrl = TextEditingController();
  bool _submitting = false;
  String? _validationError;

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitDecision(ProviderApprovalStatus decision) async {
    final reason = _reasonCtrl.text.trim();
    if ((decision == ProviderApprovalStatus.rejected ||
            decision == ProviderApprovalStatus.suspended) &&
        reason.isEmpty) {
      setState(() {
        _validationError = widget.isAr
            ? 'يرجى كتابة سبب واضح للرفض أو الإيقاف (إلزامي).'
            : 'Mandatory reason is required when rejecting or suspending.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _validationError = null;
    });

    final admin = context.read<AdminProvider>();
    final ok = await admin.reviewWorksiteProvider(
      userId: widget.record.profile.userId,
      decision: decision,
      reason: reason.isEmpty ? null : reason,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (ok) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            widget.isAr
                ? 'تم تحديث حالة المزود: ${decision.label(isArabic: true)}'
                : 'Provider status updated: ${decision.label(isArabic: false)}',
          ),
          backgroundColor: decision == ProviderApprovalStatus.approved
              ? AppColors.teal
              : AppColors.navy,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      setState(() {
        _validationError = admin.worksiteActionError ??
            (widget.isAr ? 'تعذر حفظ القرار' : 'Failed to submit decision');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.record.profile;
    final isAr = widget.isAr;
    final qidValid =
        _saudiIdRegex.hasMatch((p.qidNumber ?? '').trim());

    final docs = <({String label, String? url, IconData icon})>[
      (
        label: isAr ? 'الهوية / الإقامة — أمام' : 'Saudi ID / Iqama Front',
        url: p.qidFrontUrl,
        icon: Icons.badge_outlined,
      ),
      (
        label: isAr ? 'الهوية / الإقامة — خلف' : 'Saudi ID / Iqama Back',
        url: p.qidBackUrl,
        icon: Icons.qr_code_scanner_outlined,
      ),
      (
        label: isAr ? 'صورة السيلفي' : 'Live Selfie',
        url: p.selfieUrl,
        icon: Icons.face_rounded,
      ),
      (
        label: isAr ? 'رخصة المركبة / الاستمارة' : 'Vehicle License',
        url: widget.record.vehicleLicenseUrl,
        icon: Icons.directions_car_filled_outlined,
      ),
    ];

    final t = AdminThemeTokens.of(context);
    return AlertDialog(
      backgroundColor: t.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        '${p.fullName} · ${p.approvalStatus.label(isArabic: isAr)}',
        style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detailRow(isAr ? 'معرف المزود' : 'Provider UID', p.userId),
                _detailRow(isAr ? 'الهاتف' : 'Phone', p.phone),
                _detailRow(
                  isAr ? 'الهوية الوطنية / الإقامة (10 أرقام)' : 'Saudi National ID / Iqama (10-digit)',
                  '${p.qidNumber ?? '—'} (${qidValid ? (isAr ? 'صالح 10 أرقام' : 'Valid 10-digit') : (isAr ? 'غير مكتمل' : 'Invalid format')})',
                ),
                _detailRow(
                  isAr ? 'المركبة واللوحة' : 'Vehicle & Plate',
                  '${p.vehicleType ?? '—'} · ${p.vehiclePlate ?? '—'}',
                ),
                _detailRow(
                  isAr ? 'نطاق المناطق والمدن' : 'Saudi Regions & Cities',
                  p.serviceMunicipalities.isEmpty
                      ? '—'
                      : p.serviceMunicipalities.join('، '),
                ),
                const SizedBox(height: 12),
                Text(
                  isAr
                      ? 'مستندات التحقق المرفوعة (اضغط على الصورة للتكبير):'
                      : 'KYC Documents (Tap thumbnail to zoom):',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final doc in docs)
                      AdminDocumentThumbnailCard(
                        label: doc.label,
                        imageUrl: doc.url,
                        fallbackIcon: doc.icon,
                        isAr: isAr,
                        width: 138,
                        height: 114,
                        showCopyButton: true,
                        subtitle: '${p.fullName} · ${p.qidNumber ?? p.userId}',
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final doc in docs)
                  if (doc.url != null && doc.url!.trim().isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AdminThemeTokens.of(context).surfaceAlt,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AdminThemeTokens.of(context).border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${doc.label}: ${doc.url}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: isAr ? 'نسخ الرابط' : 'Copy URL',
                            icon: const Icon(Icons.copy_rounded, size: 15),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: doc.url!));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isAr
                                        ? 'تم نسخ رابط المستند'
                                        : 'Copied document URL',
                                  ),
                                  duration: const Duration(seconds: 1),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                const SizedBox(height: 10),
                TextField(
                  controller: _reasonCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'سبب الرفض أو الإيقاف (إلزامي للرفض/الإيقاف)'
                        : 'Rejection / Suspension Reason (Mandatory for reject/suspend)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                if (_validationError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _validationError!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: t.textSecondary),
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: Text(isAr ? 'إغلاق' : 'Close'),
        ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.warning,
            side: const BorderSide(color: AppColors.warning),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _submitting
              ? null
              : () => _submitDecision(ProviderApprovalStatus.suspended),
          icon: const Icon(Icons.pause_circle_outline_rounded, size: 16),
          label: Text(
            isAr ? 'إيقاف' : 'Suspend',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.coral,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _submitting
              ? null
              : () => _submitDecision(ProviderApprovalStatus.rejected),
          icon: const Icon(Icons.cancel_outlined, size: 16),
          label: Text(
            isAr ? 'رفض' : 'Reject',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AdminThemeTokens.saudiEmerald,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _submitting
              ? null
              : () => _submitDecision(ProviderApprovalStatus.approved),
          icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
          label: Text(
            isAr ? 'اعتماد المزود' : 'Approve',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _detailRow(String k, String v) {
    final t = AdminThemeTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 100, maxWidth: 135),
            child: Text(
              k,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              v,
              style: TextStyle(
                color: t.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkRequestModerationDialog extends StatefulWidget {
  final WorkRequest request;
  final bool isAr;

  const _WorkRequestModerationDialog({
    required this.request,
    required this.isAr,
  });

  @override
  State<_WorkRequestModerationDialog> createState() =>
      _WorkRequestModerationDialogState();
}

class _WorkRequestModerationDialogState
    extends State<_WorkRequestModerationDialog> {
  final TextEditingController _txRefCtrl = TextEditingController();
  final TextEditingController _reasonCtrl = TextEditingController();
  WorkRequestStatus _disputeTarget = WorkRequestStatus.inProgress;
  bool _submitting = false;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _txRefCtrl.text = widget.request.paymentReference ?? '';
  }

  @override
  void dispose() {
    _txRefCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _verifyPayment() async {
    setState(() {
      _submitting = true;
      _errorMsg = null;
    });
    final admin = context.read<AdminProvider>();
    final ok = await admin.verifyWorksitePaymentSettlement(
      requestId: widget.request.id,
      transactionReference: _txRefCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            widget.isAr
                ? 'تم توثيق السداد البنكي للطلب بنجاح'
                : 'Payment settlement verified & recorded',
          ),
          backgroundColor: AppColors.teal,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      setState(() => _errorMsg = admin.worksiteActionError);
    }
  }

  Future<void> _moderateDispute(String action, {WorkRequestStatus? target}) async {
    setState(() {
      _submitting = true;
      _errorMsg = null;
    });
    final admin = context.read<AdminProvider>();
    final ok = await admin.moderateWorksiteRequestDispute(
      requestId: widget.request.id,
      action: action,
      targetStatus: target,
      reason: _reasonCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            widget.isAr
                ? 'تم تحديث حالة الطلب وتسجيل الإجراء'
                : 'Work request moderation saved',
          ),
          backgroundColor: AppColors.teal,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      setState(() => _errorMsg = admin.worksiteActionError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    final isAr = widget.isAr;
    final canVerifyTransfer = req.paymentSettlementStatus ==
        PaymentSettlementStatus.transferProofSubmitted;
    final canFlagDispute = WorkRequestStatusMachine.canTransition(
      req.status,
      WorkRequestStatus.disputed,
      actorRole: 'admin',
    );
    final isDisputed = req.status == WorkRequestStatus.disputed;
    final canCancel = WorkRequestStatusMachine.canTransition(
      req.status,
      WorkRequestStatus.cancelled,
      actorRole: 'admin',
    );

    final t = AdminThemeTokens.of(context);
    return AlertDialog(
      backgroundColor: t.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        '${req.id} · ${req.status.label(isArabic: isAr)}',
        style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  req.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                _kv(isAr ? 'الطالب' : 'Requester', req.requesterName),
                _kv(
                  isAr ? 'المزود المعيّن' : 'Assigned Provider',
                  req.assignedProviderName ?? '—',
                ),
                _kv(isAr ? 'الاستلام' : 'Pickup', req.pickupLocation),
                _kv(isAr ? 'الموقع' : 'Dropoff Worksite', req.dropoffWorksite),
                _kv(
                  isAr ? 'الإجمالي الفعلي' : 'Effective Total',
                  req.effectiveTotalMinor.format(isArabic: isAr),
                ),
                _kv(
                  isAr ? 'طريقة الدفع' : 'Payment Method',
                  req.paymentMethod.label(isArabic: isAr),
                ),
                _kv(
                  isAr ? 'حالة التسوية' : 'Settlement Status',
                  req.paymentSettlementStatus.label(isArabic: isAr),
                ),
                if (req.paymentProofUrl != null &&
                    req.paymentProofUrl!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    isAr
                        ? 'إيصال التحويل المرفق (اضغط للتكبير):'
                        : 'Transfer Proof Image (Tap to zoom):',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  AdminDocumentThumbnailCard(
                    label: isAr ? 'إيصال التحويل البنكي' : 'Payment Proof',
                    imageUrl: req.paymentProofUrl,
                    fallbackIcon: Icons.receipt_long_rounded,
                    isAr: isAr,
                    width: 220,
                    height: 136,
                    showCopyButton: true,
                    subtitle: '${req.id} · ${req.requesterName}',
                  ),
                ] else if (canVerifyTransfer) ...[
                  const SizedBox(height: 6),
                  AdminDocumentThumbnailCard(
                    label: isAr ? 'إيصال التحويل البنكي' : 'Payment Proof',
                    imageUrl: null,
                    fallbackIcon: Icons.receipt_long_rounded,
                    isAr: isAr,
                    width: 220,
                    height: 112,
                  ),
                ],
                if (req.disputeReason != null && req.disputeReason!.isNotEmpty)
                  _kv(isAr ? 'سبب النزاع' : 'Dispute Reason', req.disputeReason!),
                const Divider(height: 20),

                // Pilot Manual Transfer Verification Section
                Text(
                  isAr
                      ? 'التحقق من السداد والمرجع البنكي:'
                      : 'Pilot Payment Settlement Verification:',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                if (req.paymentSettlementStatus ==
                    PaymentSettlementStatus.verifiedSettled)
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.tealSurface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.teal),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.verified_rounded,
                          color: AppColors.teal,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isAr
                                ? 'تم التحقق والتسوية (غير قابل للتعديل) · مرجع: ${req.paymentReference ?? '—'}'
                                : 'Verified & Settled (Immutable) · Ref: ${req.paymentReference ?? '—'}',
                            style: const TextStyle(
                              color: AppColors.teal,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  TextField(
                    controller: _txRefCtrl,
                    enabled: canVerifyTransfer && !_submitting,
                    decoration: InputDecoration(
                      labelText: isAr
                          ? 'رقم المرجع البنكي للتحويل (مطلوب للتحقق)'
                          : 'Bank Transfer Transaction Reference',
                      hintText: 'SARIE-2026-XXXXX',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.teal,
                      foregroundColor: Colors.white,
                    ),
                    onPressed:
                        canVerifyTransfer && !_submitting ? _verifyPayment : null,
                    icon: const Icon(Icons.verified_rounded, size: 16),
                    label: Text(
                      isAr
                          ? 'تأكيد التحويل ← verified_settled'
                          : 'Verify Transfer -> verified_settled',
                    ),
                  ),
                ],
                const Divider(height: 20),

                // Dispute / Cancellation Moderation
                Text(
                  isAr ? 'إدارة النزاعات والحالة:' : 'Dispute & Status Moderation:',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                if (isDisputed) ...[
                  DropdownButtonFormField<WorkRequestStatus>(
                    initialValue: _disputeTarget,
                    decoration: InputDecoration(
                      labelText:
                          isAr ? 'حالة الحسم المستهدفة' : 'Resolution Target Status',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    items: const [
                      WorkRequestStatus.cancelled,
                      WorkRequestStatus.inProgress,
                      WorkRequestStatus.deliveredPendingConfirmation,
                      WorkRequestStatus.completed,
                    ]
                        .map(
                          (st) => DropdownMenuItem(
                            value: st,
                            child: Text(st.label(isArabic: isAr)),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _disputeTarget = v);
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                TextField(
                  controller: _reasonCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'سبب النزاع / الحسم / الإلغاء (إلزامي)'
                        : 'Dispute / Resolution / Cancellation Reason',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (canFlagDispute)
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.coral,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _submitting
                            ? null
                            : () => _moderateDispute('flag_dispute'),
                        child: Text(isAr ? 'تحويل لنزاع' : 'Flag Disputed'),
                      ),
                    if (isDisputed)
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: t.isDark
                              ? AdminThemeTokens.warmGold
                              : AdminThemeTokens.deepNavy,
                          foregroundColor: t.isDark
                              ? AdminThemeTokens.deepNavy
                              : Colors.white,
                        ),
                        onPressed: _submitting
                            ? null
                            : () => _moderateDispute(
                                  'resolve_dispute',
                                  target: _disputeTarget,
                                ),
                        child: Text(isAr ? 'حسم النزاع' : 'Resolve Dispute'),
                      ),
                    if (canCancel && !isDisputed)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.coral,
                          side: const BorderSide(color: AppColors.coral),
                        ),
                        onPressed: _submitting
                            ? null
                            : () => _moderateDispute('cancel'),
                        child: Text(isAr ? 'إلغاء الطلب' : 'Cancel Request'),
                      ),
                  ],
                ),
                if (_errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _errorMsg!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: t.textSecondary),
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: Text(isAr ? 'إغلاق' : 'Close'),
        ),
      ],
    );
  }

  Widget _kv(String k, String v) {
    final t = AdminThemeTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 100, maxWidth: 130),
            child: Text(
              k,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              v,
              style: TextStyle(
                color: t.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
