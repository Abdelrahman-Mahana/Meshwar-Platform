import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/admin_platform_models.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'widgets/admin_ui_kit.dart';

class AdminEscrowFinanceScreen extends StatefulWidget {
  const AdminEscrowFinanceScreen({super.key});

  @override
  State<AdminEscrowFinanceScreen> createState() =>
      _AdminEscrowFinanceScreenState();
}

class _AdminEscrowFinanceScreenState extends State<AdminEscrowFinanceScreen> {
  String _statusFilter = 'all';
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Color _escrowColor(String st) {
    switch (st) {
      case 'released':
        return AppColors.teal;
      case 'frozen':
      case 'disputed':
      case 'refunded':
      case 'cancelled':
        return AppColors.coral;
      case 'pending':
      case 'receipt_pending':
      case 'locked':
        return AppColors.gold;
      case 'held':
      case 'in_transit':
      default:
        return AppColors.info;
    }
  }

  String _escrowLabel(String st, bool isAr) {
    switch (st) {
      case 'pending':
        return isAr ? 'قيد الانتظار' : 'Pending';
      case 'held':
        return isAr ? 'محتجز بالضمان' : 'Held';
      case 'locked':
        return isAr ? 'مقفل للتنفيذ' : 'Locked';
      case 'disputed':
        return isAr ? 'متنازع عليه' : 'Disputed';
      case 'frozen':
        return isAr ? 'مجمّد للمراجعة' : 'Frozen';
      case 'released':
        return isAr ? 'تمت التسوية' : 'Released';
      case 'refunded':
        return isAr ? 'مسترد للعميل' : 'Refunded';
      case 'cancelled':
        return isAr ? 'ملغى' : 'Cancelled';
      case 'receipt_pending':
        return isAr ? 'مراجعة الفاتورة' : 'Receipt Review';
      case 'in_transit':
        return isAr ? 'بالطريق (OTP)' : 'In Transit';
      default:
        return isAr ? 'قيد التحقق' : 'Pending Check';
    }
  }

  String _resolveParticipant(
    AdminProvider admin,
    String? uid,
    String rawName,
    bool isAr,
  ) {
    final cleanUid = (uid ?? '').trim();
    final cleanName = rawName.trim();
    if (cleanUid.isNotEmpty) {
      for (final u in admin.users) {
        if (u.id == cleanUid && u.fullName.trim().isNotEmpty) {
          if (cleanName.isEmpty || cleanName == cleanUid) {
            return u.fullName.trim();
          }
          return cleanName;
        }
      }
    }
    if (cleanName.isNotEmpty) return cleanName;
    if (cleanUid.isNotEmpty) return cleanUid;
    return isAr ? 'غير محدد' : 'Unassigned';
  }

  Future<void> _runEscrowMutation({
    required BuildContext dialogCtx,
    required BuildContext parentCtx,
    required AdminProvider admin,
    required VoidCallback mutate,
    required String successMessage,
  }) async {
    final prevErr = admin.lastError;
    mutate();
    if (!admin.canSwitchRoleLocally) {
      await Future<void>.delayed(const Duration(milliseconds: 220));
    }
    if (!dialogCtx.mounted) return;
    final err = admin.lastError;
    if (err != null && err != prevErr) {
      ScaffoldMessenger.maybeOf(parentCtx)?.showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: AppColors.coral,
        ),
      );
      return;
    }
    Navigator.of(dialogCtx).pop();
    ScaffoldMessenger.maybeOf(parentCtx)?.showSnackBar(
      SnackBar(
        content: Text(successMessage),
        backgroundColor: AppColors.teal,
      ),
    );
  }

  void _openEscrowActionModal(
    BuildContext context,
    AdminEscrowLedgerItem item,
    bool isAr,
  ) {
    final admin = context.read<AdminProvider>();
    final noteCtrl = TextEditingController();
    final requesterLabel = _resolveParticipant(
      admin,
      item.requesterId,
      item.requesterName,
      isAr,
    );
    final providerLabel = _resolveParticipant(
      admin,
      item.providerId,
      item.providerName,
      isAr,
    );

    showDialog(
      context: context,
      builder: (ctx) {
        final t = AdminThemeTokens.of(ctx);
        return AlertDialog(
        backgroundColor: t.surface,
        actionsOverflowButtonSpacing: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          '${item.id} · ${isAr ? item.serviceTitleAr : item.serviceTitleEn}',
          style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _kv(
                  t,
                  isAr ? 'طالب الخدمة' : 'Requester',
                  item.requesterId != null &&
                          item.requesterId!.isNotEmpty &&
                          requesterLabel != item.requesterId
                      ? '$requesterLabel (${item.requesterId})'
                      : requesterLabel,
                ),
                _kv(
                  t,
                  isAr ? 'المنفذ' : 'Provider',
                  item.providerId != null &&
                          item.providerId!.isNotEmpty &&
                          providerLabel != item.providerId
                      ? '$providerLabel (${item.providerId})'
                      : providerLabel,
                ),
                _kv(
                  t,
                  isAr ? 'المسار' : 'Corridor',
                  isAr ? item.corridorAr : item.corridorEn,
                ),
                _kv(
                  t,
                  isAr ? 'قناة التسوية' : 'Settlement Channel',
                  item.paymentRail,
                ),
                _kv(
                  t,
                  isAr ? 'الأتعاب + المشتريات' : 'Settlement Total',
                  '${item.totalProtectedQar.toStringAsFixed(0)} ${isAr ? "ر.س" : "SAR"}',
                ),
                _kv(t, isAr ? 'كود الاستلام OTP' : 'Handover OTP', item.otpCode),
                _kv(
                  t,
                  isAr ? 'الحالة الحالية' : 'Current Status',
                  _escrowLabel(item.status, isAr),
                ),
                if (item.notes != null && item.notes!.trim().isNotEmpty)
                  _kv(
                    t,
                    isAr ? 'ملاحظات السجل' : 'Hold Notes',
                    item.notes!,
                  ),
                if ((item.receiptImageUrl != null &&
                        item.receiptImageUrl!.trim().isNotEmpty) ||
                    item.hasReceiptPhoto) ...[
                  const SizedBox(height: 10),
                  Text(
                    isAr
                        ? 'إيصال الشراء / التحويل المرفق:'
                        : 'Attached Receipt / Transfer Proof:',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 6),
                  AdminDocumentThumbnailCard(
                    label: isAr ? 'صورة الفاتورة / الإيصال' : 'Receipt Photo',
                    imageUrl: item.receiptImageUrl,
                    fallbackIcon: Icons.receipt_long_rounded,
                    isAr: isAr,
                    width: 220,
                    height: 132,
                    showCopyButton: true,
                    subtitle: '${item.id} · $requesterLabel -> $providerLabel',
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: isAr
                        ? 'مبرر الإجراء الرقابي'
                        : 'Compliance / Settlement Note',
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
          if ((item.hasReceiptPhoto ||
                  (item.receiptImageUrl != null &&
                      item.receiptImageUrl!.trim().isNotEmpty)) &&
              !item.receiptApproved)
            TextButton(
              onPressed: () => _runEscrowMutation(
                dialogCtx: ctx,
                parentCtx: context,
                admin: admin,
                mutate: () => admin.approveEscrowReceipt(item.id),
                successMessage: isAr
                    ? 'تم اعتماد الفاتورة بنجاح'
                    : 'Receipt approved & persisted',
              ),
              child: Text(isAr ? 'اعتماد الفاتورة' : 'Approve Receipt'),
            ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.coral),
            onPressed: () {
              final reason = noteCtrl.text.trim().isEmpty
                  ? (isAr
                      ? 'تعليق احترازي لحين التحقق'
                      : 'Precautionary hold pending review')
                  : noteCtrl.text.trim();
              _runEscrowMutation(
                dialogCtx: ctx,
                parentCtx: context,
                admin: admin,
                mutate: () => admin.freezeEscrow(item.id, reason),
                successMessage: isAr
                    ? 'تم تجميد التسوية للمراجعة وإشعار الأطراف'
                    : 'Escrow frozen for review & parties notified',
              );
            },
            child: Text(isAr ? 'تعليق للمراجعة' : 'Hold for Review'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.warning),
            onPressed: () {
              final reason = noteCtrl.text.trim().isEmpty
                  ? (isAr
                      ? 'استرداد بناءً على مراجعة المشرف'
                      : 'Refund approved after admin review')
                  : noteCtrl.text.trim();
              _runEscrowMutation(
                dialogCtx: ctx,
                parentCtx: context,
                admin: admin,
                mutate: () => admin.refundEscrow(item.id, reason),
                successMessage: isAr
                    ? 'تم استرداد المبلغ للعميل وتحديث السجل'
                    : 'Escrow refunded to requester & persisted',
              );
            },
            child: Text(isAr ? 'استرداد للعميل' : 'Refund Requester'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.teal,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final note = noteCtrl.text.trim().isEmpty
                  ? (isAr
                      ? 'تسليم موثق وتسوية مباشرة مكتملة'
                      : 'Verified handover & direct settlement confirmed')
                  : noteCtrl.text.trim();
              _runEscrowMutation(
                dialogCtx: ctx,
                parentCtx: context,
                admin: admin,
                mutate: () => admin.releaseEscrow(item.id, note),
                successMessage: isAr
                    ? 'تم إطلاق التسوية وتوثيق العملية بنجاح'
                    : 'Settlement released & parties notified',
              );
            },
            child: Text(isAr ? 'تأكيد التسوية' : 'Confirm Settlement'),
          ),
        ],
      );
      },
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        noteCtrl.dispose();
      });
    });
  }

  Widget _kv(AdminThemeTokens t, String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            k,
            style: TextStyle(color: t.textSecondary, fontSize: 12),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              v,
              textAlign: TextAlign.end,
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

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);

    final q = _searchQuery.toLowerCase();
    final filtered = admin.escrowItems.where((e) {
      bool statusOk = true;
      if (_statusFilter == 'pending') {
        statusOk = e.status == 'pending' || e.status == 'receipt_pending';
      } else if (_statusFilter == 'held') {
        statusOk = e.status == 'held' || e.status == 'in_transit';
      } else if (_statusFilter != 'all') {
        statusOk = e.status == _statusFilter;
      }
      if (!statusOk) return false;
      if (q.isEmpty) return true;
      return e.id.toLowerCase().contains(q) ||
          e.serviceTitleAr.toLowerCase().contains(q) ||
          e.serviceTitleEn.toLowerCase().contains(q) ||
          e.requesterName.toLowerCase().contains(q) ||
          e.providerName.toLowerCase().contains(q) ||
          e.paymentRail.toLowerCase().contains(q) ||
          e.otpCode.toLowerCase().contains(q) ||
          (e.notes ?? '').toLowerCase().contains(q);
    }).toList();

    const statusChips = [
      ('all', 'الكل', 'All'),
      ('pending', 'قيد الانتظار', 'Pending'),
      ('held', 'محتجز', 'Held'),
      ('locked', 'مقفل', 'Locked'),
      ('disputed', 'متنازع عليه', 'Disputed'),
      ('frozen', 'مجمّد', 'Frozen'),
      ('released', 'مسوّى', 'Released'),
      ('refunded', 'مسترد', 'Refunded'),
      ('cancelled', 'ملغى', 'Cancelled'),
    ];

    return AdminPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr
                      ? 'التسوية المباشرة والمالية'
                      : 'Direct Settlement & Finance',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isAr
                      ? 'متابعة التسويات المباشرة (نقداً عند التسليم والتحويل البنكي الموثّق) وإيصالات الشراء ورموز التسليم OTP.'
                      : 'Track direct settlements (Cash on Delivery & Verified Bank Transfer), store receipts, and handover OTPs.',
                  style: TextStyle(color: t.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Financial Direct Settlement KPI Strip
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
                      title: isAr
                          ? 'التسويات قيد التحقق'
                          : 'Pending Settlements',
                      value:
                          '${admin.kpiActiveEscrowHoldQar.toStringAsFixed(0)} ${isAr ? "ر.س" : "SAR"}',
                      deltaText: isAr
                          ? 'محمي بـ OTP والفاتورة'
                          : 'OTP & Receipt Gated',
                      accentColor: t.accentPrimary,
                      icon: Icons.lock_clock_rounded,
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'المبالغ المسوّاة اليوم' : 'Settled Today',
                      value:
                          '${admin.kpiReleasedTodayQar.toStringAsFixed(0)} ${isAr ? "ر.س" : "SAR"}',
                      deltaText: isAr
                          ? 'تسوية مباشرة وموثقة'
                          : 'Direct Verified Settlement',
                      accentColor: t.accentTeal,
                      icon: Icons.verified_rounded,
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr
                          ? 'الطلبات المعلّقة للمراجعة'
                          : 'Held for Review',
                      value:
                          '${admin.kpiFrozenEscrowQar.toStringAsFixed(0)} ${isAr ? "ر.س" : "SAR"}',
                      deltaText: isAr
                          ? 'بانتظار حسم المشرف'
                          : 'Requires Dispute Verdict',
                      accentColor: AppColors.coral,
                      icon: Icons.gavel_rounded,
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title:
                          isAr ? 'صافي عمولات المنصة' : 'Net Platform Take',
                      value:
                          '${admin.kpiNetPlatformCommissionQar.toStringAsFixed(1)} ${isAr ? "ر.س" : "SAR"}',
                      deltaText: isAr
                          ? 'الرسوم التشغيلية المعتمدة'
                          : 'Settled Platform Revenue',
                      accentColor: AppColors.gold,
                      icon: Icons.account_balance_wallet_rounded,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Direct Settlement Transactions Ledger
          AdminSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      isAr
                          ? 'سجل التسويات المباشرة وإيصالات التحويل (#SA)'
                          : 'Direct Settlement & Receipt Audit Ledger (#SA)',
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 280),
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) =>
                            setState(() => _searchQuery = v.trim()),
                        style: TextStyle(color: t.textPrimary, fontSize: 12.5),
                        decoration: InputDecoration(
                          isDense: true,
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            size: 17,
                            color: t.accentPrimary,
                          ),
                          hintText: isAr
                              ? 'ابحث بالمعرف، الأطراف، أو OTP...'
                              : 'Search ID, party, rail, or OTP...',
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
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final st in statusChips)
                      Builder(
                        builder: (_) {
                          final isSelected = _statusFilter == st.$1;
                          return ChoiceChip(
                            label: Text(isAr ? st.$2 : st.$3),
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
                                setState(() => _statusFilter = st.$1),
                          );
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                AdminAdaptiveDataView<AdminEscrowLedgerItem>(
                  items: filtered,
                  minTableWidth: 940,
                  columns: [
                    DataColumn(
                      label: Text(isAr ? 'المعرف' : 'Settlement ID'),
                    ),
                    DataColumn(
                      label: Text(
                        isAr ? 'الخدمة والأطراف' : 'Service & Parties',
                      ),
                    ),
                    DataColumn(label: Text(isAr ? 'القناة' : 'Channel')),
                    DataColumn(
                      label: Text(isAr ? 'القيمة الإجمالية' : 'Total Value'),
                    ),
                    DataColumn(label: Text(isAr ? 'OTP' : 'OTP')),
                    DataColumn(label: Text(isAr ? 'الحالة' : 'Status')),
                    DataColumn(label: Text(isAr ? 'تحكم' : 'Control')),
                  ],
                  buildRow: (item) {
                    final col = _escrowColor(item.status);
                    final reqLabel = _resolveParticipant(
                      admin,
                      item.requesterId,
                      item.requesterName,
                      isAr,
                    );
                    final provLabel = _resolveParticipant(
                      admin,
                      item.providerId,
                      item.providerName,
                      isAr,
                    );
                    final hasReceiptImg = item.receiptImageUrl != null &&
                        item.receiptImageUrl!.trim().isNotEmpty;
                    return DataRow(
                      cells: [
                        DataCell(
                          Text(
                            item.id,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 250),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAr
                                      ? item.serviceTitleAr
                                      : item.serviceTitleEn,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  '$reqLabel -> $provLabel',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: t.textSecondary,
                                  ),
                                ),
                                if (item.notes != null &&
                                    item.notes!.trim().isNotEmpty)
                                  Text(
                                    item.notes!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: t.accentTeal,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            item.paymentRail,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            '${item.totalProtectedQar.toStringAsFixed(0)} ${isAr ? "ر.س" : "SAR"}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: t.textPrimary,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            item.otpCode,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.bold,
                              color: item.otpVerified
                                  ? t.accentTeal
                                  : AppColors.gold,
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
                              color: col.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _escrowLabel(item.status, isAr),
                              style: TextStyle(
                                color: col,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (hasReceiptImg)
                                IconButton(
                                  tooltip: isAr
                                      ? 'معاينة صورة الإيصال'
                                      : 'Preview Receipt Image',
                                  icon: Icon(
                                    Icons.receipt_long_rounded,
                                    size: 18,
                                    color: t.accentTeal,
                                  ),
                                  onPressed: () => showAdminImageLightbox(
                                    context,
                                    imageUrl: item.receiptImageUrl!,
                                    title: isAr
                                        ? 'إيصال التسوية ${item.id}'
                                        : 'Settlement Receipt ${item.id}',
                                    subtitle: '$reqLabel -> $provLabel',
                                    isAr: isAr,
                                  ),
                                ),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: t.textPrimary,
                                  side: BorderSide(color: t.border),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: () =>
                                    _openEscrowActionModal(context, item, isAr),
                                child: Text(
                                  isAr ? 'حسم / إدارة' : 'Manage',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                  buildMobileCard: (ctx, item) {
                    final col = _escrowColor(item.status);
                    final reqLabel = _resolveParticipant(
                      admin,
                      item.requesterId,
                      item.requesterName,
                      isAr,
                    );
                    final provLabel = _resolveParticipant(
                      admin,
                      item.providerId,
                      item.providerName,
                      isAr,
                    );
                    final hasReceiptImg = item.receiptImageUrl != null &&
                        item.receiptImageUrl!.trim().isNotEmpty;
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
                                  item.id,
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w800,
                                    color: t.textPrimary,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: col.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _escrowLabel(item.status, isAr),
                                  style: TextStyle(
                                    color: col,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isAr ? item.serviceTitleAr : item.serviceTitleEn,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$reqLabel -> $provLabel · ${item.paymentRail} · ${item.totalProtectedQar.toStringAsFixed(0)} ${isAr ? "ر.س" : "SAR"}',
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                          if (item.notes != null &&
                              item.notes!.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              item.notes!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.accentTeal,
                                fontSize: 11,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.end,
                            children: [
                              if (hasReceiptImg)
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: t.textPrimary,
                                    side: BorderSide(color: t.border),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.receipt_long_rounded,
                                    size: 15,
                                  ),
                                  onPressed: () => showAdminImageLightbox(
                                    context,
                                    imageUrl: item.receiptImageUrl!,
                                    title: isAr
                                        ? 'إيصال التسوية ${item.id}'
                                        : 'Settlement Receipt ${item.id}',
                                    subtitle: '$reqLabel -> $provLabel',
                                    isAr: isAr,
                                  ),
                                  label: Text(
                                    isAr ? 'الفاتورة' : 'Receipt',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ElevatedButton(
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
                                    _openEscrowActionModal(context, item, isAr),
                                child: Text(
                                  isAr ? 'حسم وإدارة' : 'Manage Settlement',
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
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Saudi Payment Gateways Switchboard
          AdminSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr
                      ? 'قنوات التسوية والدفع السعودية (مدى Mada · STC Pay · Apple Pay · تحويل بنكي · نقداً)'
                      : 'Saudi Settlement Channels (Mada · STC Pay · Apple Pay · Bank Transfer · Cash)',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    final cols = w >= 1020 ? 3 : (w >= 620 ? 2 : 1);
                    final cardW = (w - (12 * (cols - 1))) / cols;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: admin.paymentGateways.map((gw) {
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
                                    Expanded(
                                      child: Text(
                                        isAr ? gw.nameAr : gw.nameEn,
                                        style: TextStyle(
                                          color: t.textPrimary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    Switch(
                                      value: gw.isEnabled,
                                      activeThumbColor: t.accentTeal,
                                      onChanged: (v) {
                                        admin.togglePaymentGateway(gw.id);
                                        ScaffoldMessenger.maybeOf(context)
                                            ?.showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              isAr
                                                  ? '${gw.nameAr}: ${v ? "تم التفعيل" : "تم الإيقاف"}'
                                                  : '${gw.nameEn}: ${v ? "Enabled" : "Disabled"}',
                                            ),
                                            backgroundColor: v
                                                ? AppColors.teal
                                                : AppColors.navy,
                                            behavior: SnackBarBehavior.floating,
                                            duration:
                                                const Duration(seconds: 2),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${isAr ? gw.settlementAr : gw.settlementEn} · Fee ${gw.feePct}% · ${gw.latencyMs}ms (${gw.uptimePct}%)',
                                  style: TextStyle(
                                    color: t.textSecondary,
                                    fontSize: 11,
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
        ],
      ),
    );
  }
}
