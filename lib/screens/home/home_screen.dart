import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/route_compatibility.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_google_map_panel.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../core/widgets/mashwar_worksite_icons.dart';
import '../../data/models/board_ad_model.dart';
import '../../data/models/parcel_model.dart';
import '../../data/models/ride_model.dart';
import '../../data/models/user_model.dart';
import '../../data/models/worksite_models.dart';
import '../../data/repositories/app_repositories.dart';
import '../../data/repositories/contracts/i_maps_repository.dart';
import '../../data/services/google_maps_service.dart';
import '../../state/admin_provider.dart';
import '../../state/auth_provider.dart';
import '../../state/board_provider.dart';
import '../../state/chat_provider.dart';
import '../../state/parcels_provider.dart';
import '../../state/rides_provider.dart';
import '../../state/worksite_provider.dart';
import '../account/account_extra_screens.dart';
import '../auth/id_verification_screen.dart';
import '../board/make_offer_sheet.dart';
import '../chat/messages_inbox_screen.dart';
import '../driver/driver_onboarding_screens.dart';
import '../driver/driver_rides_management_screens.dart';
import '../driver/publish_ride_screen.dart';
import '../escrow/service_escrow_screen.dart';
import '../parcel/parcel_tracking_screen.dart';
import '../parcel/send_parcel_screen.dart';
import '../ride_details/ride_details_screen.dart';
import '../safety/safety_screens.dart';
import '../trips/trips_and_parcels_hub_screen.dart';
import '../worksite/create_work_request_screen.dart';
import '../worksite/provider_profile_screen.dart';
import '../worksite/work_request_details_screen.dart';
import '../worksite/work_requests_feed_screen.dart';
import 'city_search_modal.dart';
import 'provider_earnings_calculator_sheet.dart';

/// Flagship 3-Service Home Screen for MASHWAR in the official brand palette
/// (`Navy #0F2A43` · `Teal #1B7F79` · `Gold #F5A524` · `Sand #FAF7F0`):
/// - Top 3-Icon Studio Service Launcher (`رحلة ومقاعد` · `طرد مع مسافر` · `شراء وتوريد`)
///   + Smart Origin/Destination Route Search
/// - Full-frame, natural-aspect, non-repeating photography (`0` duplicate images,
///   `0` dark overlay cropping)
/// - Bidirectional 3 Core Services, 3-Step Visual Journey, Live Travelers,
///   Quick Supply Categories, Active Requests & Interactive Corridor Map.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isProvideMode = false; // false = Request a Service (default), true = Provide a Service
  int _selectedHeroMode = 0; // 0 = Trips, 1 = Parcels, 2 = Supply & Tasks
  double _swapTurns = 0.0;
  bool _dismissedOnboardingChecklist = false;

  MashwarMapVehicleMode get _activeHomeVehicleMode {
    switch (_selectedHeroMode) {
      case 1:
        return MashwarMapVehicleMode.parcel;
      case 2:
        return MashwarMapVehicleMode.supply;
      default:
        return MashwarMapVehicleMode.trip;
    }
  }

  String _resolveDistinctCorridorDestination(String from, String candidate) {
    final cleanFrom = from.trim();
    final cleanCandidate = candidate.trim();
    final fromHub = GoogleMapsService.resolveHubEntry(cleanFrom);
    final candHub = GoogleMapsService.resolveHubEntry(cleanCandidate);
    final bool sameHub = cleanCandidate.isEmpty ||
        cleanFrom.toLowerCase() == cleanCandidate.toLowerCase() ||
        (fromHub != null && candHub != null && fromHub.id == candHub.id);
    if (!sameHub) return cleanCandidate;
    if (fromHub?.id == 'lusail' || cleanFrom == 'لوسيل') {
      return 'الدوحة';
    }
    if (fromHub?.id == 'doha' || cleanFrom == 'الدوحة') {
      return 'الخور';
    }
    return 'لوسيل';
  }

  String? _selectedSavedWorksiteId;
  RouteDetails? _corridorRouteDetails;
  String? _lastCorridorFrom;
  String? _lastCorridorTo;
  int _corridorLoadSeq = 0;
  bool _didAttemptInitialLoad = false;
  WorksiteProvider? _lastInitializedWorksite;

  WorksiteProvider? _fallbackWorksiteProvider;
  RidesProvider? _fallbackRidesProvider;
  BoardProvider? _fallbackBoardProvider;
  ParcelsProvider? _fallbackParcelsProvider;

  WorksiteProvider _resolveWorksite(BuildContext context, AuthProvider auth) {
    final provided = context.watch<WorksiteProvider?>();
    if (provided != null) return provided;
    return _fallbackWorksiteProvider ??= WorksiteProvider(
      initialUserId: auth.user.id.isNotEmpty ? auth.user.id : null,
      initialUserName:
          auth.user.fullName.isNotEmpty ? auth.user.fullName : null,
    );
  }

  RidesProvider _resolveRides(BuildContext context) {
    final provided = context.watch<RidesProvider?>();
    if (provided != null) return provided;
    return _fallbackRidesProvider ??= RidesProvider();
  }

  BoardProvider _resolveBoard(BuildContext context) {
    final provided = context.watch<BoardProvider?>();
    if (provided != null) return provided;
    return _fallbackBoardProvider ??= BoardProvider();
  }

  ParcelsProvider _resolveParcels(BuildContext context) {
    final provided = context.watch<ParcelsProvider?>();
    if (provided != null) return provided;
    return _fallbackParcelsProvider ??= ParcelsProvider();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _didAttemptInitialLoad) return;
      _didAttemptInitialLoad = true;

      final auth = context.read<AuthProvider?>();
      final rides = context.read<RidesProvider?>() ?? _fallbackRidesProvider;
      final board = context.read<BoardProvider?>() ?? _fallbackBoardProvider;
      final parcels =
          context.read<ParcelsProvider?>() ?? _fallbackParcelsProvider;
      final ws = context.read<WorksiteProvider?>() ?? _fallbackWorksiteProvider;

      rides?.loadRides();
      board?.loadBoardAds();
      parcels?.loadParcels();

      if (ws != null) {
        _lastInitializedWorksite = ws;
        if (ws.allLoadedRequests.isEmpty && !ws.isLoading && !ws.hasError) {
          ws.loadRequests();
        }
        ws.loadNotifications();
        final uid = ws.currentUserId ?? auth?.user.id ?? '';
        if (uid.isNotEmpty && ws.savedWorksites.isEmpty) {
          ws.loadSavedWorksites(uid);
        }
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ws = Provider.of<WorksiteProvider?>(context, listen: false);
    if (ws != null && ws != _lastInitializedWorksite) {
      _lastInitializedWorksite = ws;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (ws.allLoadedRequests.isEmpty && !ws.isLoading && !ws.hasError) {
          ws.loadRequests();
        }
      });
    }
  }

  @override
  void dispose() {
    _fallbackWorksiteProvider?.dispose();
    _fallbackRidesProvider?.dispose();
    _fallbackBoardProvider?.dispose();
    _fallbackParcelsProvider?.dispose();
    super.dispose();
  }

  Future<void> _pickHeroCity({
    required BuildContext context,
    required RidesProvider rides,
    required BoardProvider board,
    required bool isFrom,
    required bool isAr,
  }) async {
    final selected = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => CitySearchModal(
          title: isFrom
              ? (isAr ? 'نقطة الانطلاق' : 'Origin City')
              : (isAr ? 'الوجهة المطلوبة' : 'Destination City'),
          initialValue: isFrom ? rides.fromCity : rides.toCity,
        ),
      ),
    );
    if (selected != null && mounted) {
      if (isFrom) {
        rides.setRoute(from: selected);
        board.setRouteFilter(from: selected);
      } else {
        rides.setRoute(to: selected);
        board.setRouteFilter(to: selected);
      }
    }
  }

  Future<void> _pickHeroOnMap({
    required BuildContext context,
    required RidesProvider rides,
    required BoardProvider board,
    required bool isFrom,
    required bool isAr,
  }) async {
    final picked = await openMashwarMapPicker(
      context,
      initialLocation: isFrom ? rides.fromCity : rides.toCity,
      origin: rides.fromCity.trim().isNotEmpty ? rides.fromCity : null,
      destination: rides.toCity.trim().isNotEmpty ? rides.toCity : null,
      enableGps: true,
      pickMode:
          isFrom ? MashwarMapPickMode.origin : MashwarMapPickMode.destination,
      titleAr:
          isFrom ? 'اختر نقطة الانطلاق على الخريطة' : 'اختر الوجهة على الخريطة',
      titleEn: isFrom ? 'Pick Origin on Map' : 'Pick Destination on Map',
    );
    if (picked != null && mounted) {
      final label = picked.localizedLabel(isArabic: isAr);
      if (isFrom) {
        rides.setRoute(from: label);
        board.setRouteFilter(from: label);
      } else {
        rides.setRoute(to: label);
        board.setRouteFilter(to: label);
      }
    }
  }

  void _triggerHeroAction({
    required BuildContext context,
    required RidesProvider rides,
    required BoardProvider board,
    required SavedWorksite? activeSite,
  }) {
    final from = rides.fromCity.trim();
    final to = rides.toCity.trim();
    if (_selectedHeroMode == 0) {
      rides.searchCorridor(from: from, to: to);
      board.setRouteFilter(from: from, to: to);
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const TripsAndParcelsHubScreen(initialTabIndex: 0),
        ),
      );
    } else if (_selectedHeroMode == 1) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SendParcelScreen(
            initialFromCity: from.isNotEmpty ? from : null,
            initialToCity: to.isNotEmpty ? to : null,
          ),
        ),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CreateWorkRequestScreen(
            initialSavedWorksite: activeSite,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final worksite = _resolveWorksite(context, auth);
    final rides = _resolveRides(context);
    final board = _resolveBoard(context);
    final parcels = _resolveParcels(context);
    final chat = context.watch<ChatProvider?>();
    final admin = context.watch<AdminProvider?>();
    final isAr = context.isArabic;

    final savedSites = worksite.savedWorksites;
    SavedWorksite? activeSite;
    if (savedSites.isNotEmpty) {
      activeSite = savedSites.firstWhere(
        (s) => s.id == _selectedSavedWorksiteId,
        orElse: () => savedSites.firstWhere(
          (s) => s.isDefault,
          orElse: () => savedSites.first,
        ),
      );
    }

    final uid = worksite.currentUserId ??
        (auth.user.id.isNotEmpty ? auth.user.id : null);
    final allLoaded = worksite.allLoadedRequests;
    final publicOpen = worksite.publicOpenRequests;
    final activeSupplyCount = publicOpen.length;
    final myRecent = uid == null
        ? const <WorkRequest>[]
        : allLoaded
            .where((r) => r.requesterId == uid || r.assignedProviderId == uid)
            .toList();
    final recentToShow =
        (myRecent.isNotEmpty ? myRecent : publicOpen).take(3).toList();
    final topTrips = rides.filteredRides.take(3).toList();

    final unreadNotifications =
        worksite.notifications.where((n) => !n.isRead).toList();
    final unreadCount = worksite.unreadNotificationsCount;
    final unreadMessagesCount = uid == null ? 0 : (chat?.totalUnreadCount ?? 0);
    final openOffersCount = uid == null
        ? 0
        : allLoaded
            .where((r) =>
                r.requesterId == uid &&
                r.status == WorkRequestStatus.offerReceived)
            .fold<int>(0, (sum, r) => sum + r.offerCount);

    final firstName = auth.user.fullName.trim().isNotEmpty
        ? auth.user.fullName.trim().split(' ').first
        : (isAr ? 'بك' : 'Member');

    final user = auth.user;
    final hasPhone = user.phone.trim().isNotEmpty;
    final hasGovernorate =
        user.governorate != null && user.governorate!.trim().isNotEmpty;
    final hasEmergencyContact = user.emergencyContactPhone != null &&
        user.emergencyContactPhone!.trim().isNotEmpty;
    final hasIdSubmitted = user.isVerified ||
        user.idVerificationStatus != IdVerificationStatus.unverified;
    final completedSetupSteps = (hasPhone ? 1 : 0) +
        (hasGovernorate ? 1 : 0) +
        (hasEmergencyContact ? 1 : 0) +
        (hasIdSubmitted ? 1 : 0);
    final isSignedInUser = auth.isAuthenticated || user.id.trim().isNotEmpty;
    final showOnboardingChecklist = isSignedInUser &&
        !_dismissedOnboardingChecklist &&
        completedSetupSteps < 4;

    final corridorFrom = rides.fromCity.trim().isNotEmpty
        ? rides.fromCity.trim()
        : (activeSite?.municipality ?? 'الدوحة');
    final rawPreviewHub =
        rides.toCity.trim().isNotEmpty ? rides.toCity.trim() : 'لوسيل';
    final previewHub = _resolveDistinctCorridorDestination(
      corridorFrom,
      rawPreviewHub,
    );

    return Scaffold(
      backgroundColor: AppTheme.gulfPearl,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 840;
            final isDesktopThreeCol = constraints.maxWidth >= 960;
            final isMedium = constraints.maxWidth >= 680;
            final isUltraCompact = constraints.maxWidth < 360;
            final hPad = isWide
                ? AppDimens.space32
                : (isUltraCompact ? 12.0 : AppDimens.space20);

            return RefreshIndicator(
              color: AppTheme.gulfNavy,
              backgroundColor: Colors.white,
              onRefresh: () async {
                await Future.wait([
                  rides.loadRides(),
                  board.loadBoardAds(),
                  parcels.loadParcels(),
                  worksite.loadRequests(),
                  worksite.loadNotifications(),
                ]);
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.symmetric(
                  horizontal: hPad,
                  vertical: AppDimens.space16,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(maxWidth: isWide ? 1160 : 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (admin != null &&
                            admin.broadcastBanner.isEnabled) ...[
                          _buildBroadcastBanner(admin, isAr),
                          const SizedBox(height: 12),
                        ],

                        // 1. Top Classic MASHWAR Brand Header
                        _buildTopBrandHeader(
                          context: context,
                          auth: auth,
                          worksite: worksite,
                          activeSite: activeSite,
                          firstName: firstName,
                          unreadCount: unreadCount,
                          unreadMessagesCount: unreadMessagesCount,
                          isAr: isAr,
                          isUltraCompact: isUltraCompact,
                        ),
                        const SizedBox(height: 12),

                        // 1B. Gulf Two-Sided Marketplace Mode Switch
                        //     (`أحتاج خدمة` Request vs `أقدم خدمة` Provide)
                        _buildMarketplaceModeSwitch(
                          isAr: isAr,
                          isUltraCompact: isUltraCompact,
                        ),
                        const SizedBox(height: 14),

                        if (_isProvideMode) ...[
                          MashwarFadeSlideIn(
                            duration: const Duration(milliseconds: 240),
                            offsetY: 8,
                            child: _buildProviderHub(
                              context: context,
                              auth: auth,
                              rides: rides,
                              parcels: parcels,
                              worksite: worksite,
                              board: board,
                              admin: admin,
                              uid: uid,
                              corridorFrom: corridorFrom,
                              corridorTo: previewHub,
                              isAr: isAr,
                              isWide: isWide,
                              isUltraCompact: isUltraCompact,
                            ),
                          ),
                          const SizedBox(height: 18),
                        ] else ...[
                          // 2. FIRST FOCAL SECTION: "إلى أين مشوارك أو طلبك اليوم؟"
                          //    3 Full-Frame 3D Studio Service Icons + Smart Route Search
                          MashwarFadeSlideIn(
                            duration: const Duration(milliseconds: 260),
                            offsetY: 10,
                            child: _buildHeroThreeIconsLauncherCard(
                              context: context,
                              rides: rides,
                              board: board,
                              worksite: worksite,
                              activeSite: activeSite,
                              activeTripsCount: rides.publicActiveRides.length,
                              activeSupplyCount: activeSupplyCount,
                              isAr: isAr,
                              isWide: isWide,
                              isUltraCompact: isUltraCompact,
                            ),
                          ),
                          if (showOnboardingChecklist) ...[
                            const SizedBox(height: 14),
                            _buildOnboardingChecklistCard(
                              context: context,
                              firstName: firstName,
                              hasPhone: hasPhone,
                              hasGovernorate: hasGovernorate,
                              hasEmergencyContact: hasEmergencyContact,
                              hasIdSubmitted: hasIdSubmitted,
                              completedSteps: completedSetupSteps,
                              isAr: isAr,
                              isMedium: isMedium,
                            ),
                          ],
                          const SizedBox(height: 22),

                          // 3. Full-Size 16:9 Traveler & Corridor Panorama Banner
                          //    (`home_hero_mobility.jpg` — used ONCE, 100% uncropped)
                          MashwarFadeSlideIn(
                            duration: const Duration(milliseconds: 300),
                            offsetY: 12,
                            child: _buildFullSizeMobilityPanoramaCard(
                              context: context,
                              isAr: isAr,
                              isMedium: isMedium,
                            ),
                          ),
                          const SizedBox(height: 24),

                          // 4. Three Core Services Showcase (3 Unique 16:9 Photos,
                          //    Full Aspect Ratio, Zero Cropping, Zero Overlay Text)
                          MashwarFadeSlideIn(
                            duration: const Duration(milliseconds: 330),
                            offsetY: 12,
                            child: _buildThreeServicesShowcase(
                              context: context,
                              admin: admin,
                              activeSite: activeSite,
                              isAr: isAr,
                              isDesktopThreeCol: isDesktopThreeCol,
                            ),
                          ),
                          const SizedBox(height: 22),

                          // 5. "How MASHWAR Works in 3 Steps" + Bilateral Trust Card
                          MashwarFadeSlideIn(
                            duration: const Duration(milliseconds: 350),
                            offsetY: 10,
                            child: _buildHowItWorksAndTrustSection(
                              context: context,
                              isAr: isAr,
                              isMedium: isMedium,
                              isUltraCompact: isUltraCompact,
                            ),
                          ),
                          const SizedBox(height: 24),

                          // 6. Live Available Travelers (Seats + Parcel Space)
                          _buildAvailableTravelersSection(
                            context: context,
                            topTrips: topTrips,
                            isLoading: rides.isLoading,
                            isAr: isAr,
                            isWide: isWide,
                          ),
                          const SizedBox(height: 22),

                          // 7. Quick Supply Categories Card with Full 4:3 Photo
                          //    (`cat_tools_ppe.jpg` — used ONCE, 100% uncropped)
                          _buildQuickSupplyCategoriesCard(
                            context: context,
                            activeSite: activeSite,
                            isAr: isAr,
                            isMedium: isMedium,
                          ),
                          const SizedBox(height: 18),

                          // 8. Real Notifications Summary Strip (hidden when empty)
                          if (unreadCount > 0 || openOffersCount > 0) ...[
                            _buildNotificationsSummaryStrip(
                              context: context,
                              unreadNotifications: unreadNotifications,
                              unreadCount: unreadCount,
                              openOffersCount: openOffersCount,
                              isAr: isAr,
                            ),
                            const SizedBox(height: 22),
                          ],

                          // 9. Active Supply & Route Requests
                          _buildRecentSupplyRequestsSection(
                            context: context,
                            worksite: worksite,
                            activeSite: activeSite,
                            recentToShow: recentToShow,
                            isAr: isAr,
                          ),
                          const SizedBox(height: 20),

                          // 10. Sleek MASHWAR Live Map Launcher Strip
                          _buildLiveMapLauncherStrip(
                            context: context,
                            corridorFrom: corridorFrom,
                            previewHub: previewHub,
                            isAr: isAr,
                            isWide: isWide,
                          ),
                          const SizedBox(height: 18),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBroadcastBanner(AdminProvider admin, bool isAr) {
    final banner = admin.broadcastBanner;
    final message = banner.localizedMessage(isAr);
    if (message.isEmpty) return const SizedBox.shrink();

    final isUrgent = banner.isUrgent;
    final isWarning = !isUrgent && banner.isWarning;
    final bgColor = isUrgent
        ? AppColors.dangerBg
        : (isWarning ? AppColors.goldSurface : Colors.white);
    final borderColor = isUrgent
        ? AppColors.danger.withValues(alpha: 0.45)
        : (isWarning
            ? AppColors.gold.withValues(alpha: 0.45)
            : AppColors.slateBorder);
    final accentColor = isUrgent
        ? AppColors.danger
        : (isWarning ? AppColors.goldDark : AppColors.navy);

    return Container(
      key: const ValueKey('home_broadcast_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(
            isUrgent
                ? Icons.warning_amber_rounded
                : Icons.campaign_rounded,
            size: 18,
            color: accentColor,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTypography.body(
                color: isUrgent ? AppColors.danger : AppColors.navy,
              ).copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBrandHeader({
    required BuildContext context,
    required AuthProvider auth,
    required WorksiteProvider worksite,
    required SavedWorksite? activeSite,
    required String firstName,
    required int unreadCount,
    required int unreadMessagesCount,
    required bool isAr,
    required bool isUltraCompact,
  }) {
    final greetingText = auth.user.fullName.trim().isNotEmpty
        ? (isAr ? 'أهلاً بك، $firstName' : 'Welcome, $firstName')
        : (isAr ? 'أهلاً بك في مشوار' : 'Welcome to MASHWAR');

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isUltraCompact ? 12 : 16,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.slateBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                BrandLogo(
                  fontSize: isUltraCompact ? 22 : 25,
                  showEnglish: !isUltraCompact,
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.slateBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.slateBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          greetingText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              AppTypography.body(color: AppColors.navy).copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: isUltraCompact ? 12 : 13,
                          ),
                        ),
                      ),
                      if (auth.user.isVerified ||
                          worksite.isApprovedProvider) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.verified_rounded,
                          size: 15,
                          color: AppColors.teal,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: const ValueKey('home_messages_inbox_btn'),
                tooltip: isAr ? 'المحادثات' : 'Messages',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const MessagesInboxScreen(),
                    ),
                  );
                },
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.slateBg,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.slateBorder),
                      ),
                      child: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: AppColors.navy,
                        size: 19,
                      ),
                    ),
                    if (unreadMessagesCount > 0)
                      PositionedDirectional(
                        top: -3,
                        end: -3,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.teal,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white, width: 1.4),
                          ),
                          constraints: const BoxConstraints(minWidth: 17),
                          child: Text(
                            unreadMessagesCount > 9
                                ? '9+'
                                : '$unreadMessagesCount',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                key: const ValueKey('home_notifications_bell_btn'),
                tooltip: isAr ? 'الإشعارات' : 'Notifications',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const NotificationsCenterScreen(),
                    ),
                  );
                },
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.slateBg,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.slateBorder),
                      ),
                      child: Icon(
                        unreadCount > 0
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_none_rounded,
                        color: AppColors.navy,
                        size: 20,
                      ),
                    ),
                    if (unreadCount > 0)
                      PositionedDirectional(
                        top: -3,
                        end: -3,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.danger,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white, width: 1.4),
                          ),
                          constraints: const BoxConstraints(minWidth: 17),
                          child: Text(
                            unreadCount > 9 ? '9+' : '$unreadCount',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                key: const ValueKey('home_profile_avatar_btn'),
                customBorder: const CircleBorder(),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const UserProfileScreen(),
                    ),
                  );
                },
                child: MashwarUserAvatar(
                  avatarUrl: auth.user.avatarUrl,
                  fullName: auth.user.fullName.isNotEmpty
                      ? auth.user.fullName
                      : 'م',
                  size: isUltraCompact ? 38 : 42,
                  borderWidth: 1.5,
                  borderColor: AppColors.slateBorder,
                  backgroundColor: AppColors.navy,
                  initialColor: Colors.white,
                  showVerifiedBadge:
                      auth.user.isVerified || worksite.isApprovedProvider,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Calm, dismissible Account Setup & Safety Checklist for signed-in users
  /// who still have incomplete profile/trust fields. Uses ZERO Image.asset
  /// widgets to preserve HomeScreen's unique-asset invariant.
  Widget _buildOnboardingChecklistCard({
    required BuildContext context,
    required String firstName,
    required bool hasPhone,
    required bool hasGovernorate,
    required bool hasEmergencyContact,
    required bool hasIdSubmitted,
    required int completedSteps,
    required bool isAr,
    required bool isMedium,
  }) {
    final steps = <({
      Key key,
      bool done,
      IconData icon,
      String title,
      String actionLabel,
      VoidCallback onTap,
    })>[
      (
        key: const ValueKey('home_checklist_phone'),
        done: hasPhone,
        icon: Icons.phone_iphone_rounded,
        title: isAr ? 'رقم الجوال القطري (+974)' : 'Qatar Mobile Number (+974)',
        actionLabel: isAr ? 'إضافة' : 'Add',
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const EditProfileScreen()),
          );
        },
      ),
      (
        key: const ValueKey('home_checklist_governorate'),
        done: hasGovernorate,
        icon: Icons.location_city_rounded,
        title: isAr ? 'البلدية / المنطقة السكنية' : 'Municipality / Area',
        actionLabel: isAr ? 'تحديد' : 'Set',
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const EditProfileScreen()),
          );
        },
      ),
      (
        key: const ValueKey('home_checklist_emergency'),
        done: hasEmergencyContact,
        icon: Icons.health_and_safety_outlined,
        title: isAr ? 'جهة اتصال الطوارئ (SOS)' : 'Emergency Contact (SOS)',
        actionLabel: isAr ? 'حفظ' : 'Save',
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const EmergencyContactsScreen()),
          );
        },
      ),
      (
        key: const ValueKey('home_checklist_qid'),
        done: hasIdSubmitted,
        icon: Icons.badge_outlined,
        title: isAr ? 'توثيق البطاقة القطرية (QID)' : 'Verify Qatar ID (QID)',
        actionLabel: isAr ? 'توثيق' : 'Verify',
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const IdVerificationScreen(isOnboarding: false),
            ),
          );
        },
      ),
    ];

    Widget buildStepTile(
      ({
        Key key,
        bool done,
        IconData icon,
        String title,
        String actionLabel,
        VoidCallback onTap,
      }) step,
    ) {
      return Material(
        color: step.done ? AppColors.slateBg : Colors.white,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: step.key,
          borderRadius: BorderRadius.circular(12),
          onTap: step.onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: step.done
                    ? AppColors.teal.withValues(alpha: 0.28)
                    : AppColors.slateBorder,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  step.done ? Icons.check_circle_rounded : step.icon,
                  size: 17,
                  color: step.done ? AppColors.teal : AppColors.navy,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    step.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label(
                      color: step.done
                          ? AppColors.textSecondary
                          : AppColors.navy,
                    ).copyWith(
                      fontSize: 12.5,
                      fontWeight:
                          step.done ? FontWeight.w500 : FontWeight.w700,
                      decoration:
                          step.done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (step.done)
                  Text(
                    isAr ? 'مكتمل' : 'Done',
                    style: AppTypography.label(color: AppColors.tealDark)
                        .copyWith(fontSize: 11, fontWeight: FontWeight.w700),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.tealSurface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      step.actionLabel,
                      style: AppTypography.label(color: AppColors.tealDark)
                          .copyWith(fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      key: const ValueKey('home_onboarding_checklist_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.teal.withValues(alpha: 0.35),
          width: AppDimens.borderWidth,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.tealSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  size: 19,
                  color: AppColors.teal,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr
                          ? 'أهلاً بك، $firstName — أكمل حماية حسابك'
                          : 'Welcome, $firstName — Secure Your Account',
                      style: AppTypography.body(color: AppColors.navy).copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAr
                          ? 'أضف بياناتك الأساسية لحماية رحلاتك وتسهيل التواصل وأكواد التسليم.'
                          : 'Complete your essentials for safer rides, smoother coordination & OTP handovers.',
                      style: AppTypography.bodySmall(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.tealSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$completedSteps / 4',
                  style: AppTypography.label(color: AppColors.tealDark)
                      .copyWith(fontSize: 11.5, fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                key: const ValueKey('home_onboarding_dismiss_btn'),
                tooltip: isAr ? 'إخفاء' : 'Dismiss',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                onPressed: () =>
                    setState(() => _dismissedOnboardingChecklist = true),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: completedSteps / 4.0,
              minHeight: 5,
              backgroundColor: AppColors.slateBg,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.teal),
            ),
          ),
          const SizedBox(height: 10),
          if (isMedium)
            Column(
              children: [
                Row(
                  children: [
                    Expanded(child: buildStepTile(steps[0])),
                    const SizedBox(width: 8),
                    Expanded(child: buildStepTile(steps[1])),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: buildStepTile(steps[2])),
                    const SizedBox(width: 8),
                    Expanded(child: buildStepTile(steps[3])),
                  ],
                ),
              ],
            )
          else
            Column(
              children: [
                for (var i = 0; i < steps.length; i++) ...[
                  buildStepTile(steps[i]),
                  if (i < steps.length - 1) const SizedBox(height: 6),
                ],
              ],
            ),
        ],
      ),
    );
  }

  /// Section 2 — First Focal Section:
  /// "إلى أين مشوارك أو طلبك اليوم؟" featuring 3 large, uncropped studio icons
  /// (`service_ride.jpg`, `service_parcel.jpg`, `service_errand.jpg` via `BoxFit.contain`)
  /// + integrated Origin/Destination smart route search bar.
  Widget _buildHeroThreeIconsLauncherCard({
    required BuildContext context,
    required RidesProvider rides,
    required BoardProvider board,
    required WorksiteProvider worksite,
    required SavedWorksite? activeSite,
    required int activeTripsCount,
    required int activeSupplyCount,
    required bool isAr,
    required bool isWide,
    required bool isUltraCompact,
  }) {
    final launcherModes = <({
      int index,
      Key key,
      String title,
      String badge,
      String studioAsset,
      IconData fallbackIcon,
    })>[
      (
        index: 0,
        key: const ValueKey('home_hero_mode_trips'),
        title: isAr ? 'رحلة ومقاعد' : 'Shared Trips',
        badge: isAr ? 'مقاعد شاغرة' : 'Empty Seats',
        studioAsset: 'assets/images/service_ride.jpg',
        fallbackIcon: Icons.directions_car_filled_rounded,
      ),
      (
        index: 1,
        key: const ValueKey('home_hero_mode_parcels'),
        title: isAr ? 'طرد مع مسافر' : 'Send Parcel',
        badge: isAr ? 'في نفس الطريق' : 'On the Way',
        studioAsset: 'assets/images/service_parcel.jpg',
        fallbackIcon: Icons.inventory_2_rounded,
      ),
      (
        index: 2,
        key: const ValueKey('home_hero_mode_supply'),
        title: isAr ? 'شراء وتوريد' : 'Supply & Tasks',
        badge: isAr ? 'بفاتورة موثّقة' : 'With Receipt',
        studioAsset: 'assets/images/service_errand.jpg',
        fallbackIcon: Icons.shopping_bag_rounded,
      ),
    ];

    final heroButtonLabel = _selectedHeroMode == 0
        ? (isAr ? 'ابحث عن الرحلات والمقاعد' : 'Search Available Trips')
        : (_selectedHeroMode == 1
            ? (isAr ? 'ابدأ إرسال طرد على الطريق' : 'Send Parcel on Route')
            : (isAr ? 'ابدأ طلب شراء أو توريد' : 'Start Supply Request'));

    final fromDisplay = rides.fromCity.trim().isNotEmpty
        ? context.trCity(rides.fromCity)
        : (isAr ? 'من أين؟ (نقطة الانطلاق)' : 'From where? (Origin)');
    final toDisplay = rides.toCity.trim().isNotEmpty
        ? context.trCity(rides.toCity)
        : (isAr ? 'إلى أين؟ (الوجهة المطلوبة)' : 'Where to? (Destination)');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.slateBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: EdgeInsets.all(isUltraCompact ? 14 : (isWide ? 24 : 18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Status & Saved Location Row
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.tealSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.teal.withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const MashwarLivePulseDot(
                      color: AppColors.teal,
                      size: 7.0,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        (activeTripsCount == 0 && activeSupplyCount == 0)
                            ? (isAr
                                ? 'ابدأ أول رحلة أو طرد أو طلب توريد في قطر'
                                : 'Start your first trip, parcel, or supply request')
                            : (isAr
                                ? '$activeTripsCount رحلة متاحة · $activeSupplyCount طلب نشط'
                                : '$activeTripsCount Trips · $activeSupplyCount Open Requests'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(color: AppColors.tealDark)
                            .copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                key: const ValueKey('home_saved_worksite_chip'),
                borderRadius: BorderRadius.circular(14),
                onTap: () =>
                    _showSavedWorksitePicker(context, worksite, isAr),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.slateBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.slateBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.bookmark_border_rounded,
                        size: 15,
                        color: AppColors.navy,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          activeSite != null
                              ? activeSite.label
                              : (isAr ? 'المواقع المحفوظة' : 'Saved Spots'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.label(color: AppColors.navy)
                              .copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Primary Headline & Concise 1-Line Subtitle
          Text(
            isAr
                ? 'إلى أين مشوارك أو طلبك اليوم؟'
                : 'Where does your journey take you today?',
            style: AppTypography.largeTitle(color: AppColors.navy).copyWith(
              fontSize: isUltraCompact ? 18.5 : (isWide ? 23 : 20.5),
              fontWeight: FontWeight.w700,
              height: 1.28,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isAr
                ? 'اختر الخدمة وحدّد مسارك للوصول الفوري إلى المسافرين والمزودين'
                : 'Select a service and enter your route to connect right away',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySecondary(color: AppColors.textSecondary)
                .copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),

          // THE 3 STUDIO ICON TILES (100% Uncropped 1:1 Studio Art via BoxFit.contain)
          Row(
            key: const ValueKey('home_hero_three_icons_row'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < launcherModes.length; i++) ...[
                Expanded(
                  child: _buildHeroStudioIconTile(
                    mode: launcherModes[i],
                    selected: _selectedHeroMode == launcherModes[i].index,
                    isWide: isWide,
                    isUltraCompact: isUltraCompact,
                    onTap: () => setState(
                      () => _selectedHeroMode = launcherModes[i].index,
                    ),
                  ),
                ),
                if (i < launcherModes.length - 1)
                  SizedBox(width: isUltraCompact ? 6 : (isWide ? 14 : 10)),
              ],
            ],
          ),
          const SizedBox(height: 16),

          // Integrated Warm-Sand Route Search Container (`من أين -> إلى أين`)
          Container(
            padding: EdgeInsets.all(isUltraCompact ? 10 : 14),
            decoration: BoxDecoration(
              color: AppColors.sand,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.gold.withValues(alpha: 0.22),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isWide)
                  Row(
                    children: [
                      Expanded(
                        child: _buildRouteFieldTile(
                          key: const ValueKey('home_hero_from_field'),
                          label: isAr ? 'من أين' : 'Origin',
                          value: fromDisplay,
                          hasValue: rides.fromCity.trim().isNotEmpty,
                          dotColor: AppColors.teal,
                          mapPinKey: const ValueKey('home_hero_from_map_btn'),
                          mapPinTooltip:
                              isAr ? 'اختر على الخريطة' : 'Pick on Map',
                          onPickOnMap: () => _pickHeroOnMap(
                            context: context,
                            rides: rides,
                            board: board,
                            isFrom: true,
                            isAr: isAr,
                          ),
                          onTap: () => _pickHeroCity(
                            context: context,
                            rides: rides,
                            board: board,
                            isFrom: true,
                            isAr: isAr,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildSwapButton(rides, board, isAr),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildRouteFieldTile(
                          key: const ValueKey('home_hero_to_field'),
                          label: isAr ? 'إلى أين' : 'Destination',
                          value: toDisplay,
                          hasValue: rides.toCity.trim().isNotEmpty,
                          dotColor: AppColors.gold,
                          mapPinKey: const ValueKey('home_hero_to_map_btn'),
                          mapPinTooltip:
                              isAr ? 'اختر على الخريطة' : 'Pick on Map',
                          onPickOnMap: () => _pickHeroOnMap(
                            context: context,
                            rides: rides,
                            board: board,
                            isFrom: false,
                            isAr: isAr,
                          ),
                          onTap: () => _pickHeroCity(
                            context: context,
                            rides: rides,
                            board: board,
                            isFrom: false,
                            isAr: isAr,
                          ),
                        ),
                      ),
                      if (rides.hasCorridorQuery) ...[
                        const SizedBox(width: 6),
                        IconButton(
                          key: const ValueKey('home_hero_clear_route_btn'),
                          tooltip: isAr ? 'مسح المسار' : 'Clear route',
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppColors.textSecondary,
                          ),
                          onPressed: () {
                            rides.clearRoute();
                            board.clearRouteFilter();
                          },
                        ),
                      ],
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 245,
                        child: MashwarButton(
                          key: const ValueKey('home_hero_action_btn'),
                          text: heroButtonLabel,
                          icon: const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          onPressed: () => _triggerHeroAction(
                            context: context,
                            rides: rides,
                            board: board,
                            activeSite: activeSite,
                          ),
                        ),
                      ),
                    ],
                  )
                else ...[
                  Stack(
                    alignment: AlignmentDirectional.centerEnd,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildRouteFieldTile(
                            key: const ValueKey('home_hero_from_field'),
                            label: isAr ? 'من أين' : 'Origin',
                            value: fromDisplay,
                            hasValue: rides.fromCity.trim().isNotEmpty,
                            dotColor: AppColors.teal,
                            reserveSwapSpace: true,
                            mapPinKey: const ValueKey('home_hero_from_map_btn'),
                            mapPinTooltip:
                                isAr ? 'اختر على الخريطة' : 'Pick on Map',
                            onPickOnMap: () => _pickHeroOnMap(
                              context: context,
                              rides: rides,
                              board: board,
                              isFrom: true,
                              isAr: isAr,
                            ),
                            onTap: () => _pickHeroCity(
                              context: context,
                              rides: rides,
                              board: board,
                              isFrom: true,
                              isAr: isAr,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildRouteFieldTile(
                            key: const ValueKey('home_hero_to_field'),
                            label: isAr ? 'إلى أين' : 'Destination',
                            value: toDisplay,
                            hasValue: rides.toCity.trim().isNotEmpty,
                            dotColor: AppColors.gold,
                            reserveSwapSpace: true,
                            mapPinKey: const ValueKey('home_hero_to_map_btn'),
                            mapPinTooltip:
                                isAr ? 'اختر على الخريطة' : 'Pick on Map',
                            onPickOnMap: () => _pickHeroOnMap(
                              context: context,
                              rides: rides,
                              board: board,
                              isFrom: false,
                              isAr: isAr,
                            ),
                            onTap: () => _pickHeroCity(
                              context: context,
                              rides: rides,
                              board: board,
                              isFrom: false,
                              isAr: isAr,
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 12),
                        child: _buildSwapButton(rides, board, isAr),
                      ),
                    ],
                  ),
                  if (rides.hasCorridorQuery)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        key: const ValueKey('home_hero_clear_route_btn'),
                        onPressed: () {
                          rides.clearRoute();
                          board.clearRouteFilter();
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 15,
                          color: AppColors.textSecondary,
                        ),
                        label: Text(
                          isAr ? 'مسح المسار' : 'Clear route',
                          style:
                              AppTypography.label(color: AppColors.textSecondary)
                                  .copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 12),
                  MashwarButton(
                    key: const ValueKey('home_hero_action_btn'),
                    text: heroButtonLabel,
                    icon: const Icon(
                      Icons.search_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
                    onPressed: () => _triggerHeroAction(
                      context: context,
                      rides: rides,
                      board: board,
                      activeSite: activeSite,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroStudioIconTile({
    required ({
      int index,
      Key key,
      String title,
      String badge,
      String studioAsset,
      IconData fallbackIcon,
    }) mode,
    required bool selected,
    required bool isWide,
    required bool isUltraCompact,
    required VoidCallback onTap,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: mode.key,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(
            horizontal: isUltraCompact ? 6 : 10,
            vertical: isUltraCompact ? 8 : 11,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.slateBg : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? AppColors.navy : AppColors.slateBorder,
              width: selected ? 1.5 : 1.0,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.navy.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Pure-white studio stage holding the full 1:1 3D icon with ZERO crop
              Container(
                width: double.infinity,
                height: isWide ? 92 : (isUltraCompact ? 60 : 74),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: selected
                        ? AppColors.slateBorder
                        : const Color(0xFFF1F5F9),
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Image.asset(
                        mode.studioAsset,
                        fit: BoxFit.contain,
                        alignment: Alignment.center,
                        errorBuilder: (_, __, ___) => Icon(
                          mode.fallbackIcon,
                          size: 32,
                          color: AppColors.navy,
                        ),
                      ),
                    ),
                    if (selected)
                      PositionedDirectional(
                        top: 2,
                        end: 2,
                        child: Container(
                          width: 19,
                          height: 19,
                          decoration: const BoxDecoration(
                            color: AppColors.teal,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                mode.title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body(color: AppColors.navy).copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: isUltraCompact ? 11.5 : (isWide ? 14.5 : 13.5),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: selected ? AppColors.tealSurface : AppColors.slateBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  mode.badge,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label(
                    color: selected
                        ? AppColors.tealDark
                        : AppColors.textSecondary,
                  ).copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: isUltraCompact ? 10.0 : 11.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRouteFieldTile({
    required Key key,
    required String label,
    required String value,
    required bool hasValue,
    required Color dotColor,
    required VoidCallback onTap,
    VoidCallback? onPickOnMap,
    Key? mapPinKey,
    String? mapPinTooltip,
    bool reserveSwapSpace = false,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: EdgeInsetsDirectional.fromSTEB(
            12,
            10,
            reserveSwapSpace ? 46 : 10,
            10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: hasValue
                  ? AppColors.navy.withValues(alpha: 0.25)
                  : AppColors.slateBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label(
                        color: AppColors.textSecondary,
                      ).copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body(
                        color: hasValue
                            ? AppColors.navy
                            : AppColors.textSecondary,
                      ).copyWith(
                        fontWeight:
                            hasValue ? FontWeight.w700 : FontWeight.w500,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (onPickOnMap != null) ...[
                const SizedBox(width: 6),
                Tooltip(
                  message: mapPinTooltip ?? 'Pick on Map',
                  child: Material(
                    color: AppColors.tealSurface,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      key: mapPinKey,
                      borderRadius: BorderRadius.circular(10),
                      onTap: onPickOnMap,
                      child: const Padding(
                        padding: EdgeInsets.all(7),
                        child: Icon(
                          Icons.pin_drop_rounded,
                          size: 16,
                          color: AppColors.teal,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSwapButton(
    RidesProvider rides,
    BoardProvider board,
    bool isAr,
  ) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(
        side: BorderSide(color: AppColors.slateBorder, width: 1.0),
      ),
      elevation: 1,
      shadowColor: AppColors.navy.withValues(alpha: 0.08),
      child: InkWell(
        key: const ValueKey('home_route_swap_btn'),
        customBorder: const CircleBorder(),
        onTap: () {
          setState(() => _swapTurns += 0.5);
          rides.swapLocations();
          board.setRouteFilter(from: rides.fromCity, to: rides.toCity);
        },
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: AnimatedRotation(
            turns: _swapTurns,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            child: const Icon(
              Icons.swap_vert_rounded,
              size: 18,
              color: AppColors.navy,
            ),
          ),
        ),
      ),
    );
  }

  /// Section 3 — Full-Size `16:9` Mobility & Traveler Earnings Panorama Card:
  /// Renders `assets/images/home_hero_mobility.jpg` (`1376x768`) at its exact
  /// native `1376 / 768` ratio with ZERO dark overlay or cropping.
  Widget _buildFullSizeMobilityPanoramaCard({
    required BuildContext context,
    required bool isAr,
    required bool isMedium,
  }) {
    final fullImage = AspectRatio(
      aspectRatio: 1376 / 768,
      child: Image.asset(
        'assets/images/home_hero_mobility.jpg',
        fit: BoxFit.cover,
        alignment: Alignment.center,
        errorBuilder: (_, __, ___) => Container(
          color: AppColors.slateBg,
          child: const Center(
            child: Icon(
              Icons.directions_car_rounded,
              color: AppColors.navy,
              size: 40,
            ),
          ),
        ),
      ),
    );

    final copyPanel = Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.tealSurface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              isAr ? 'مسافر بسيارتك الخاصة؟' : 'Driving Along Your Route?',
              style: AppTypography.label(color: AppColors.tealDark).copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            isAr
                ? 'شارك مقاعدك الفارغة أو وصّل طرداً خفيفاً معك في نفس الطريق'
                : 'Share Your Empty Seats or Carry a Verified Parcel Along the Way',
            style: AppTypography.title(color: AppColors.navy).copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 1.32,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isAr
                ? 'انشر وجهتك في أقل من دقيقة واستقبل حجوزات المقاعد والطرود الموثّقة.'
                : 'Publish your departure in under a minute and offset travel costs safely.',
            style: AppTypography.bodySecondary(color: AppColors.textSecondary)
                .copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PublishRideScreen(),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.add_road_rounded,
                  size: 17,
                  color: Colors.white,
                ),
                label: Text(
                  isAr ? 'انشر رحلتك الآن' : 'Publish Your Trip',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: Colors.white,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.navy,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.slateBorder),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          const TripsAndParcelsHubScreen(initialTabIndex: 1),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.campaign_outlined,
                  size: 17,
                  color: AppColors.navy,
                ),
                label: Text(
                  isAr ? 'طلبات المسافرين والطرود' : 'Route Requests',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: AppColors.navy,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.slateBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: isMedium
          ? Row(
              children: [
                Expanded(flex: 6, child: copyPanel),
                Expanded(flex: 5, child: fullImage),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                fullImage,
                copyPanel,
              ],
            ),
    );
  }

  /// Section 4 — 3 Core Services Showcase:
  bool _isServicePillarEnabled(AdminProvider? admin, List<String> codes) {
    if (admin == null) return true;
    final matching = admin.servicesCatalog
        .where((s) => codes.contains(s.code) || codes.contains(s.id))
        .toList();
    if (matching.isEmpty) return true;
    return matching.any((s) => s.isEnabled && !s.isMaintenance);
  }

  void _showServicePausedNotice(BuildContext context, bool isAr) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'هذه الخدمة متوقفة مؤقتاً من إدارة مشوار.'
                : 'This service is temporarily paused by Mashwar Operations.',
          ),
          backgroundColor: AppColors.warning,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  /// Each card uses a 100% unique `1376x768` (`16:9`) photograph rendered at
  /// its exact native aspect ratio (`1376 / 768`) with ZERO dark overlay.
  Widget _buildThreeServicesShowcase({
    required BuildContext context,
    required AdminProvider? admin,
    required SavedWorksite? activeSite,
    required bool isAr,
    required bool isDesktopThreeCol,
  }) {
    final sharedTripsEnabled =
        _isServicePillarEnabled(admin, const ['shared_seats', 'svc_shared_seats']);
    final parcelsEnabled =
        _isServicePillarEnabled(admin, const ['doc_parcel', 'svc_doc_parcel']);
    final supplyEnabled = _isServicePillarEnabled(
      admin,
      const ['site_supply', 'store_errand', 'svc_site_supply', 'svc_store_errand'],
    );

    final cards = <Widget>[
      // Pillar 1: Shared Trips & Empty Seats (`pillar_shared_trips.jpg` — unique!)
      _buildServicePillarCard(
        pillar: MashwarServicePillar.sharedTrips,
        imageAsset: 'assets/images/pillar_shared_trips.jpg',
        badgeLabel: sharedTripsEnabled
            ? (isAr ? 'مقاعد تشاركية' : 'Shared Seats')
            : (isAr ? 'متوقف مؤقتاً' : 'Temporarily Paused'),
        badgeBg:
            sharedTripsEnabled ? AppColors.slateBg : AppColors.badgeReviewBg,
        badgeFg: sharedTripsEnabled ? AppColors.navy : AppColors.warning,
        title: isAr ? 'سفر ومقاعد تشاركية' : 'Shared Trips & Empty Seats',
        benefit: isAr
            ? 'شارك مقاعد سيارتك الشاغرة أو احجز مقعداً مريحاً مع مسافر موثّق.'
            : 'Share empty seats along your route or book a seat with verified travelers.',
        primaryKey: const ValueKey('home_publish_trip_cta'),
        primaryLabel: isAr
            ? 'انشر رحلتك (مقاعد شاغرة)'
            : 'Publish Trip (Empty Seats)',
        primaryIcon: Icons.add_road_rounded,
        isEnabled: sharedTripsEnabled,
        onPrimary: sharedTripsEnabled
            ? () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PublishRideScreen()),
                );
              }
            : () => _showServicePausedNotice(context, isAr),
        secondaryKey: const ValueKey('home_find_trip_cta'),
        secondaryLabel:
            isAr ? 'اطلب أو ابحث عن مقعد' : 'Find or Request a Seat',
        secondaryIcon: Icons.airline_seat_recline_normal_rounded,
        onSecondary: sharedTripsEnabled
            ? () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        const TripsAndParcelsHubScreen(initialTabIndex: 0),
                  ),
                );
              }
            : () => _showServicePausedNotice(context, isAr),
      ),

      // Pillar 2: Parcels & Items on the Way (`pillar_route_parcels.jpg` — unique!)
      _buildServicePillarCard(
        pillar: MashwarServicePillar.routeParcels,
        imageAsset: 'assets/images/pillar_route_parcels.jpg',
        badgeLabel: parcelsEnabled
            ? (isAr ? 'تأكيد بكود OTP' : 'Dual OTP Safe')
            : (isAr ? 'متوقف مؤقتاً' : 'Temporarily Paused'),
        badgeBg:
            parcelsEnabled ? AppColors.tealSurface : AppColors.badgeReviewBg,
        badgeFg: parcelsEnabled ? AppColors.tealDark : AppColors.warning,
        title: isAr ? 'طرود وأغراض مع مسافر' : 'Parcels & Items on the Way',
        benefit: isAr
            ? 'أرسل الطرود والمستندات بسرعة مع مسافر متجه لنفس الوجهة بتأكيد OTP.'
            : 'Send documents and packages faster with travelers heading your way.',
        primaryKey: const ValueKey('home_send_parcel_cta'),
        primaryLabel:
            isAr ? 'أرسل طرداً مع مسافر' : 'Send Parcel with Traveler',
        primaryIcon: Icons.local_shipping_outlined,
        isEnabled: parcelsEnabled,
        onPrimary: parcelsEnabled
            ? () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SendParcelScreen()),
                );
              }
            : () => _showServicePausedNotice(context, isAr),
        secondaryKey: const ValueKey('home_browse_parcels_cta'),
        secondaryLabel:
            isAr ? 'طلبات الطرود في طريقك' : 'Parcel Requests on Route',
        secondaryIcon: Icons.inventory_2_outlined,
        onSecondary: parcelsEnabled
            ? () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const TripsAndParcelsHubScreen(
                      initialTabIndex: 1,
                      initialRequestFilter: 2,
                    ),
                  ),
                );
              }
            : () => _showServicePausedNotice(context, isAr),
      ),

      // Pillar 3: Smart Shopping, Supply & Tasks (`pillar_smart_supply.jpg` — unique!)
      _buildServicePillarCard(
        pillar: MashwarServicePillar.smartSupply,
        imageAsset: 'assets/images/pillar_smart_supply.jpg',
        badgeLabel: supplyEnabled
            ? (isAr ? 'فاتورة موثّقة' : 'Verified Receipt')
            : (isAr ? 'متوقف مؤقتاً' : 'Temporarily Paused'),
        badgeBg:
            supplyEnabled ? AppColors.tealSurface : AppColors.badgeReviewBg,
        badgeFg: supplyEnabled ? AppColors.tealDark : AppColors.warning,
        title: isAr ? 'شراء وتوريد ومهام خاصة' : 'Smart Shopping & Supply',
        benefit: isAr
            ? 'اطلب شراء وتوريد المواد والطلبات الخاصة بفاتورة موثّقة ورمز تسليم.'
            : 'Coordinate hardware, site materials, and custom errands with verified receipts.',
        primaryKey: const ValueKey('home_create_request_cta'),
        primaryLabel: isAr ? 'إنشاء طلب توريد' : 'Create a Request',
        primaryIcon: Icons.add_task_rounded,
        isEnabled: supplyEnabled,
        onPrimary: supplyEnabled
            ? () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CreateWorkRequestScreen(
                      initialSavedWorksite: activeSite,
                    ),
                  ),
                );
              }
            : () => _showServicePausedNotice(context, isAr),
        secondaryKey: const ValueKey('home_browse_requests_cta'),
        secondaryLabel:
            isAr ? 'تصفح الطلبات المتاحة' : 'Browse Available Requests',
        secondaryIcon: Icons.fact_check_outlined,
        onSecondary: supplyEnabled
            ? () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const WorkRequestsFeedScreen(),
                  ),
                );
              }
            : () => _showServicePausedNotice(context, isAr),
      ),
    ];

    return Column(
      key: const ValueKey('home_three_services_section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 4,
                  height: 18,
                  decoration: BoxDecoration(
                    color: AppColors.navy,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    isAr ? 'خدمات مشوار الأساسية' : 'Core MASHWAR Services',
                    style: AppTypography.title(color: AppColors.navy).copyWith(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.slateBorder),
              ),
              child: Text(
                isAr
                    ? 'اطلب أو نفّذ في طريقك'
                    : 'Request or Earn on Route',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.label(color: AppColors.textSecondary)
                    .copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (isDesktopThreeCol)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 16),
              Expanded(child: cards[1]),
              const SizedBox(width: 16),
              Expanded(child: cards[2]),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cards[0],
              const SizedBox(height: 16),
              cards[1],
              const SizedBox(height: 16),
              cards[2],
            ],
          ),
      ],
    );
  }

  Widget _buildServicePillarCard({
    required MashwarServicePillar pillar,
    required String imageAsset,
    required String badgeLabel,
    required Color badgeBg,
    required Color badgeFg,
    required String title,
    required String benefit,
    required Key primaryKey,
    required String primaryLabel,
    required IconData primaryIcon,
    required VoidCallback onPrimary,
    required Key secondaryKey,
    required String secondaryLabel,
    required IconData secondaryIcon,
    required VoidCallback onSecondary,
    bool isEnabled = true,
  }) {
    return Opacity(
      opacity: isEnabled ? 1.0 : 0.72,
      child: MashwarHoverCard(
        borderRadius: BorderRadius.circular(20),
        backgroundColor: Colors.white,
        borderColor: isEnabled
            ? AppColors.slateBorder
            : AppColors.warning.withValues(alpha: 0.45),
        hoverBorderColor: isEnabled ? AppColors.navy : AppColors.warning,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Full-size 16:9 (`1376x768`) natural photograph — ZERO dark overlay, ZERO cropping!
          AspectRatio(
            aspectRatio: 1376 / 768,
            child: Image.asset(
              imageAsset,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              errorBuilder: (_, __, ___) => Container(
                color: AppColors.slateBg,
                child: Center(
                  child: Icon(primaryIcon, size: 38, color: AppColors.navy),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    MashwarServicePillarIcon(
                      pillar: pillar,
                      size: 36,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.title(color: AppColors.navy)
                            .copyWith(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badgeLabel,
                        style: AppTypography.label(color: badgeFg).copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  benefit,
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
                const SizedBox(height: 14),
                  SizedBox(
                    height: 44,
                    child: ElevatedButton.icon(
                      key: primaryKey,
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            isEnabled ? AppColors.navy : AppColors.textSecondary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: onPrimary,
                      icon: Icon(primaryIcon, size: 17, color: Colors.white),
                      label: Text(
                        primaryLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: Colors.white,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 42,
                    child: OutlinedButton.icon(
                      key: secondaryKey,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.navy,
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: AppColors.slateBorder),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: onSecondary,
                      icon: Icon(secondaryIcon, size: 16, color: AppColors.navy),
                      label: Text(
                        secondaryLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                          color: AppColors.navy,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Section 5 — "How MASHWAR Works in 3 Steps" + Bilateral Escrow/OTP Shield
  /// (`escrow_trust_shield.jpg` rendered at 1:1 `BoxFit.contain`, used ONCE).
  Widget _buildHowItWorksAndTrustSection({
    required BuildContext context,
    required bool isAr,
    required bool isMedium,
    required bool isUltraCompact,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MashwarThreeStepsBanner(
          isAr: isAr,
          compact: isUltraCompact,
        ),
        const SizedBox(height: 14),
        MashwarHoverCard(
          borderRadius: BorderRadius.circular(18),
          backgroundColor: Colors.white,
          borderColor: AppColors.slateBorder,
          hoverBorderColor: AppColors.teal,
          padding: const EdgeInsets.all(14),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const ServiceEscrowScreen(),
              ),
            );
          },
          child: Row(
            children: [
              Container(
                width: isMedium ? 74 : 60,
                height: isMedium ? 74 : 60,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.slateBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.slateBorder),
                ),
                child: Image.asset(
                  'assets/images/escrow_trust_shield.jpg',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.verified_user_rounded,
                    color: AppColors.teal,
                    size: 30,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr
                          ? 'حماية مزدوجة بكود الأمان OTP واعتماد الفواتير'
                          : 'Bilateral OTP Handover & Verified Receipt Protection',
                      style: AppTypography.body(color: AppColors.navy).copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAr
                          ? 'توثيق الهوية، تأكيد الاستلام والتسليم بكود سري، واعتماد الفواتير.'
                          : 'Verified profiles, dual pickup/delivery OTP codes, and transparent receipts.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySecondary(
                        color: AppColors.textSecondary,
                      ).copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 15,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAvailableTravelersSection({
    required BuildContext context,
    required List<RideModel> topTrips,
    required bool isLoading,
    required bool isAr,
    required bool isWide,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 18,
                    decoration: BoxDecoration(
                      color: AppColors.teal,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isAr
                          ? 'مسافرون متاحون الآن (مقاعد ومساحة طرود)'
                          : 'Available Travelers (Seats & Parcel Space)',
                      style: AppTypography.title(color: AppColors.navy)
                          .copyWith(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        const TripsAndParcelsHubScreen(initialTabIndex: 0),
                  ),
                );
              },
              child: Text(
                isAr ? 'كل الرحلات' : 'See All Trips',
                style: AppTypography.label(color: AppColors.navy).copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (isLoading && topTrips.isEmpty)
          const MashwarShimmerBox(height: 110, borderRadius: 16)
        else if (topTrips.isEmpty)
          MashwarSectionCard(
            padding: const EdgeInsets.all(20),
            backgroundColor: Colors.white,
            borderColor: AppColors.slateBorder,
            child: Column(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.tealSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.directions_car_outlined,
                    size: 22,
                    color: AppColors.teal,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  isAr
                      ? 'لا توجد رحلات متاحة على هذا المسار حالياً'
                      : 'No available trips on this corridor yet',
                  textAlign: TextAlign.center,
                  style: AppTypography.title(color: AppColors.navy).copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isAr
                      ? 'كن أول من يشارك مقاعد رحلته القادمة أو استعرض طلبات المسافرين والطرود على الطريق.'
                      : 'Be the first to share empty seats on your route or browse open trip & parcel requests.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySecondary(
                    color: AppColors.textSecondary,
                  ).copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PublishRideScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_road_rounded, size: 17),
                      label: Text(
                        isAr ? 'انشر رحلتك الآن' : 'Publish Your Trip',
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.navy,
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: AppColors.slateBorder),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const TripsAndParcelsHubScreen(
                              initialTabIndex: 1,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.campaign_outlined, size: 17),
                      label: Text(
                        isAr ? 'استعرض طلبات المسار' : 'Browse Route Requests',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
        else
          ...topTrips.map((ride) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: MashwarHoverCard(
                key: ValueKey('home_live_trip_${ride.id}'),
                borderRadius: BorderRadius.circular(18),
                backgroundColor: Colors.white,
                borderColor: AppColors.slateBorder,
                hoverBorderColor: AppColors.navy,
                padding: const EdgeInsets.all(14),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RideDetailsScreen(ride: ride),
                    ),
                  );
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MashwarUserAvatar(
                              avatarUrl: null,
                              fullName: ride.driverName,
                              size: 36,
                              borderWidth: 1.2,
                              borderColor: AppColors.slateBorder,
                              autoCommunityPortrait: true,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '${ride.driverName} · ${ride.driverRating.toStringAsFixed(1)} ★',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.body(color: AppColors.navy)
                                    .copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            if (ride.isVerified) ...[
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.verified_rounded,
                                size: 15,
                                color: AppColors.teal,
                              ),
                            ],
                          ],
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.slateBg,
                                borderRadius: BorderRadius.circular(8),
                                border:
                                    Border.all(color: AppColors.slateBorder),
                              ),
                              child: Text(
                                isAr
                                    ? '${ride.remainingSeats} مقاعد شاغرة'
                                    : '${ride.remainingSeats} empty seats',
                                style: AppTypography.label(
                                        color: AppColors.navy)
                                    .copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (ride.acceptsParcels)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.tealSurface,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  isAr ? 'يقبل طرود' : 'Accepts Parcels',
                                  style: AppTypography.label(
                                          color: AppColors.tealDark)
                                      .copyWith(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    MashwarRouteTimeline(
                      from: context.trCity(ride.fromCity),
                      to: context.trCity(ride.toCity),
                      trailingTop:
                          '${ride.departureDate} · ${ride.departureTime}',
                      compact: true,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Text(
                          isAr
                              ? '${ride.pricePerSeat} ر.ق / مقعد${ride.acceptsParcels ? " · طرد ${ride.parcelPrice} ر.ق" : ""}'
                              : '${ride.pricePerSeat} QAR / seat${ride.acceptsParcels ? " · Parcel ${ride.parcelPrice} QAR" : ""}',
                          style: AppTypography.body(color: AppColors.navy)
                              .copyWith(
                                  fontWeight: FontWeight.w700, fontSize: 13.5),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            ElevatedButton(
                              key: ValueKey('home_book_trip_${ride.id}'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.navy,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        RideDetailsScreen(ride: ride),
                                  ),
                                );
                              },
                              child: Text(
                                isAr ? 'حجز مقعد' : 'Book Seat',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                            if (ride.acceptsParcels)
                              OutlinedButton.icon(
                                key: ValueKey('home_trip_parcel_${ride.id}'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.navy,
                                  backgroundColor: Colors.white,
                                  side: const BorderSide(
                                    color: AppColors.slateBorder,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 8),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          SendParcelScreen(ride: ride),
                                    ),
                                  );
                                },
                                icon: const Icon(
                                  Icons.inventory_2_outlined,
                                  size: 14,
                                  color: AppColors.navy,
                                ),
                                label: Text(
                                  isAr ? 'أرسل طرداً' : 'Send Parcel',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.navy,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  /// Section 7 — Quick Supply & Hardware Categories Card:
  /// Features `assets/images/cat_tools_ppe.jpg` (`1200x896` — used ONCE!) at its
  /// exact native `1200 / 896` (`4:3`) aspect ratio with ZERO cropping.
  Widget _buildQuickSupplyCategoriesCard({
    required BuildContext context,
    required SavedWorksite? activeSite,
    required bool isAr,
    required bool isMedium,
  }) {
    final quickCategories = <(String, String)>[
      ('electrical', isAr ? 'كهرباء وكابلات' : 'Electrical'),
      ('plumbing', isAr ? 'سباكة ومواسير' : 'Plumbing'),
      ('hardware', isAr ? 'عدد ومسامير' : 'Hardware'),
      ('safety_ppe', isAr ? 'سلامة مهنية PPE' : 'Safety PPE'),
      ('civil_materials', isAr ? 'مواد بناء' : 'Civil Materials'),
      ('tools', isAr ? 'معدات وأدوات' : 'Power Tools'),
      ('other', isAr ? 'أخرى (طلب مخصص)' : 'Other (Custom)'),
    ];

    final categoryContent = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MashwarCategoryIcon(
                category: 'general_site_supply',
                size: 36,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr
                          ? 'فئات التوريد السريع للمشاريع والمهام'
                          : 'Quick Supply & Hardware Categories',
                      style: AppTypography.title(color: AppColors.navy)
                          .copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      isAr
                          ? 'اختر فئة المواد لفتح الطلب المباشر بنقرة واحدة'
                          : 'Tap a category to open a pre-selected request',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySecondary(
                        color: AppColors.textSecondary,
                      ).copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: quickCategories.map((cat) {
              return MashwarPressable(
                key: ValueKey('home_quick_category_${cat.$1}'),
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CreateWorkRequestScreen(
                        initialSavedWorksite: activeSite,
                        initialSupplyCategory: cat.$1,
                      ),
                    ),
                  );
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.slateBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.slateBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MashwarCategoryIcon(
                        category: cat.$1,
                        size: 22,
                        showSurface: true,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        cat.$2,
                        style: AppTypography.label(color: AppColors.navy)
                            .copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );

    final uncroppedPhoto = AspectRatio(
      aspectRatio: 1200 / 896,
      child: Image.asset(
        'assets/images/cat_tools_ppe.jpg',
        fit: BoxFit.cover,
        alignment: Alignment.center,
        errorBuilder: (_, __, ___) => Container(
          color: AppColors.slateBg,
          child: const Center(
            child: Icon(
              Icons.handyman_rounded,
              color: AppColors.navy,
              size: 36,
            ),
          ),
        ),
      ),
    );

    return Container(
      key: const ValueKey('home_worksite_supply_card'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.slateBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: isMedium
          ? Row(
              children: [
                Expanded(flex: 7, child: categoryContent),
                Expanded(flex: 4, child: uncroppedPhoto),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                uncroppedPhoto,
                categoryContent,
              ],
            ),
    );
  }

  Widget _buildNotificationsSummaryStrip({
    required BuildContext context,
    required List<WorksiteNotificationItem> unreadNotifications,
    required int unreadCount,
    required int openOffersCount,
    required bool isAr,
  }) {
    final hasActivity = unreadCount > 0 || openOffersCount > 0;
    return MashwarHoverCard(
      key: const ValueKey('home_notifications_summary'),
      borderRadius: BorderRadius.circular(16),
      backgroundColor: Colors.white,
      borderColor: hasActivity
          ? AppColors.teal.withValues(alpha: 0.35)
          : AppColors.slateBorder,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const NotificationsCenterScreen(),
          ),
        );
      },
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: hasActivity ? AppColors.tealSurface : AppColors.slateBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              hasActivity
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_none_rounded,
              size: 18,
              color: hasActivity ? AppColors.tealDark : AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  unreadNotifications.isNotEmpty
                      ? unreadNotifications.first.localizedTitle(isArabic: isAr)
                      : (openOffersCount > 0
                          ? (isAr
                              ? 'لديك $openOffersCount عروض جديدة بانتظار المراجعة على طلباتك.'
                              : 'You have $openOffersCount new offer(s) awaiting review.')
                          : (isAr
                              ? 'صندوق التنبيهات نظيف — ستظهر تحديثاتك الحقيقية هنا فور بدء نشاطك.'
                              : 'Clean inbox — real alerts will appear here once you start using MASHWAR.')),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(color: AppColors.navy).copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (unreadCount > 0)
                  Text(
                    isAr
                        ? '$unreadCount تنبيهات غير مقروءة · اضغط للعرض'
                        : '$unreadCount unread alert(s) · Tap to open',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.label(color: AppColors.tealDark)
                        .copyWith(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textSecondary,
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildRecentSupplyRequestsSection({
    required BuildContext context,
    required WorksiteProvider worksite,
    required SavedWorksite? activeSite,
    required List<WorkRequest> recentToShow,
    required bool isAr,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 18,
                    decoration: BoxDecoration(
                      color: AppColors.navy,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isAr
                          ? 'طلبات التوريد والمهام النشطة'
                          : 'Active Supply & Errand Requests',
                      style: AppTypography.title(color: AppColors.navy)
                          .copyWith(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const WorkRequestsFeedScreen(),
                  ),
                );
              },
              child: Text(
                isAr ? 'عرض الكل' : 'View All',
                style: AppTypography.label(color: AppColors.navy).copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (worksite.isLoading && recentToShow.isEmpty)
          Column(
            children: List.generate(
              2,
              (_) => const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: MashwarShimmerBox(height: 92, borderRadius: 16),
              ),
            ),
          )
        else if (recentToShow.isEmpty)
          MashwarSectionCard(
            padding: const EdgeInsets.all(20),
            backgroundColor: Colors.white,
            borderColor: AppColors.slateBorder,
            child: Column(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.slateBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.slateBorder),
                  ),
                  child: const Icon(
                    Icons.add_task_rounded,
                    size: 22,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  isAr
                      ? 'لا توجد طلبات توريد نشطة بعد'
                      : 'No active supply requests yet',
                  textAlign: TextAlign.center,
                  style: AppTypography.title(color: AppColors.navy).copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isAr
                      ? 'أنشئ أول طلب شراء أو توريد لموقعك أو مهمتك الخاصة مع فاتورة موثّقة ورمز تسليم آمن.'
                      : 'Create your first hardware, site supply, or custom errand request with verified receipts and handover protection.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySecondary(
                    color: AppColors.textSecondary,
                  ).copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => CreateWorkRequestScreen(
                              initialSavedWorksite: activeSite,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_task_rounded, size: 17),
                      label: Text(
                        isAr ? 'أنشئ طلب توريد الآن' : 'Start a Supply Request',
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.navy,
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: AppColors.slateBorder),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const WorkRequestsFeedScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.fact_check_outlined, size: 17),
                      label: Text(
                        isAr ? 'تصفح ساحة التوريد' : 'Explore Supply Feed',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
        else
          ...recentToShow.map((req) {
            final areaLabel =
                AppStrings.translateCity(req.municipality, isArabic: isAr);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: MashwarHoverCard(
                key: ValueKey('home_recent_req_${req.id}'),
                borderRadius: BorderRadius.circular(18),
                backgroundColor: Colors.white,
                borderColor: AppColors.slateBorder,
                hoverBorderColor: AppColors.navy,
                padding: const EdgeInsets.all(14),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          WorkRequestDetailsScreen(requestId: req.id),
                    ),
                  );
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        MashwarCategoryIcon(
                          category: req.supplyCategory,
                          size: 34,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              MashwarBadge(
                                type: req.status == WorkRequestStatus.completed
                                    ? BadgeType.verified
                                    : BadgeType.confirmed,
                                customLabel:
                                    req.status.label(isArabic: isAr),
                              ),
                              Text(
                                req.effectiveTotalMinor.format(isArabic: isAr),
                                style: AppTypography.body(color: AppColors.navy)
                                    .copyWith(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      req.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.title(color: AppColors.navy)
                          .copyWith(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    MashwarRouteTimeline(
                      from: req.pickupLocation,
                      to: '${req.dropoffWorksite} ($areaLabel)',
                      compact: true,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          key: ValueKey('home_quick_reorder_${req.id}'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.navy,
                            backgroundColor: Colors.white,
                            side:
                                const BorderSide(color: AppColors.slateBorder),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 7),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () {
                            final draft = worksite.buildReorderDraft(req);
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => CreateWorkRequestScreen(
                                  initialDraft: draft,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.replay_rounded,
                            size: 15,
                            color: AppColors.navy,
                          ),
                          label: Text(
                            isAr ? 'إعادة طلب سريعة' : 'Quick Reorder',
                            style: AppTypography.label(color: AppColors.navy)
                                .copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 7),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => WorkRequestDetailsScreen(
                                  requestId: req.id,
                                ),
                              ),
                            );
                          },
                          child: Text(
                            isAr ? 'عرض التفاصيل' : 'View Details',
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
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  void _syncCorridorRouteDetails(String from, String to) {
    if (_lastCorridorFrom == from &&
        _lastCorridorTo == to &&
        _corridorRouteDetails != null) {
      return;
    }
    _lastCorridorFrom = from;
    _lastCorridorTo = to;
    _corridorRouteDetails = GoogleMapsService.estimateRouteSync(from, to);
    final seq = ++_corridorLoadSeq;
    AppRepositories.instance.maps.getRouteDetails(from, to).then((details) {
      if (!mounted || seq != _corridorLoadSeq) return;
      setState(() {
        _corridorRouteDetails = details;
      });
    }).catchError((_) {});
  }

  Widget _buildLiveMapLauncherStrip({
    required BuildContext context,
    required String corridorFrom,
    required String previewHub,
    required bool isAr,
    required bool isWide,
  }) {
    _syncCorridorRouteDetails(corridorFrom, previewHub);
    final route = _corridorRouteDetails ??
        GoogleMapsService.estimateRouteSync(corridorFrom, previewHub);
    final distText = isAr
        ? '${route.distanceKm.round()} كم'
        : '${route.distanceKm.round()} km';
    final etaText = isAr
        ? '${route.durationMinutes} دقيقة'
        : '${route.durationMinutes} min';
    final vehicleMode = _activeHomeVehicleMode;
    final routeSummary =
        '${AppStrings.translateCity(corridorFrom, isArabic: isAr)} ${isAr ? "←" : "→"} ${AppStrings.translateCity(previewHub, isArabic: isAr)} · $distText · $etaText';

    void launchLiveMap() {
      openMashwarInAppMap(
        context,
        origin: corridorFrom,
        destination: previewHub,
        vehicleMode: vehicleMode,
        stylePreset: MashwarMapStylePreset.standard,
        showTraffic: true,
        enableGps: true,
        pickMode: MashwarMapPickMode.both,
        titleAr: 'خريطة مشوار المباشرة',
        titleEn: 'MASHWAR Live Map',
      );
    }

    return MashwarSectionCard(
      key: const ValueKey('home_corridor_map_card'),
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 20 : 16,
        vertical: 14,
      ),
      backgroundColor: Colors.white,
      borderColor: AppColors.slateBorder,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isWide ? 620 : 480),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const MashwarTrustEmblem(
                  type: MashwarTrustType.liveCorridor,
                  size: 40,
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr ? 'خريطة مشوار المباشرة' : 'MASHWAR Live Map',
                        style: AppTypography.title(color: AppColors.navy)
                            .copyWith(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAr
                            ? 'حدّد موقعك المباشر أو مسارك على خريطة قطر التفاعلية'
                            : 'Locate yourself live or plan your route on Qatar’s interactive map',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(
                          color: AppColors.textSecondary,
                        ).copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        routeSummary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(color: AppColors.tealDark)
                            .copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            key: const ValueKey('home_open_gmaps_btn'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: launchLiveMap,
            icon: const Icon(Icons.my_location_rounded, size: 16),
            label: Text(
              isAr ? 'افتح الخريطة المباشرة' : 'Open Live Map',
              style: AppTypography.label(color: Colors.white).copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSavedWorksitePicker(
    BuildContext context,
    WorksiteProvider worksite,
    bool isAr,
  ) {
    final sites = worksite.savedWorksites;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppDimens.space20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isAr ? 'اختيار الموقع المحفوظ' : 'Select Saved Location',
                  style: AppTypography.title(color: AppColors.navy).copyWith(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                if (sites.isEmpty)
                  Text(
                    isAr
                        ? 'لا توجد مواقع محفوظة بعد. أضف مواقعك لتعبئة الطلبات تلقائياً.'
                        : 'No saved locations yet. Add your frequent spots for 1-tap prefill.',
                    style: AppTypography.bodySecondary(
                      color: AppColors.textSecondary,
                    ).copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  )
                else
                  ...sites.map(
                    (site) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.location_on_rounded,
                        color: AppColors.teal,
                      ),
                      title: Text(
                        site.label,
                        style: AppTypography.body(color: AppColors.navy)
                            .copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '${AppStrings.translateCity(site.municipality, isArabic: isAr)} · ${site.zoneOrStreet}',
                        style: AppTypography.bodySecondary(
                          color: AppColors.textSecondary,
                        ).copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      onTap: () {
                        setState(() => _selectedSavedWorksiteId = site.id);
                        Navigator.of(sheetCtx).pop();
                      },
                    ),
                  ),
                const SizedBox(height: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.navy,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.slateBorder),
                    minimumSize: const Size(double.infinity, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ProviderProfileScreen(
                          focusSavedWorksites: true,
                        ),
                      ),
                    );
                  },
                  child: Text(
                    isAr
                        ? 'إضافة / إدارة المواقع المحفوظة'
                        : 'Add / Manage Saved Locations',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.navy,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // GULF TWO-SIDED MARKETPLACE SWITCH & EXECUTIVE PROVIDER HUB
  // ---------------------------------------------------------------------------

  Widget _buildMarketplaceModeSwitch({
    required bool isAr,
    required bool isUltraCompact,
  }) {
    return Container(
      key: const ValueKey('home_marketplace_mode_switch'),
      padding: EdgeInsets.all(isUltraCompact ? 10 : 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.gulfCardRadius),
        border: Border.all(color: AppTheme.gulfBorder),
        boxShadow: [
          BoxShadow(
            color: AppTheme.gulfNavy.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _isProvideMode ? AppTheme.gulfTeal : AppTheme.gulfAmber,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  isAr
                      ? 'وين مشوارك اليوم؟ · اطلب خدمة أو استفد من طريقك'
                      : 'Where to today? · Request a service or earn on your route',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label(color: AppTheme.gulfNavy).copyWith(
                    fontSize: isUltraCompact ? 11.5 : 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppTheme.gulfPearl,
              borderRadius: BorderRadius.circular(AppTheme.gulfSurfaceRadius),
              border: Border.all(color: AppTheme.gulfBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildModeSegmentPill(
                    key: const ValueKey('home_mode_request'),
                    selected: !_isProvideMode,
                    activeColor: AppTheme.gulfNavy,
                    icon: Icons.explore_rounded,
                    label: isAr ? 'أحتاج خدمة' : 'Request a Service',
                    isUltraCompact: isUltraCompact,
                    onTap: () {
                      if (_isProvideMode) {
                        setState(() => _isProvideMode = false);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _buildModeSegmentPill(
                    key: const ValueKey('home_mode_provide'),
                    selected: _isProvideMode,
                    activeColor: AppTheme.gulfTeal,
                    icon: Icons.directions_car_filled_rounded,
                    label: isAr ? 'أقدم خدمة' : 'Provide a Service',
                    isUltraCompact: isUltraCompact,
                    onTap: () {
                      if (!_isProvideMode) {
                        setState(() => _isProvideMode = true);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeSegmentPill({
    required Key key,
    required bool selected,
    required Color activeColor,
    required IconData icon,
    required String label,
    required bool isUltraCompact,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? activeColor : Colors.transparent,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: EdgeInsets.symmetric(
            horizontal: isUltraCompact ? 8 : 12,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: activeColor.withValues(alpha: 0.22),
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
                size: isUltraCompact ? 16 : 18,
                color: selected ? Colors.white : AppTheme.gulfSlate,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label(
                    color: selected ? Colors.white : AppTheme.gulfNavy,
                  ).copyWith(
                    fontSize: isUltraCompact ? 12 : 13.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  ({String from, String to}) _resolveParcelCorridorEndpoints(ParcelModel parcel) {
    final fromRaw = parcel.fromCity?.trim() ?? '';
    final toRaw = parcel.toCity?.trim() ?? '';
    if (fromRaw.isNotEmpty && toRaw.isNotEmpty) {
      return (from: fromRaw, to: toRaw);
    }
    final parts = parcel.route
        .split(RegExp(r'←|→|↔|-'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return (from: parts.first, to: parts.last);
    }
    return (
      from: fromRaw.isNotEmpty ? fromRaw : 'الدوحة',
      to: toRaw.isNotEmpty ? toRaw : 'الخور',
    );
  }

  Widget _buildProviderHub({
    required BuildContext context,
    required AuthProvider auth,
    required RidesProvider rides,
    required ParcelsProvider parcels,
    required WorksiteProvider worksite,
    required BoardProvider board,
    required AdminProvider? admin,
    required String? uid,
    required String corridorFrom,
    required String corridorTo,
    required bool isAr,
    required bool isWide,
    required bool isUltraCompact,
  }) {
    final now = DateTime.now();
    final activeDriverRides = rides.myPublishedRides
        .where((r) => (r.isActive || r.isInTransit) && !r.isExpiredAt(now))
        .toList();
    final RideModel? nextRide =
        activeDriverRides.isNotEmpty ? activeDriverRides.first : null;

    final effectiveFrom =
        nextRide != null && nextRide.fromCity.trim().isNotEmpty
            ? nextRide.fromCity.trim()
            : corridorFrom;
    final effectiveTo = nextRide != null && nextRide.toCity.trim().isNotEmpty
        ? nextRide.toCity.trim()
        : corridorTo;
    final effectiveStopover = nextRide?.stopoverCity;
    final availableSeats = nextRide?.remainingSeats ?? 3;
    final acceptsParcels = nextRide?.acceptsParcels ?? true;

    final opportunities = _collectProviderOpportunities(
      parcels: parcels,
      worksite: worksite,
      board: board,
      uid: uid,
      driverFrom: effectiveFrom,
      driverTo: effectiveTo,
      driverStopover: effectiveStopover,
      availableSeats: availableSeats,
      acceptsParcels: acceptsParcels,
      isAr: isAr,
    );

    final sharedTripsEnabled = _isServicePillarEnabled(
      admin,
      const ['shared_seats', 'svc_shared_seats'],
    );

    void openPublishRide() {
      if (!sharedTripsEnabled) {
        _showServicePausedNotice(context, isAr);
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PublishRideScreen()),
      );
    }

    return Column(
      key: const ValueKey('home_provider_hub'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Strict Zero-Auto-Verify Gate Banner
        if (!auth.user.isVerified) ...[
          _buildProviderVerificationGateBanner(
            context: context,
            user: auth.user,
            isAr: isAr,
          ),
          const SizedBox(height: 14),
        ],

        // 2. Next Trip & Capacity Card (or Publish Trip CTA)
        _buildProviderNextTripCard(
          context: context,
          nextRide: nextRide,
          isAr: isAr,
          isUltraCompact: isUltraCompact,
          onPublishTrip: openPublishRide,
        ),
        const SizedBox(height: 16),

        // 3. Live Matching Opportunities on Your Route
        _buildProviderOpportunitiesSection(
          context: context,
          opportunities: opportunities,
          corridorFrom: effectiveFrom,
          corridorTo: effectiveTo,
          isAr: isAr,
          isWide: isWide,
        ),
        const SizedBox(height: 16),

        // 4. Embedded Interactive Driver Earnings Calculator
        DriverEarningsCalculatorCard(
          key: const ValueKey('home_provider_earnings_calculator'),
          corridorLabel: isAr
              ? '${context.trCity(effectiveFrom)} ← ${context.trCity(effectiveTo)}'
              : '${context.trCity(effectiveFrom)} → ${context.trCity(effectiveTo)}',
          onPublishTripTap: openPublishRide,
        ),
      ],
    );
  }

  Widget _buildProviderVerificationGateBanner({
    required BuildContext context,
    required UserModel user,
    required bool isAr,
  }) {
    final isUnderReview =
        user.idVerificationStatus == IdVerificationStatus.underReview;
    final title = isUnderReview
        ? (isAr
            ? 'حسابك قيد المراجعة والتوثيق'
            : 'Account under verification review')
        : (isAr
            ? 'حسابك بانتظار التوثيق'
            : 'Account awaiting verification');
    final subtitle = isUnderReview
        ? (isAr
            ? 'تم استلام مستنداتك وسيتم تفعيل صلاحية تقديم الخدمات فور اعتماد الإدارة.'
            : 'Your documents were received. Provider privileges unlock once Operations approves your verification.')
        : (isAr
            ? 'وثّق البطاقة القطرية (QID) وبيانات السائق لقبول الركاب والطرود وطلبات التوريد.'
            : 'Verify your Qatar ID (QID) and driver documents to accept passengers, parcels & supply orders.');

    return Container(
      key: const ValueKey('home_provider_verification_banner'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.gulfAmberSurface,
        borderRadius: BorderRadius.circular(AppTheme.gulfCardRadius),
        border: Border.all(
          color: AppTheme.gulfAmber.withValues(alpha: 0.65),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: AppTheme.gulfAmber.withValues(alpha: 0.45),
                  ),
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  color: Color(0xFFB26A00),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.body(color: AppTheme.gulfNavy)
                          .copyWith(fontSize: 14.5, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: AppTypography.bodySmall(color: AppTheme.gulfNavy)
                          .copyWith(fontSize: 12.2, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const ValueKey('home_provider_verify_qid_btn'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.gulfNavy,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          const IdVerificationScreen(isOnboarding: false),
                    ),
                  );
                },
                icon: const Icon(Icons.badge_outlined, size: 17),
                label: Text(isAr ? 'توثيق الهوية (QID)' : 'Verify Qatar ID'),
              ),
              OutlinedButton.icon(
                key: const ValueKey('home_provider_verify_driver_btn'),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.gulfNavy,
                  side: BorderSide(
                    color: AppTheme.gulfNavy.withValues(alpha: 0.25),
                  ),
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const DriverVerificationStepsScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.assignment_turned_in_outlined, size: 17),
                label: Text(
                  isAr ? 'توثيق السائق والمركبة' : 'Driver Verification',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProviderNextTripCard({
    required BuildContext context,
    required RideModel? nextRide,
    required bool isAr,
    required bool isUltraCompact,
    required VoidCallback onPublishTrip,
  }) {
    if (nextRide == null) {
      return Container(
        key: const ValueKey('home_provider_next_trip_card'),
        padding: EdgeInsets.all(isUltraCompact ? 14 : 18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [AppTheme.gulfNavy, Color(0xFF0E455C)],
          ),
          borderRadius: BorderRadius.circular(AppTheme.gulfCardRadius),
          boxShadow: [
            BoxShadow(
              color: AppTheme.gulfNavy.withValues(alpha: 0.16),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.gulfAmber.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: AppTheme.gulfAmber.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    isAr ? 'رحلتك القادمة' : 'Your Next Trip',
                    style: AppTypography.label(color: AppTheme.gulfAmber)
                        .copyWith(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              isAr ? 'انشر رحلتك واستقبل الطلبات' : 'Publish Trip & Earn',
              style: AppTypography.largeTitle(color: Colors.white).copyWith(
                fontSize: isUltraCompact ? 18 : 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isAr
                  ? 'حوّل المقاعد الفارغة ومساحة الصندوق على طريقك اليومي في قطر إلى دخل إضافي مضمون.'
                  : 'Turn empty seats and trunk space along your daily Qatar route into extra QAR income.',
              style: AppTypography.bodySecondary(
                color: Colors.white.withValues(alpha: 0.85),
              ).copyWith(fontSize: 13, height: 1.45),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              key: const ValueKey('home_provider_publish_trip_cta'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.gulfAmber,
                foregroundColor: AppTheme.gulfNavy,
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(AppTheme.gulfSurfaceRadius),
                ),
              ),
              onPressed: onPublishTrip,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
              label: Text(
                isAr ? 'انشر رحلتك واستقبل الطلبات' : 'Publish Trip & Earn',
                style: AppTypography.button(color: AppTheme.gulfNavy).copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final fromLabel = context.trCity(nextRide.fromCity);
    final toLabel = context.trCity(nextRide.toCity);

    return Container(
      key: const ValueKey('home_provider_next_trip_card'),
      padding: EdgeInsets.all(isUltraCompact ? 14 : 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [AppTheme.gulfNavy, Color(0xFF0E455C)],
        ),
        borderRadius: BorderRadius.circular(AppTheme.gulfCardRadius),
        boxShadow: [
          BoxShadow(
            color: AppTheme.gulfNavy.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.gulfTeal.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.route_rounded,
                      size: 14,
                      color: AppTheme.gulfAmber,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isAr ? 'رحلتك القادمة' : 'Your Next Trip',
                      style: AppTypography.label(color: Colors.white).copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${nextRide.departureDate} · ${nextRide.departureTime}',
                style: AppTypography.bodySmall(
                  color: Colors.white.withValues(alpha: 0.8),
                ).copyWith(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.trip_origin_rounded,
                size: 16,
                color: AppTheme.gulfAmber,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isAr ? '$fromLabel ← $toLabel' : '$fromLabel → $toLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.largeTitle(color: Colors.white).copyWith(
                    fontSize: isUltraCompact ? 17 : 19.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildDarkCapacityPill(
                icon: Icons.event_seat_rounded,
                label: isAr
                    ? '${nextRide.remainingSeats} مقاعد شاغرة'
                    : '${nextRide.remainingSeats} empty seats',
              ),
              _buildDarkCapacityPill(
                icon: Icons.inventory_2_outlined,
                label: nextRide.acceptsParcels
                    ? (isAr ? 'يقبل الطرود' : 'Accepts parcels')
                    : (isAr ? 'ركاب فقط' : 'Seats only'),
              ),
              _buildDarkCapacityPill(
                icon: Icons.payments_outlined,
                label: isAr
                    ? '${nextRide.pricePerSeat} ر.ق / مقعد'
                    : '${nextRide.pricePerSeat} QAR / seat',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const ValueKey('home_provider_manage_requests_btn'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.gulfAmber,
                  foregroundColor: AppTheme.gulfNavy,
                  minimumSize: const Size(0, 42),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => DriverRequestsScreen(ride: nextRide),
                    ),
                  );
                },
                icon: const Icon(Icons.inbox_rounded, size: 18),
                label: Text(
                  isAr ? 'الطلبات الواردة' : 'Incoming Requests',
                  style: AppTypography.label(color: AppTheme.gulfNavy).copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('home_provider_publish_another_btn'),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                  minimumSize: const Size(0, 42),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                ),
                onPressed: onPublishTrip,
                icon: const Icon(Icons.add_road_rounded, size: 17),
                label: Text(
                  isAr ? 'انشر رحلة أخرى' : 'Publish Another',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDarkCapacityPill({
    required IconData icon,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.gulfAmber),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTypography.label(color: Colors.white).copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  List<_ProviderOpportunityItem> _collectProviderOpportunities({
    required ParcelsProvider parcels,
    required WorksiteProvider worksite,
    required BoardProvider board,
    required String? uid,
    required String driverFrom,
    required String driverTo,
    required String? driverStopover,
    required int availableSeats,
    required bool acceptsParcels,
    required bool isAr,
  }) {
    final items = <_ProviderOpportunityItem>[];

    // 1. Open route parcels
    for (final parcel in parcels.openParcels) {
      final endpoints = _resolveParcelCorridorEndpoints(parcel);
      final assessment = RouteCompatibility.evaluate(
        driverFrom: driverFrom,
        driverTo: driverTo,
        driverStopover: driverStopover,
        requestFrom: endpoints.from,
        requestTo: endpoints.to,
        payoutQar: parcel.fee.toDouble(),
        kind: RouteOpportunityKind.parcel,
        availableSeats: availableSeats,
        acceptsParcels: acceptsParcels,
      );
      items.add(
        _ProviderOpportunityItem(
          id: 'parcel_${parcel.id}',
          kind: RouteOpportunityKind.parcel,
          typeBadge: isAr ? 'طرد على الطريق' : 'Route Parcel',
          title: parcel.description.trim().isNotEmpty
              ? parcel.description.trim()
              : (isAr ? 'طرد جاهز للتوصيل' : 'Parcel ready for delivery'),
          fromCity: endpoints.from,
          toCity: endpoints.to,
          metaText:
              '${parcel.sizeLabel(isAr)} · ${parcel.weightKg.toStringAsFixed(1)} kg',
          assessment: assessment,
          parcel: parcel,
        ),
      );
    }

    // 2. Open worksite supply requests
    for (final req in worksite.publicOpenRequests) {
      if (uid != null && req.requesterId == uid) continue;
      final feeQar =
          (req.agreedFeeMinor ?? req.deliveryFeeBudgetMinor).minorUnits / 100.0;
      final fromLoc = req.pickupLocation.trim().isNotEmpty
          ? req.pickupLocation.trim()
          : req.municipality;
      final toLoc = req.dropoffWorksite.trim().isNotEmpty
          ? req.dropoffWorksite.trim()
          : req.municipality;
      final assessment = RouteCompatibility.evaluate(
        driverFrom: driverFrom,
        driverTo: driverTo,
        driverStopover: driverStopover,
        requestFrom: fromLoc,
        requestTo: toLoc,
        payoutQar: feeQar,
        kind: RouteOpportunityKind.worksiteSupply,
        availableSeats: availableSeats,
        acceptsParcels: acceptsParcels,
      );
      items.add(
        _ProviderOpportunityItem(
          id: 'supply_${req.id}',
          kind: RouteOpportunityKind.worksiteSupply,
          typeBadge: isAr ? 'توريد ومشتريات' : 'Worksite Supply',
          title: req.title.trim().isNotEmpty ? req.title.trim() : req.description,
          fromCity: fromLoc,
          toCity: toLoc,
          metaText: req.municipality,
          assessment: assessment,
          workRequest: req,
        ),
      );
    }

    // 3. Open customer board requests (ride requests, parcels, errands)
    for (final ad in board.filteredAds) {
      if (!ad.isOpenForOffers || ad.isOfferCard || ad.isOwnedBy(uid)) continue;
      final kind = (ad.type == BoardAdType.rideRequest ||
              ad.type == BoardAdType.localTrip)
          ? RouteOpportunityKind.sharedRide
          : (ad.type == BoardAdType.parcelRequest
              ? RouteOpportunityKind.parcel
              : RouteOpportunityKind.worksiteSupply);
      final assessment = RouteCompatibility.evaluate(
        driverFrom: driverFrom,
        driverTo: driverTo,
        driverStopover: driverStopover,
        requestFrom: ad.fromCity,
        requestTo: ad.toCity,
        payoutQar: ad.priceOrBudget.toDouble(),
        kind: kind,
        availableSeats: availableSeats,
        requiredSeats: ad.seatsNeeded ?? 1,
        acceptsParcels: acceptsParcels,
      );
      items.add(
        _ProviderOpportunityItem(
          id: 'board_${ad.id}',
          kind: kind,
          typeBadge: ad.typeTitle(isAr),
          title: ad.description.trim().isNotEmpty
              ? ad.description.trim()
              : ad.route,
          fromCity: ad.fromCity,
          toCity: ad.toCity,
          metaText: ad.timeText,
          assessment: assessment,
          boardAd: ad,
        ),
      );
    }

    items.sort((a, b) {
      if (a.assessment.isOnRoute != b.assessment.isOnRoute) {
        return a.assessment.isOnRoute ? -1 : 1;
      }
      final detourCmp =
          a.assessment.extraMinutes.compareTo(b.assessment.extraMinutes);
      if (detourCmp != 0) return detourCmp;
      return b.assessment.netPayoutQar.compareTo(a.assessment.netPayoutQar);
    });

    return items.take(6).toList();
  }

  Widget _buildProviderOpportunitiesSection({
    required BuildContext context,
    required List<_ProviderOpportunityItem> opportunities,
    required String corridorFrom,
    required String corridorTo,
    required bool isAr,
    required bool isWide,
  }) {
    final corridorText = isAr
        ? '${context.trCity(corridorFrom)} ← ${context.trCity(corridorTo)}'
        : '${context.trCity(corridorFrom)} → ${context.trCity(corridorTo)}';

    return Container(
      key: const ValueKey('home_provider_opportunities_section'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.gulfCardRadius),
        border: Border.all(color: AppTheme.gulfBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 19,
                    color: AppTheme.gulfTeal,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      isAr
                          ? 'فرص متوافقة على طريقك'
                          : 'Matching Opportunities on Your Route',
                      style: AppTypography.title(color: AppTheme.gulfNavy)
                          .copyWith(fontSize: 15.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.gulfTealSurface,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  corridorText,
                  style: AppTypography.label(color: AppTheme.gulfTeal).copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isAr
                ? 'طلبات حقيقية مصنّفة حسب التحويل الزمني والدخل الصافي المتوقع'
                : 'Live open requests ranked by real corridor detour minutes and net QAR payout',
            style: AppTypography.bodySmall(color: AppTheme.gulfSlate)
                .copyWith(fontSize: 12),
          ),
          const SizedBox(height: 12),
          if (opportunities.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.gulfPearl,
                borderRadius: BorderRadius.circular(AppTheme.gulfSurfaceRadius),
                border: Border.all(color: AppTheme.gulfBorder),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.travel_explore_rounded,
                    size: 30,
                    color: AppTheme.gulfSlate,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isAr
                        ? 'لا توجد طلبات مفتوحة مطابقة حالياً على هذا المسار'
                        : 'No matching open requests on this corridor right now',
                    textAlign: TextAlign.center,
                    style: AppTypography.body(color: AppTheme.gulfNavy)
                        .copyWith(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      OutlinedButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const TripsAndParcelsHubScreen(
                                initialTabIndex: 1,
                              ),
                            ),
                          );
                        },
                        child: Text(
                          isAr ? 'تصفح طلبات الرحلات والطرود' : 'Browse Requests',
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const WorkRequestsFeedScreen(),
                            ),
                          );
                        },
                        child: Text(
                          isAr ? 'تصفح طلبات التوريد' : 'Browse Supply',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < opportunities.length; i++) ...[
                  _buildProviderOpportunityCard(
                    context: context,
                    item: opportunities[i],
                    isAr: isAr,
                  ),
                  if (i < opportunities.length - 1) const SizedBox(height: 10),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildProviderOpportunityCard({
    required BuildContext context,
    required _ProviderOpportunityItem item,
    required bool isAr,
  }) {
    final assessment = item.assessment;
    final Color typeColor;
    final Color typeBg;
    final IconData typeIcon;
    switch (item.kind) {
      case RouteOpportunityKind.sharedRide:
        typeColor = AppTheme.gulfNavy;
        typeBg = AppTheme.gulfNavySurface;
        typeIcon = Icons.airline_seat_recline_normal_rounded;
        break;
      case RouteOpportunityKind.parcel:
        typeColor = AppTheme.gulfTeal;
        typeBg = AppTheme.gulfTealSurface;
        typeIcon = Icons.inventory_2_rounded;
        break;
      case RouteOpportunityKind.worksiteSupply:
        typeColor = const Color(0xFFB26A00);
        typeBg = AppTheme.gulfAmberSurface;
        typeIcon = Icons.local_shipping_rounded;
        break;
    }

    void handleTap() {
      if (item.parcel != null) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ParcelTrackingScreen(parcel: item.parcel!),
          ),
        );
      } else if (item.workRequest != null) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                WorkRequestDetailsScreen(requestId: item.workRequest!.id),
          ),
        );
      } else if (item.boardAd != null) {
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => MakeOfferSheet(ad: item.boardAd!),
        );
      }
    }

    final routeLine = isAr
        ? '${context.trCity(item.fromCity)} ← ${context.trCity(item.toCity)}'
        : '${context.trCity(item.fromCity)} → ${context.trCity(item.toCity)}';

    return Material(
      color: AppTheme.gulfPearl,
      borderRadius: BorderRadius.circular(AppTheme.gulfSurfaceRadius),
      child: InkWell(
        key: ValueKey('provider_opp_${item.id}'),
        borderRadius: BorderRadius.circular(AppTheme.gulfSurfaceRadius),
        onTap: handleTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.gulfSurfaceRadius),
            border: Border.all(
              color: assessment.isOnRoute
                  ? AppTheme.gulfTeal.withValues(alpha: 0.35)
                  : AppTheme.gulfBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: typeBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(typeIcon, size: 13.5, color: typeColor),
                        const SizedBox(width: 4),
                        Text(
                          item.typeBadge,
                          style: AppTypography.label(color: typeColor).copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      routeLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label(color: AppTheme.gulfNavy)
                          .copyWith(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppTheme.gulfSlate,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body(color: AppTheme.gulfNavy).copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _buildOpportunityPill(
                    icon: assessment.isOnRoute
                        ? Icons.check_circle_rounded
                        : Icons.alt_route_rounded,
                    label: assessment.matchLabel(isAr),
                    bg: assessment.isOnRoute
                        ? AppTheme.gulfSuccessSurface
                        : Colors.white,
                    fg: assessment.isOnRoute
                        ? AppTheme.gulfSuccess
                        : AppTheme.gulfSlate,
                  ),
                  _buildOpportunityPill(
                    icon: Icons.schedule_rounded,
                    label: assessment.detourLabel(isAr),
                    bg: Colors.white,
                    fg: AppTheme.gulfNavy,
                  ),
                  _buildOpportunityPill(
                    icon: Icons.payments_rounded,
                    label: assessment.expectedIncomeLabel(isAr),
                    bg: AppTheme.gulfTealSurface,
                    fg: AppTheme.gulfTeal,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOpportunityPill({
    required IconData icon,
    required String label,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: fg.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.label(color: fg).copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProviderOpportunityItem {
  final String id;
  final RouteOpportunityKind kind;
  final String typeBadge;
  final String title;
  final String fromCity;
  final String toCity;
  final String metaText;
  final RouteMatchAssessment assessment;
  final ParcelModel? parcel;
  final WorkRequest? workRequest;
  final BoardAdModel? boardAd;

  const _ProviderOpportunityItem({
    required this.id,
    required this.kind,
    required this.typeBadge,
    required this.title,
    required this.fromCity,
    required this.toCity,
    required this.metaText,
    required this.assessment,
    this.parcel,
    this.workRequest,
    this.boardAd,
  });
}
