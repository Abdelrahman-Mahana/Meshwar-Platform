import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/admin_platform_models.dart';
import '../../data/services/firebase_firestore_service.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'widgets/admin_ui_kit.dart';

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

  Color _statusColor(String st) {
    switch (st) {
      case 'contacted':
        return AppColors.teal;
      case 'archived':
        return AppColors.textSecondary;
      default:
        return AppColors.coral;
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
            style: TextStyle(
              color: t.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          content: Text(
            isAr
                ? 'سيتم حذف طلب "${item.fullName}" نهائياً من قاعدة البيانات وتسجيل العملية في سجل التدقيق.'
                : 'Permanently deletes inquiry from "${item.fullName}" in Firestore and logs an audit entry.',
            style: TextStyle(color: t.textSecondary, fontSize: 13),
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
          title: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _statusColor(item.status).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.mark_email_read_outlined,
                  size: 18,
                  color: _statusColor(item.status),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      '#${item.shortRef} · ${_statusLabel(item.status, isAr)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _statusColor(item.status),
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
            constraints: const BoxConstraints(maxWidth: 540),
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
                              style: TextStyle(
                                color: t.textSecondary,
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                              ),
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
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 12.5,
                            height: 1.45,
                          ),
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
                            'mailto:${item.email}?subject=${Uri.encodeComponent('RAFEEQAK KSA — Follow-up (#${item.shortRef})')}',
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
                    style: TextStyle(color: t.textPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: isAr
                          ? 'ملاحظات المتابعة الإدارية'
                          : 'Admin Follow-up Notes',
                      hintText: isAr
                          ? 'تُحفظ بشكل مستقل دون المساس برسالة الزائر...'
                          : 'Stored separately without modifying visitor message...',
                      filled: true,
                      fillColor: t.surfaceAlt,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actionsOverflowButtonSpacing: 8,
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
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
            width: 112,
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText(
              value,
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
    final archivedCount =
        admin.inquiries.where((inq) => inq.status == 'archived').length;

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
                        style: TextStyle(
                          color: t.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isAr
                            ? 'سجل الطلبات المباشر · تنبيه فوري إلى: info@mashwar.sa · +966 11 400 9999'
                            : 'Live Operational Records · Ops Alert: info@mashwar.sa · +966 11 400 9999',
                        style: TextStyle(color: t.textSecondary, fontSize: 12),
                      ),
                      if (admin.inquiriesSyncStatus != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          admin.inquiriesSyncStatus!,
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
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 600;
                    final searchField = TextField(
                      controller: _searchCtrl,
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: t.surfaceAlt,
                        prefixIcon:
                            Icon(Icons.search_rounded, size: 18, color: t.accentPrimary),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                tooltip: isAr ? 'مسح البحث' : 'Clear search',
                                icon: const Icon(Icons.close_rounded, size: 16),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() {});
                                },
                              )
                            : null,
                        hintText: isAr
                            ? 'ابحث بالاسم، البريد، الجهة أو #REF'
                            : 'Search name, email, org or #REF',
                        hintStyle: TextStyle(color: t.textSecondary, fontSize: 12.5),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: t.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: t.border),
                        ),
                      ),
                    );
                    final filterChips = Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final st in [
                          ('all', 'الكل (${admin.inquiries.length})', 'All (${admin.inquiries.length})'),
                          ('new', 'جديد (${admin.newInquiriesCount})', 'New (${admin.newInquiriesCount})'),
                          ('contacted', 'تم التواصل ($contactedCount)', 'Contacted ($contactedCount)'),
                          ('archived', 'مؤرشف ($archivedCount)', 'Archived ($archivedCount)'),
                        ])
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
                    );

                    if (isNarrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          searchField,
                          const SizedBox(height: 10),
                          filterChips,
                        ],
                      );
                    }
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(width: 300, child: searchField),
                        filterChips,
                      ],
                    );
                  },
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
                    final col = _statusColor(item.status);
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
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  item.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: t.accentTeal,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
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
                              style: const TextStyle(fontSize: 12),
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
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11.5,
                                  ),
                                ),
                                if (item.notes.trim().isNotEmpty)
                                  Text(
                                    item.notes,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: t.textSecondary,
                                      fontSize: 11,
                                    ),
                                  )
                                else if (item.pageUrl.trim().isNotEmpty)
                                  Text(
                                    item.pageUrl,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: t.textSecondary,
                                      fontSize: 10.5,
                                    ),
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
                                onPressed: () =>
                                    _openInquiryDialog(context, item, isAr),
                                child: Text(
                                  isAr ? 'تفاصيل / رد' : 'View / Reply',
                                  style: const TextStyle(fontSize: 12),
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
                    final col = _statusColor(item.status);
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
                                  '#${item.shortRef}',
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
                                  color: col.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _statusLabel(item.status, isAr),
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
                            '${item.fullName} · ${item.organization}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.email +
                                (item.phone.isEmpty ? '' : ' · ${item.phone}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.accentTeal,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.inquiryType,
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (item.notes.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              item.notes,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: 11.5,
                              ),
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
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.navy,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () =>
                                    _openInquiryDialog(context, item, isAr),
                                child: Text(
                                  isAr ? 'تفاصيل / حالة' : 'Manage',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.coral,
                                  side:
                                      const BorderSide(color: AppColors.coral),
                                ),
                                onPressed: () =>
                                    _confirmDeleteInquiry(context, item, isAr),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 15,
                                ),
                                label: Text(
                                  isAr ? 'حذف' : 'Delete',
                                  style: const TextStyle(fontSize: 11),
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
