import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'widgets/admin_ui_kit.dart';

class AdminAuditLogScreen extends StatefulWidget {
  const AdminAuditLogScreen({super.key});

  @override
  State<AdminAuditLogScreen> createState() => _AdminAuditLogScreenState();
}

class _AdminAuditLogScreenState extends State<AdminAuditLogScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchText = '';
  String _selectedTarget = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _searchText = '';
      _selectedTarget = 'all';
    });
  }

  void _showAuditDetailDialog(
    BuildContext context,
    AdminAuditLogEntry log,
    bool isAr,
  ) {
    showDialog(
      context: context,
      builder: (ctx) {
        final t = AdminThemeTokens.of(ctx);
        return AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            log.action,
            style: TextStyle(
              color: t.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _detailRow(t, isAr ? 'الوقت' : 'Time', log.time),
                  _detailRow(t, isAr ? 'الفاعل' : 'Actor', log.actor),
                  _detailRow(t, isAr ? 'الكائن' : 'Target', log.target),
                  const SizedBox(height: 10),
                  Text(
                    isAr ? 'تفاصيل التغيير (قبل ← بعد):' : 'Change Diff (Before -> After):',
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: t.surfaceAlt,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: t.border),
                    ),
                    child: SelectableText(
                      log.beforeAfter,
                      style: TextStyle(
                        color: t.accentTeal,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton.icon(
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: Text(isAr ? 'نسخ السجل' : 'Copy Record'),
              onPressed: () {
                final payload = const JsonEncoder.withIndent('  ').convert(log.toJson());
                Clipboard.setData(ClipboardData(text: payload));
                Navigator.of(ctx).pop();
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  SnackBar(
                    content: Text(
                      isAr ? 'تم نسخ سجل التدقيق' : 'Audit record copied',
                    ),
                    backgroundColor: AppColors.teal,
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isAr ? 'إغلاق' : 'Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _detailRow(AdminThemeTokens t, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 85,
            child: Text(
              label,
              style: TextStyle(color: t.textSecondary, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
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

  void _copyAuditJson(BuildContext context, List<AdminAuditLogEntry> logs, bool isAr) {
    final jsonStr = const JsonEncoder.withIndent('  ').convert(logs.map((l) => l.toJson()).toList());
    Clipboard.setData(ClipboardData(text: jsonStr));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isAr ? 'تم نسخ ${logs.length} سجل تدقيق بصيغة JSON' : 'Copied ${logs.length} audit records as JSON'),
        backgroundColor: AppColors.teal,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);

    const targetOptions = [
      ('all', 'الكل', 'All', <String>[]),
      ('driver', 'سائق', 'Driver', ['سائق', 'driver', 'provider']),
      ('user', 'مستخدم', 'User', ['مستخدم', 'user']),
      ('ride', 'رحلة', 'Ride', ['رحلة', 'ride']),
      ('dispute', 'بلاغ', 'Dispute', ['بلاغ', 'dispute']),
      ('setting', 'إعداد', 'Setting', ['إعداد', 'setting', 'config']),
      ('escrow', 'التسوية', 'Settlement', ['escrow', 'ضمان', 'settlement', 'payment']),
      ('flag', 'Flag', 'Flag', ['flag', 'علم']),
    ];

    final filteredLogs = admin.auditLogs.where((log) {
      if (_searchText.isNotEmpty) {
        final q = _searchText.toLowerCase();
        if (!log.actor.toLowerCase().contains(q) &&
            !log.action.toLowerCase().contains(q) &&
            !log.target.toLowerCase().contains(q) &&
            !log.beforeAfter.toLowerCase().contains(q)) {
          return false;
        }
      }
      if (_selectedTarget != 'all') {
        final matchedOpt = targetOptions.firstWhere(
          (o) => o.$1 == _selectedTarget,
          orElse: () => targetOptions.first,
        );
        final targetLower = log.target.toLowerCase();
        final actionLower = log.action.toLowerCase();
        final matches = matchedOpt.$4.any(
          (term) => targetLower.contains(term) || actionLower.contains(term),
        );
        if (!matches) return false;
      }
      return true;
    }).toList();

    return AdminPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminSectionCard(
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: TextField(
                    controller: _searchController,
                    style: TextStyle(color: t.textPrimary, fontSize: 13),
                    onChanged: (v) => setState(() => _searchText = v.trim()),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: isAr ? 'بحث في الأحداث، الفاعل، أو القيمة...' : 'Search audit events, actor, or diff...',
                      hintStyle: TextStyle(color: t.textSecondary, fontSize: 12),
                      prefixIcon: Icon(Icons.search_rounded, size: 18, color: t.accentPrimary),
                      filled: true,
                      fillColor: t.surfaceAlt,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: t.border)),
                    ),
                  ),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final opt in targetOptions)
                      Builder(
                        builder: (_) {
                          final isSelected = _selectedTarget == opt.$1;
                          return ChoiceChip(
                            label: Text(isAr ? opt.$2 : opt.$3),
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
                                setState(() => _selectedTarget = opt.$1),
                          );
                        },
                      ),
                    if (_searchText.isNotEmpty || _selectedTarget != 'all')
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: t.accentPrimary,
                        ),
                        onPressed: _resetFilters,
                        child: Text(isAr ? 'إعادة ضبط' : 'Reset'),
                      ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: t.textPrimary,
                        side: BorderSide(color: t.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.copy_all_rounded, size: 16),
                      label: Text(
                        isAr ? 'نسخ JSON' : 'Export JSON',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () => _copyAuditJson(context, filteredLogs, isAr),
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
                AdminAdaptiveDataView<AdminAuditLogEntry>(
                  items: filteredLogs,
                  minTableWidth: 860,
                  columns: [
                    DataColumn(label: Text(isAr ? 'الوقت' : 'Time')),
                    DataColumn(label: Text(isAr ? 'الفاعل' : 'Actor')),
                    DataColumn(label: Text(isAr ? 'الإجراء' : 'Action')),
                    DataColumn(label: Text(isAr ? 'الكائن' : 'Target')),
                    DataColumn(label: Text(isAr ? 'قبل ← بعد' : 'Before -> After')),
                  ],
                  buildRow: (log) => DataRow(
                    cells: [
                      DataCell(Text(log.time, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                      DataCell(Text(log.actor, style: TextStyle(fontWeight: FontWeight.w600, color: t.textPrimary))),
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: t.surfaceMuted,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: t.border),
                          ),
                          child: Text(log.action, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: t.textPrimary)),
                        ),
                      ),
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 180),
                          child: Text(
                            log.target,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                          ),
                        ),
                      ),
                      DataCell(
                        InkWell(
                          onTap: () => _showAuditDetailDialog(context, log, isAr),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 260),
                            child: Text(
                              log.beforeAfter,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  buildMobileCard: (ctx, log) => InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _showAuditDetailDialog(context, log, isAr),
                    child: Container(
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
                            Expanded(child: Text(log.action, style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800, fontSize: 13))),
                            const SizedBox(width: 8),
                            Text(log.time, style: TextStyle(color: t.textSecondary, fontSize: 11)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text('${log.actor} · ${log.target}', style: TextStyle(color: t.textSecondary, fontSize: 11)),
                        const SizedBox(height: 4),
                        Text(log.beforeAfter, style: TextStyle(color: t.accentTeal, fontWeight: FontWeight.w700, fontSize: 12)),
                      ],
                    ),
                  ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.surfaceAlt,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: t.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_rounded, size: 16, color: t.textSecondary),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          isAr
                              ? 'السجل للقراءة فقط ومحمي بالتشفير وغير قابل للتعديل أو الحذف (Append-Only).'
                              : 'Audit trail is append-only, tamper-proof and immutable by regulation.',
                          textAlign: TextAlign.center,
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
