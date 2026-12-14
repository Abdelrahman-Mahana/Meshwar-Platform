import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../core/widgets/mashwar_chip.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../core/widgets/mashwar_worksite_icons.dart';
import '../../data/models/board_ad_model.dart';
import '../../data/models/ride_model.dart';
import '../../state/auth_provider.dart';
import '../../state/board_provider.dart';
import '../../state/rides_provider.dart';
import '../board/board_extra_screens.dart';
import '../board/make_offer_sheet.dart';
import '../board/post_ad_screen.dart';
import '../chat/chat_screen.dart';
import '../driver/publish_ride_screen.dart';
import '../home/city_search_modal.dart';
import '../parcel/send_parcel_screen.dart';
import '../ride_details/ride_details_screen.dart';

// Unified Explore Hub Executive Design Tokens
const Color _kHubCanvasLight = Color(0xFFF4F7FB);
const Color _kHubCanvasDark = Color(0xFF0A1626);
const Color _kHubNavy = Color(0xFF0A2240);
const Color _kHubGold = Color(0xFFF5A524);
const Color _kHubSurfaceLight = Color(0xFFFFFFFF);
const Color _kHubSurfaceDark = Color(0xFF13263E);
const Color _kHubBorderLight = Color(0xFFDCE4EE);
const Color _kHubBorderDark = Color(0xFF233B59);
const Color _kHubEmerald = Color(0xFF0D9488);

class TripsAndParcelsHubScreen extends StatefulWidget {
  const TripsAndParcelsHubScreen({
    super.key,
    this.embeddedInTab = false,
    this.initialTabIndex = 0, // 0 = Available Traveler Trips, 1 = Passenger & Parcel Route Requests
    this.initialAcceptsParcelsOnly = false,
    this.initialRequestFilter = 0, // 0 = All, 1 = Ride Requests, 2 = Parcel & Errand Requests
  });

  final bool embeddedInTab;
  final int initialTabIndex;
  final bool initialAcceptsParcelsOnly;
  final int initialRequestFilter;

  @override
  State<TripsAndParcelsHubScreen> createState() =>
      _TripsAndParcelsHubScreenState();
}

class _TripsAndParcelsHubScreenState extends State<TripsAndParcelsHubScreen> {
  late int _tabIndex;
  late int _requestFilter;
  double _swapTurns = 0.0;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTabIndex.clamp(0, 1);
    _requestFilter = widget.initialRequestFilter.clamp(0, 2);

    if (widget.initialAcceptsParcelsOnly) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<RidesProvider>().setFilterAcceptsParcels(true);
      });
    }
  }

  @override
  void didUpdateWidget(covariant TripsAndParcelsHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex) {
      _tabIndex = widget.initialTabIndex.clamp(0, 1);
    }
    if (widget.initialRequestFilter != oldWidget.initialRequestFilter) {
      _requestFilter = widget.initialRequestFilter.clamp(0, 2);
    }
    if (widget.initialAcceptsParcelsOnly !=
        oldWidget.initialAcceptsParcelsOnly) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context
            .read<RidesProvider>()
            .setFilterAcceptsParcels(widget.initialAcceptsParcelsOnly);
      });
    }
  }

  Future<void> _selectCity({
    required bool isFrom,
    required RidesProvider rides,
    required BoardProvider board,
    required bool isAr,
  }) async {
    final currentVal = isFrom
        ? (rides.fromCity.isNotEmpty ? rides.fromCity : board.fromFilter)
        : (rides.toCity.isNotEmpty ? rides.toCity : board.toFilter);

    final picked = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => CitySearchModal(
          title: isFrom
              ? (isAr ? 'من أين تنطلق؟' : 'Departure City')
              : (isAr ? 'إلى أين تتجه؟' : 'Destination City'),
          initialValue: currentVal.isNotEmpty ? currentVal : null,
        ),
      ),
    );

    if (picked != null && picked.trim().isNotEmpty && mounted) {
      if (isFrom) {
        rides.setRoute(from: picked.trim());
        board.setRouteFilter(from: picked.trim());
      } else {
        rides.setRoute(to: picked.trim());
        board.setRouteFilter(to: picked.trim());
      }
    }
  }

  void _swapRoute(RidesProvider rides, BoardProvider board) {
    final currentFrom =
        rides.fromCity.isNotEmpty ? rides.fromCity : board.fromFilter;
    final currentTo = rides.toCity.isNotEmpty ? rides.toCity : board.toFilter;
    setState(() => _swapTurns += 0.5);
    rides.searchCorridor(from: currentTo, to: currentFrom);
    board.setRouteFilter(from: currentTo, to: currentFrom);
  }

  void _clearRoute(RidesProvider rides, BoardProvider board) {
    rides.clearRoute();
    board.clearRouteFilter();
  }

  void _openComposerSheet(BuildContext context, bool isAr) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? _kHubSurfaceDark : _kHubSurfaceLight,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MashwarSheetHeader(
                      title: isAr
                          ? 'ماذا تريد أن تنشر اليوم؟'
                          : 'What would you like to post?',
                      subtitle: isAr
                          ? 'اختر نوع الرحلة أو الطلب ليظهر فوراً للمسافرين على نفس الخط'
                          : 'Choose how you want to connect along your route',
                      onClose: () => Navigator.of(sheetCtx).pop(),
                    ),
                    const SizedBox(height: 16),
                    _ComposerOptionTile(
                      pillar: MashwarServicePillar.sharedTrips,
                      accentColor: _kHubNavy,
                      surfaceColor: _kHubCanvasLight,
                      title: isAr
                          ? 'مسافر ولديك مقاعد شاغرة (انشر رحلتك)'
                          : 'Traveling with Empty Seats (Publish Trip)',
                      subtitle: isAr
                          ? 'شارك مقاعد سيارتك أو استقبل طروداً خفيفة في طريقك'
                          : 'Share empty car seats and carry light parcels',
                      onTap: () {
                        final nav = Navigator.of(context);
                        Navigator.of(sheetCtx).pop();
                        nav.push(
                          MaterialPageRoute(
                            builder: (_) => const PublishRideScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    _ComposerOptionTile(
                      pillar: MashwarServicePillar.sharedTrips,
                      accentColor: _kHubNavy,
                      surfaceColor: _kHubCanvasLight,
                      badgeIcon: Icons.person_pin_circle_outlined,
                      title: isAr
                          ? 'تبحث عن سفر لوجهة معينة (انشر طلب رحلة)'
                          : 'Looking for a Ride (Post Ride Request)',
                      subtitle: isAr
                          ? 'انشر وجهتك وموعدك ليصلك عرض مباشر من مسافر'
                          : 'Post your route so travelers heading there can offer a seat',
                      onTap: () {
                        final nav = Navigator.of(context);
                        Navigator.of(sheetCtx).pop();
                        nav.push(
                          MaterialPageRoute(
                            builder: (_) => const PostAdScreen(
                              initialCategory: BoardAdType.rideRequest,
                              initialIntent: 0,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    _ComposerOptionTile(
                      pillar: MashwarServicePillar.routeParcels,
                      accentColor: _kHubEmerald,
                      surfaceColor: _kHubCanvasLight,
                      title: isAr
                          ? 'أرسل طرداً أو غرضاً على الطريق'
                          : 'Send a Parcel or Item Along the Route',
                      subtitle: isAr
                          ? 'اختر مسافراً متجهاً الآن أو انشر طلب طرد محمي بكود OTP'
                          : 'Pick an active traveler or post an OTP-protected parcel',
                      onTap: () {
                        final rides = context.read<RidesProvider>();
                        final nav = Navigator.of(context);
                        Navigator.of(sheetCtx).pop();
                        nav.push(
                          MaterialPageRoute(
                            builder: (_) => SendParcelScreen(
                              initialFromCity: rides.fromCity.isNotEmpty
                                  ? rides.fromCity
                                  : null,
                              initialToCity:
                                  rides.toCity.isNotEmpty ? rides.toCity : null,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  List<BoardAdModel> _filterBoardRequests(List<BoardAdModel> source) {
    Iterable<BoardAdModel> items = source;
    if (_requestFilter == 1) {
      items = items.where(
        (ad) =>
            ad.type == BoardAdType.rideRequest ||
            ad.type == BoardAdType.localTrip,
      );
    } else if (_requestFilter == 2) {
      items = items.where(
        (ad) =>
            ad.type == BoardAdType.parcelRequest ||
            ad.type == BoardAdType.errandService ||
            ad.type == BoardAdType.goodsDelivery,
      );
    } else {
      items = items.where((ad) => !ad.isOfferCard);
    }
    return items.toList();
  }

  @override
  Widget build(BuildContext context) {
    final rides = context.watch<RidesProvider>();
    final board = context.watch<BoardProvider>();
    final isAr = context.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _kHubCanvasDark : _kHubCanvasLight;
    final surfaceBg = isDark ? _kHubSurfaceDark : _kHubSurfaceLight;
    final borderColor = isDark ? _kHubBorderDark : _kHubBorderLight;

    final availableTrips = rides.filteredRides;
    final routeRequests = _filterBoardRequests(board.filteredAds);

    final activeFrom =
        rides.fromCity.isNotEmpty ? rides.fromCity : board.fromFilter;
    final activeTo = rides.toCity.isNotEmpty ? rides.toCity : board.toFilter;
    final hasRoute = activeFrom.isNotEmpty || activeTo.isNotEmpty;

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
                    onTap: () => Navigator.of(context).pop(),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: isDark ? Colors.white : _kHubNavy,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ),
              titleSpacing: 4,
              title: LayoutBuilder(
                builder: (context, titleConstraints) {
                  final showPillarIcon = titleConstraints.maxWidth >= 110;
                  final showSubtitle = titleConstraints.maxWidth >= 160;
                  return Row(
                    children: [
                      if (showPillarIcon) ...[
                        const MashwarServicePillarIcon(
                          pillar: MashwarServicePillar.sharedTrips,
                          size: 32,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr ? 'الرحلات والطرود' : 'Trips & Parcels',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.title(
                                color: isDark ? Colors.white : _kHubNavy,
                              ).copyWith(
                                fontSize: 17.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (showSubtitle)
                              Text(
                                isAr
                                    ? 'مقاعد شاغرة وطلبات طريق مباشرة'
                                    : 'Shared seats & parcels on active routes',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySecondary(
                                  color: AppColors.textSecondary,
                                ).copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              actions: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 12),
                  child: Center(
                    child: _buildComposerActionBtn(context, isAr),
                  ),
                ),
              ],
            ),
      body: SafeArea(
        top: !widget.embeddedInTab,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 860;
            final hPad = isWide ? AppDimens.space24 : AppDimens.space16;

            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isWide ? 1180 : 740),
                child: Column(
                  children: [
                    // Top Route Filter, Popular Corridors & Segment Control Header
                    Container(
                      decoration: BoxDecoration(
                        color: surfaceBg,
                        border: Border(
                          bottom: BorderSide(color: borderColor),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _kHubNavy.withValues(alpha: 0.03),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      padding: EdgeInsets.fromLTRB(
                        hPad,
                        widget.embeddedInTab ? 10 : 8,
                        hPad,
                        12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (widget.embeddedInTab)
                            Row(
                              children: [
                                Expanded(
                                  child: _buildRouteFilterBar(
                                    rides: rides,
                                    board: board,
                                    activeFrom: activeFrom,
                                    activeTo: activeTo,
                                    hasRoute: hasRoute,
                                    isAr: isAr,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _buildComposerActionBtn(
                                  context,
                                  isAr,
                                  compact: true,
                                ),
                              ],
                            )
                          else
                            _buildRouteFilterBar(
                              rides: rides,
                              board: board,
                              activeFrom: activeFrom,
                              activeTo: activeTo,
                              hasRoute: hasRoute,
                              isAr: isAr,
                            ),
                          const SizedBox(height: 10),

                          // 1-Tap Popular Saudi Arabia Corridor Chips
                          _buildPopularCorridorChips(
                            rides: rides,
                            board: board,
                            activeFrom: activeFrom,
                            activeTo: activeTo,
                            isAr: isAr,
                          ),
                          const SizedBox(height: 10),

                          // Crisp Inner Switch (Available Trips | Requests & Routes)
                          _buildSegmentedSwitcher(
                            isAr: isAr,
                            tripsCount: availableTrips.length,
                            requestsCount: routeRequests.length,
                          ),
                          const SizedBox(height: 10),

                          // Quick Contextual Filter Chips
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _buildParcelsFilterChip(rides, isAr),
                                const SizedBox(width: 8),
                                if (_tabIndex == 0) ...[
                                  MashwarChip(
                                    label: isAr ? 'الأقرب وقتاً' : 'Earliest',
                                    isSelected:
                                        rides.sortBy == SortOption.closestTime,
                                    onTap: () => rides
                                        .setSortOption(SortOption.closestTime),
                                  ),
                                  const SizedBox(width: 8),
                                  MashwarChip(
                                    label: isAr ? 'الأقل تكلفة' : 'Lowest Cost',
                                    isSelected:
                                        rides.sortBy == SortOption.cheapest,
                                    onTap: () => rides
                                        .setSortOption(SortOption.cheapest),
                                  ),
                                  const SizedBox(width: 8),
                                  MashwarChip(
                                    label: isAr ? 'سيدات فقط' : 'Ladies Only',
                                    isSelected: rides.filterLadiesOnly,
                                    onTap: rides.toggleFilterLadiesOnly,
                                  ),
                                ] else ...[
                                  MashwarChip(
                                    label: isAr ? 'كل الطلبات' : 'All Requests',
                                    isSelected: _requestFilter == 0,
                                    onTap: () =>
                                        setState(() => _requestFilter = 0),
                                  ),
                                  const SizedBox(width: 8),
                                  MashwarChip(
                                    label: isAr
                                        ? 'طلبات مقاعد وسفر'
                                        : 'Ride Requests',
                                    isSelected: _requestFilter == 1,
                                    onTap: () =>
                                        setState(() => _requestFilter = 1),
                                  ),
                                  const SizedBox(width: 8),
                                  MashwarChip(
                                    label: isAr
                                        ? 'طرود ومهام على الطريق'
                                        : 'Parcels & Errands',
                                    isSelected: _requestFilter == 2,
                                    onTap: () =>
                                        setState(() => _requestFilter = 2),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Feed Body
                    Expanded(
                      child: RefreshIndicator(
                        color: _kHubNavy,
                        onRefresh: () async {
                          await Future.wait([
                            rides.loadRides(),
                            board.loadBoardAds(),
                          ]);
                        },
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 260),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: _tabIndex == 0
                              ? (rides.isLoading && availableTrips.isEmpty
                                  ? MashwarListSkeleton(
                                      key: const ValueKey(
                                        'hub_trips_loading_skeleton',
                                      ),
                                      count: 4,
                                      padding: EdgeInsets.fromLTRB(
                                        hPad,
                                        14,
                                        hPad,
                                        88,
                                      ),
                                    )
                                  : _buildTripsFeed(
                                      key: const ValueKey(
                                        'hub_trips_feed_view',
                                      ),
                                      trips: availableTrips,
                                      rides: rides,
                                      board: board,
                                      hasRoute: hasRoute,
                                      isAr: isAr,
                                      isWide: isWide,
                                      hPad: hPad,
                                    ))
                              : (board.isLoading && routeRequests.isEmpty
                                  ? MashwarListSkeleton(
                                      key: const ValueKey(
                                        'hub_requests_loading_skeleton',
                                      ),
                                      count: 4,
                                      padding: EdgeInsets.fromLTRB(
                                        hPad,
                                        14,
                                        hPad,
                                        88,
                                      ),
                                    )
                                  : _buildRequestsFeed(
                                      key: const ValueKey(
                                        'hub_requests_feed_view',
                                      ),
                                      requests: routeRequests,
                                      rides: rides,
                                      board: board,
                                      hasRoute: hasRoute,
                                      isAr: isAr,
                                      isWide: isWide,
                                      hPad: hPad,
                                    )),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildComposerActionBtn(
    BuildContext context,
    bool isAr, {
    bool compact = false,
  }) {
    final isNarrow = compact || MediaQuery.sizeOf(context).width < 430;
    return FilledButton.icon(
      key: const ValueKey('hub_open_composer_btn'),
      style: FilledButton.styleFrom(
        backgroundColor: _kHubNavy,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: EdgeInsets.symmetric(
          horizontal: isNarrow ? 12 : 15,
          vertical: 10,
        ),
        minimumSize: const Size(0, 44),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      onPressed: () => _openComposerSheet(context, isAr),
      icon: const Icon(Icons.add_rounded, size: 17, color: _kHubGold),
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          isNarrow
              ? (isAr ? 'انشر' : 'Post')
              : (isAr ? 'انشر رحلة أو طلب' : 'Post Trip or Request'),
          maxLines: 1,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            fontFamily: 'Cairo',
          ),
        ),
      ),
    );
  }

  Widget _buildPopularCorridorChips({
    required RidesProvider rides,
    required BoardProvider board,
    required String activeFrom,
    required String activeTo,
    required bool isAr,
  }) {
    const corridors = <({String from, String to, String ar, String en})>[
      (from: '', to: '', ar: 'الكل', en: 'All'),
      (from: 'الرياض', to: 'جدة', ar: 'الرياض ← جدة', en: 'Riyadh → Jeddah'),
      (from: 'الرياض', to: 'الدمام', ar: 'الرياض ← الدمام', en: 'Riyadh → Dammam'),
      (
        from: 'الرياض',
        to: 'الخبر',
        ar: 'الرياض ← الخبر',
        en: 'Riyadh → Khobar'
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: corridors.map((corridor) {
          final isAll = corridor.from.isEmpty && corridor.to.isEmpty;
          final isSelected = isAll
              ? (activeFrom.isEmpty && activeTo.isEmpty)
              : (activeFrom == corridor.from && activeTo == corridor.to);
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                if (isAll) {
                  _clearRoute(rides, board);
                } else {
                  rides.searchCorridor(from: corridor.from, to: corridor.to);
                  board.setRouteFilter(from: corridor.from, to: corridor.to);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                constraints: const BoxConstraints(minHeight: 38),
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                decoration: BoxDecoration(
                  color: isSelected ? _kHubNavy : _kHubSurfaceLight,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected ? _kHubNavy : _kHubBorderLight,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isAll) ...[
                      Icon(
                        Icons.near_me_outlined,
                        size: 13.5,
                        color: isSelected ? _kHubGold : _kHubEmerald,
                      ),
                      const SizedBox(width: 5),
                    ],
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isAr ? corridor.ar : corridor.en,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w600,
                          color: isSelected ? Colors.white : _kHubNavy,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRouteFilterBar({
    required RidesProvider rides,
    required BoardProvider board,
    required String activeFrom,
    required String activeTo,
    required bool hasRoute,
    required bool isAr,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _kHubCanvasLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasRoute
              ? _kHubNavy.withValues(alpha: 0.30)
              : _kHubBorderLight,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _selectCity(
                isFrom: true,
                rides: rides,
                board: board,
                isAr: isAr,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        color: _kHubEmerald,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isAr ? 'من أين' : 'From',
                            style: AppTypography.label(
                              color: AppColors.textSecondary,
                            ).copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            activeFrom.isNotEmpty
                                ? context.trCity(activeFrom)
                                : (isAr ? 'كل نقاط الانطلاق' : 'Any origin'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body().copyWith(
                              fontSize: 13.5,
                              fontWeight: activeFrom.isNotEmpty
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: activeFrom.isNotEmpty
                                  ? _kHubNavy
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _swapRoute(rides, board),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: _kHubBorderLight),
                ),
                child: AnimatedRotation(
                  turns: _swapTurns,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: const Icon(
                    Icons.swap_horiz_rounded,
                    size: 18,
                    color: _kHubNavy,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _selectCity(
                isFrom: false,
                rides: rides,
                board: board,
                isAr: isAr,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: _kHubGold,
                        borderRadius: BorderRadius.circular(2.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isAr ? 'إلى أين' : 'To',
                            style: AppTypography.label(
                              color: AppColors.textSecondary,
                            ).copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            activeTo.isNotEmpty
                                ? context.trCity(activeTo)
                                : (isAr ? 'كل الوجهات' : 'Any destination'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body().copyWith(
                              fontSize: 13.5,
                              fontWeight: activeTo.isNotEmpty
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: activeTo.isNotEmpty
                                  ? _kHubNavy
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (hasRoute) ...[
            const SizedBox(width: 4),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: isAr ? 'مسح المسار' : 'Clear route',
              onPressed: () => _clearRoute(rides, board),
              icon: const Icon(
                Icons.close_rounded,
                size: 18,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildParcelsFilterChip(RidesProvider rides, bool isAr) {
    final selected = rides.filterAcceptsParcels;
    return InkWell(
      key: const ValueKey('hub_filter_parcels_chip'),
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        rides.toggleFilterAcceptsParcels();
        if (_tabIndex == 1 && !selected) {
          setState(() => _requestFilter = 2);
        } else if (_tabIndex == 1 && selected && _requestFilter == 2) {
          setState(() => _requestFilter = 0);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        constraints: const BoxConstraints(minHeight: 38),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? _kHubNavy : _kHubSurfaceLight,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? _kHubNavy : _kHubBorderLight,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 14.5,
              color: selected ? _kHubGold : _kHubEmerald,
            ),
            const SizedBox(width: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                isAr ? 'يقبل طرود في طريقه' : 'Accepts Parcels on Route',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : _kHubNavy,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSegmentedSwitcher({
    required bool isAr,
    required int tripsCount,
    required int requestsCount,
  }) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _kHubCanvasLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kHubBorderLight),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentTabButton(
              key: const ValueKey('hub_tab_trips'),
              isSelected: _tabIndex == 0,
              accentColor: _kHubGold,
              icon: Icons.directions_car_outlined,
              label: isAr ? 'رحلات متاحة' : 'Available Trips',
              count: tripsCount,
              onTap: () => setState(() => _tabIndex = 0),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentTabButton(
              key: const ValueKey('hub_tab_requests'),
              isSelected: _tabIndex == 1,
              accentColor: _kHubGold,
              icon: Icons.alt_route_rounded,
              label: isAr ? 'طلبات وطرق' : 'Requests & Routes',
              count: requestsCount,
              onTap: () => setState(() => _tabIndex = 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTripsFeed({
    required Key key,
    required List<RideModel> trips,
    required RidesProvider rides,
    required BoardProvider board,
    required bool hasRoute,
    required bool isAr,
    required bool isWide,
    required double hPad,
  }) {
    if (trips.isEmpty) {
      return ListView(
        key: key,
        padding: EdgeInsets.all(hPad),
        children: [
          const SizedBox(height: 32),
          _buildEmptyStateCard(
            pillar: MashwarServicePillar.sharedTrips,
            title: isAr
                ? 'لا توجد رحلات مطابقة لهذا المسار حالياً'
                : 'No matching traveler trips right now',
            subtitle: isAr
                ? 'انشر طلب رحلة أو طرد على هذا المسار ليصلك عرض فور تحرك مسافر بنفس الاتجاه.'
                : 'Post a route or parcel request so travelers heading this way can send you an offer.',
            primaryLabel:
                isAr ? 'اطلب مقعداً أو طرداً على المسار' : 'Post Route Request',
            onPrimary: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PostAdScreen(
                    initialCategory: BoardAdType.rideRequest,
                    initialIntent: 0,
                  ),
                ),
              );
            },
            secondaryLabel: hasRoute
                ? (isAr ? 'عرض كل المسارات' : 'Show All Routes')
                : null,
            onSecondary:
                hasRoute ? () => _clearRoute(rides, board) : null,
          ),
        ],
      );
    }

    if (!isWide) {
      return ListView.builder(
        key: key,
        padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 88),
        itemCount: trips.length,
        itemBuilder: (context, index) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildTripCard(context, trips[index], isAr, index),
          );
        },
      );
    }

    final rowCount = (trips.length / 2).ceil();
    return ListView.builder(
      key: key,
      padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 88),
      itemCount: rowCount,
      itemBuilder: (context, rowIdx) {
        final first = rowIdx * 2;
        final second = first + 1;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildTripCard(context, trips[first], isAr, first),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: second < trips.length
                    ? _buildTripCard(context, trips[second], isAr, second)
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTripCard(
    BuildContext context,
    RideModel ride,
    bool isAr,
    int index,
  ) {
    final currentUid = context.watch<AuthProvider?>()?.user.id.trim();
    final isOwnRide = currentUid != null &&
        currentUid.isNotEmpty &&
        ride.driverId?.trim() == currentUid;
    final fromCity = context.trCity(ride.fromCity);
    final toCity = context.trCity(ride.toCity);

    return MashwarFadeSlideIn(
      duration: Duration(milliseconds: 200 + (index.clamp(0, 4) * 20)),
      offsetY: 8,
      child: MashwarHoverCard(
        backgroundColor: _kHubSurfaceLight,
        borderColor: _kHubBorderLight,
        hoverBorderColor: _kHubNavy.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
        padding: const EdgeInsets.all(16),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => RideDetailsScreen(ride: ride)),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Route Timeline + Prominent SAR Price Chip
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MashwarRouteTimeline(
                        from: fromCity,
                        to: toCity,
                        compact: true,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${ride.pickupPoint} · ${ride.dropoffPoint}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySecondary(
                          color: AppColors.textSecondary,
                        ).copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _kHubCanvasLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _kHubGold.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${ride.pricePerSeat} ${isAr ? 'ر.س' : 'SAR'}',
                        style: AppTypography.title(color: _kHubNavy).copyWith(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      Text(
                        isAr ? 'للمقعد' : 'per seat',
                        style: AppTypography.label(
                          color: AppColors.textSecondary,
                        ).copyWith(fontSize: 10.5, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (ride.stopoverCity != null &&
                ride.stopoverCity!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.linear_scale_rounded,
                    size: 14,
                    color: Color(0xFF0D9488),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      isAr
                          ? 'يمر عبر ${context.trCity(ride.stopoverCity!)}'
                          : 'Via ${context.trCity(ride.stopoverCity!)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label(
                        color: AppColors.textSecondary,
                      ).copyWith(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),

            // Row 2: Departure time + Seats/Capacity + Parcel capability
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE6EDF2)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 13.5,
                        color: AppColors.navy,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '${ride.departureTime} · ${context.trDate(ride.departureDate)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: ride.remainingSeats > 0
                        ? const Color(0xFFEBF7F5)
                        : AppColors.dangerBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.event_seat_outlined,
                        size: 13,
                        color: ride.remainingSeats > 0
                            ? const Color(0xFF0D9488)
                            : AppColors.danger,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          ride.remainingSeats > 0
                              ? (isAr
                                  ? '${ride.remainingSeats} مقاعد'
                                  : '${ride.remainingSeats} seats')
                              : (isAr ? 'مكتمل' : 'Full'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: ride.remainingSeats > 0
                                ? const Color(0xFF0D9488)
                                : AppColors.danger,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (ride.acceptsParcels)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE6EDF2)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.inventory_2_outlined,
                          size: 13,
                          color: Color(0xFF0D9488),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            isAr
                                ? 'طرود · ${ride.parcelPrice} ر.س'
                                : 'Parcels · ${ride.parcelPrice} SAR',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.navy,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (ride.isLadiesOnly)
                  const MashwarBadge(type: BadgeType.ladiesOnly),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1, color: Color(0xFFE6EDF2)),
            const SizedBox(height: 12),

            // Row 3: Traveler Identity + Action CTA
            Row(
              children: [
                MashwarUserAvatar(
                  avatarUrl: null,
                  fullName: ride.driverName,
                  size: 36,
                  borderWidth: 1,
                  borderColor: const Color(0xFFE6EDF2),
                  autoCommunityPortrait: true,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              ride.driverName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body(color: AppColors.navy)
                                  .copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (ride.isVerified) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _kHubEmerald.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.verified_rounded,
                                    size: 12.5,
                                    color: _kHubEmerald,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    isAr ? 'موثق' : 'Verified',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: _kHubEmerald,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 13.5,
                            color: AppColors.gold,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '${ride.driverRating}',
                            style: AppTypography.label(color: AppColors.navy)
                                .copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              '· ${ride.driverCar}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodySecondary(
                                color: AppColors.textSecondary,
                              ).copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!isOwnRide) ...[
                  const SizedBox(width: 6),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: isAr ? 'محادثة المسافر' : 'Chat Traveler',
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                            driverName: ride.driverName,
                            driverCar: ride.driverCar,
                            driverPhone: ride.driverPhone,
                            tripRoute: context
                                .trRoute('${ride.fromCity} ← ${ride.toCity}'),
                            recipientId: ride.driverId,
                            contextType: 'ride',
                            contextId: ride.id,
                          ),
                        ),
                      );
                    },
                    icon: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE6EDF2)),
                      ),
                      child: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 16,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),

            // Focused Action Bar
            LayoutBuilder(
              builder: (context, actionConstraints) {
                final stackButtons =
                    actionConstraints.maxWidth < 290 && ride.acceptsParcels;

                final bookBtn = FilledButton(
                  key: ValueKey('hub_book_seat_${ride.id}'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _kHubNavy,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RideDetailsScreen(ride: ride),
                      ),
                    );
                  },
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      isAr ? 'احجز مقعداً' : 'Book Seat',
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                );

                if (!ride.acceptsParcels) {
                  return SizedBox(width: double.infinity, child: bookBtn);
                }

                final parcelBtn = OutlinedButton.icon(
                  key: ValueKey('hub_send_parcel_${ride.id}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _kHubNavy,
                    backgroundColor: _kHubSurfaceLight,
                    side: const BorderSide(color: _kHubBorderLight),
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => SendParcelScreen(ride: ride),
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.inventory_2_outlined,
                    size: 16,
                    color: _kHubEmerald,
                  ),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      isAr ? 'أرسل طرد' : 'Send Parcel',
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _kHubNavy,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                );

                if (stackButtons) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      bookBtn,
                      const SizedBox(height: 8),
                      parcelBtn,
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: bookBtn),
                    const SizedBox(width: 10),
                    Expanded(child: parcelBtn),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRequestsFeed({
    required Key key,
    required List<BoardAdModel> requests,
    required RidesProvider rides,
    required BoardProvider board,
    required bool hasRoute,
    required bool isAr,
    required bool isWide,
    required double hPad,
  }) {
    if (requests.isEmpty) {
      return ListView(
        key: key,
        padding: EdgeInsets.all(hPad),
        children: [
          const SizedBox(height: 32),
          _buildEmptyStateCard(
            pillar: MashwarServicePillar.routeParcels,
            title: isAr
                ? 'لا توجد طلبات مسجلة على هذا الخط حالياً'
                : 'No open route requests right now',
            subtitle: isAr
                ? 'كن أول من ينشر طلب سفر أو توصيل طرد على هذا المسار.'
                : 'Be the first to post a ride or parcel request on this route.',
            primaryLabel: isAr ? 'أرسل طرداً على الطريق' : 'Send Route Parcel',
            onPrimary: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SendParcelScreen()),
              );
            },
            secondaryLabel: (hasRoute || _requestFilter != 0)
                ? (isAr ? 'عرض كافة الطلبات' : 'Show All Requests')
                : null,
            onSecondary: (hasRoute || _requestFilter != 0)
                ? () {
                    setState(() => _requestFilter = 0);
                    _clearRoute(rides, board);
                  }
                : null,
          ),
        ],
      );
    }

    if (!isWide) {
      return ListView.builder(
        key: key,
        padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 88),
        itemCount: requests.length,
        itemBuilder: (context, index) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildRequestCard(context, requests[index], isAr, index),
          );
        },
      );
    }

    final rowCount = (requests.length / 2).ceil();
    return ListView.builder(
      key: key,
      padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 88),
      itemCount: rowCount,
      itemBuilder: (context, rowIdx) {
        final first = rowIdx * 2;
        final second = first + 1;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildRequestCard(context, requests[first], isAr, first),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: second < requests.length
                    ? _buildRequestCard(context, requests[second], isAr, second)
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRequestCard(
    BuildContext context,
    BoardAdModel ad,
    bool isAr,
    int index,
  ) {
    final isParcelOrErrand = ad.type == BoardAdType.parcelRequest ||
        ad.type == BoardAdType.errandService ||
        ad.type == BoardAdType.goodsDelivery;
    final currentUid =
        Provider.of<AuthProvider?>(context, listen: false)?.user.id;
    final isOwnAd = ad.isOwnedBy(currentUid);
    final isOfferSent = ad.status == BoardAdStatus.offerSent;
    final fromCity = context.trCity(ad.fromCity);
    final toCity = context.trCity(ad.toCity);

    void openOfferFlow() {
      if (isOwnAd) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => BoardAdOffersScreen(ad: ad)),
        );
      } else {
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => MakeOfferSheet(ad: ad),
        );
      }
    }

    return MashwarFadeSlideIn(
      duration: Duration(milliseconds: 200 + (index.clamp(0, 4) * 20)),
      offsetY: 8,
      child: MashwarHoverCard(
        backgroundColor: _kHubSurfaceLight,
        borderColor: isOfferSent ? _kHubEmerald : _kHubBorderLight,
        hoverBorderColor: _kHubNavy.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
        padding: const EdgeInsets.all(16),
        onTap: openOfferFlow,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Route Timeline + Prominent SAR Price Chip
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MashwarRouteTimeline(
                        from: fromCity,
                        to: toCity,
                        compact: true,
                      ),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isParcelOrErrand
                                  ? _kHubEmerald.withValues(alpha: 0.10)
                                  : _kHubCanvasLight,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isParcelOrErrand
                                    ? _kHubEmerald.withValues(alpha: 0.25)
                                    : _kHubBorderLight,
                              ),
                            ),
                            child: Text(
                              ad.displaySubTag(isAr),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isParcelOrErrand
                                    ? _kHubEmerald
                                    : _kHubNavy,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.schedule_rounded,
                                size: 13.5,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  ad.timeText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.label(
                                    color: AppColors.textSecondary,
                                  ).copyWith(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (ad.isLadiesOnly)
                            const MashwarBadge(type: BadgeType.ladiesOnly),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _kHubCanvasLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _kHubGold.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${ad.priceOrBudget} ${isAr ? 'ر.س' : 'SAR'}',
                        style: AppTypography.title(color: _kHubNavy).copyWith(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      Text(
                        ad.priceTagLabel(isAr),
                        style: AppTypography.label(
                          color: AppColors.textSecondary,
                        ).copyWith(fontSize: 10.5, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (ad.description.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                ad.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySecondary(
                  color: AppColors.textSecondary,
                ).copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 12),
            const Divider(height: 1, color: Color(0xFFE6EDF2)),
            const SizedBox(height: 12),

            // Row 2 & 3: Requester + Focused Primary CTA
            Row(
              children: [
                MashwarUserAvatar(
                  avatarUrl: null,
                  fullName: ad.authorName,
                  size: 34,
                  borderWidth: 1,
                  borderColor: const Color(0xFFE6EDF2),
                  autoCommunityPortrait: true,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              ad.authorName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body(color: AppColors.navy)
                                  .copyWith(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (ad.isVerified) ...[
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.verified_rounded,
                              size: 14,
                              color: Color(0xFF0D9488),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        '${context.trDate(ad.timeAgo)} · ★ ${ad.authorRating}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(
                          color: AppColors.textSecondary,
                        ).copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isOwnAd) ...[
                  const SizedBox(width: 6),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: isAr ? 'محادثة مباشرة' : 'Direct Chat',
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                            driverName: ad.authorName,
                            driverCar: ad.timeText,
                            tripRoute: context.trRoute(ad.route),
                            recipientId: ad.authorId,
                            contextType: 'board',
                            contextId: ad.id,
                          ),
                        ),
                      );
                    },
                    icon: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE6EDF2)),
                      ),
                      child: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 16,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                Flexible(
                  child: FilledButton(
                    key: ValueKey('hub_make_offer_${ad.id}'),
                    style: FilledButton.styleFrom(
                      backgroundColor: isOfferSent ? _kHubEmerald : _kHubNavy,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: openOfferFlow,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isOwnAd
                            ? (isAr ? 'مراجعة العروض' : 'View Offers')
                            : isOfferSent
                                ? (isAr
                                    ? 'تم العرض (${ad.myOfferPrice ?? ad.priceOrBudget} ر.س)'
                                    : 'Sent (${ad.myOfferPrice ?? ad.priceOrBudget} SAR)')
                                : (isAr ? 'قدّم عرضك' : 'Make Offer'),
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Cairo',
                        ),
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

  Widget _buildEmptyStateCard({
    required MashwarServicePillar pillar,
    required String title,
    required String subtitle,
    required String primaryLabel,
    required VoidCallback onPrimary,
    String? secondaryLabel,
    VoidCallback? onSecondary,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _kHubSurfaceLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kHubBorderLight),
        boxShadow: [
          BoxShadow(
            color: _kHubNavy.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MashwarServicePillarIcon(pillar: pillar, size: 54),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTypography.title(color: _kHubNavy).copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTypography.bodySecondary(
              color: AppColors.textSecondary,
            ).copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _kHubNavy,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 46),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: onPrimary,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                primaryLabel,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          ),
          if (secondaryLabel != null && onSecondary != null) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: _kHubNavy,
                backgroundColor: _kHubSurfaceLight,
                side: const BorderSide(color: _kHubBorderLight),
                minimumSize: const Size(0, 44),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: onSecondary,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  secondaryLabel,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _kHubNavy,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SegmentTabButton extends StatelessWidget {
  const _SegmentTabButton({
    super.key,
    required this.isSelected,
    required this.accentColor,
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });

  final bool isSelected;
  final Color accentColor;
  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? _kHubNavy : Colors.transparent,
          borderRadius: BorderRadius.circular(13),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: _kHubNavy.withValues(alpha: 0.14),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? accentColor : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: isSelected ? Colors.white : _kHubNavy,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected
                    ? _kHubGold.withValues(alpha: 0.22)
                    : _kHubBorderLight.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? _kHubGold : AppColors.textSecondary,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComposerOptionTile extends StatelessWidget {
  const _ComposerOptionTile({
    required this.pillar,
    required this.accentColor,
    required this.surfaceColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badgeIcon,
  });

  final MashwarServicePillar pillar;
  final Color accentColor;
  final Color surfaceColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final IconData? badgeIcon;

  @override
  Widget build(BuildContext context) {
    return MashwarHoverCard(
      backgroundColor: _kHubSurfaceLight,
      borderColor: _kHubBorderLight,
      hoverBorderColor: _kHubNavy,
      borderRadius: BorderRadius.circular(20),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          if (badgeIcon != null)
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _kHubBorderLight),
              ),
              child: Icon(badgeIcon, color: accentColor, size: 22),
            )
          else
            MashwarServicePillarIcon(pillar: pillar, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.body(color: _kHubNavy).copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: AppTypography.bodySecondary(
                    color: AppColors.textSecondary,
                  ).copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 15,
            color: AppColors.textSecondary,
          ),
        ],
      ),
    );
  }
}
