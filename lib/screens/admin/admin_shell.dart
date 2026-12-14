import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'admin_audit_log_screen.dart';
import 'admin_corridors_geo_screen.dart';
import 'admin_dashboard_screen.dart';
import 'admin_devops_sre_screen.dart';
import 'admin_disputes_screen.dart';
import 'admin_driver_verifications_screen.dart';
import 'admin_escrow_finance_screen.dart';
import 'admin_inquiries_screen.dart';
import 'admin_login_screen.dart';
import 'admin_rides_parcels_screen.dart';
import 'admin_services_catalog_screen.dart';
import 'admin_settings_screen.dart';
import 'admin_staff_screen.dart';
import 'admin_users_screen.dart';
import 'admin_worksite_ops_screen.dart';
import 'widgets/admin_ui_kit.dart';

class AdminShell extends StatefulWidget {
  final int initialIndex;
  const AdminShell({super.key, this.initialIndex = 0});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  late int _selectedIndex;
  bool _isRefreshing = false;

  static const List<({String groupAr, String groupEn, List<int> indices})>
      _sidebarGroups = [
    (
      groupAr: 'القيادة والعمليات',
      groupEn: 'Command & Operations',
      indices: [0, 3, 13, 4],
    ),
    (
      groupAr: 'المستخدمون والتواصل',
      groupEn: 'Users & Comms',
      indices: [2, 1, 12, 6],
    ),
    (
      groupAr: 'الخدمات والخرائط',
      groupEn: 'Services & Maps',
      indices: [9, 8],
    ),
    (
      groupAr: 'المالية والتحكم',
      groupEn: 'Finance & Control',
      indices: [10, 5, 11, 7],
    ),
  ];

  static const Map<int, IconData> _moduleIcons = {
    0: Icons.dashboard_rounded,
    1: Icons.verified_user_rounded,
    2: Icons.people_alt_rounded,
    3: Icons.directions_car_rounded,
    4: Icons.report_problem_rounded,
    5: Icons.settings_suggest_rounded,
    6: Icons.badge_rounded,
    7: Icons.receipt_long_rounded,
    8: Icons.grid_view_rounded,
    9: Icons.map_rounded,
    10: Icons.account_balance_wallet_rounded,
    11: Icons.terminal_rounded,
    12: Icons.mark_email_unread_rounded,
    13: Icons.engineering_rounded,
  };

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
  }

  Future<void> _handleRefresh(AdminProvider admin, bool isAr) async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    try {
      await Future.wait([
        admin.syncWorksiteOpsFromFirestore(),
        admin.syncInquiriesFromFirestore(),
      ]).timeout(const Duration(seconds: 6));
    } catch (_) {
      // Non-blocking: keep UI responsive even on offline/mock mode.
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'تم تحديث بيانات لوحة القيادة بنجاح' : 'Command center data refreshed',
            ),
            backgroundColor: AdminThemeTokens.saudiEmerald,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _navigateToModule(int index, AdminProvider admin, bool isAr, {bool closeDrawer = false}) {
    if (!admin.canAccessMenu(index)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'هذه الشاشة مقصورة على أدوار إدارية أخرى وفق سياسة الصلاحيات.'
                : 'Access restricted for your current staff role.',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    setState(() => _selectedIndex = index);
    if (closeDrawer) {
      Navigator.of(context).pop();
    }
  }

  void _openSpotlight(BuildContext context, AdminProvider admin, bool isAr) {
    showDialog(
      context: context,
      builder: (_) => AdminCommandPaletteDialog(
        onNavigate: (idx) => _navigateToModule(idx, admin, isAr),
      ),
    );
  }

  void _showNotificationsDialog(BuildContext context, AdminProvider admin, bool isAr) {
    final pendingDrivers =
        admin.driverRequests.where((r) => r.status == 'قيد المراجعة').length;
    final openDisputes =
        admin.disputes.where((d) => d.status == 'مفتوح').length;
    final pendingSupplyKyc = admin.pendingVerificationsCount;
    final pendingTransferProofs = admin.pendingPaymentProofsCount;
    final supplyTotal = pendingSupplyKyc + pendingTransferProofs;
    final newInquiries = admin.newInquiriesCount;
    final heldEscrows = admin.escrowItems
        .where(
          (e) =>
              e.status == 'frozen' ||
              e.status == 'disputed' ||
              e.status == 'held' ||
              e.status == 'pending' ||
              e.status == 'receipt_pending',
        )
        .length;
    final totalActiveAlerts =
        pendingDrivers + openDisputes + supplyTotal + newInquiries + heldEscrows;
    final recentAudits = admin.auditLogs.take(4).toList();

    final alertItems = <({
      IconData icon,
      Color color,
      String badge,
      String title,
      String subtitle,
      int targetModule,
    })>[
      if (pendingDrivers > 0)
        (
          icon: Icons.verified_user_rounded,
          color: const Color(0xFFD97706),
          badge: '$pendingDrivers',
          title: isAr
              ? 'طلبات توثيق السائقين (KYC)'
              : 'Pending Driver KYC',
          subtitle: isAr
              ? '$pendingDrivers طلب بانتظار مراجعة الهوية الوطنية / الإقامة والرخصة'
              : '$pendingDrivers requests awaiting Saudi ID / Iqama & license review',
          targetModule: 1,
        ),
      if (openDisputes > 0)
        (
          icon: Icons.report_problem_rounded,
          color: AppColors.coral,
          badge: '$openDisputes',
          title: isAr ? 'البلاغات والنزاعات المفتوحة' : 'Open Disputes',
          subtitle: isAr
              ? '$openDisputes نزاع مفتوح يتطلب مراجعة وحسماً فورياً'
              : '$openDisputes open disputes requiring immediate arbitration',
          targetModule: 4,
        ),
      if (supplyTotal > 0)
        (
          icon: Icons.engineering_rounded,
          color: AppColors.teal,
          badge: '$supplyTotal',
          title: isAr
              ? 'توريد المواقع وإيصالات التحويل'
              : 'Worksite Supply KYC & Transfer Proofs',
          subtitle: isAr
              ? '$pendingSupplyKyc توثيق مزود · $pendingTransferProofs إيصال تحويل بانتظار الاعتماد'
              : '$pendingSupplyKyc supplier KYC · $pendingTransferProofs transfer proofs pending',
          targetModule: 13,
        ),
      if (newInquiries > 0)
        (
          icon: Icons.mark_email_unread_rounded,
          color: const Color(0xFF4F46E5),
          badge: '$newInquiries',
          title: isAr
              ? 'رسائل واستفسارات الموقع الجديدة'
              : 'New Website Inquiries',
          subtitle: isAr
              ? '$newInquiries رسالة جديدة لطلبات المعاينة والشراكات والمستثمرين'
              : '$newInquiries new demo, partnership & investor leads',
          targetModule: 12,
        ),
      if (heldEscrows > 0)
        (
          icon: Icons.account_balance_wallet_rounded,
          color: AdminThemeTokens.saudiEmerald,
          badge: '$heldEscrows',
          title: isAr
              ? 'التسويات والمبالغ المعلّقة'
              : 'Held & Frozen Escrows',
          subtitle: isAr
              ? '$heldEscrows تسوية مالية معلّقة أو مجمّدة بانتظار الإفراج'
              : '$heldEscrows held or frozen settlements awaiting action',
          targetModule: 10,
        ),
    ];

    showDialog<void>(
      context: context,
      builder: (ctx) {
        final t = AdminThemeTokens.of(ctx);
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
            child: Container(
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: t.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: t.isDark ? 0.45 : 0.18),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 16, 12, 14),
                    decoration: BoxDecoration(
                      color: t.isDark ? const Color(0xFF0D1B2C) : AdminThemeTokens.deepNavy,
                      border: Border(bottom: BorderSide(color: t.border)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AdminThemeTokens.warmGold.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: AdminThemeTokens.warmGold.withValues(alpha: 0.45),
                            ),
                          ),
                          child: const Icon(
                            Icons.notifications_active_rounded,
                            color: AdminThemeTokens.warmGold,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      isAr
                                          ? 'مركز الإشعارات والعمليات'
                                          : 'Admin Notification Center',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: totalActiveAlerts > 0
                                          ? AppColors.coral
                                          : AdminThemeTokens.saudiEmeraldBright,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '$totalActiveAlerts',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isAr
                                    ? 'انتقل بنقرة واحدة لأي تنبيه أو أرسل إشعاراً جماعياً فورياً'
                                    : '1-tap jump to active alerts or send an instant broadcast',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFFCBD5E1),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: isAr ? 'إغلاق' : 'Close',
                          icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                  ),

                  // Quick Broadcast CTA Banner
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: Material(
                      color: t.isDark
                          ? AdminThemeTokens.warmGold
                          : AdminThemeTokens.deepNavy,
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _showQuickBroadcastDialog(context, admin, isAr);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: t.isDark
                                      ? AdminThemeTokens.deepNavy.withValues(alpha: 0.14)
                                      : AdminThemeTokens.warmGold.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Icon(
                                  Icons.campaign_rounded,
                                  size: 18,
                                  color: t.isDark
                                      ? AdminThemeTokens.deepNavy
                                      : AdminThemeTokens.warmGold,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      isAr
                                          ? 'إرسال إشعار جماعي فوري'
                                          : 'Send Instant Quick Broadcast',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: t.isDark
                                            ? AdminThemeTokens.deepNavy
                                            : Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      isAr
                                          ? 'بث تنبيه مباشر لجميع المستخدمين أو السائقين من أي صفحة'
                                          : 'Notify all users, drivers, or verified members from any view',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: t.isDark
                                            ? AdminThemeTokens.deepNavy.withValues(alpha: 0.78)
                                            : const Color(0xFFCBD5E1),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.send_rounded,
                                size: 17,
                                color: t.isDark
                                    ? AdminThemeTokens.deepNavy
                                    : AdminThemeTokens.warmGold,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Scrollable Body: Operational Alerts + Recent Audit Events
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            isAr ? 'التنبيهات التشغيلية الحية' : 'Live Operational Alerts',
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (alertItems.isEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                              decoration: BoxDecoration(
                                color: t.surfaceAlt,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AdminThemeTokens.saudiEmeraldBright.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: AdminThemeTokens.saudiEmeraldBright.withValues(alpha: 0.16),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.check_circle_rounded,
                                      color: AdminThemeTokens.saudiEmeraldBright,
                                      size: 26,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    isAr
                                        ? 'لا توجد تنبيهات معلّقة — كل الأنظمة تعمل بكفاءة'
                                        : 'No pending alerts — all systems operating smoothly',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: t.textPrimary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            for (int i = 0; i < alertItems.length; i++) ...[
                              _buildNotificationAlertRow(
                                t: t,
                                icon: alertItems[i].icon,
                                color: alertItems[i].color,
                                badge: alertItems[i].badge,
                                title: alertItems[i].title,
                                subtitle: alertItems[i].subtitle,
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  _navigateToModule(alertItems[i].targetModule, admin, isAr);
                                },
                              ),
                              if (i < alertItems.length - 1) const SizedBox(height: 8),
                            ],

                          if (recentAudits.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  isAr ? 'أحدث أحداث سجل التدقيق' : 'Recent Audit Events',
                                  style: TextStyle(
                                    color: t.textSecondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                                TextButton(
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  ),
                                  onPressed: () {
                                    Navigator.of(ctx).pop();
                                    _navigateToModule(7, admin, isAr);
                                  },
                                  child: Text(
                                    isAr ? 'عرض السجل الكامل' : 'Full Audit Log',
                                    style: TextStyle(
                                      color: t.accentPrimary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Container(
                              decoration: BoxDecoration(
                                color: t.surfaceAlt,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: t.border),
                              ),
                              child: Column(
                                children: [
                                  for (int i = 0; i < recentAudits.length; i++) ...[
                                    InkWell(
                                      onTap: () {
                                        Navigator.of(ctx).pop();
                                        _navigateToModule(7, admin, isAr);
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 9,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.history_rounded,
                                              size: 16,
                                              color: t.accentTeal,
                                            ),
                                            const SizedBox(width: 9),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    recentAudits[i].action,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: t.textPrimary,
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w700,
                                                    ),
                                                  ),
                                                  Text(
                                                    '${recentAudits[i].actor} · ${recentAudits[i].target}',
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
                                            const SizedBox(width: 8),
                                            Text(
                                              recentAudits[i].time,
                                              style: TextStyle(
                                                color: t.textSecondary,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (i < recentAudits.length - 1)
                                      Divider(height: 1, color: t.border),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildNotificationAlertRow({
    required AdminThemeTokens t,
    required IconData icon,
    required Color color,
    required String badge,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: t.surfaceAlt,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: t.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: color.withValues(alpha: t.isDark ? 0.14 : 0.06),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: t.isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: color.withValues(alpha: 0.35)),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: 11,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: t.textSecondary, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  void _showQuickBroadcastDialog(
    BuildContext context,
    AdminProvider admin,
    bool isAr,
  ) {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    String selectedAudience = 'all';
    bool isSending = false;

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final t = AdminThemeTokens.of(ctx);
            final audiences = <({String key, String ar, String en, IconData icon})>[
              (key: 'all', ar: 'الكل', en: 'All Users', icon: Icons.groups_rounded),
              (key: 'drivers', ar: 'السائقون', en: 'Drivers', icon: Icons.directions_car_rounded),
              (key: 'passengers', ar: 'الركاب', en: 'Passengers', icon: Icons.person_rounded),
              (key: 'verified', ar: 'الموثقون', en: 'Verified', icon: Icons.verified_rounded),
              (key: 'active', ar: 'النشطون', en: 'Active', icon: Icons.bolt_rounded),
            ];

            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: t.border),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AdminThemeTokens.warmGold.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.campaign_rounded,
                                color: AdminThemeTokens.warmGold,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                isAr ? 'إرسال إشعار جماعي فوري' : 'Quick Broadcast Notification',
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.close_rounded, color: t.textSecondary, size: 20),
                              onPressed: isSending ? null : () => Navigator.of(ctx).pop(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          isAr ? 'الجمهور المستهدف' : 'Target Audience',
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final a in audiences)
                              AdminFilterPill(
                                label: isAr ? a.ar : a.en,
                                icon: a.icon,
                                selected: selectedAudience == a.key,
                                onTap: () => setDialogState(() => selectedAudience = a.key),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: titleCtrl,
                          style: TextStyle(color: t.textPrimary, fontSize: 13.5),
                          decoration: InputDecoration(
                            labelText: isAr ? 'عنوان الإشعار' : 'Notification Title',
                            labelStyle: TextStyle(color: t.textSecondary, fontSize: 12.5),
                            filled: true,
                            fillColor: t.surfaceAlt,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: t.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: t.border),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: bodyCtrl,
                          maxLines: 3,
                          style: TextStyle(color: t.textPrimary, fontSize: 13.5),
                          decoration: InputDecoration(
                            labelText: isAr ? 'نص الإشعار' : 'Notification Message',
                            labelStyle: TextStyle(color: t.textSecondary, fontSize: 12.5),
                            filled: true,
                            fillColor: t.surfaceAlt,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: t.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: t.border),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: isSending ? null : () => Navigator.of(ctx).pop(),
                              child: Text(isAr ? 'إلغاء' : 'Cancel'),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: t.isDark
                                    ? AdminThemeTokens.warmGold
                                    : AdminThemeTokens.deepNavy,
                                foregroundColor: t.isDark
                                    ? AdminThemeTokens.deepNavy
                                    : Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: isSending
                                  ? SizedBox(
                                      width: 15,
                                      height: 15,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: t.isDark
                                            ? AdminThemeTokens.deepNavy
                                            : Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.send_rounded, size: 16),
                              label: Text(
                                isAr ? 'إرسال الآن' : 'Broadcast Now',
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              onPressed: isSending
                                  ? null
                                  : () async {
                                      final title = titleCtrl.text.trim();
                                      final body = bodyCtrl.text.trim();
                                      if (title.isEmpty || body.isEmpty) {
                                        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              isAr
                                                  ? 'يرجى إدخال عنوان ونص الإشعار'
                                                  : 'Please enter both title and message',
                                            ),
                                            backgroundColor: AppColors.coral,
                                          ),
                                        );
                                        return;
                                      }
                                      setDialogState(() => isSending = true);
                                      final sentCount =
                                          await admin.sendBulkBroadcastNotification(
                                        audience: selectedAudience,
                                        titleAr: title,
                                        titleEn: title,
                                        bodyAr: body,
                                        bodyEn: body,
                                      );
                                      if (!ctx.mounted) return;
                                      Navigator.of(ctx).pop();
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            isAr
                                                ? 'تم إرسال الإشعار الجماعي بنجاح إلى $sentCount مستخدم'
                                                : 'Broadcast delivered to $sentCount recipients',
                                          ),
                                          backgroundColor: AdminThemeTokens.saudiEmerald,
                                          duration: const Duration(seconds: 3),
                                        ),
                                      );
                                    },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        titleCtrl.dispose();
        bodyCtrl.dispose();
      });
    });
  }

  Widget _getSelectedView(AdminProvider admin, bool isAr, AdminThemeTokens t) {
    if (!admin.canAccessMenu(_selectedIndex)) {
      return Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          padding: const EdgeInsets.all(28),
          margin: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: t.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.coral.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock_person_rounded, size: 34, color: AppColors.coral),
              ),
              const SizedBox(height: 18),
              Text(
                isAr ? 'الصفحة غير متاحة لدورك الحالي' : 'Access Restricted for Current Role',
                style: TextStyle(color: t.textPrimary, fontSize: 18, fontWeight: FontWeight.w800),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                isAr
                    ? 'دورك الإداري الحالي مخصص لأقسام محددة فقط وفق سياسة الصلاحيات. تواصل مع المشرف الأول لطلب صلاحيات إضافية.'
                    : 'Your current staff role is scoped to specific operational sections.',
                style: TextStyle(color: t.textSecondary, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 22),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.dashboard_rounded, size: 18),
                label: Text(isAr ? 'العودة للوحة الأرقام' : 'Return to Dashboard'),
                onPressed: () => setState(() => _selectedIndex = 0),
              ),
            ],
          ),
        ),
      );
    }

    switch (_selectedIndex) {
      case 0:
        return AdminDashboardScreen(onJumpToModule: (idx) => _navigateToModule(idx, admin, isAr));
      case 1:
        return const AdminDriverVerificationsScreen();
      case 2:
        return const AdminUsersScreen();
      case 3:
        return const AdminRidesParcelsScreen();
      case 4:
        return const AdminDisputesScreen();
      case 5:
        return const AdminSettingsScreen();
      case 6:
        return const AdminStaffScreen();
      case 7:
        return const AdminAuditLogScreen();
      case 8:
        return const AdminServicesCatalogScreen();
      case 9:
        return const AdminCorridorsGeoScreen();
      case 10:
        return const AdminEscrowFinanceScreen();
      case 11:
        return const AdminDevOpsSreScreen();
      case 12:
        return const AdminInquiriesScreen();
      case 13:
        return const AdminWorksiteOpsScreen();
      default:
        return AdminDashboardScreen(onJumpToModule: (idx) => _navigateToModule(idx, admin, isAr));
    }
  }

  String _getRoleLabel(AdminRole role, bool isAr) {
    switch (role) {
      case AdminRole.superAdmin:
        return isAr ? 'مشرف أول' : 'Super Admin';
      case AdminRole.reviewAdmin:
        return isAr ? 'مشرف مراجعة' : 'Review Admin';
      case AdminRole.supportAdmin:
        return isAr ? 'مشرف دعم' : 'Support Admin';
      case AdminRole.financeAdmin:
        return isAr ? 'مشرف المالية' : 'Finance Admin';
      case AdminRole.devopsAdmin:
        return isAr ? 'مشرف DevOps' : 'DevOps Admin';
    }
  }

  Color _getRoleColor(AdminRole role, {bool onDark = false}) {
    switch (role) {
      case AdminRole.superAdmin:
        return onDark ? AppColors.gold : AdminThemeTokens.saudiEmerald;
      case AdminRole.reviewAdmin:
        return onDark ? const Color(0xFF2DD4BF) : AppColors.teal;
      case AdminRole.supportAdmin:
        return onDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
      case AdminRole.financeAdmin:
        return onDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1);
      case AdminRole.devopsAdmin:
        return onDark ? const Color(0xFFA5B4FC) : const Color(0xFF4338CA);
    }
  }

  IconData _getRoleIcon(AdminRole role) {
    switch (role) {
      case AdminRole.superAdmin:
        return Icons.shield_rounded;
      case AdminRole.reviewAdmin:
        return Icons.verified_user_rounded;
      case AdminRole.supportAdmin:
        return Icons.support_agent_rounded;
      case AdminRole.financeAdmin:
        return Icons.account_balance_wallet_rounded;
      case AdminRole.devopsAdmin:
        return Icons.terminal_rounded;
    }
  }

  PopupMenuItem<AdminRole> _buildRoleMenuItem(AdminRole role, bool isAr, AdminRole currentRole) {
    final isSel = role == currentRole;
    final roleColor = _getRoleColor(role);
    String desc;
    switch (role) {
      case AdminRole.superAdmin:
        desc = isAr ? 'كامل الصلاحيات + DevOps والمالية' : 'Full Command Center access';
      case AdminRole.reviewAdmin:
        desc = isAr ? 'توثيق السائقين والهوية الوطنية / الإقامة' : 'Driver & Saudi ID / Iqama KYC only';
      case AdminRole.supportAdmin:
        desc = isAr ? 'المستخدمون، الطلبات والنزاعات' : 'Users, Orders & Disputes';
      case AdminRole.financeAdmin:
        desc = isAr ? 'التسوية المباشرة، القنوات والتسعير' : 'Direct Settlement, Channels & Pricing';
      case AdminRole.devopsAdmin:
        desc = isAr ? 'SRE، الأعلام البرمجية والمحاور' : 'Infra SRE, Flags & Corridors';
    }
    return PopupMenuItem<AdminRole>(
      value: role,
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: roleColor.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isSel ? Icons.check_rounded : _getRoleIcon(role),
              size: 14,
              color: roleColor,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _getRoleLabel(role, isAr),
                  style: TextStyle(
                    fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                    color: isSel ? roleColor : null,
                  ),
                ),
                Text(desc, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar({
    required BuildContext context,
    required AdminProvider admin,
    required SettingsProvider settings,
    required bool isAr,
    required bool isCollapsed,
    required bool closeOnSelect,
    required int pendingDriversCount,
    required int openDisputesCount,
    required int pendingEscrowCount,
  }) {
    final double width = isCollapsed ? 76 : 272;
    final catalogByIndex = {
      for (final m in AdminProvider.modulesCatalog) m.index: m,
    };

    return Container(
      width: width,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AdminThemeTokens.deepNavy, AdminThemeTokens.deepNavyDark],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Brand Header (Preserves 'مشوار · الإدارة' and 'لوحة تحكم النظام')
          Container(
            padding: EdgeInsets.symmetric(horizontal: isCollapsed ? 12 : 18, vertical: 18),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFF1E3A58))),
            ),
            child: Column(
              crossAxisAlignment: isCollapsed ? CrossAxisAlignment.center : CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: isCollapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.gold, Color(0xFFE08D0B)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: Text(
                          isAr ? 'م' : 'M',
                          style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w900, fontSize: 18),
                        ),
                      ),
                    ),
                    if (!isCollapsed) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr ? 'مشوار السعودية' : 'MASHWAR KSA',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                letterSpacing: 0.2,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    isAr ? 'قيادة العمليات' : 'Operations Command',
                                    style: const TextStyle(color: Color(0xFF8FA3B8), fontSize: 11),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: AdminThemeTokens.saudiEmerald.withValues(alpha: 0.28),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: AdminThemeTokens.saudiEmeraldBright.withValues(alpha: 0.55),
                                      width: 0.7,
                                    ),
                                  ),
                                  child: const Text(
                                    'KSA',
                                    style: TextStyle(
                                      color: AdminThemeTokens.saudiEmeraldBright,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (!closeOnSelect)
                        IconButton(
                          tooltip: isAr ? 'طي القائمة الجانبية' : 'Collapse sidebar',
                          icon: const Icon(Icons.menu_open_rounded, color: Color(0xFF94A3B8), size: 18),
                          onPressed: admin.toggleSidebarCollapsed,
                        ),
                    ],
                  ],
                ),
                if (isCollapsed && !closeOnSelect) ...[
                  const SizedBox(height: 8),
                  IconButton(
                    tooltip: isAr ? 'توسيع القائمة' : 'Expand sidebar',
                    icon: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8), size: 20),
                    onPressed: admin.toggleSidebarCollapsed,
                  ),
                ],
                if (!isCollapsed) ...[
                  const SizedBox(height: 12),
                  Builder(
                    builder: (_) {
                      final hasIssue =
                          admin.lastStreamError != null || admin.lastError != null;
                      final dotColor = hasIssue
                          ? AppColors.coral
                          : const Color(0xFF10B981);
                      final statusText = hasIssue
                          ? (isAr ? 'تنبيه اتصال' : 'Stream Issue')
                          : (isAr ? 'متصل' : 'Live');
                      final roleColor = _getRoleColor(admin.activeRole, onDark: true);
                      return Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                            decoration: BoxDecoration(
                              color: hasIssue
                                  ? AppColors.coral.withValues(alpha: 0.18)
                                  : Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: hasIssue
                                    ? AppColors.coral.withValues(alpha: 0.55)
                                    : Colors.white.withValues(alpha: 0.12),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                MashwarLivePulseDot(color: dotColor, size: 7),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    '${admin.activeEnvironment.toUpperCase()} · $statusText',
                                    style: TextStyle(
                                      color: hasIssue
                                          ? const Color(0xFFFCA5A5)
                                          : const Color(0xFFD1D5DB),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            key: const ValueKey('admin_sidebar_rbac_pill'),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                            decoration: BoxDecoration(
                              color: roleColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: roleColor.withValues(alpha: 0.45),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _getRoleIcon(admin.activeRole),
                                  size: 11.5,
                                  color: roleColor,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    _getRoleLabel(admin.activeRole, isAr),
                                    style: TextStyle(
                                      color: roleColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),
          ),

          // Grouped 14-Module Menu (4 Executive Groups)
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 10),
              children: [
                for (final group in _sidebarGroups) ...[
                  if (!isCollapsed)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 5),
                      child: Row(
                        children: [
                          Container(
                            width: 3,
                            height: 11,
                            decoration: BoxDecoration(
                              color: AdminThemeTokens.warmGold,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              isAr ? group.groupAr : group.groupEn,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final modIdx in group.indices)
                    if (catalogByIndex[modIdx] != null)
                      Builder(
                        builder: (context) {
                          final mod = catalogByIndex[modIdx]!;
                          final isSelected = _selectedIndex == mod.index;
                          final canAccess = admin.canAccessMenu(mod.index);
                          final icon = _moduleIcons[mod.index] ?? Icons.extension_rounded;
                          final title = isAr ? mod.titleAr : mod.titleEn;

                          int? badgeCount;
                          Color badgeBg = AdminThemeTokens.warmGold;
                          Color badgeText = AdminThemeTokens.deepNavy;
                          if (mod.index == 1 && pendingDriversCount > 0) {
                            badgeCount = pendingDriversCount;
                          } else if (mod.index == 4 && openDisputesCount > 0) {
                            badgeCount = openDisputesCount;
                            badgeBg = AppColors.coral;
                            badgeText = Colors.white;
                          } else if (mod.index == 10 && pendingEscrowCount > 0) {
                            badgeCount = pendingEscrowCount;
                            badgeBg = AdminThemeTokens.saudiEmeraldBright;
                            badgeText = AdminThemeTokens.deepNavy;
                          } else if (mod.index == 12 && admin.newInquiriesCount > 0) {
                            badgeCount = admin.newInquiriesCount;
                            badgeBg = AppColors.coral;
                            badgeText = Colors.white;
                          } else if (mod.index == 13 && admin.pendingVerificationsCount > 0) {
                            badgeCount = admin.pendingVerificationsCount;
                          }

                          return Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: isCollapsed ? 8 : 10,
                              vertical: 2,
                            ),
                            child: Tooltip(
                              message: isCollapsed ? title : '',
                              child: Material(
                                color: isSelected
                                    ? Colors.white.withValues(alpha: 0.11)
                                    : Colors.transparent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: isSelected
                                      ? BorderSide(
                                          color: AdminThemeTokens.warmGold.withValues(alpha: 0.42),
                                          width: 0.9,
                                        )
                                      : BorderSide.none,
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Stack(
                                  children: [
                                    if (isSelected)
                                      PositionedDirectional(
                                        start: 0,
                                        top: 6,
                                        bottom: 6,
                                        child: Container(
                                          width: 3.5,
                                          decoration: BoxDecoration(
                                            color: AdminThemeTokens.warmGold,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                        ),
                                      ),
                                    isCollapsed
                                        ? InkWell(
                                            onTap: () => _navigateToModule(
                                              mod.index,
                                              admin,
                                              isAr,
                                              closeDrawer: closeOnSelect,
                                            ),
                                            hoverColor: Colors.white.withValues(alpha: 0.07),
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(vertical: 11),
                                              child: Stack(
                                                alignment: Alignment.center,
                                                children: [
                                                  Icon(
                                                    canAccess ? icon : Icons.lock_outline_rounded,
                                                    color: isSelected
                                                        ? AdminThemeTokens.warmGold
                                                        : canAccess
                                                            ? const Color(0xFFA8B9CC)
                                                            : const Color(0xFF5A7188),
                                                    size: 21,
                                                  ),
                                                  if (badgeCount != null)
                                                    Positioned(
                                                      top: 0,
                                                      right: 14,
                                                      child: Container(
                                                        width: 8,
                                                        height: 8,
                                                        decoration: BoxDecoration(
                                                          color: badgeBg,
                                                          shape: BoxShape.circle,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          )
                                        : ListTile(
                                            dense: true,
                                            hoverColor: Colors.white.withValues(alpha: 0.07),
                                            contentPadding: const EdgeInsetsDirectional.only(
                                              start: 14,
                                              end: 10,
                                            ),
                                            minLeadingWidth: 22,
                                            visualDensity: const VisualDensity(vertical: -1),
                                            leading: Icon(
                                              canAccess ? icon : Icons.lock_outline_rounded,
                                              color: isSelected
                                                  ? AdminThemeTokens.warmGold
                                                  : canAccess
                                                      ? const Color(0xFFA8B9CC)
                                                      : const Color(0xFF5A7188),
                                              size: 19,
                                            ),
                                            title: Text(
                                              title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: isSelected
                                                    ? Colors.white
                                                    : canAccess
                                                        ? const Color(0xFFE2E8F0)
                                                        : const Color(0xFF6C8299),
                                                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                                fontSize: 12.5,
                                              ),
                                            ),
                                            trailing: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (badgeCount != null && badgeCount > 0)
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: badgeBg,
                                                      borderRadius: BorderRadius.circular(10),
                                                    ),
                                                    child: Text(
                                                      '$badgeCount',
                                                      maxLines: 1,
                                                      style: TextStyle(
                                                        color: badgeText,
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.w800,
                                                      ),
                                                    ),
                                                  ),
                                                if (!canAccess) ...[
                                                  const SizedBox(width: 4),
                                                  const Icon(Icons.lock_rounded, size: 13, color: Color(0xFF5A7188)),
                                                ],
                                              ],
                                            ),
                                            onTap: () => _navigateToModule(
                                              mod.index,
                                              admin,
                                              isAr,
                                              closeDrawer: closeOnSelect,
                                            ),
                                          ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                ],
              ],
            ),
          ),

          // Footer Controls
          Container(
            padding: EdgeInsets.all(isCollapsed ? 8 : 14),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFF1E3A58))),
            ),
            child: Material(
              color: Colors.transparent,
              child: isCollapsed
                  ? Column(
                      children: [
                        IconButton(
                          tooltip: isAr ? 'صفحة مشوار التعريفية' : 'Public Landing Page',
                          icon: const Icon(Icons.public_rounded, color: Colors.white70, size: 20),
                          onPressed: () async {
                            try {
                              await launchUrl(
                                Uri.base.resolve('/landing/'),
                                webOnlyWindowName: '_blank',
                              );
                            } catch (_) {}
                          },
                        ),
                        IconButton(
                          tooltip: isAr ? 'تبديل اللغة' : 'Switch Language',
                          icon: const Icon(Icons.language_rounded, color: AppColors.teal, size: 20),
                          onPressed: () => settings.setLocale(isAr ? const Locale('en', 'US') : const Locale('ar', 'SA')),
                        ),
                        IconButton(
                          tooltip: isAr ? 'الوضع الداكن/الفاتح' : 'Toggle Theme',
                          icon: Icon(admin.isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: AppColors.gold, size: 20),
                          onPressed: admin.toggleDarkMode,
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        ListTile(
                          dense: true,
                          visualDensity: const VisualDensity(vertical: -2),
                          leading: const Icon(Icons.public_rounded, color: Colors.white70, size: 19),
                          title: Text(
                            isAr ? 'صفحة مشوار التعريفية' : 'Public Landing Page',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          onTap: () async {
                            try {
                              await launchUrl(
                                Uri.base.resolve('/landing/'),
                                webOnlyWindowName: '_blank',
                              );
                            } catch (_) {}
                          },
                        ),
                        ListTile(
                          dense: true,
                          visualDensity: const VisualDensity(vertical: -2),
                          leading: Icon(
                            admin.isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                            color: AdminThemeTokens.warmGold,
                            size: 19,
                          ),
                          title: Text(
                            admin.isDarkMode
                                ? (isAr ? 'الوضع الفاتح القياسي' : 'Light Workspace')
                                : (isAr ? 'الوضع الليلي NOC' : 'Dark NOC Mode'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          onTap: admin.toggleDarkMode,
                        ),
                        ListTile(
                          dense: true,
                          visualDensity: const VisualDensity(vertical: -2),
                          leading: const Icon(Icons.language_rounded, color: AdminThemeTokens.saudiEmeraldBright, size: 19),
                          title: Text(
                            isAr ? 'English (US)' : 'العربية (السعودية)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          onTap: () => settings.setLocale(isAr ? const Locale('en', 'US') : const Locale('ar', 'SA')),
                        ),
                        ListTile(
                          dense: true,
                          visualDensity: const VisualDensity(vertical: -2),
                          leading: const Icon(Icons.logout_rounded, color: AppColors.coral, size: 19),
                          title: Text(
                            isAr ? 'تسجيل الخروج' : 'Log Out',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                          onTap: () => admin.logout(),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isAr ? 'مشوار السعودية · قيادة العمليات · v2.5.0 🇸🇦' : 'MASHWAR KSA Ops · v2.5.0 🇸🇦',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.62), fontSize: 10, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRolePillOrSwitcher(
    AdminProvider admin,
    AdminThemeTokens t,
    bool isAr, {
    required bool compact,
  }) {
    final roleColor = _getRoleColor(admin.activeRole, onDark: t.isDark);
    final roleLabel = _getRoleLabel(admin.activeRole, isAr);
    final pill = Container(
      key: const ValueKey('admin_rbac_role_pill'),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: roleColor.withValues(alpha: t.isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(compact ? 16 : 18),
        border: Border.all(
          color: roleColor.withValues(alpha: t.isDark ? 0.48 : 0.35),
          width: 0.9,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 20 : 22,
            height: compact ? 20 : 22,
            decoration: BoxDecoration(
              color: roleColor.withValues(alpha: t.isDark ? 0.28 : 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _getRoleIcon(admin.activeRole),
              size: compact ? 11.5 : 12.5,
              color: roleColor,
            ),
          ),
          SizedBox(width: compact ? 5 : 6),
          Text(
            roleLabel,
            style: TextStyle(
              color: roleColor,
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.1,
            ),
          ),
          if (admin.canSwitchRoleLocally)
            Icon(
              Icons.arrow_drop_down_rounded,
              size: compact ? 15 : 16,
              color: roleColor,
            ),
        ],
      ),
    );

    if (!admin.canSwitchRoleLocally) {
      return Tooltip(
        message: admin.staffEmail != null
            ? '$roleLabel · ${admin.staffEmail}'
            : roleLabel,
        child: pill,
      );
    }

    return PopupMenuButton<AdminRole>(
      tooltip: isAr ? 'تبديل الدور الإداري' : 'Switch Role',
      onSelected: (newRole) {
        admin.setActiveRole(newRole);
        if (!admin.canAccessMenu(_selectedIndex)) {
          setState(() => _selectedIndex = 0);
        }
      },
      itemBuilder: (ctx) => [
        for (final role in AdminRole.values)
          _buildRoleMenuItem(role, isAr, admin.activeRole),
      ],
      child: pill,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final admin = context.watch<AdminProvider>();

    // Strict route guard: never expose any admin module or sidebar when unauthenticated.
    if (!admin.isLoggedIn) {
      return const AdminLoginScreen();
    }

    final t = AdminThemeTokens.of(context);
    final isAr = settings.isArabic;

    final pendingDriversCount = admin.driverRequests.where((r) => r.status == 'قيد المراجعة').length;
    final openDisputesCount = admin.disputes.where((d) => d.status == 'مفتوح').length;
    final pendingEscrowCount = admin.escrowItems
        .where(
          (e) =>
              e.status == 'frozen' ||
              e.status == 'disputed' ||
              e.status == 'held' ||
              e.status == 'pending' ||
              e.status == 'receipt_pending',
        )
        .length;
    final totalAlertsCount =
        pendingDriversCount +
        openDisputesCount +
        admin.pendingVerificationsCount +
        admin.newInquiriesCount +
        admin.pendingPaymentProofsCount;

    final currentMod = AdminProvider.modulesCatalog.firstWhere(
      (m) => m.index == _selectedIndex,
      orElse: () => AdminProvider.modulesCatalog.first,
    );
    final currentTitle = isAr ? currentMod.titleAr : currentMod.titleEn;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            _openSpotlight(context, admin, isAr),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () =>
            _openSpotlight(context, admin, isAr),
      },
      child: Focus(
        autofocus: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final isWideDesktop = width >= 1080;
            final isTabletRail = width >= 680 && width < 1080;
            final isMobile = width < 680;

            return Scaffold(
              backgroundColor: t.scaffoldBg,
              appBar: isMobile
                  ? AppBar(
                      backgroundColor: AdminThemeTokens.deepNavy,
                      elevation: 0,
                      titleSpacing: 4,
                      iconTheme: const IconThemeData(color: Colors.white),
                      title: Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: AdminThemeTokens.warmGold,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Center(
                              child: Text(
                                isAr ? 'م' : 'M',
                                style: const TextStyle(
                                  color: AdminThemeTokens.deepNavy,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${isAr ? "مشوار" : "MASHWAR"} · $currentTitle',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      actions: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: isAr ? 'تحديث البيانات' : 'Refresh Data',
                          icon: _isRefreshing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AdminThemeTokens.warmGold,
                                  ),
                                )
                              : const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
                          onPressed: _isRefreshing ? null : () => _handleRefresh(admin, isAr),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: isAr ? 'بحث سريع' : 'Search',
                          icon: const Icon(Icons.search_rounded, color: Colors.white, size: 20),
                          onPressed: () => _openSpotlight(context, admin, isAr),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: isAr ? 'التنبيهات' : 'Alerts',
                          icon: Badge(
                            label: Text('$totalAlertsCount'),
                            isLabelVisible: totalAlertsCount > 0,
                            child: const Icon(Icons.notifications_none_rounded, color: Colors.white, size: 20),
                          ),
                          onPressed: () => _showNotificationsDialog(context, admin, isAr),
                        ),
                        if (Navigator.of(context).canPop())
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: isAr ? 'العودة للتطبيق' : 'Back to App',
                            icon: const Icon(Icons.exit_to_app_rounded, color: AdminThemeTokens.warmGold, size: 20),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        const SizedBox(width: 4),
                      ],
                    )
                  : null,
              drawer: isWideDesktop
                  ? null
                  : Drawer(
                      child: _buildSidebar(
                        context: context,
                        admin: admin,
                        settings: settings,
                        isAr: isAr,
                        isCollapsed: false,
                        closeOnSelect: true,
                        pendingDriversCount: pendingDriversCount,
                        openDisputesCount: openDisputesCount,
                        pendingEscrowCount: pendingEscrowCount,
                      ),
                    ),
              body: Row(
                children: [
                  if (isWideDesktop)
                    _buildSidebar(
                      context: context,
                      admin: admin,
                      settings: settings,
                      isAr: isAr,
                      isCollapsed: admin.isSidebarCollapsed,
                      closeOnSelect: false,
                      pendingDriversCount: pendingDriversCount,
                      openDisputesCount: openDisputesCount,
                      pendingEscrowCount: pendingEscrowCount,
                    )
                  else if (isTabletRail)
                    _buildSidebar(
                      context: context,
                      admin: admin,
                      settings: settings,
                      isAr: isAr,
                      isCollapsed: true,
                      closeOnSelect: false,
                      pendingDriversCount: pendingDriversCount,
                      openDisputesCount: openDisputesCount,
                      pendingEscrowCount: pendingEscrowCount,
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        // Prominent Dismissible Stream / Write Error Banner
                        if (admin.lastStreamError != null || admin.lastError != null)
                          Container(
                            key: const ValueKey('admin_shell_error_banner'),
                            width: double.infinity,
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 12 : 20,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.coral.withValues(alpha: t.isDark ? 0.22 : 0.12),
                              border: const Border(
                                bottom: BorderSide(color: AppColors.coral, width: 1.2),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  color: AppColors.coral,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (admin.lastStreamError != null)
                                        Text(
                                          isAr
                                              ? 'تنبيه اتصال مباشر / صلاحيات Firestore: ${admin.lastStreamError}'
                                              : 'Live Firestore Stream Issue: ${admin.lastStreamError}',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: t.textPrimary,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12,
                                          ),
                                        ),
                                      if (admin.lastError != null)
                                        Text(
                                          isAr
                                              ? 'تعذّر حفظ الإجراء الإداري: ${admin.lastError}'
                                              : 'Admin Action Failed: ${admin.lastError}',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: t.textPrimary,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppColors.coral,
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                  ),
                                  onPressed: admin.clearLastError,
                                  icon: const Icon(Icons.close_rounded, size: 16),
                                  label: Text(
                                    isAr ? 'إخفاء' : 'Dismiss',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // Global Command Top Bar
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(
                            horizontal: isMobile ? 12 : 20,
                            vertical: isMobile ? 8 : 10,
                          ),
                          decoration: BoxDecoration(
                            color: t.headerBg,
                            border: Border(bottom: BorderSide(color: t.border)),
                          ),
                          child: isMobile
                              ? Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    // Compact Period Switcher
                                    Container(
                                      decoration: BoxDecoration(
                                        color: t.surfaceMuted,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(color: t.border, width: 0.8),
                                      ),
                                      padding: const EdgeInsets.all(2),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          for (int i = 0; i < 3; i++)
                                            Builder(
                                              builder: (_) {
                                                final periods = isAr ? ['اليوم', '7 أيام', '30 يوم'] : ['Today', '7 Days', '30 Days'];
                                                final isSel = (i == 1 && admin.currentPeriod.contains('7')) ||
                                                    (i == 0 && (admin.currentPeriod == 'اليوم' || admin.currentPeriod == 'Today')) ||
                                                    (i == 2 && admin.currentPeriod.contains('30'));
                                                  return GestureDetector(
                                                    onTap: () => admin.setPeriod(periods[i]),
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                                      decoration: BoxDecoration(
                                                        color: isSel
                                                            ? (t.isDark
                                                                ? AdminThemeTokens.warmGold
                                                                : AdminThemeTokens.deepNavy)
                                                            : Colors.transparent,
                                                        borderRadius: BorderRadius.circular(14),
                                                      ),
                                                      child: Text(
                                                        periods[i],
                                                        style: TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight: FontWeight.w800,
                                                          color: isSel
                                                              ? (t.isDark
                                                                  ? AdminThemeTokens.deepNavy
                                                                  : Colors.white)
                                                              : t.textPrimary,
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                              },
                                            ),
                                        ],
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          onTap: () => settings.setLocale(
                                            isAr ? const Locale('en', 'US') : const Locale('ar', 'SA'),
                                          ),
                                          borderRadius: BorderRadius.circular(14),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: t.surfaceMuted,
                                              borderRadius: BorderRadius.circular(14),
                                              border: Border.all(color: t.border, width: 0.8),
                                            ),
                                            child: Text(
                                              isAr ? 'EN' : 'AR',
                                              style: TextStyle(
                                                color: t.textPrimary,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        InkWell(
                                          onTap: admin.toggleDarkMode,
                                          borderRadius: BorderRadius.circular(14),
                                          child: Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: t.surfaceMuted,
                                              borderRadius: BorderRadius.circular(14),
                                              border: Border.all(color: t.border, width: 0.8),
                                            ),
                                            child: Icon(
                                              admin.isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                                              color: admin.isDarkMode ? AdminThemeTokens.warmGold : t.textPrimary,
                                              size: 16,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        _buildRolePillOrSwitcher(admin, t, isAr, compact: true),
                                      ],
                                    ),
                                  ],
                                )
                              : LayoutBuilder(
                            builder: (ctx, topConstraints) {
                              return SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(minWidth: topConstraints.maxWidth),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (isTabletRail)
                                            Builder(
                                              builder: (scaffoldCtx) => IconButton(
                                                tooltip: isAr ? 'فتح القائمة الكاملة' : 'Open full menu',
                                                icon: Icon(Icons.menu_rounded, color: t.textPrimary),
                                                onPressed: () => Scaffold.of(scaffoldCtx).openDrawer(),
                                              ),
                                            ),
                                          Icon(_moduleIcons[_selectedIndex] ?? Icons.dashboard_rounded,
                                              color: t.accentPrimary, size: 20),
                                          const SizedBox(width: 8),
                                          Text(
                                            currentTitle,
                                            style: TextStyle(
                                              fontSize: isMobile ? 14 : 17,
                                              fontWeight: FontWeight.w800,
                                              color: t.textPrimary,
                                            ),
                                          ),
                                          if (!isMobile) ...[
                                            const SizedBox(width: 14),
                                            InkWell(
                                              onTap: () => _openSpotlight(context, admin, isAr),
                                              borderRadius: BorderRadius.circular(10),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                                decoration: BoxDecoration(
                                                  color: t.surfaceAlt,
                                                  borderRadius: BorderRadius.circular(10),
                                                  border: Border.all(color: t.border),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(Icons.search_rounded, size: 15, color: t.textSecondary),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      isAr ? 'بحث سريع (Ctrl+K)' : 'Quick Jump (Ctrl+K)',
                                                      style: TextStyle(color: t.textSecondary, fontSize: 11, fontWeight: FontWeight.w600),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(width: 12),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            tooltip: isAr ? 'تحديث البيانات الحية' : 'Refresh Live Data',
                                            icon: _isRefreshing
                                                ? SizedBox(
                                                    width: 17,
                                                    height: 17,
                                                    child: CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: t.accentPrimary,
                                                    ),
                                                  )
                                                : Icon(Icons.refresh_rounded, color: t.textPrimary, size: 20),
                                            onPressed: _isRefreshing ? null : () => _handleRefresh(admin, isAr),
                                          ),
                                          InkWell(
                                            onTap: () => settings.setLocale(
                                              isAr ? const Locale('en', 'US') : const Locale('ar', 'SA'),
                                            ),
                                            borderRadius: BorderRadius.circular(10),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                              decoration: BoxDecoration(
                                                color: t.surfaceAlt,
                                                borderRadius: BorderRadius.circular(10),
                                                border: Border.all(color: t.border),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.language_rounded, size: 15, color: t.accentSaudiEmerald),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    isAr ? 'EN' : 'عربي',
                                                    style: TextStyle(
                                                      color: t.textPrimary,
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w800,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          if (!isMobile)
                                            IconButton(
                                              tooltip: isAr ? 'تبديل الوضع الليلي/الفاتح' : 'Toggle Dark/Light Mode',
                                              icon: Icon(
                                                admin.isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                                                color: admin.isDarkMode ? AdminThemeTokens.warmGold : t.textPrimary,
                                                size: 20,
                                              ),
                                              onPressed: admin.toggleDarkMode,
                                            ),
                                          if (!isMobile)
                                            IconButton(
                                              tooltip: isAr ? 'التنبيهات' : 'Alerts',
                                              icon: Badge(
                                                label: Text('$totalAlertsCount'),
                                                isLabelVisible: totalAlertsCount > 0,
                                                child: Icon(Icons.notifications_none_rounded, color: t.textPrimary, size: 20),
                                              ),
                                              onPressed: () => _showNotificationsDialog(context, admin, isAr),
                                            ),
                                          const SizedBox(width: 6),
                                          // Period Switcher
                                          Container(
                                            decoration: BoxDecoration(
                                              color: t.surfaceMuted,
                                              borderRadius: BorderRadius.circular(18),
                                              border: Border.all(color: t.border, width: 0.8),
                                            ),
                                            padding: const EdgeInsets.all(2),
                                            child: Row(
                                              children: [
                                                for (int i = 0; i < 3; i++)
                                                  Builder(
                                                    builder: (_) {
                                                      final periods = isAr ? ['اليوم', '7 أيام', '30 يوم'] : ['Today', '7 Days', '30 Days'];
                                                      final isSel = (i == 1 && admin.currentPeriod.contains('7')) ||
                                                          (i == 0 && (admin.currentPeriod == 'اليوم' || admin.currentPeriod == 'Today')) ||
                                                          (i == 2 && admin.currentPeriod.contains('30'));
                                                        return GestureDetector(
                                                          onTap: () => admin.setPeriod(periods[i]),
                                                          child: Container(
                                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                                            decoration: BoxDecoration(
                                                              color: isSel
                                                                  ? (t.isDark
                                                                      ? AdminThemeTokens.warmGold
                                                                      : AdminThemeTokens.deepNavy)
                                                                  : Colors.transparent,
                                                              borderRadius: BorderRadius.circular(14),
                                                            ),
                                                            child: Text(
                                                              periods[i],
                                                              style: TextStyle(
                                                                fontSize: 11,
                                                                fontWeight: FontWeight.w800,
                                                                color: isSel
                                                                    ? (t.isDark
                                                                        ? AdminThemeTokens.deepNavy
                                                                        : Colors.white)
                                                                    : t.textPrimary,
                                                              ),
                                                            ),
                                                          ),
                                                        );
                                                    },
                                                  ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          _buildRolePillOrSwitcher(admin, t, isAr, compact: false),
                                          if (!isMobile && Navigator.of(context).canPop()) ...[
                                            const SizedBox(width: 8),
                                            OutlinedButton.icon(
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: t.accentPrimary,
                                                side: BorderSide(color: t.border),
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                              ),
                                              icon: const Icon(Icons.arrow_back_rounded, size: 15),
                                              label: Text(isAr ? 'التطبيق' : 'App', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                              onPressed: () => Navigator.of(context).pop(),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),

                        // Mobile Quick-Jump Strip (1-tap module switcher on small screens)
                        if (isMobile)
                          Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: t.surface,
                              border: Border(bottom: BorderSide(color: t.border)),
                            ),
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                              children: AdminProvider.modulesCatalog
                                  .where((m) => admin.canAccessMenu(m.index))
                                  .map((m) {
                                final isSel = _selectedIndex == m.index;
                                return Padding(
                                  padding: const EdgeInsetsDirectional.only(end: 8),
                                  child: AdminFilterPill(
                                    label: isAr ? m.shortAr : m.shortEn,
                                    selected: isSel,
                                    onTap: () => _navigateToModule(m.index, admin, isAr),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),

                        // Active Screen Content
                        Expanded(
                          child: _getSelectedView(admin, isAr, t),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
