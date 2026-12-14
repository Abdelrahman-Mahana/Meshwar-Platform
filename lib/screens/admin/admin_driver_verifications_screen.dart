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

    final q = _searchQuery.toLowerCase();
    final filteredList = admin.driverRequests.where((r) {
      final matchesTab = _selectedTab == 'all' ||
          (_selectedTab == 'pending' && r.status == 'قيد المراجعة') ||
          (_selectedTab == 'rejected' && r.status == 'مرفوضة') ||
          (_selectedTab == 'approved' && r.status == 'مقبولة');
      if (!matchesTab) return false;
      if (q.isEmpty) return true;
      return r.driverName.toLowerCase().contains(q) ||
          r.qidMasked.toLowerCase().contains(q) ||
          r.governorate.toLowerCase().contains(q) ||
          r.carModel.toLowerCase().contains(q) ||
          r.carPlate.toLowerCase().contains(q);
    }).toList();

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
                          ? 'ابحث بالاسم، الهوية، المنطقة، أو المركبة...'
                          : 'Search driver, ID, region, or vehicle...',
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
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildFilterTab(
                      label: isAr
                          ? 'الكل (${admin.driverRequests.length})'
                          : 'All (${admin.driverRequests.length})',
                      isSelected: _selectedTab == 'all',
                      t: t,
                      onTap: () => setState(() => _selectedTab = 'all'),
                    ),
                    _buildFilterTab(
                      label: isAr
                          ? 'قيد المراجعة ($pendingCount)'
                          : 'Pending ($pendingCount)',
                      isSelected: _selectedTab == 'pending',
                      t: t,
                      onTap: () => setState(() => _selectedTab = 'pending'),
                    ),
                    _buildFilterTab(
                      label: isAr
                          ? 'مرفوضة ($rejectedCount)'
                          : 'Rejected ($rejectedCount)',
                      isSelected: _selectedTab == 'rejected',
                      t: t,
                      onTap: () => setState(() => _selectedTab = 'rejected'),
                    ),
                    _buildFilterTab(
                      label: isAr
                          ? 'مقبولة ($approvedCount)'
                          : 'Approved ($approvedCount)',
                      isSelected: _selectedTab == 'approved',
                      t: t,
                      onTap: () => setState(() => _selectedTab = 'approved'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AdminSectionCard(
            padding: const EdgeInsets.all(14),
            child: filteredList.isEmpty
                ? _buildEmptyState(isAr, t)
                : AdminAdaptiveDataView<AdminDriverVerificationRequest>(
                    items: filteredList,
                    minTableWidth: 860,
                    columns: [
                      DataColumn(label: Text(isAr ? 'السائق' : 'Driver')),
                      DataColumn(label: Text(isAr ? 'الهوية / الإقامة' : 'Saudi ID / Iqama')),
                      DataColumn(label: Text(isAr ? 'المنطقة' : 'Region')),
                      DataColumn(label: Text(isAr ? 'المركبة' : 'Vehicle')),
                      DataColumn(label: Text(isAr ? 'المدة' : 'Wait')),
                      DataColumn(label: Text(isAr ? 'الحالة' : 'Status')),
                      DataColumn(label: Text(isAr ? 'الإجراء' : 'Action')),
                    ],
                    buildRow: (req) {
                      final bType = req.status == 'مقبولة'
                          ? BadgeType.verified
                          : (req.status == 'مرفوضة'
                              ? BadgeType.rejected
                              : BadgeType.pending);
                      return DataRow(
                        cells: [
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
                      final bType = req.status == 'مقبولة'
                          ? BadgeType.verified
                          : (req.status == 'مرفوضة'
                              ? BadgeType.rejected
                              : BadgeType.pending);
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
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.navy : t.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? AppColors.navy : t.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : t.textPrimary,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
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
