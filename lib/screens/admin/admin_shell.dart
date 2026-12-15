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

  ({String groupAr, String groupEn}) _resolveGroupForModule(int index) {
    for (final g in _sidebarGroups) {
      if (g.indices.contains(index)) {
        return (groupAr: g.groupAr, groupEn: g.groupEn);
      }
    }
    return (
      groupAr: _sidebarGroups.first.groupAr,
      groupEn: _sidebarGroups.first.groupEn,
    );
  }

  void _showNotificationsDialog(BuildContext context, AdminProvider admin, bool isAr) {
    showDialog<void>(
      context: context,
      builder: (ctx) => _AdminNotificationCenterDialog(
        isAr: isAr,
        onNavigateToModule: (moduleIndex) {
          _navigateToModule(moduleIndex, admin, isAr);
        },
        onOpenQuickBroadcast: () {
          _showQuickBroadcastDialog(context, admin, isAr);
        },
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
                              isAr ? 'رفيقك السعودية' : 'RAFEEQAK KSA',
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
                          tooltip: isAr ? 'صفحة رفيقك التعريفية' : 'Public Landing Page',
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
                            isAr ? 'صفحة رفيقك التعريفية' : 'Public Landing Page',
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
                          isAr ? 'رفيقك السعودية · قيادة العمليات · v2.5.0 🇸🇦' : 'RAFEEQAK KSA Ops · v2.5.0 🇸🇦',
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
    final unreadNotifsCount = admin.unreadAdminNotificationsCount;

    final currentMod = AdminProvider.modulesCatalog.firstWhere(
      (m) => m.index == _selectedIndex,
      orElse: () => AdminProvider.modulesCatalog.first,
    );
    final currentTitle = isAr ? currentMod.titleAr : currentMod.titleEn;
    final currentGroup = _resolveGroupForModule(_selectedIndex);
    final currentGroupLabel = isAr ? currentGroup.groupAr : currentGroup.groupEn;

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
                              '${isAr ? "رفيقك" : "RAFEEQAK"} · $currentTitle',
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
                          tooltip: isAr ? 'التنبيهات' : 'Notifications',
                          icon: Badge(
                            label: Text('$unreadNotifsCount'),
                            isLabelVisible: unreadNotifsCount > 0,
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
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                isAr
                                                    ? 'رفيقك · قيادة العمليات › $currentGroupLabel › $currentTitle'
                                                    : 'RAFEEQAK · Operations Command › $currentGroupLabel › $currentTitle',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: t.textSecondary,
                                                  height: 1.15,
                                                ),
                                              ),
                                              const SizedBox(height: 1),
                                              Text(
                                                currentTitle,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w800,
                                                  color: t.textPrimary,
                                                  height: 1.2,
                                                ),
                                              ),
                                            ],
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
                                              tooltip: isAr ? 'التنبيهات' : 'Notifications',
                                              icon: Badge(
                                                label: Text('$unreadNotifsCount'),
                                                isLabelVisible: unreadNotifsCount > 0,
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

                        // Active Screen Content (Reduced-motion-safe smooth page transition)
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 180),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            child: KeyedSubtree(
                              key: ValueKey<String>('admin_module_$_selectedIndex'),
                              child: _getSelectedView(admin, isAr, t),
                            ),
                          ),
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

/// Full-featured Enterprise Admin Notification Center modal bound to live
/// `AdminProvider.adminNotifications` with category filtering, priority badges,
/// relative timestamps, 1-tap Read/Unread, Mark All Read, Dismiss, and jump-to-module.
class _AdminNotificationCenterDialog extends StatefulWidget {
  final bool isAr;
  final ValueChanged<int> onNavigateToModule;
  final VoidCallback onOpenQuickBroadcast;

  const _AdminNotificationCenterDialog({
    required this.isAr,
    required this.onNavigateToModule,
    required this.onOpenQuickBroadcast,
  });

  @override
  State<_AdminNotificationCenterDialog> createState() =>
      _AdminNotificationCenterDialogState();
}

class _AdminNotificationCenterDialogState
    extends State<_AdminNotificationCenterDialog> {
  String _selectedFilter = 'all';

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'orders':
        return Icons.engineering_rounded;
      case 'kyc':
        return Icons.verified_user_rounded;
      case 'disputes':
        return Icons.report_problem_rounded;
      case 'finance':
        return Icons.account_balance_wallet_rounded;
      case 'inquiries':
        return Icons.mark_email_unread_rounded;
      default:
        return Icons.notifications_active_rounded;
    }
  }

  Color _categoryColor(String category, AdminThemeTokens t) {
    switch (category) {
      case 'orders':
        return AppColors.teal;
      case 'kyc':
        return const Color(0xFFD97706);
      case 'disputes':
        return AppColors.coral;
      case 'finance':
        return t.accentSaudiEmerald;
      case 'inquiries':
        return const Color(0xFF4F46E5);
      default:
        return AdminThemeTokens.warmGold;
    }
  }

  ({String label, Color color}) _priorityMeta(String priority, bool isAr) {
    switch (priority) {
      case 'high':
        return (
          label: isAr ? 'عاجل' : 'Urgent',
          color: AppColors.coral,
        );
      case 'medium':
        return (
          label: isAr ? 'متوسط' : 'Medium',
          color: const Color(0xFFD97706),
        );
      default:
        return (
          label: isAr ? 'عادي' : 'Normal',
          color: AdminThemeTokens.saudiEmeraldBright,
        );
    }
  }

  String _formatRelativeTime(DateTime createdAt, bool isAr) {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inSeconds < 60) {
      return isAr ? 'الآن' : 'Just now';
    }
    if (diff.inMinutes < 60) {
      final m = diff.inMinutes;
      return isAr ? 'منذ $m د' : '${m}m ago';
    }
    if (diff.inHours < 24) {
      final h = diff.inHours;
      return isAr ? 'منذ $h س' : '${h}h ago';
    }
    final d = diff.inDays;
    return isAr ? 'منذ $d ي' : '${d}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final t = AdminThemeTokens.of(context);
    final admin = context.watch<AdminProvider>();
    final isAr = widget.isAr;

    final allItems = admin.adminNotifications;
    final unreadCount = admin.unreadAdminNotificationsCount;
    final isLoading = admin.isNotificationsLoading;
    final errorText = admin.notificationsError;

    final filteredItems = allItems.where((item) {
      if (_selectedFilter == 'all') return true;
      if (_selectedFilter == 'unread') return !item.isRead;
      return item.category == _selectedFilter;
    }).toList();

    final filters = <({String key, String ar, String en, int? count})>[
      (key: 'all', ar: 'الكل', en: 'All', count: allItems.length),
      (key: 'unread', ar: 'غير مقروءة', en: 'Unread', count: unreadCount),
      (
        key: 'orders',
        ar: 'الطلبات والتوريد',
        en: 'Orders & Supply',
        count: allItems.where((e) => e.category == 'orders').length,
      ),
      (
        key: 'kyc',
        ar: 'التوثيق',
        en: 'KYC',
        count: allItems.where((e) => e.category == 'kyc').length,
      ),
      (
        key: 'disputes',
        ar: 'النزاعات',
        en: 'Disputes',
        count: allItems.where((e) => e.category == 'disputes').length,
      ),
      (
        key: 'finance',
        ar: 'المالية',
        en: 'Finance',
        count: allItems.where((e) => e.category == 'finance').length,
      ),
      (
        key: 'inquiries',
        ar: 'الاستفسارات',
        en: 'Inquiries',
        count: allItems.where((e) => e.category == 'inquiries').length,
      ),
    ];

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 720),
        child: Container(
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: t.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: t.isDark ? 0.48 : 0.20),
                blurRadius: 30,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header with unread count badge + Mark All Read button
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 10, 12),
                decoration: BoxDecoration(
                  color: t.isDark
                      ? const Color(0xFF0D1B2C)
                      : AdminThemeTokens.deepNavy,
                  border: Border(bottom: BorderSide(color: t.border)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AdminThemeTokens.warmGold.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AdminThemeTokens.warmGold.withValues(alpha: 0.45),
                            ),
                          ),
                          child: const Icon(
                            Icons.notifications_active_rounded,
                            color: AdminThemeTokens.warmGold,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 10),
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
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: unreadCount > 0
                                          ? AppColors.coral
                                          : AdminThemeTokens.saudiEmeraldBright,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '$unreadCount',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                        fontFeatures: [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isAr
                                    ? 'متابعة حية للأحداث التشغيلية مع القراءة والأرشفة الفورية'
                                    : 'Real-time operational feed with instant read & archive controls',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFFCBD5E1),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: isAr ? 'إغلاق' : 'Close',
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white70,
                            size: 20,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: unreadCount > 0
                                ? AdminThemeTokens.warmGold
                                : Colors.white38,
                            backgroundColor: Colors.white.withValues(alpha: 0.08),
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
                              side: BorderSide(
                                color: unreadCount > 0
                                    ? AdminThemeTokens.warmGold.withValues(alpha: 0.45)
                                    : Colors.white12,
                              ),
                            ),
                          ),
                          onPressed: unreadCount > 0
                              ? () => admin.markAllAdminNotificationsRead()
                              : null,
                          icon: const Icon(Icons.done_all_rounded, size: 15),
                          label: Text(
                            isAr ? 'تحديد الكل كمقروء' : 'Mark All Read',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: AdminThemeTokens.deepNavy,
                            backgroundColor: AdminThemeTokens.warmGold,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(context).pop();
                            widget.onOpenQuickBroadcast();
                          },
                          icon: const Icon(Icons.campaign_rounded, size: 15),
                          label: Text(
                            isAr ? 'إشعار جماعي فوري' : 'Quick Broadcast',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Category Filter Pills
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: t.surfaceAlt,
                  border: Border(bottom: BorderSide(color: t.border)),
                ),
                child: SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    itemCount: filters.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, idx) {
                      final f = filters[idx];
                      return AdminFilterPill(
                        label: isAr ? f.ar : f.en,
                        count: f.count,
                        selected: _selectedFilter == f.key,
                        onTap: () => setState(() => _selectedFilter = f.key),
                      );
                    },
                  ),
                ),
              ),

              // Error Banner (if any)
              if (errorText != null && errorText.trim().isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  color: AppColors.coral.withValues(alpha: t.isDark ? 0.20 : 0.10),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: AppColors.coral,
                        size: 17,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          errorText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // Body: Loading / Empty / Scrollable Notification List
              Flexible(
                child: isLoading && allItems.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: t.accentPrimary,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              isAr
                                  ? 'جارٍ تحميل الإشعارات الحية...'
                                  : 'Loading live notifications...',
                              style: TextStyle(
                                color: t.textSecondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      )
                    : filteredItems.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 42,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: AdminThemeTokens.saudiEmeraldBright
                                        .withValues(alpha: 0.15),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.check_circle_rounded,
                                    color: AdminThemeTokens.saudiEmeraldBright,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _selectedFilter == 'unread'
                                      ? (isAr
                                          ? 'لا توجد إشعارات غير مقروءة — كل شيء مقروء'
                                          : 'All caught up — no unread notifications')
                                      : (isAr
                                          ? 'لا توجد إشعارات في هذا التصنيف حالياً'
                                          : 'No notifications in this category'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isAr
                                      ? 'ستظهر التنبيهات الجديدة تلقائياً فور وصولها من النظام'
                                      : 'New operational alerts will appear here automatically',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: t.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.all(14),
                            itemCount: filteredItems.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (_, index) {
                              final item = filteredItems[index];
                              return _buildNotificationCard(
                                context: context,
                                item: item,
                                admin: admin,
                                t: t,
                                isAr: isAr,
                              );
                            },
                          ),
              ),

              // Footer
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: t.surfaceAlt,
                  border: Border(top: BorderSide(color: t.border)),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      isAr
                          ? 'عرض ${filteredItems.length} من ${allItems.length} إشعار'
                          : 'Showing ${filteredItems.length} of ${allItems.length} notifications',
                      style: TextStyle(
                        color: t.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (admin.canAccessMenu(7))
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                          widget.onNavigateToModule(7);
                        },
                        icon: Icon(Icons.history_rounded, size: 14, color: t.accentPrimary),
                        label: Text(
                          isAr ? 'سجل التدقيق الكامل' : 'Full Audit Log',
                          style: TextStyle(
                            color: t.accentPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationCard({
    required BuildContext context,
    required AdminNotificationItem item,
    required AdminProvider admin,
    required AdminThemeTokens t,
    required bool isAr,
  }) {
    final catColor = _categoryColor(item.category, t);
    final catIcon = _categoryIcon(item.category);
    final priority = _priorityMeta(item.priority, isAr);
    final isUnread = !item.isRead;
    final title = isAr ? item.titleAr : item.titleEn;
    final body = isAr ? item.bodyAr : item.bodyEn;
    final relTime = _formatRelativeTime(item.createdAt, isAr);

    final Color cardBg = isUnread
        ? (t.isDark
            ? const Color(0xFF162C46)
            : const Color(0xFFF6FAFF))
        : t.surfaceAlt;
    final Color cardBorder = isUnread
        ? catColor.withValues(alpha: t.isDark ? 0.55 : 0.35)
        : t.border;

    return Material(
      color: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cardBorder, width: isUnread ? 1.1 : 0.9),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          if (isUnread) {
            admin.markAdminNotificationRead(item.id, isRead: true);
          }
          Navigator.of(context).pop();
          widget.onNavigateToModule(item.targetModuleIndex);
        },
        hoverColor: catColor.withValues(alpha: t.isDark ? 0.14 : 0.06),
        child: Stack(
          children: [
            if (isUnread)
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                child: Container(
                  width: 3.5,
                  color: catColor,
                ),
              ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: catColor.withValues(alpha: t.isDark ? 0.22 : 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: catColor.withValues(alpha: 0.32),
                      ),
                    ),
                    child: Icon(catIcon, color: catColor, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            if (isUnread) ...[
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: catColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontWeight: isUnread ? FontWeight.w800 : FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textSecondary,
                            fontSize: 11,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: priority.color.withValues(
                                  alpha: t.isDark ? 0.20 : 0.11,
                                ),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: priority.color.withValues(alpha: 0.38),
                                  width: 0.7,
                                ),
                              ),
                              child: Text(
                                priority.label,
                                style: TextStyle(
                                  color: priority.color,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 11,
                                  color: t.textSecondary,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  relTime,
                                  style: TextStyle(
                                    color: t.textSecondary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                        padding: EdgeInsets.zero,
                        tooltip: isUnread
                            ? (isAr ? 'تحديد كمقروء' : 'Mark as read')
                            : (isAr ? 'تحديد كغير مقروء' : 'Mark as unread'),
                        icon: Icon(
                          isUnread
                              ? Icons.mark_email_read_outlined
                              : Icons.mark_email_unread_outlined,
                          size: 17,
                          color: isUnread ? t.accentTeal : t.textSecondary,
                        ),
                        onPressed: () => admin.markAdminNotificationRead(
                          item.id,
                          isRead: isUnread,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                        padding: EdgeInsets.zero,
                        tooltip: isAr ? 'أرشفة / إخفاء' : 'Dismiss / Archive',
                        icon: Icon(
                          Icons.archive_outlined,
                          size: 17,
                          color: t.textSecondary,
                        ),
                        onPressed: () => admin.dismissAdminNotification(item.id),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
