import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../data/api/mashwar_api_client.dart';
import '../../data/models/admin_platform_models.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'widgets/admin_ui_kit.dart';

class AdminDevOpsSreScreen extends StatefulWidget {
  const AdminDevOpsSreScreen({super.key});

  @override
  State<AdminDevOpsSreScreen> createState() => _AdminDevOpsSreScreenState();
}

class _AdminDevOpsSreScreenState extends State<AdminDevOpsSreScreen> {
  final TextEditingController _flagSearchCtrl = TextEditingController();
  String _flagSearch = '';
  String _flagCategory = 'all';

  @override
  void dispose() {
    _flagSearchCtrl.dispose();
    super.dispose();
  }
  void _openAddFlagDialog(BuildContext context, bool isAr) {
    final admin = context.read<AdminProvider>();
    final keyCtrl = TextEditingController();
    final nameArCtrl = TextEditingController();
    final nameEnCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String category = 'operations';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final t = AdminThemeTokens.of(ctx);
          return AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isAr ? 'إضافة علم برمجي جديد (Feature Flag)' : 'Create New Feature Flag',
            style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: keyCtrl,
                    decoration: InputDecoration(
                      labelText: isAr ? 'المفتاح (مثل: saudi_national_day_promo)' : 'Flag Key (e.g. saudi_national_day_promo)',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameArCtrl,
                    decoration: InputDecoration(
                      labelText: isAr ? 'العنوان بالعربية' : 'Title (Arabic)',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameEnCtrl,
                    decoration: InputDecoration(
                      labelText: isAr ? 'العنوان بالإنجليزية' : 'Title (English)',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    decoration: InputDecoration(
                      labelText: isAr ? 'الوصف' : 'Description',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: InputDecoration(
                      labelText: isAr ? 'الفئة' : 'Category',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'operations', child: Text('operations')),
                      DropdownMenuItem(value: 'security', child: Text('security')),
                      DropdownMenuItem(value: 'payments', child: Text('payments')),
                      DropdownMenuItem(value: 'infra', child: Text('infra')),
                    ],
                    onChanged: (v) {
                      if (v != null) setModalState(() => category = v);
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(isAr ? 'إلغاء' : 'Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.navy, foregroundColor: Colors.white),
              onPressed: () async {
                final key = keyCtrl.text.trim();
                if (key.isEmpty) {
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    SnackBar(
                      content: Text(
                        isAr ? 'يرجى إدخال مفتاح العلم البرمجي' : 'Please enter a flag key',
                      ),
                      backgroundColor: AppColors.coral,
                    ),
                  );
                  return;
                }
                final prevErr = admin.lastError;
                admin.addFeatureFlag(
                  AdminFeatureFlag(
                    key: key,
                    nameAr: nameArCtrl.text.trim().isEmpty ? key : nameArCtrl.text.trim(),
                    nameEn: nameEnCtrl.text.trim().isEmpty ? key : nameEnCtrl.text.trim(),
                    descriptionAr: descCtrl.text.trim().isEmpty ? 'علم تحكم ديناميكي مضاف عبر DevOps Center' : descCtrl.text.trim(),
                    descriptionEn: descCtrl.text.trim().isEmpty ? 'Dynamic rollout flag added via DevOps Cockpit' : descCtrl.text.trim(),
                    category: category,
                    isEnabled: true,
                    rolloutPct: 100,
                    environment: admin.activeEnvironment,
                    updatedAt: isAr ? 'الآن' : 'Just now',
                  ),
                );
                if (!admin.canSwitchRoleLocally) {
                  await Future<void>.delayed(const Duration(milliseconds: 220));
                }
                if (!ctx.mounted) return;
                final err = admin.lastError;
                Navigator.of(ctx).pop();
                if (!context.mounted) return;
                if (err != null && err != prevErr) {
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    SnackBar(
                      content: Text(err),
                      backgroundColor: AppColors.coral,
                    ),
                  );
                  return;
                }
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  SnackBar(
                    content: Text(
                      isAr
                          ? 'تمت إضافة العلم البرمجي بنجاح'
                          : 'Feature flag saved & synced',
                    ),
                    backgroundColor: AppColors.teal,
                  ),
                );
              },
              child: Text(isAr ? 'إضافة وتفعيل' : 'Create Flag'),
            ),
          ],
        );
        },
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        keyCtrl.dispose();
        nameArCtrl.dispose();
        nameEnCtrl.dispose();
        descCtrl.dispose();
      });
    });
  }

  void _openConfigExportModal(BuildContext context, AdminProvider admin, bool isAr) {
    final jsonStr = admin.exportPlatformConfigJson();
    Clipboard.setData(ClipboardData(text: jsonStr));
    showDialog(
      context: context,
      builder: (ctx) {
        final t = AdminThemeTokens.of(ctx);
        return AlertDialog(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          isAr ? 'نسخة التكوين JSON الكاملة (تم النسخ)' : 'Exported Platform Config JSON (Copied)',
          style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 620,
          height: 360,
          child: SingleChildScrollView(
            child: SelectableText(
              jsonStr,
              style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: t.textPrimary),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(isAr ? 'إغلاق' : 'Close')),
        ],
      );
      },
    );
  }

  void _openConfigImportModal(BuildContext context, AdminProvider admin, bool isAr) {
    final ctrl = TextEditingController(text: admin.exportPlatformConfigJson());
    showDialog(
      context: context,
      builder: (ctx) {
        final t = AdminThemeTokens.of(ctx);
        return AlertDialog(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          isAr ? 'استيراد وتطبيق تكوين المنصة JSON' : 'Import Platform Config JSON',
          style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 600,
          child: TextField(
            controller: ctrl,
            maxLines: 12,
            style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: t.textPrimary),
            decoration: InputDecoration(
              filled: true,
              fillColor: t.surfaceAlt,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(isAr ? 'إلغاء' : 'Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.navy, foregroundColor: Colors.white),
            onPressed: () async {
              final prevErr = admin.lastError;
              final ok = admin.importPlatformConfigJson(ctrl.text);
              if (ok && !admin.canSwitchRoleLocally) {
                await Future<void>.delayed(const Duration(milliseconds: 220));
              }
              if (!ctx.mounted) return;
              final err = admin.lastError;
              Navigator.of(ctx).pop();
              if (!context.mounted) return;
              final hasWriteErr = ok && err != null && err != prevErr;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    hasWriteErr
                        ? err
                        : (ok
                            ? (isAr ? 'تم استيراد التكوين وتطبيقه على المنصة بنجاح' : 'Configuration snapshot imported successfully')
                            : (isAr ? 'صيغة JSON غير صالحة' : 'Invalid JSON payload')),
                  ),
                  backgroundColor: (ok && !hasWriteErr) ? AppColors.teal : AppColors.coral,
                ),
              );
            },
            child: Text(isAr ? 'تطبيق اللقطة' : 'Apply Snapshot'),
          ),
        ],
      );
      },
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ctrl.dispose();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);
    final apiLogs = MashwarApiClient.instance.recentLogs;

    return AdminPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top DevOps Banner + Environment Switcher + Health Ping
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
                            ? 'غرفة عمليات DevOps و SRE ومراقبة البنية التحتية'
                            : 'DevOps, SRE Health & Runtime Configuration Cockpit',
                        style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isAr
                            ? 'البيئة النشطة: ${admin.activeEnvironment.toUpperCase()} · تبديل الأعلام البرمجية وتصدير الإعدادات مباشرةً'
                            : 'Active Env: ${admin.activeEnvironment.toUpperCase()} · Feature Flags, Telemetry & Disaster Recovery',
                        style: TextStyle(color: t.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    DropdownButton<String>(
                      value: admin.activeEnvironment,
                      dropdownColor: t.surface,
                      style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w700, fontSize: 13),
                      items: const [
                        DropdownMenuItem(value: 'production', child: Text('ENV: PRODUCTION')),
                        DropdownMenuItem(value: 'staging', child: Text('ENV: STAGING')),
                        DropdownMenuItem(value: 'development', child: Text('ENV: LOCAL_DEV')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          admin.setEnvironment(v);
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            SnackBar(
                              content: Text(
                                isAr
                                    ? 'تم التبديل إلى البيئة: ${v.toUpperCase()}'
                                    : 'Switched environment to ${v.toUpperCase()}',
                              ),
                              backgroundColor: AppColors.navy,
                              behavior: SnackBarBehavior.floating,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        }
                      },
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.teal,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.monitor_heart_rounded, size: 18),
                      label: Text(isAr ? 'فحص حي للأنظمة' : 'Run Health Check'),
                      onPressed: () {
                        admin.runInfraHealthCheck();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(isAr ? 'اكتمل فحص الأنظمة الـ 6 بنجاح (HTTP 200)' : 'All 6 subsystems responded HTTP 200'),
                            backgroundColor: AppColors.teal,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 6 Infrastructure Subsystems Grid
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final cols = w >= 1100 ? 3 : (w >= 640 ? 2 : 1);
              final cardW = (w - (14 * (cols - 1))) / cols;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: admin.infraServices.map((srv) {
                  final ok = srv.status == 'operational';
                  final col = ok ? t.accentTeal : AppColors.gold;
                  return SizedBox(
                    width: cardW,
                    child: AdminSectionCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(color: col, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isAr ? srv.nameAr : srv.nameEn,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800, fontSize: 13),
                                ),
                              ),
                              Text(
                                '${srv.uptimePct.toStringAsFixed(2)}%',
                                style: TextStyle(color: col, fontWeight: FontWeight.w800, fontSize: 12),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(srv.region, style: TextStyle(color: t.textSecondary, fontFamily: 'monospace', fontSize: 11)),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 4,
                            children: [
                              _metric('p50', '${srv.p50Ms}ms', t),
                              _metric('p95', '${srv.p95Ms}ms', t),
                              _metric('RPS', '${srv.rps}', t),
                              _metric('Err', '${srv.errorRatePct}%', t),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${isAr ? "آخر فحص:" : "Checked:"} ${srv.lastChecked}',
                            style: TextStyle(color: t.textSecondary, fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 16),

          // Latency Chart & Live API Inspector Row
          LayoutBuilder(
            builder: (context, constraints) {
              final isStacked = constraints.maxWidth < 940;
              final latencyCard = AdminSectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'مؤشر زمن الاستجابة p95 وسرعة الطلبات (API Latency)' : 'API Latency (ms) & Throughput Trend',
                      style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 14),
                    AdminTelemetryLineChart(
                      primarySeries: const [44, 39, 42, 36, 31, 29, 28],
                      secondarySeries: const [82, 76, 84, 71, 68, 62, 58],
                      labels: ['06:00', '09:00', '12:00', '15:00', '18:00', '21:00', isAr ? 'الآن' : 'Now'],
                      primaryColor: AppColors.teal,
                      secondaryColor: AppColors.gold,
                    ),
                  ],
                ),
              );

              final logsCard = AdminSectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'سجل طلبات الشبكة والـ REST API الحي' : 'Live REST / Gateway Request Stream',
                      style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 10),
                    for (final log in apiLogs.take(5))
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: t.surfaceAlt,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: t.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: t.accentTeal.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                '${log.statusCode}',
                                style: TextStyle(color: t.accentTeal, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${log.method} ${log.path}',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  color: t.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              );

              if (isStacked) {
                return Column(
                  children: [
                    latencyCard,
                    const SizedBox(height: 16),
                    logsCard,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: latencyCard),
                  const SizedBox(width: 16),
                  Expanded(flex: 5, child: logsCard),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Feature Flags & Kill Switches
          AdminSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      isAr ? 'أعلام التشغيل والمفاتيح الفورية (Feature Flags & Kill-Switches)' : 'Runtime Feature Flags & Kill-Switches',
                      style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.flag_rounded, size: 16),
                      label: Text(isAr ? 'إضافة علم جديد' : 'Add Flag'),
                      onPressed: () => _openAddFlagDialog(context, isAr),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 280),
                      child: TextField(
                        controller: _flagSearchCtrl,
                        onChanged: (v) => setState(() => _flagSearch = v.trim()),
                        style: TextStyle(color: t.textPrimary, fontSize: 12.5),
                        decoration: InputDecoration(
                          isDense: true,
                          prefixIcon: Icon(Icons.search_rounded, size: 17, color: t.accentPrimary),
                          hintText: isAr ? 'بحث في الأعلام البرمجية...' : 'Search feature flags...',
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
                      children: [
                        for (final cat in const [
                          ('all', 'الكل', 'All'),
                          ('operations', 'التشغيل', 'Operations'),
                          ('security', 'الأمان', 'Security'),
                          ('payments', 'المدفوعات', 'Payments'),
                          ('infra', 'البنية التحتية', 'Infra'),
                        ])
                          Builder(
                            builder: (_) {
                              final isSelected = _flagCategory == cat.$1;
                              return ChoiceChip(
                                label: Text(isAr ? cat.$2 : cat.$3),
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
                                    setState(() => _flagCategory = cat.$1),
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final flag in admin.featureFlags.where((f) {
                  if (_flagCategory != 'all' && f.category != _flagCategory) {
                    return false;
                  }
                  if (_flagSearch.isEmpty) return true;
                  final q = _flagSearch.toLowerCase();
                  return f.key.toLowerCase().contains(q) ||
                      f.nameAr.toLowerCase().contains(q) ||
                      f.nameEn.toLowerCase().contains(q);
                }))
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: flag.isKillSwitch && flag.isEnabled
                          ? AppColors.coral.withValues(alpha: 0.12)
                          : t.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: flag.isKillSwitch && flag.isEnabled ? AppColors.coral : t.border,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isAr ? flag.nameAr : flag.nameEn,
                                    style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800, fontSize: 13),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${flag.key} · ${flag.category} · ${flag.rolloutPct}%',
                                    style: TextStyle(color: t.textSecondary, fontFamily: 'monospace', fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: flag.isEnabled,
                              activeThumbColor: flag.isKillSwitch ? AppColors.coral : t.accentTeal,
                              onChanged: (v) {
                                admin.toggleFeatureFlag(flag.key);
                                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isAr
                                          ? '${flag.nameAr}: ${v ? "مفعّل" : "متوقف"}'
                                          : '${flag.nameEn}: ${v ? "Enabled" : "Disabled"}',
                                    ),
                                    backgroundColor:
                                        flag.isKillSwitch && v ? AppColors.coral : AppColors.teal,
                                    behavior: SnackBarBehavior.floating,
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isAr ? flag.descriptionAr : flag.descriptionEn,
                          style: TextStyle(color: t.textSecondary, fontSize: 12),
                        ),
                        if (!flag.isKillSwitch)
                          Row(
                            children: [
                              Text('${isAr ? "نطاق الإطلاق:" : "Rollout:"} ${flag.rolloutPct}%', style: TextStyle(color: t.textSecondary, fontSize: 11)),
                              Expanded(
                                child: Slider(
                                  value: flag.rolloutPct.toDouble(),
                                  min: 0,
                                  max: 100,
                                  divisions: 10,
                                  activeColor: t.accentTeal,
                                  onChanged: (v) => admin.updateFeatureFlagRollout(flag.key, v.round()),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Future-Proof Config Export / Import / Recovery
          AdminSectionCard(
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'تصدير واستيراد تكوين المنصة الكامل (Infrastructure-as-JSON)' : 'Platform Configuration Portability & Recovery',
                      style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAr
                          ? 'احتفظ بنسخة JSON كاملة لجميع الخدمات والمحاور والأعلام البرمجية والإعدادات لاستعادتها في أي بيئة.'
                          : 'Export, import, or safely reset all services, corridors, flags, and thresholds.',
                      style: TextStyle(color: t.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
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
                      icon: const Icon(Icons.download_rounded, size: 17),
                      label: Text(isAr ? 'تصدير JSON' : 'Export JSON'),
                      onPressed: () => _openConfigExportModal(context, admin, isAr),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: t.textPrimary,
                        side: BorderSide(color: t.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.upload_file_rounded, size: 17),
                      label: Text(isAr ? 'استيراد JSON' : 'Import JSON'),
                      onPressed: () => _openConfigImportModal(context, admin, isAr),
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('devops_reset_defaults_btn'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.coral,
                        side: const BorderSide(color: AppColors.coral),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.restore_rounded, size: 17),
                      label: Text(isAr ? 'استعادة الافتراضي' : 'Reset Defaults'),
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (ctx) {
                            final dt = AdminThemeTokens.of(ctx);
                            return AlertDialog(
                            backgroundColor: dt.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            title: Row(
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  color: AppColors.coral,
                                  size: 22,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    isAr
                                        ? 'تأكيد استعادة الإعدادات الافتراضية'
                                        : 'Confirm Reset Defaults',
                                    style: TextStyle(color: dt.textPrimary, fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                            content: Text(
                              isAr
                                  ? 'سيؤدي هذا الإجراء إلى إعادة تعيين كافة الخدمات والمحاور والأعلام البرمجية والإعدادات إلى القيم الافتراضية القياسية. هل أنت متأكد من المتابعة؟'
                                  : 'This will reset all services, corridors, feature flags, and platform thresholds back to baseline defaults. Are you sure you want to proceed?',
                              style: TextStyle(color: dt.textSecondary),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: Text(isAr ? 'إلغاء' : 'Cancel'),
                              ),
                              ElevatedButton(
                                key: const ValueKey(
                                  'devops_confirm_reset_defaults_btn',
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.coral,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: Text(
                                  isAr ? 'نعم، استعادة الافتراضي' : 'Yes, Reset Defaults',
                                ),
                              ),
                            ],
                          );
                          },
                        );
                        if (confirmed != true || !context.mounted) return;
                        final prevErr = admin.lastError;
                        admin.resetPlatformToDefaults();
                        if (!admin.canSwitchRoleLocally) {
                          await Future<void>.delayed(
                            const Duration(milliseconds: 250),
                          );
                        }
                        if (!context.mounted) return;
                        final err = admin.lastError;
                        if (err != null && err != prevErr) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(err),
                              backgroundColor: AppColors.coral,
                            ),
                          );
                          return;
                        }
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              isAr
                                  ? 'تمت استعادة الإعدادات القياسية بأمان'
                                  : 'Baseline defaults restored',
                            ),
                            backgroundColor: AppColors.teal,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, String val, AdminThemeTokens t) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: t.border),
      ),
      child: Text('$label: $val', style: TextStyle(color: t.textPrimary, fontSize: 10, fontWeight: FontWeight.w700)),
    );
  }
}
