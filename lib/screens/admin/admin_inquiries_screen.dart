import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../data/models/admin_platform_models.dart';
import '../../data/services/firebase_firestore_service.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'widgets/admin_ui_kit.dart';
import '../../core/theme/app_theme.dart';

class AdminInquiriesScreen extends StatefulWidget {
  @visibleForTesting
  static Future<bool> Function(Uri uri, {LaunchMode mode})? debugUrlLauncher;

  const AdminInquiriesScreen({super.key});

  @override
  State<AdminInquiriesScreen> createState() => _AdminInquiriesScreenState();
}

class _AdminInquiriesScreenState extends State<AdminInquiriesScreen> {
  static const String _firestoreConsoleUrl =
      'https://console.firebase.google.com/project/${FirebaseConfig.projectId}/firestore/databases/-default-/data/~2F${FirestoreCollections.investorInquiries}';

  final TextEditingController _searchCtrl = TextEditingController();
  String _statusFilter = 'all';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _copyText(BuildContext context, String value, String feedback) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(feedback),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _launchExternal(
    BuildContext context,
    Uri uri, {
    required String fallbackMessage,
    LaunchMode mode = LaunchMode.platformDefault,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    bool launched = false;
    try {
      final override = AdminInquiriesScreen.debugUrlLauncher;
      launched = override != null
          ? await override(uri, mode: mode)
          : await launchUrl(uri, mode: mode);
    } catch (_) {
      launched = false;
    }
    if (!launched) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(fallbackMessage),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Color _statusColor(String st, AdminThemeTokens t) {
    switch (st) {
      case 'contacted':
        return t.accentTeal;
      case 'archived':
        return t.textSecondary;
      default:
        return t.accentCoral;
    }
  }

  String _statusLabel(String st, bool isAr) {
    switch (st) {
      case 'contacted':
        return isAr ? 'تم التواصل' : 'Contacted';
      case 'archived':
        return isAr ? 'مؤرشف' : 'Archived';
      default:
        return isAr ? 'جديد' : 'New';
    }
  }

  Future<void> _confirmDeleteInquiry(
    BuildContext context,
    AdminInvestorInquiry item,
    bool isAr,
  ) async {
    final admin = context.read<AdminProvider>();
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
            isAr
                ? 'تأكيد حذف الرسالة #${item.shortRef}'
                : 'Confirm Delete Inquiry #${item.shortRef}',
            style: AppTypography.cardTitle(color: t.textPrimary),
          ),
          content: Text(
            isAr
                ? 'سيتم حذف طلب "${item.fullName}" نهائياً من قاعدة البيانات وتسجيل العملية في سجل التدقيق.'
                : 'Permanently deletes inquiry from "${item.fullName}" in Firestore and logs an audit entry.',
            style: AppTypography.cardBody(color: t.textSecondary),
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
              child: Text(isAr ? 'حذف نهائي' : 'Delete Inquiry'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    final ok = await admin.deleteInquiry(item.id);
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (isAr
                  ? 'تم حذف الرسالة نهائياً'
                  : 'Inquiry permanently deleted')
              : (admin.lastError ??
                  (isAr
                      ? 'تعذّر حذف الرسالة من قاعدة البيانات'
                      : 'Failed to delete inquiry')),
        ),
        backgroundColor: ok ? AppColors.teal : AppColors.coral,
      ),
    );
  }

  Future<void> _saveInquiryUpdate({
    required BuildContext dialogCtx,
    required BuildContext parentCtx,
    required AdminProvider admin,
    required String inquiryId,
    required String newStatus,
    required String adminNotes,
    required bool isAr,
  }) async {
    final prevErr = admin.lastError;
    await admin.updateInquiryStatus(
      inquiryId,
      newStatus,
      adminNotes: adminNotes,
    );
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
        content: Text(
          isAr
              ? 'تم حفظ حالة الطلب وملاحظات المتابعة الإدارية'
              : 'Inquiry status & admin follow-up notes saved',
        ),
        backgroundColor: AppColors.teal,
      ),
    );
  }

  void _openInquiryDialog(
    BuildContext context,
    AdminInvestorInquiry item,
    bool isAr,
  ) {
    final admin = context.read<AdminProvider>();
    // Bind ONLY to `item.adminNotes` so visitor's original `item.notes` stays 100% read-only!
    final noteCtrl = TextEditingController(text: item.adminNotes);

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
            '#${item.shortRef} · ${item.fullName}',
            style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 540,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _kv(
                    t,
                    isAr ? 'الجهة / الصندوق' : 'Organization',
                    item.organization,
                  ),
                  _kv(t, isAr ? 'البريد الإلكتروني' : 'Email', item.email),
                  _kv(
                    t,
                    isAr ? 'الهاتف / واتساب' : 'Phone',
                    item.phone.isEmpty ? '—' : item.phone,
                  ),
                  _kv(t, isAr ? 'نوع الطلب' : 'Inquiry Type', item.inquiryType),
                  _kv(
                    t,
                    isAr ? 'المصدر / اللغة' : 'Source / Lang',
                    '${item.source} (${item.lang.toUpperCase()})',
                  ),
                  _kv(
                    t,
                    isAr ? 'رابط الصفحة' : 'Page URL',
                    item.pageUrl.trim().isEmpty ? '—' : item.pageUrl,
                  ),
                  _kv(t, isAr ? 'وقت الإرسال' : 'Submitted', item.createdAtIso),
                  const SizedBox(height: 8),
                  // Read-Only Visitor Original Message Box
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: t.surfaceAlt,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: t.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 14,
                              color: t.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isAr
                                  ? 'رسالة الزائر الأصلية (للقراءة فقط)'
                                  : 'Visitor Original Message (Read-Only)',
                              style: AppTypography.tileTitle(color: t.textSecondary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SelectableText(
                          item.notes.trim().isEmpty
                              ? (isAr
                                  ? 'لم يرفق الزائر رسالة نصية إضافية.'
                                  : 'No visitor message submitted.')
                              : item.notes,
                          style: AppTypography.bodySmall(color: t.textPrimary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        key: const ValueKey('admin_inquiry_mailto_btn'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _launchExternal(
                          context,
                          Uri.parse(
                            'mailto:${item.email}?subject=${Uri.encodeComponent('MASHWAR KSA — Follow-up (#${item.shortRef})')}',
                          ),
                          fallbackMessage: isAr
                              ? 'لا يوجد تطبيق بريد افتراضي. راسل ${item.email} مباشرة.'
                              : 'No mail client configured. Email ${item.email} directly.',
                        ),
                        icon: const Icon(Icons.send_rounded, size: 15),
                        label: Text(isAr ? 'مراسلة بالبريد' : 'Send Email'),
                      ),
                      if (item.phone.trim().isNotEmpty)
                        OutlinedButton.icon(
                          key: const ValueKey('admin_inquiry_call_btn'),
                          onPressed: () {
                            final digits = item.phone.replaceAll(
                              RegExp(r'[^0-9+]'),
                              '',
                            );
                            final dialTarget = digits.startsWith('+')
                                ? digits
                                : (digits.startsWith('0') && digits.length == 10
                                    ? '+966${digits.substring(1)}'
                                    : (digits.length == 9 ? '+966$digits' : digits));
                            _launchExternal(
                              context,
                              Uri(scheme: 'tel', path: dialTarget),
                              fallbackMessage: isAr
                                  ? 'لا يدعم هذا الجهاز الاتصال المباشر ($dialTarget).'
                                  : 'Phone dialer unavailable on this device ($dialTarget).',
                            );
                          },
                          icon: const Icon(
                            Icons.phone_in_talk_rounded,
                            size: 15,
                          ),
                          label: Text(isAr ? 'اتصال هاتفي' : 'Call Phone'),
                        ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(textStyle: AppTypography.label(color: context.mwText)),
                        onPressed: () => _copyText(
                          context,
                          item.email,
                          isAr
                              ? 'تم نسخ البريد: ${item.email}'
                              : 'Copied email: ${item.email}',
                        ),
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: Text(isAr ? 'نسخ البريد' : 'Copy Email'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: isAr
                          ? 'ملاحظات المتابعة الإدارية (adminNotes)'
                          : 'Admin Follow-up Notes (adminNotes)',
                      hintText: isAr
                          ? 'تُحفظ بشكل مستقل دون المساس برسالة الزائر...'
                          : 'Stored separately without modifying visitor message...',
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
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: AppColors.coral),
              icon: const Icon(Icons.delete_outline_rounded, size: 16),
              label: Text(isAr ? 'حذف' : 'Delete'),
              onPressed: () {
                Navigator.of(ctx).pop();
                _confirmDeleteInquiry(context, item, isAr);
              },
            ),
            TextButton(
              onPressed: () => _saveInquiryUpdate(
                dialogCtx: ctx,
                parentCtx: context,
                admin: admin,
                inquiryId: item.id,
                newStatus: 'archived',
                adminNotes: noteCtrl.text.trim(),
                isAr: isAr,
              ),
              child: Text(isAr ? 'أرشفة' : 'Archive'),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.warning),
              onPressed: () => _saveInquiryUpdate(
                dialogCtx: ctx,
                parentCtx: context,
                admin: admin,
                inquiryId: item.id,
                newStatus: 'new',
                adminNotes: noteCtrl.text.trim(),
                isAr: isAr,
              ),
              child: Text(isAr ? 'إبقاء كجديد' : 'Mark New'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.teal,
                foregroundColor: Colors.white,
              ),
              onPressed: () => _saveInquiryUpdate(
                dialogCtx: ctx,
                parentCtx: context,
                admin: admin,
                inquiryId: item.id,
                newStatus: 'contacted',
                adminNotes: noteCtrl.text.trim(),
                isAr: isAr,
              ),
              child: Text(isAr ? 'تم التواصل' : 'Mark Contacted'),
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

  Widget _kv(AdminThemeTokens t, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 128,
            child: Text(
              label,
              style: AppTypography.bodySmall(color: t.textSecondary),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: AppTypography.label(color: t.textPrimary),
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
    final query = _searchCtrl.text.trim().toLowerCase();

    final filtered = admin.inquiries.where((inq) {
      if (_statusFilter != 'all' && inq.status != _statusFilter) return false;
      if (query.isEmpty) return true;
      return inq.fullName.toLowerCase().contains(query) ||
          inq.organization.toLowerCase().contains(query) ||
          inq.email.toLowerCase().contains(query) ||
          inq.inquiryType.toLowerCase().contains(query) ||
          inq.notes.toLowerCase().contains(query) ||
          inq.shortRef.toLowerCase().contains(query);
    }).toList();

    final contactedCount =
        admin.inquiries.where((inq) => inq.status == 'contacted').length;

    return AdminPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Firebase Project & Alert Pipeline Banner
          AdminSectionCard(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 660),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr
                            ? 'صندوق تواصل المستثمرين والشركاء — السجل السحابي المباشر'
                            : 'Investor & Partner Inquiries — Live Cloud Inbox',
                        style: AppTypography.cardTitle(color: t.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isAr
                            ? 'سجل الطلبات المباشر · تنبيه فوري إلى: info@mashwar.sa · +966 11 400 9999'
                            : 'Live Operational Records · Ops Alert: info@mashwar.sa · +966 11 400 9999',
                        style: AppTypography.bodySmall(color: t.textSecondary),
                      ),
                      if (admin.inquiriesSyncStatus != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          admin.inquiriesSyncStatus!,
                          style: AppTypography.label(color: t.accentTeal),
                        ),
                      ],
                    ],
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.teal,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: admin.isSyncingInquiries
                          ? null
                          : () => admin.syncInquiriesFromFirestore(),
                      icon: admin.isSyncingInquiries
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
                    OutlinedButton.icon(
                      key: const ValueKey('admin_open_firestore_console_btn'),
                      onPressed: () => _launchExternal(
                        context,
                        Uri.parse(_firestoreConsoleUrl),
                        mode: LaunchMode.externalApplication,
                        fallbackMessage: isAr
                            ? 'تعذّر فتح لوحة السجلات السحابية تلقائياً.'
                            : 'Unable to open Cloud Records Console externally.',
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: Text(
                        isAr
                            ? 'فتح لوحة السجلات السحابية'
                            : 'Open Cloud Records Console',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _copyText(
                        context,
                        _firestoreConsoleUrl,
                        isAr
                            ? 'تم نسخ رابط السجلات السحابية المباشر'
                            : 'Copied direct Cloud Records URL',
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: Text(
                        isAr ? 'نسخ رابط السجلات' : 'Copy Records URL',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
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
                      title: isAr ? 'إجمالي الطلبات' : 'Total Inquiries',
                      value: '${admin.inquiries.length}',
                      deltaText:
                          isAr ? 'مزامنة سحابية مباشرة' : 'Live Cloud Sync',
                      accentColor: t.accentPrimary,
                      icon: Icons.inbox_rounded,
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'بانتظار المتابعة' : 'New / Unread',
                      value: '${admin.newInquiriesCount}',
                      deltaText:
                          isAr ? 'تتطلب رداً مباشراً' : 'Requires Ops Reply',
                      accentColor: AppColors.coral,
                      icon: Icons.mark_email_unread_rounded,
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'تم التواصل معهم' : 'Contacted',
                      value: '$contactedCount',
                      deltaText:
                          isAr ? 'تم الرد بالبريد' : 'Replied via Email',
                      accentColor: t.accentTeal,
                      icon: Icons.mark_email_read_rounded,
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'بريد العمليات' : 'Operations Inbox',
                      value: isAr ? 'نشط' : 'Active',
                      deltaText: 'info@mashwar.sa · +966 11 400 9999',
                      accentColor: AppColors.gold,
                      icon: Icons.alternate_email_rounded,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Search, Filter & Inquiries Ledger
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
                    SizedBox(
                      width: 280,
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          isDense: true,
                          prefixIcon:
                              const Icon(Icons.search_rounded, size: 18),
                          hintText: isAr
                              ? 'ابحث بالاسم، البريد، الجهة أو #REF'
                              : 'Search name, email, org or #REF',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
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
                          {'k': 'new', 'ar': 'جديد', 'en': 'New'},
                          {'k': 'contacted', 'ar': 'تم التواصل', 'en': 'Contacted'},
                          {'k': 'archived', 'ar': 'مؤرشف', 'en': 'Archived'},
                        ])
                          ChoiceChip(
                            label: Text(isAr ? st['ar']! : st['en']!),
                            labelStyle: AppTypography.label(
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? (_statusFilter == st['k']
                                      ? Theme.of(context).colorScheme.onSecondaryContainer
                                      : Theme.of(context).colorScheme.onSurfaceVariant)
                                  : (_statusFilter == st['k'] ? Colors.white : AppColors.navy),
                            ),
                            checkmarkColor: Theme.of(context).brightness == Brightness.light
                                ? Colors.white
                                : null,
                            selected: _statusFilter == st['k'],
                            onSelected: (_) =>
                                setState(() => _statusFilter = st['k']!),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                AdminAdaptiveDataView<AdminInvestorInquiry>(
                  items: filtered,
                  minTableWidth: 1020,
                  columns: [
                    DataColumn(label: Text(isAr ? 'المرجع' : 'Ref')),
                    DataColumn(
                      label: Text(isAr ? 'المرسل والبريد' : 'Contact & Email'),
                    ),
                    DataColumn(label: Text(isAr ? 'الجهة' : 'Organization')),
                    DataColumn(
                      label: Text(
                        isAr ? 'نوع الطلب والرسالة' : 'Type & Visitor Message',
                      ),
                    ),
                    DataColumn(label: Text(isAr ? 'الحالة' : 'Status')),
                    DataColumn(label: Text(isAr ? 'إجراء' : 'Actions')),
                  ],
                  buildRow: (item) {
                    final col = _statusColor(item.status, t);
                    return DataRow(
                      cells: [
                        DataCell(
                          Text(
                            '#${item.shortRef}',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 210),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.label(color: t.textPrimary),
                                ),
                                Text(
                                  item.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.tileCaption(color: t.accentTeal),
                                ),
                              ],
                            ),
                          ),
                        ),
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 150),
                            child: Text(
                              item.organization,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodySmall(color: t.textPrimary),
                            ),
                          ),
                        ),
                        DataCell(
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 260),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.inquiryType,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.label(color: t.textPrimary),
                                ),
                                if (item.notes.trim().isNotEmpty)
                                  Text(
                                    item.notes,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.tileCaption(color: t.textSecondary),
                                  )
                                else if (item.pageUrl.trim().isNotEmpty)
                                  Text(
                                    item.pageUrl,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.tileCaption(color: t.textSecondary),
                                  ),
                              ],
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
                              _statusLabel(item.status, isAr),
                              style: AppTypography.label(color: col),
                            ),
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: isAr ? 'نسخ البريد' : 'Copy Email',
                                onPressed: () => _copyText(
                                  context,
                                  item.email,
                                  isAr
                                      ? 'تم نسخ ${item.email}'
                                      : 'Copied ${item.email}',
                                ),
                                icon: const Icon(Icons.copy_rounded, size: 17),
                              ),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(textStyle: AppTypography.label(color: context.mwText)),
                                onPressed: () =>
                                    _openInquiryDialog(context, item, isAr),
                                child: Text(
                                  isAr ? 'تفاصيل / رد' : 'View / Reply',
                                ),
                              ),
                              IconButton(
                                tooltip:
                                    isAr ? 'حذف الرسالة' : 'Delete Inquiry',
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: AppColors.coral,
                                ),
                                onPressed: () =>
                                    _confirmDeleteInquiry(context, item, isAr),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                  buildMobileCard: (ctx, item) {
                    final col = _statusColor(item.status, t);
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
                              Text(
                                '#${item.shortRef}',
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w800,
                                  color: t.textPrimary,
                                ),
                              ),
                              const Spacer(),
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
                                  _statusLabel(item.status, isAr),
                                  style: AppTypography.label(color: col),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${item.fullName} · ${item.organization}',
                            style: AppTypography.cardMeta(color: t.textPrimary),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.email +
                                (item.phone.isEmpty ? '' : ' · ${item.phone}'),
                            style: AppTypography.label(color: t.accentTeal),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.inquiryType,
                            style: AppTypography.label(color: t.textSecondary),
                          ),
                          if (item.notes.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              item.notes,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodySmall(color: t.textPrimary),
                            ),
                          ],
                          if (item.pageUrl.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              item.pageUrl,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.textSecondary,
                                fontSize: 10.5,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(textStyle: AppTypography.label(color: context.mwText)),
                                onPressed: () => _copyText(
                                  context,
                                  item.email,
                                  isAr
                                      ? 'تم نسخ ${item.email}'
                                      : 'Copied ${item.email}',
                                ),
                                icon: const Icon(Icons.copy_rounded, size: 15),
                                label: Text(
                                  isAr ? 'نسخ البريد' : 'Copy Email',
                                ),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  textStyle: AppTypography.label(color: context.mwText),
                                  backgroundColor: AppColors.navy,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () =>
                                    _openInquiryDialog(context, item, isAr),
                                child: Text(
                                  isAr ? 'تفاصيل / حالة' : 'Manage',
                                ),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  textStyle: AppTypography.label(color: context.mwText),
                                  foregroundColor: t.accentCoral,
                                  side: BorderSide(color: t.accentCoral),
                                ),
                                onPressed: () =>
                                    _confirmDeleteInquiry(context, item, isAr),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 15,
                                ),
                                label: Text(
                                  isAr ? 'حذف' : 'Delete',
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
        ],
      ),
    );
  }
}
