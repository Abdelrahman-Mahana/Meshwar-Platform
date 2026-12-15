import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../core/widgets/mashwar_worksite_icons.dart';
import '../../data/models/worksite_models.dart';
import '../../state/auth_provider.dart';
import '../../state/worksite_provider.dart';
import '../chat/chat_screen.dart';
import 'create_work_request_screen.dart';
import 'work_request_details_screen.dart';

/// Worksite Supply Open & Active Requests Feed (`التوريد والمهام`).
///
/// Decluttered executive layout: compact header, instant search + filter sheet,
/// 1-row quick filter chips, crisp 20px request cards with 1-tap details/offer/chat
/// actions, and floating `+ طلب توريد` CTA.
const Color _kFeedCanvasLight = Color(0xFFF4F7FB);
const Color _kFeedCanvasDark = Color(0xFF0A1626);
const Color _kFeedNavy = Color(0xFF0A2240);
const Color _kFeedGold = Color(0xFFF5A524);
const Color _kFeedSurfaceLight = Color(0xFFFFFFFF);
const Color _kFeedSurfaceDark = Color(0xFF13263E);
const Color _kFeedBorderLight = Color(0xFFDCE4EE);
const Color _kFeedBorderDark = Color(0xFF233B59);
const Color _kFeedEmerald = Color(0xFF0D9488);

class _QuickChipSpec {
  final String keySuffix;
  final String? categoryId;
  final bool isUrgentToggle;
  final String labelAr;
  final String labelEn;
  final IconData icon;

  const _QuickChipSpec({
    required this.keySuffix,
    this.categoryId,
    this.isUrgentToggle = false,
    required this.labelAr,
    required this.labelEn,
    required this.icon,
  });
}

class WorkRequestsFeedScreen extends StatefulWidget {
  final bool embeddedInTab;
  final String? initialArea;

  const WorkRequestsFeedScreen({
    super.key,
    this.embeddedInTab = false,
    this.initialArea,
  });

  @override
  State<WorkRequestsFeedScreen> createState() => _WorkRequestsFeedScreenState();
}

class _WorkRequestsFeedScreenState extends State<WorkRequestsFeedScreen> {
  static const List<String> _areaFilterOptions = [
    '',
    'الرياض',
    'جدة',
    'المنطقة الصناعية',
    'الخبر',
    'الدمام',
    'مكة المكرمة',
    'الجبيل',
  ];

  static const List<int?> _budgetSarOptions = [
    null,
    250,
    400,
    600,
  ];

  static const List<_QuickChipSpec> _quickChips = [
    _QuickChipSpec(
      keySuffix: 'all',
      labelAr: 'الكل',
      labelEn: 'All',
      icon: Icons.apps_rounded,
    ),
    _QuickChipSpec(
      keySuffix: 'urgent',
      isUrgentToggle: true,
      labelAr: 'عاجل',
      labelEn: 'Urgent',
      icon: Icons.bolt_rounded,
    ),
    _QuickChipSpec(
      keySuffix: 'civil_materials',
      categoryId: 'civil_materials',
      labelAr: 'مواد بناء',
      labelEn: 'Building Materials',
      icon: Icons.construction_rounded,
    ),
    _QuickChipSpec(
      keySuffix: 'electrical',
      categoryId: 'electrical',
      labelAr: 'صيانة',
      labelEn: 'Maintenance',
      icon: Icons.build_rounded,
    ),
    _QuickChipSpec(
      keySuffix: 'general_site_supply',
      categoryId: 'general_site_supply',
      labelAr: 'مشتريات',
      labelEn: 'Purchases',
      icon: Icons.shopping_bag_outlined,
    ),
    _QuickChipSpec(
      keySuffix: 'tools',
      categoryId: 'tools',
      labelAr: 'توصيل',
      labelEn: 'Delivery',
      icon: Icons.local_shipping_outlined,
    ),
  ];

  static final RegExp _refPhotoPattern = RegExp(
    r'RefPhoto:\s*(\S+)',
    caseSensitive: false,
  );

  bool _urgentOnly = false;
  bool _openMarketOnly = false;
  bool _attemptedInitialLoad = false;
  late final TextEditingController _searchController;
  WorksiteProvider? _fallbackWorksiteProvider;

  WorksiteProvider _resolveWorksite(BuildContext context) {
    final provided = context.watch<WorksiteProvider?>();
    if (provided != null) return provided;
    final auth = context.read<AuthProvider?>();
    return _fallbackWorksiteProvider ??= WorksiteProvider(
      initialUserId: auth?.user.id,
      initialUserName: auth?.user.fullName,
    );
  }

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _attemptedInitialLoad) return;
      _attemptedInitialLoad = true;
      final provider = context.read<WorksiteProvider?>();
      if (provider != null) {
        if (provider.searchQuery.isNotEmpty &&
            _searchController.text != provider.searchQuery) {
          _searchController.text = provider.searchQuery;
        }
        if (widget.initialArea != null && widget.initialArea!.isNotEmpty) {
          provider.applyFilters(area: widget.initialArea);
        }
        if (provider.allLoadedRequests.isEmpty &&
            !provider.isLoading &&
            !provider.hasError) {
          provider.loadRequests();
        }
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _fallbackWorksiteProvider?.dispose();
    super.dispose();
  }

  bool _isUrgent(WorkRequest req) {
    if (req.scheduledBy == null) return false;
    final diff = req.scheduledBy!.difference(DateTime.now().toUtc());
    return diff.inSeconds > 0 && diff.inHours <= 6;
  }

  bool _isActiveStatus(WorkRequestStatus status) {
    return status != WorkRequestStatus.completed &&
        status != WorkRequestStatus.cancelled &&
        status != WorkRequestStatus.disputed;
  }

  bool _hasAttachments(WorkRequest req) {
    if (req.receiptImageUrl != null && req.receiptImageUrl!.trim().isNotEmpty) {
      return true;
    }
    if (req.paymentProofUrl != null && req.paymentProofUrl!.trim().isNotEmpty) {
      return true;
    }
    if (req.itemNotes != null && _refPhotoPattern.hasMatch(req.itemNotes!)) {
      return true;
    }
    return false;
  }

  bool _hasInvoice(WorkRequest req) =>
      req.receiptImageUrl != null && req.receiptImageUrl!.trim().isNotEmpty;

  Color _statusColor(WorkRequestStatus status) {
    switch (status) {
      case WorkRequestStatus.open:
        return _kFeedEmerald;
      case WorkRequestStatus.offerReceived:
      case WorkRequestStatus.offerSelected:
        return AppColors.warning;
      case WorkRequestStatus.accepted:
      case WorkRequestStatus.inProgress:
      case WorkRequestStatus.pickedUp:
      case WorkRequestStatus.inTransit:
      case WorkRequestStatus.deliveredPendingConfirmation:
        return AppColors.info;
      case WorkRequestStatus.completed:
        return _kFeedEmerald;
      case WorkRequestStatus.cancelled:
      case WorkRequestStatus.disputed:
        return AppColors.danger;
    }
  }

  String _formatDeadline(WorkRequest req, bool isAr) {
    if (req.scheduledBy == null) {
      return isAr ? 'مرن / حسب الاتفاق' : 'Flexible schedule';
    }
    final local = req.scheduledBy!.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return isAr
        ? '${local.day}/${local.month} · $hh:$mm'
        : '${local.month}/${local.day} · $hh:$mm';
  }

  String _sortLabel(WorksiteSortOption option, bool isAr) {
    switch (option) {
      case WorksiteSortOption.newest:
        return isAr ? 'الأحدث' : 'Newest';
      case WorksiteSortOption.highestBudget:
        return isAr ? 'الأعلى ميزانية' : 'Highest Budget';
      case WorksiteSortOption.soonestDeadline:
        return isAr ? 'الأقرب موعداً' : 'Soonest';
      case WorksiteSortOption.fewestOffers:
        return isAr ? 'الأقل عروضاً' : 'Fewest Offers';
    }
  }

  int _secondaryFilterCount(WorksiteProvider provider) {
    int count = 0;
    if ((provider.filterArea ?? '').isNotEmpty) count++;
    if (provider.filterStatus != null) count++;
    if (provider.filterMaxBudgetMinor != null) count++;
    if (provider.filterOnlyMine ||
        provider.filterAssignedToMe ||
        _openMarketOnly) {
      count++;
    }
    if (provider.sortBy != WorksiteSortOption.newest) count++;
    return count;
  }

  void _resetAllFilters(WorksiteProvider provider) {
    setState(() {
      _urgentOnly = false;
      _openMarketOnly = false;
      _searchController.clear();
    });
    provider.clearFilters();
  }

  void _openCreateRequest(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const CreateWorkRequestScreen(),
      ),
    );
  }

  void _openDirectChat(
    BuildContext context,
    WorkRequest req,
    bool isMine,
    bool isAr,
  ) {
    final counterpartyName = isMine
        ? (req.assignedProviderName?.trim().isNotEmpty == true
            ? req.assignedProviderName!.trim()
            : (isAr ? 'مزود التوريد' : 'Supply Provider'))
        : (req.requesterName.trim().isNotEmpty
            ? req.requesterName.trim()
            : (isAr ? 'طالب الخدمة' : 'Requester'));
    final recipientId = isMine ? req.assignedProviderId : req.requesterId;

    // If own request has no assigned provider yet, navigate to details to review offers.
    if (isMine && (recipientId == null || recipientId.trim().isEmpty)) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => WorkRequestDetailsScreen(requestId: req.id),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          driverName: counterpartyName,
          driverCar: req.title,
          driverPhone: req.siteContactPhone,
          tripRoute: '${req.pickupLocation} ← ${req.dropoffWorksite}',
          recipientId: recipientId,
          contextType: 'worksite',
          contextId: req.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final provider = _resolveWorksite(context);
    final auth = context.watch<AuthProvider?>();
    final currentUid = provider.currentUserId ??
        ((auth != null && auth.user.id.trim().isNotEmpty)
            ? auth.user.id.trim()
            : null);

    var displayed = provider.requests;
    if (_openMarketOnly) {
      displayed = displayed.where((req) {
        final openForOffers = req.status == WorkRequestStatus.open ||
            req.status == WorkRequestStatus.offerReceived;
        if (!openForOffers) return false;
        if (currentUid == null) return true;
        return req.requesterId != currentUid &&
            req.assignedProviderId != currentUid;
      }).toList();
    }
    if (_urgentOnly) {
      displayed = displayed.where(_isUrgent).toList();
    }

    final hasAnyFilter = provider.hasActiveFilters ||
        _urgentOnly ||
        _openMarketOnly ||
        _searchController.text.trim().isNotEmpty;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _kFeedCanvasDark : _kFeedCanvasLight;
    final surfaceBg = isDark ? _kFeedSurfaceDark : _kFeedSurfaceLight;
    final borderColor = isDark ? _kFeedBorderDark : _kFeedBorderLight;

    return Scaffold(
      backgroundColor: canvasBg,
      appBar: widget.embeddedInTab
          ? null
          : AppBar(
              backgroundColor: surfaceBg,
              elevation: 0,
              surfaceTintColor: Colors.transparent,
              leadingWidth: 56,
              leading: Center(
                child: Material(
                  color: canvasBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: borderColor),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(context).maybePop(),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: isDark ? Colors.white : _kFeedNavy,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ),
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MashwarPinIcon(size: 18),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      isAr ? 'التوريد والمهام' : 'Supply & Tasks',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.title(
                        color: isDark ? Colors.white : _kFeedNavy,
                      ).copyWith(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  key: const ValueKey('feed_refresh_btn'),
                  tooltip: isAr ? 'تحديث' : 'Refresh',
                  icon: Icon(
                    Icons.refresh_rounded,
                    color: isDark ? Colors.white : _kFeedNavy,
                  ),
                  onPressed:
                      provider.isLoading ? null : () => provider.loadRequests(),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('feed_create_btn'),
        backgroundColor: _kFeedNavy,
        foregroundColor: Colors.white,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: _kFeedGold.withValues(alpha: 0.45),
            width: 1,
          ),
        ),
        onPressed: () => _openCreateRequest(context),
        icon: const Icon(Icons.add_rounded, color: _kFeedGold, size: 20),
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            isAr ? 'طلب توريد' : 'New Supply',
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              fontFamily: 'Cairo',
              color: Colors.white,
            ),
          ),
        ),
      ),
      body: SafeArea(
        top: !widget.embeddedInTab,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildCompactTopBar(
                  context,
                  provider,
                  isAr,
                  isDark,
                  hasAnyFilter,
                ),
                Divider(height: 1, color: borderColor),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    switchInCurve: Curves.easeOutCubic,
                    child: _buildFeedBody(
                      context,
                      provider,
                      displayed,
                      isAr,
                      isDark,
                      hasAnyFilter,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Ultra-compact 2-row top bar:
  /// Row 1: Instant Search + Filter Sheet trigger (+ Refresh when embedded)
  /// Row 2: 1-row horizontal quick category/urgency chips
  Widget _buildCompactTopBar(
    BuildContext context,
    WorksiteProvider provider,
    bool isAr,
    bool isDark,
    bool hasAnyFilter,
  ) {
    final surfaceBg = isDark ? _kFeedSurfaceDark : _kFeedSurfaceLight;
    final canvasBg = isDark ? _kFeedCanvasDark : _kFeedCanvasLight;
    final borderColor = isDark ? _kFeedBorderDark : _kFeedBorderLight;
    final primaryText = isDark ? Colors.white : _kFeedNavy;
    final secondaryCount = _secondaryFilterCount(provider);
    final activeCategory = provider.filterCategory ?? '';

    return Container(
      color: surfaceBg,
      padding: const EdgeInsets.fromLTRB(
        AppDimens.space16,
        10,
        AppDimens.space16,
        10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Search Bar + Compact Filter Sheet Button + Refresh (if embedded)
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('feed_search_input'),
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  style: AppTypography.body(color: primaryText).copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: canvasBg,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    hintText: isAr
                        ? 'ابحث عن طلب، مادة، أو مدينة...'
                        : 'Search request, material, or city...',
                    hintStyle: AppTypography.bodySecondary(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.55)
                          : AppColors.textSecondary,
                    ).copyWith(fontSize: 12.5, fontWeight: FontWeight.w500),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 19,
                      color: isDark ? _kFeedGold : _kFeedNavy,
                    ),
                    prefixIconConstraints:
                        const BoxConstraints(minWidth: 38, minHeight: 38),
                    suffixIcon: (_searchController.text.isNotEmpty ||
                            provider.searchQuery.isNotEmpty)
                        ? IconButton(
                            key: const ValueKey('feed_search_clear_btn'),
                            tooltip: isAr ? 'مسح البحث' : 'Clear search',
                            icon: Icon(
                              Icons.close_rounded,
                              size: 17,
                              color: isDark
                                  ? Colors.white70
                                  : AppColors.textSecondary,
                            ),
                            onPressed: () {
                              setState(() => _searchController.clear());
                              provider.applyFilters(clearSearchQuery: true);
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(
                        color: isDark ? _kFeedGold : _kFeedNavy,
                        width: 1.4,
                      ),
                    ),
                  ),
                  onChanged: (val) {
                    setState(() {});
                    if (val.trim().isEmpty) {
                      provider.applyFilters(clearSearchQuery: true);
                    } else {
                      provider.applyFilters(searchQuery: val);
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              // Filter Sheet Trigger
              Material(
                color: secondaryCount > 0 ? _kFeedNavy : canvasBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: secondaryCount > 0 ? _kFeedNavy : borderColor,
                  ),
                ),
                child: InkWell(
                  key: const ValueKey('feed_filters_sheet_btn'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openFiltersSheet(context, provider, isAr),
                  child: SizedBox(
                    height: 42,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.tune_rounded,
                            size: 18,
                            color: secondaryCount > 0
                                ? _kFeedGold
                                : primaryText,
                          ),
                          if (secondaryCount > 0) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: _kFeedGold,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$secondaryCount',
                                style: const TextStyle(
                                  color: _kFeedNavy,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.embeddedInTab) ...[
                const SizedBox(width: 6),
                Material(
                  color: canvasBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: borderColor),
                  ),
                  child: InkWell(
                    key: const ValueKey('feed_refresh_btn'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: provider.isLoading
                        ? null
                        : () => provider.loadRequests(),
                    child: SizedBox(
                      width: 42,
                      height: 42,
                      child: Icon(
                        Icons.refresh_rounded,
                        size: 18,
                        color: primaryText,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),

          // Row 2: Single clean horizontal row of quick category & urgency chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final chip in _quickChips) ...[
                  _buildQuickChip(
                    chip: chip,
                    selected: chip.isUrgentToggle
                        ? _urgentOnly
                        : (chip.categoryId == null
                            ? (activeCategory.isEmpty && !_urgentOnly)
                            : activeCategory == chip.categoryId),
                    isAr: isAr,
                    isDark: isDark,
                    onTap: () {
                      if (chip.isUrgentToggle) {
                        setState(() => _urgentOnly = !_urgentOnly);
                      } else if (chip.categoryId == null) {
                        setState(() => _urgentOnly = false);
                        provider.applyFilters(clearCategory: true);
                      } else if (activeCategory == chip.categoryId) {
                        provider.applyFilters(clearCategory: true);
                      } else {
                        provider.applyFilters(category: chip.categoryId);
                      }
                    },
                  ),
                  const SizedBox(width: 6),
                ],
                if (hasAnyFilter)
                  InkWell(
                    key: const ValueKey('feed_clear_filters_btn'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _resetAllFilters(provider),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 34),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.danger.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.filter_alt_off_rounded,
                            size: 14,
                            color: AppColors.danger,
                          ),
                          const SizedBox(width: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              isAr ? 'مسح' : 'Clear',
                              style: const TextStyle(
                                color: AppColors.danger,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ],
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

  Widget _buildQuickChip({
    required _QuickChipSpec chip,
    required bool selected,
    required bool isAr,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final key = chip.isUrgentToggle
        ? const ValueKey('feed_urgent_toggle')
        : ValueKey('feed_category_chip_${chip.keySuffix}');
    final surfaceBg = isDark ? _kFeedCanvasDark : _kFeedCanvasLight;
    final borderColor = isDark ? _kFeedBorderDark : _kFeedBorderLight;
    final selectedBg = chip.isUrgentToggle ? _kFeedGold : _kFeedNavy;
    final selectedFg = chip.isUrgentToggle ? _kFeedNavy : Colors.white;
    final unselectedFg = isDark ? Colors.white : _kFeedNavy;

    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        constraints: const BoxConstraints(minHeight: 34),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? selectedBg : surfaceBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? selectedBg : borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              chip.icon,
              size: 15,
              color: selected
                  ? (chip.isUrgentToggle ? _kFeedNavy : _kFeedGold)
                  : (chip.isUrgentToggle ? _kFeedGold : unselectedFg),
            ),
            const SizedBox(width: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                isAr ? chip.labelAr : chip.labelEn,
                style: TextStyle(
                  color: selected ? selectedFg : unselectedFg,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFiltersSheet(
    BuildContext context,
    WorksiteProvider provider,
    bool isAr,
  ) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? _kFeedSurfaceDark : _kFeedSurfaceLight;
    final borderColor = isDark ? _kFeedBorderDark : _kFeedBorderLight;
    final textPrimary = isDark ? Colors.white : _kFeedNavy;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final activeArea = provider.filterArea ?? '';
            final activeStatus = provider.filterStatus;
            final activeMaxBudget = provider.filterMaxBudgetMinor;
            final activeSort = provider.sortBy;
            final perspectiveAll = !_openMarketOnly &&
                !provider.filterOnlyMine &&
                !provider.filterAssignedToMe;
            final perspectiveOpen = _openMarketOnly &&
                !provider.filterOnlyMine &&
                !provider.filterAssignedToMe;

            void syncBoth(VoidCallback fn) {
              setState(fn);
              setSheetState(() {});
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: borderColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Icon(
                            Icons.tune_rounded,
                            color: isDark ? _kFeedGold : _kFeedNavy,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isAr ? 'تصفية وترتيب الطلبات' : 'Filter & Sort',
                              style: AppTypography.title(color: textPrimary)
                                  .copyWith(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              syncBoth(() => _resetAllFilters(provider));
                            },
                            child: Text(
                              isAr ? 'إعادة ضبط' : 'Reset',
                              style: const TextStyle(
                                color: AppColors.danger,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Perspective
                      _buildSheetSectionTitle(
                        isAr ? 'نطاق العرض' : 'View',
                        textPrimary,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildCompactFilterPill(
                            key: const ValueKey('feed_perspective_all'),
                            label: isAr ? 'الكل' : 'All',
                            selected: perspectiveAll,
                            isDark: isDark,
                            onTap: () => syncBoth(() {
                              _openMarketOnly = false;
                              provider.applyFilters(
                                onlyMine: false,
                                assignedToMe: false,
                              );
                            }),
                          ),
                          _buildCompactFilterPill(
                            key: const ValueKey('feed_perspective_open_market'),
                            label: isAr ? 'متاح لتقديم عرض' : 'Open to Bid',
                            selected: perspectiveOpen,
                            isDark: isDark,
                            onTap: () => syncBoth(() {
                              _openMarketOnly = true;
                              provider.applyFilters(
                                onlyMine: false,
                                assignedToMe: false,
                              );
                            }),
                          ),
                          _buildCompactFilterPill(
                            key: const ValueKey('feed_perspective_mine'),
                            label: isAr ? 'طلباتي' : 'My Requests',
                            selected: provider.filterOnlyMine,
                            isDark: isDark,
                            onTap: () => syncBoth(() {
                              _openMarketOnly = false;
                              provider.applyFilters(
                                onlyMine: true,
                                assignedToMe: false,
                              );
                            }),
                          ),
                          _buildCompactFilterPill(
                            key: const ValueKey('feed_perspective_assigned'),
                            label: isAr ? 'مهامي كمزود' : 'Assigned Jobs',
                            selected: provider.filterAssignedToMe,
                            isDark: isDark,
                            onTap: () => syncBoth(() {
                              _openMarketOnly = false;
                              provider.applyFilters(
                                onlyMine: false,
                                assignedToMe: true,
                              );
                            }),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Saudi Arabia Area
                      _buildSheetSectionTitle(
                        isAr ? 'المدينة / المنطقة' : 'City / Area',
                        textPrimary,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _areaFilterOptions.map((area) {
                          final selected = activeArea == area;
                          final label = area.isEmpty
                              ? (isAr ? 'كل المدن' : 'All Cities')
                              : AppStrings.translateCity(area, isArabic: isAr);
                          return _buildCompactFilterPill(
                            key: ValueKey(
                              'feed_area_chip_${area.isEmpty ? 'all' : area}',
                            ),
                            label: label,
                            selected: selected,
                            isDark: isDark,
                            onTap: () => syncBoth(() {
                              if (area.isEmpty) {
                                provider.applyFilters(clearArea: true);
                              } else {
                                provider.applyFilters(area: area);
                              }
                            }),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),

                      // Status & Max Budget
                      _buildSheetSectionTitle(
                        isAr ? 'الحالة والميزانية' : 'Status & Budget',
                        textPrimary,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildCompactFilterPill(
                            key: const ValueKey('feed_status_all'),
                            label: isAr ? 'كل الحالات' : 'All Statuses',
                            selected: activeStatus == null,
                            isDark: isDark,
                            onTap: () => syncBoth(
                              () => provider.applyFilters(clearStatus: true),
                            ),
                          ),
                          _buildCompactFilterPill(
                            key: const ValueKey('feed_status_open'),
                            label: WorkRequestStatus.open.label(isArabic: isAr),
                            selected: activeStatus == WorkRequestStatus.open,
                            isDark: isDark,
                            onTap: () => syncBoth(
                              () => provider.applyFilters(
                                status: WorkRequestStatus.open,
                              ),
                            ),
                          ),
                          _buildCompactFilterPill(
                            key: const ValueKey('feed_status_offers'),
                            label: WorkRequestStatus.offerReceived
                                .label(isArabic: isAr),
                            selected:
                                activeStatus == WorkRequestStatus.offerReceived,
                            isDark: isDark,
                            onTap: () => syncBoth(
                              () => provider.applyFilters(
                                status: WorkRequestStatus.offerReceived,
                              ),
                            ),
                          ),
                          ..._budgetSarOptions.where((b) => b != null).map((sar) {
                            final minor = sar! * 100;
                            final selected = activeMaxBudget == minor;
                            return _buildCompactFilterPill(
                              key: ValueKey('feed_budget_$sar'),
                              label: isAr ? '≤ $sar ر.س' : '≤ $sar SAR',
                              selected: selected,
                              isDark: isDark,
                              onTap: () => syncBoth(() {
                                if (selected) {
                                  provider.applyFilters(clearMaxBudget: true);
                                } else {
                                  provider.applyFilters(maxBudgetMinor: minor);
                                }
                              }),
                            );
                          }),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Sort
                      _buildSheetSectionTitle(
                        isAr ? 'ترتيب حسب' : 'Sort By',
                        textPrimary,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: WorksiteSortOption.values.map((opt) {
                          return _buildCompactFilterPill(
                            key: ValueKey('feed_sort_option_${opt.name}'),
                            label: _sortLabel(opt, isAr),
                            selected: activeSort == opt,
                            isDark: isDark,
                            onTap: () => syncBoth(
                              () => provider.applyFilters(sortBy: opt),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _kFeedNavy,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              isAr ? 'تطبيق الفلاتر' : 'Apply Filters',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                fontFamily: 'Cairo',
                              ),
                            ),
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
      },
    );
  }

  Widget _buildSheetSectionTitle(String title, Color color) {
    return Text(
      title,
      style: AppTypography.label(color: color).copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  Widget _buildCompactFilterPill({
    Key? key,
    required String label,
    required bool selected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final surfaceBg = isDark ? _kFeedCanvasDark : _kFeedCanvasLight;
    final borderColor = isDark ? _kFeedBorderDark : _kFeedBorderLight;

    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? _kFeedNavy : surfaceBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? _kFeedNavy : borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              Container(
                width: 6,
                height: 6,
                margin: const EdgeInsetsDirectional.only(end: 6),
                decoration: const BoxDecoration(
                  color: _kFeedGold,
                  shape: BoxShape.circle,
                ),
              ),
            ],
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  color: selected
                      ? Colors.white
                      : (isDark ? Colors.white : _kFeedNavy),
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedBody(
    BuildContext context,
    WorksiteProvider provider,
    List<WorkRequest> displayed,
    bool isAr,
    bool isDark,
    bool hasAnyFilter,
  ) {
    final surfaceBg = isDark ? _kFeedSurfaceDark : _kFeedSurfaceLight;
    final borderColor = isDark ? _kFeedBorderDark : _kFeedBorderLight;
    final textPrimary = isDark ? Colors.white : _kFeedNavy;
    final textSecondary =
        isDark ? Colors.white.withValues(alpha: 0.72) : AppColors.textSecondary;

    // 1. Loading skeleton
    if (provider.isLoading && displayed.isEmpty) {
      return ListView.separated(
        key: const ValueKey('feed_loading_skeleton'),
        padding: const EdgeInsets.fromLTRB(
          AppDimens.space16,
          AppDimens.space16,
          AppDimens.space16,
          92,
        ),
        itemCount: 3,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, idx) => _buildSkeletonCard(idx, isDark),
      );
    }

    // 2. Error state with Retry
    if (provider.hasError && displayed.isEmpty) {
      final errText = provider.localizedError(isArabic: isAr) ??
          (isAr
              ? 'تعذّر تحميل الطلبات حالياً.'
              : 'Unable to load requests right now.');
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimens.space24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              key: const ValueKey('feed_error_state'),
              padding: const EdgeInsets.all(AppDimens.space24),
              decoration: BoxDecoration(
                color: surfaceBg,
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_rounded,
                      color: AppColors.danger, size: 42),
                  const SizedBox(height: 12),
                  Text(
                    isAr ? 'تعذّر تحميل الطلبات' : 'Failed to Load Requests',
                    textAlign: TextAlign.center,
                    style: AppTypography.title(color: textPrimary).copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    errText,
                    textAlign: TextAlign.center,
                    style: AppTypography.bodySecondary(
                      color: textSecondary,
                    ).copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  MashwarButton(
                    key: const ValueKey('feed_retry_btn'),
                    text: isAr ? 'إعادة المحاولة' : 'Retry',
                    onPressed: () => provider.retryLastLoad(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // 3. Empty state
    if (displayed.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimens.space24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              key: const ValueKey('feed_empty_state'),
              padding: const EdgeInsets.all(AppDimens.space24),
              decoration: BoxDecoration(
                color: surfaceBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    color: isDark ? _kFeedGold : _kFeedNavy,
                    size: 40,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isAr
                        ? 'لا توجد طلبات توريد مطابقة'
                        : 'No Matching Supply Requests',
                    textAlign: TextAlign.center,
                    style: AppTypography.title(color: textPrimary).copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hasAnyFilter
                        ? (isAr
                            ? 'جرّب تعديل أو مسح الفلاتر المختارة لعرض طلبات إضافية.'
                            : 'Try adjusting or clearing active filters to see more requests.')
                        : (isAr
                            ? 'انشر أول طلب توريد لموقع عملك وسيظهر للمزودين المعتمدين في السعودية.'
                            : 'Publish a worksite supply request to reach approved providers across Saudi Arabia.'),
                    textAlign: TextAlign.center,
                    style: AppTypography.bodySecondary(
                      color: textSecondary,
                    ).copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (hasAnyFilter)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: textPrimary,
                        backgroundColor: surfaceBg,
                        side: BorderSide(color: borderColor),
                        minimumSize: const Size(double.infinity, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () => _resetAllFilters(provider),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          isAr ? 'مسح الفلاتر' : 'Clear Filters',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                    )
                  else
                    MashwarButton(
                      text: isAr ? 'أنشئ طلب توريد' : 'Create Supply Request',
                      onPressed: () => _openCreateRequest(context),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // 4. Populated responsive list with pull-to-refresh
    return RefreshIndicator(
      color: _kFeedNavy,
      onRefresh: () => provider.loadRequests(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isTwoColumn = constraints.maxWidth >= 820;
          if (!isTwoColumn) {
            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppDimens.space16,
                14,
                AppDimens.space16,
                96,
              ),
              itemCount: displayed.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) =>
                  _buildRequestCard(context, displayed[index], isAr, isDark),
            );
          }

          final rowCount = (displayed.length / 2).ceil();
          return ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppDimens.space16,
              14,
              AppDimens.space16,
              96,
            ),
            itemCount: rowCount,
            itemBuilder: (context, rowIdx) {
              final i1 = rowIdx * 2;
              final i2 = i1 + 1;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildRequestCard(
                          context, displayed[i1], isAr, isDark),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: i2 < displayed.length
                          ? _buildRequestCard(
                              context, displayed[i2], isAr, isDark)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildRequestCard(
    BuildContext context,
    WorkRequest req,
    bool isAr,
    bool isDark,
  ) {
    final sColor = _statusColor(req.status);
    final areaLabel =
        AppStrings.translateCity(req.municipality, isArabic: isAr);
    final urgent = _isUrgent(req) && _isActiveStatus(req.status);
    final hasInvoice = _hasInvoice(req);
    final hasAttachments = _hasAttachments(req);
    final currentUid = Provider.of<AuthProvider?>(context, listen: false)
        ?.user
        .id
        .trim();
    final isMine = currentUid != null &&
        currentUid.isNotEmpty &&
        req.requesterId == currentUid;

    final surfaceBg = isDark ? _kFeedSurfaceDark : _kFeedSurfaceLight;
    final canvasBg = isDark ? _kFeedCanvasDark : _kFeedCanvasLight;
    final borderColor = isDark ? _kFeedBorderDark : _kFeedBorderLight;
    final textPrimary = isDark ? Colors.white : _kFeedNavy;
    final textSecondary =
        isDark ? Colors.white.withValues(alpha: 0.72) : AppColors.textSecondary;

    void openDetails() {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => WorkRequestDetailsScreen(requestId: req.id),
        ),
      );
    }

    return MashwarFadeSlideIn(
      offsetY: 8,
      child: MashwarHoverCard(
        key: ValueKey('feed_request_card_${req.id}'),
        borderRadius: BorderRadius.circular(20),
        backgroundColor: surfaceBg,
        borderColor: borderColor,
        hoverBorderColor:
            (isDark ? _kFeedGold : _kFeedNavy).withValues(alpha: 0.45),
        padding: const EdgeInsets.all(16),
        onTap: openDetails,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Category Icon + Title + SAR Budget Pill
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MashwarCategoryIcon(
                  category: req.supplyCategory,
                  size: 42,
                  showSurface: true,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        req.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.title(color: textPrimary).copyWith(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // Saudi Delivery Area Badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: canvasBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.location_on_rounded,
                                  size: 12.5,
                                  color: isDark ? _kFeedGold : _kFeedNavy,
                                ),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    areaLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.label(color: textPrimary)
                                        .copyWith(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Status Badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: sColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              req.status.label(isArabic: isAr),
                              style: AppTypography.label(color: sColor)
                                  .copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          // Urgency Badge
                          if (urgent)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: _kFeedGold.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const MashwarLivePulseDot(
                                    color: AppColors.goldDark,
                                    size: 6,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isAr ? 'عاجل' : 'Urgent',
                                    style: AppTypography.label(
                                      color: isDark
                                          ? _kFeedGold
                                          : AppColors.goldDark,
                                    ).copyWith(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // SAR Budget Pill
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? _kFeedGold.withValues(alpha: 0.12)
                        : canvasBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _kFeedGold.withValues(alpha: 0.55),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      req.effectiveTotalMinor.format(isArabic: isAr),
                      style: AppTypography.title(
                        color: isDark ? _kFeedGold : _kFeedNavy,
                      ).copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Route Summary Box
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: canvasBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: MashwarRouteTimeline(
                from: req.pickupLocation,
                to: req.dropoffWorksite,
                compact: true,
              ),
            ),
            const SizedBox(height: 10),

            // Meta Row: Deadline + Offers Count + Invoice/Attachments
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 14,
                      color: textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        _formatDeadline(req, isAr),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(color: textSecondary).copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_offer_outlined,
                      size: 14,
                      color: _kFeedEmerald,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isAr
                          ? '${req.offerCount} عروض'
                          : '${req.offerCount} offers',
                      style: AppTypography.label(color: _kFeedEmerald).copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (hasInvoice)
                  _buildAttachmentPill(
                    icon: Icons.receipt_long_rounded,
                    label: isAr ? 'فاتورة' : 'Invoice',
                    color: _kFeedEmerald,
                    bgColor: _kFeedEmerald.withValues(alpha: 0.12),
                  )
                else if (hasAttachments)
                  _buildAttachmentPill(
                    icon: Icons.attach_file_rounded,
                    label: isAr ? 'مرفقات' : 'Files',
                    color: textPrimary,
                    bgColor: canvasBg,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: borderColor),
            const SizedBox(height: 10),

            // Footer Row: Requester + Quick Chat + 1-Tap Offer/Details CTA
            Row(
              children: [
                MashwarUserAvatar(
                  avatarUrl: null,
                  fullName: req.requesterName.isNotEmpty
                      ? req.requesterName
                      : 'عضو رفيقك',
                  size: 30,
                  borderWidth: 1.0,
                  borderColor: borderColor,
                  autoCommunityPortrait: true,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    req.requesterName.isNotEmpty
                        ? req.requesterName
                        : (isAr ? 'طالب الخدمة' : 'Requester'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label(color: textPrimary).copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                // Quick 1-tap Chat Action
                Material(
                  color: canvasBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: borderColor),
                  ),
                  child: InkWell(
                    key: ValueKey('feed_chat_btn_${req.id}'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _openDirectChat(context, req, isMine, isAr),
                    child: SizedBox(
                      width: 42,
                      height: 42,
                      child: Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 18,
                        color: isDark ? _kFeedGold : _kFeedNavy,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Primary 1-Tap CTA: Submit Offer / View Details
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: isMine ? _kFeedNavy : _kFeedEmerald,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: openDetails,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      isMine
                          ? (isAr ? 'عرض التفاصيل' : 'View Details')
                          : (isAr ? 'تقديم عرض' : 'Submit Offer'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttachmentPill({
    required IconData icon,
    required String label,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: AppTypography.label(color: color).copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeletonCard(int idx, bool isDark) {
    final surfaceBg = isDark ? _kFeedSurfaceDark : _kFeedSurfaceLight;
    final borderColor = isDark ? _kFeedBorderDark : _kFeedBorderLight;

    return Container(
      key: ValueKey('skeleton_item_$idx'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              MashwarShimmerBox(width: 96, height: 22, borderRadius: 10),
              MashwarShimmerBox(width: 78, height: 24, borderRadius: 10),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: const [
              MashwarShimmerBox(width: 40, height: 40, borderRadius: 12),
              SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MashwarShimmerBox(width: 210, height: 16, borderRadius: 6),
                    SizedBox(height: 6),
                    MashwarShimmerBox(width: 110, height: 14, borderRadius: 6),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const MashwarShimmerBox(height: 46, borderRadius: 12),
          const SizedBox(height: 10),
          Row(
            children: const [
              MashwarShimmerBox(width: 84, height: 14, borderRadius: 6),
              SizedBox(width: 10),
              MashwarShimmerBox(width: 64, height: 14, borderRadius: 6),
            ],
          ),
        ],
      ),
    );
  }
}
