import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../state/admin_provider.dart';
import '../../state/settings_provider.dart';
import 'widgets/admin_ui_kit.dart';

class AdminStaffScreen extends StatefulWidget {
  const AdminStaffScreen({super.key});

  @override
  State<AdminStaffScreen> createState() => _AdminStaffScreenState();
}

class _AdminStaffScreenState extends State<AdminStaffScreen> {
  static final RegExp _staffEmailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  final TextEditingController _searchCtrl = TextEditingController();
  AdminRole? _roleFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  static bool _isValidStaffName(String raw) {
    final trimmed = raw.trim();
    return trimmed.length >= 2 && trimmed.length <= 100;
  }

  static bool _isValidStaffEmail(String raw) {
    final trimmed = raw.trim();
    return trimmed.length >= 5 &&
        trimmed.length <= 100 &&
        _staffEmailRegex.hasMatch(trimmed);
  }

  Color _roleAccent(AdminRole role, AdminThemeTokens t) {
    switch (role) {
      case AdminRole.superAdmin:
        return AppColors.gold;
      case AdminRole.reviewAdmin:
        return t.accentTeal;
      case AdminRole.supportAdmin:
        return t.accentPrimary;
      case AdminRole.financeAdmin:
        return AdminThemeTokens.saudiEmerald;
      case AdminRole.devopsAdmin:
        return const Color(0xFF7C3AED);
    }
  }

  void _showAddStaffDialog(BuildContext context, bool isAr) {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    AdminRole selectedRole = AdminRole.reviewAdmin;
    String? nameError;
    String? emailError;
    final admin = context.read<AdminProvider>();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final t = AdminThemeTokens.of(context);
          return AlertDialog(
            backgroundColor: t.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppDimens.radiusCard),
            ),
            title: Text(
              isAr ? 'إضافة موظف جديد' : 'Add New Staff Member',
              style: TextStyle(
                color: t.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      style: TextStyle(color: t.textPrimary),
                      onChanged: (_) {
                        if (nameError != null) {
                          setDialogState(() => nameError = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: isAr ? 'اسم الموظف' : 'Staff Name',
                        errorText: nameError,
                        filled: true,
                        fillColor: t.surfaceAlt,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: emailCtrl,
                      style: TextStyle(color: t.textPrimary),
                      keyboardType: TextInputType.emailAddress,
                      onChanged: (_) {
                        if (emailError != null) {
                          setDialogState(() => emailError = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: isAr ? 'البريد الإلكتروني' : 'Email Address',
                        hintText: 'staff@mashwar.sa',
                        errorText: emailError,
                        filled: true,
                        fillColor: t.surfaceAlt,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<AdminRole>(
                      initialValue: selectedRole,
                      dropdownColor: t.surface,
                      style: TextStyle(color: t.textPrimary, fontSize: 13.5),
                      decoration: InputDecoration(
                        labelText: isAr ? 'الدور والصلاحيات' : 'Role & Scope',
                        filled: true,
                        fillColor: t.surfaceAlt,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      items: AdminRole.values.map((role) {
                        final dummy = AdminStaffMember(
                          id: '',
                          name: '',
                          email: '',
                          role: role,
                        );
                        return DropdownMenuItem(
                          value: role,
                          child: Text(isAr ? dummy.roleTitleAr : dummy.roleTitleEn),
                        );
                      }).toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => selectedRole = v);
                      },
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
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  final email = emailCtrl.text.trim();
                  final validName = _isValidStaffName(name);
                  final validEmail = _isValidStaffEmail(email);

                  if (!validName || !validEmail) {
                    setDialogState(() {
                      nameError = validName
                          ? null
                          : (isAr
                              ? 'يجب أن يتكون الاسم من حرفين على الأقل (2-100 حرف)'
                              : 'Name must be between 2 and 100 characters');
                      emailError = validEmail
                          ? null
                          : (isAr
                              ? 'يرجى إدخال بريد إلكتروني صحيح (مثال: name@mashwar.sa)'
                              : 'Enter a valid email address (e.g. name@mashwar.sa)');
                    });
                    return;
                  }

                  final prevErr = admin.lastError;
                  admin.addStaff(name, email, selectedRole);
                  if (!admin.canSwitchRoleLocally) {
                    await Future<void>.delayed(const Duration(milliseconds: 220));
                  }
                  if (!ctx.mounted) return;
                  final err = admin.lastError;
                  if (err != null && err != prevErr) {
                    ScaffoldMessenger.maybeOf(this.context)?.showSnackBar(
                      SnackBar(
                        content: Text(err),
                        backgroundColor: AppColors.coral,
                      ),
                    );
                    return;
                  }
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.maybeOf(this.context)?.showSnackBar(
                    SnackBar(
                      content: Text(
                        isAr
                            ? 'تمت إضافة الموظف بنجاح'
                            : 'Staff member added successfully',
                      ),
                      backgroundColor: AppColors.teal,
                    ),
                  );
                },
                child: Text(isAr ? 'حفظ الموظف' : 'Save Staff'),
              ),
            ],
          );
        },
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        nameCtrl.dispose();
        emailCtrl.dispose();
      });
    });
  }

  void _showEditStaffDialog(
    BuildContext context,
    AdminStaffMember staff,
    bool isAr,
  ) {
    AdminRole selectedRole = staff.role;
    bool isActive = staff.isActive;
    final admin = context.read<AdminProvider>();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final t = AdminThemeTokens.of(context);
          return AlertDialog(
            backgroundColor: t.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppDimens.radiusCard),
            ),
            title: Text(
              isAr
                  ? 'تعديل صلاحيات: ${staff.name}'
                  : 'Edit Permissions: ${staff.name}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: t.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 15.5,
              ),
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: t.surfaceAlt,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: t.border),
                      ),
                      child: Text(
                        '${isAr ? "البريد:" : "Email:"} ${staff.email}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: t.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<AdminRole>(
                      initialValue: selectedRole,
                      dropdownColor: t.surface,
                      style: TextStyle(color: t.textPrimary, fontSize: 13.5),
                      decoration: InputDecoration(
                        labelText: isAr ? 'الدور والصلاحيات' : 'Role',
                        filled: true,
                        fillColor: t.surfaceAlt,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      items: AdminRole.values.map((role) {
                        final dummy = AdminStaffMember(
                          id: '',
                          name: '',
                          email: '',
                          role: role,
                        );
                        return DropdownMenuItem(
                          value: role,
                          child: Text(isAr ? dummy.roleTitleAr : dummy.roleTitleEn),
                        );
                      }).toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => selectedRole = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isAr ? 'الحساب نشط' : 'Active Account',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: t.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        isAr
                            ? 'يسمح بتسجيل الدخول والوصول للأقسام المصرّح بها'
                            : 'Allows admin sign-in and access to assigned modules',
                        style: TextStyle(color: t.textSecondary, fontSize: 11.5),
                      ),
                      value: isActive,
                      activeThumbColor: AppColors.teal,
                      onChanged: (v) => setDialogState(() => isActive = v),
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
                onPressed: () async {
                  if (!_isValidStaffName(staff.name) ||
                      !_isValidStaffEmail(staff.email)) {
                    ScaffoldMessenger.maybeOf(this.context)?.showSnackBar(
                      SnackBar(
                        content: Text(
                          isAr
                              ? 'بيانات الموظف (الاسم أو البريد) لا تطابق قواعد التحقق.'
                              : 'Staff record has an invalid name or email format.',
                        ),
                        backgroundColor: AppColors.coral,
                      ),
                    );
                    return;
                  }
                  final prevErr = admin.lastError;
                  admin.editStaff(
                    staff.id,
                    newRole: selectedRole,
                    isActive: isActive,
                  );
                  if (!admin.canSwitchRoleLocally) {
                    await Future<void>.delayed(const Duration(milliseconds: 220));
                  }
                  if (!ctx.mounted) return;
                  final err = admin.lastError;
                  if (err != null && err != prevErr) {
                    ScaffoldMessenger.maybeOf(this.context)?.showSnackBar(
                      SnackBar(
                        content: Text(err),
                        backgroundColor: AppColors.coral,
                      ),
                    );
                    return;
                  }
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.maybeOf(this.context)?.showSnackBar(
                    SnackBar(
                      content: Text(
                        isAr
                            ? 'تم حفظ تعديلات الصلاحية بنجاح'
                            : 'Staff permissions updated',
                      ),
                      backgroundColor: AppColors.teal,
                    ),
                  );
                },
                child: Text(isAr ? 'حفظ التعديلات' : 'Save Changes'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final admin = context.watch<AdminProvider>();
    final t = AdminThemeTokens.of(context);

    final query = _searchCtrl.text.trim().toLowerCase();
    final activeCount = admin.staff.where((s) => s.isActive).length;
    final inactiveCount = admin.staff.length - activeCount;

    final filteredStaff = admin.staff.where((s) {
      if (_roleFilter != null && s.role != _roleFilter) return false;
      if (query.isEmpty) return true;
      return s.name.toLowerCase().contains(query) ||
          s.email.toLowerCase().contains(query) ||
          s.roleTitleAr.toLowerCase().contains(query) ||
          s.roleTitleEn.toLowerCase().contains(query);
    }).toList();

    return AdminPageBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Executive KPI Strip
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final cols = w >= 1060 ? 4 : (w >= 580 ? 2 : 1);
              final cardW = (w - (14 * (cols - 1))) / cols;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'إجمالي فريق العمل' : 'Total Staff',
                      value: '${admin.staff.length}',
                      deltaText: isAr ? '5 مستويات صلاحية RBAC' : '5-Tier RBAC Active',
                      accentColor: t.accentPrimary,
                      icon: Icons.groups_rounded,
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'الموظفون النشطون' : 'Active Staff',
                      value: '$activeCount',
                      deltaText: isAr ? 'صلاحية دخول مفعّلة' : 'Authorized Access',
                      accentColor: t.accentTeal,
                      icon: Icons.verified_user_rounded,
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'الحسابات الموقوفة' : 'Inactive Accounts',
                      value: '$inactiveCount',
                      deltaText: isAr ? 'مقيّدة مؤقتاً' : 'Temporarily Restricted',
                      accentColor: AppColors.coral,
                      icon: Icons.person_off_outlined,
                    ),
                  ),
                  SizedBox(
                    width: cardW,
                    child: AdminKpiCard(
                      title: isAr ? 'وحدات النظام' : 'RBAC Modules',
                      value: '${AdminProvider.modulesCatalog.length}',
                      deltaText: isAr ? 'مراقبة بالتدقيق السحابي' : 'Cloud Audit Logged',
                      accentColor: AppColors.gold,
                      icon: Icons.admin_panel_settings_rounded,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Header + Search + Filters
          AdminSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr
                                ? 'إدارة فريق العمل (${admin.staff.length} موظفين) وصلاحيات RBAC'
                                : 'Staff Directory (${admin.staff.length}) & 5-Tier RBAC',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isAr
                                ? 'تحكم كامل بصلاحيات المشرفين في المملكة العربية السعودية مع سجل تدقيق فوري'
                                : 'Full role-based access control for KSA operations staff with live audit logging',
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                      ),
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                      label: Text(isAr ? 'إضافة موظف' : 'Add Staff Member'),
                      onPressed: () => _showAddStaffDialog(context, isAr),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 620;
                    final searchField = TextField(
                      controller: _searchCtrl,
                      style: TextStyle(color: t.textPrimary, fontSize: 13),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: t.surfaceAlt,
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 18,
                          color: t.accentPrimary,
                        ),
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
                            ? 'ابحث بالاسم أو البريد أو الدور...'
                            : 'Search by name, email or role...',
                        hintStyle: TextStyle(
                          color: t.textSecondary,
                          fontSize: 12.5,
                        ),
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
                    final roleChips = Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Builder(
                          builder: (_) {
                            final isSelected = _roleFilter == null;
                            return ChoiceChip(
                              label: Text(isAr ? 'الكل' : 'All'),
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
                                  setState(() => _roleFilter = null),
                            );
                          },
                        ),
                        for (final role in AdminRole.values)
                          Builder(
                            builder: (_) {
                              final isSelected = _roleFilter == role;
                              return ChoiceChip(
                                label: Text(
                                  isAr
                                      ? AdminStaffMember(
                                          id: '',
                                          name: '',
                                          email: '',
                                          role: role,
                                        ).roleTitleAr
                                      : AdminStaffMember(
                                          id: '',
                                          name: '',
                                          email: '',
                                          role: role,
                                        ).roleTitleEn,
                                ),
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
                                    setState(() => _roleFilter = role),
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
                          roleChips,
                        ],
                      );
                    }
                    return Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(width: 280, child: searchField),
                        roleChips,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Staff Directory Table / Mobile Cards
          AdminSectionCard(
            padding: const EdgeInsets.all(14),
            child: AdminAdaptiveDataView<AdminStaffMember>(
              items: filteredStaff,
              minTableWidth: 820,
              columns: [
                DataColumn(label: Text(isAr ? 'الاسم' : 'Name')),
                DataColumn(label: Text(isAr ? 'البريد' : 'Email')),
                DataColumn(label: Text(isAr ? 'الدور' : 'Role')),
                DataColumn(label: Text(isAr ? 'الحالة' : 'Status')),
                DataColumn(label: Text(isAr ? 'الإجراء' : 'Action')),
              ],
              buildRow: (s) {
                final roleColor = _roleAccent(s.role, t);
                return DataRow(
                  cells: [
                    DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 210),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 15,
                              backgroundColor: AppColors.gold,
                              child: Text(
                                s.name.isNotEmpty
                                    ? s.name[0]
                                    : (isAr ? 'م' : 'S'),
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
                                s.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: Text(
                          s.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                    DataCell(
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: roleColor.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isAr ? s.roleTitleAr : s.roleTitleEn,
                          style: TextStyle(
                            color: roleColor,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    DataCell(
                      MashwarBadge(
                        type: s.isActive ? BadgeType.verified : BadgeType.rejected,
                        customLabel: s.isActive
                            ? (isAr ? 'نشط' : 'Active')
                            : (isAr ? 'موقوف' : 'Inactive'),
                      ),
                    ),
                    DataCell(
                      s.role == AdminRole.superAdmin
                          ? Text(
                              isAr ? 'محمي' : 'Protected',
                              style: TextStyle(
                                color: t.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          : OutlinedButton.icon(
                              icon: const Icon(Icons.edit_outlined, size: 14),
                              onPressed: () =>
                                  _showEditStaffDialog(context, s, isAr),
                              label: Text(
                                isAr ? 'تعديل' : 'Edit',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                    ),
                  ],
                );
              },
              buildMobileCard: (ctx, s) {
                final roleColor = _roleAccent(s.role, t);
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: t.surfaceAlt,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: t.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 17,
                            backgroundColor: AppColors.gold,
                            child: Text(
                              s.name.isNotEmpty
                                  ? s.name[0]
                                  : (isAr ? 'م' : 'S'),
                              style: const TextStyle(
                                color: AppColors.navy,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Text(
                                  s.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: t.textSecondary,
                                    fontSize: 11.5,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          MashwarBadge(
                            type: s.isActive
                                ? BadgeType.verified
                                : BadgeType.rejected,
                            customLabel: s.isActive
                                ? (isAr ? 'نشط' : 'Active')
                                : (isAr ? 'موقوف' : 'Inactive'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: roleColor.withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isAr ? s.roleTitleAr : s.roleTitleEn,
                              style: TextStyle(
                                color: roleColor,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (s.role != AdminRole.superAdmin)
                            OutlinedButton.icon(
                              icon: const Icon(Icons.edit_outlined, size: 14),
                              onPressed: () =>
                                  _showEditStaffDialog(context, s, isAr),
                              label: Text(
                                isAr ? 'تعديل الصلاحية' : 'Edit Role',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),

          // Visual 14-Module x 5-Role Permissions Matrix
          AdminSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr
                      ? 'مصفوفة الصلاحيات التفصيلية (${AdminProvider.modulesCatalog.length} وحدة × 5 أدوار)'
                      : 'Interactive RBAC Matrix (${AdminProvider.modulesCatalog.length} Modules × 5 Roles)',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isAr
                      ? 'عرض مباشر لصلاحيات الوصول لكل دور إداري عبر أقسام لوحة التحكم'
                      : 'Live module access mapping across all five administrative tiers',
                  style: TextStyle(color: t.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: t.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(t.tableHeaderBg),
                      columns: [
                        DataColumn(
                          label: Text(
                            isAr ? 'القسم' : 'Module',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            isAr ? 'مشرف أول' : 'Super',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            isAr ? 'مراجعة' : 'Review',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            isAr ? 'دعم' : 'Support',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            isAr ? 'مالية' : 'Finance',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            'DevOps',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                      rows: AdminProvider.modulesCatalog.map((m) {
                        return DataRow(
                          cells: [
                            DataCell(
                              Text(
                                isAr ? m.titleAr : m.titleEn,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            for (final role in AdminRole.values)
                              DataCell(
                                Icon(
                                  AdminProvider.roleHasMenuAccess(role, m.index)
                                      ? Icons.check_circle_rounded
                                      : Icons.remove_circle_outline_rounded,
                                  size: 18,
                                  color: AdminProvider.roleHasMenuAccess(
                                    role,
                                    m.index,
                                  )
                                      ? t.accentTeal
                                      : t.textSecondary.withValues(alpha: 0.4),
                                ),
                              ),
                          ],
                        );
                      }).toList(),
                    ),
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
