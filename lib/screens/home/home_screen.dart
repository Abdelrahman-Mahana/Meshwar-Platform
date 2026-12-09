import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/ksa_city_normalizer.dart';
import '../../core/utils/route_compatibility.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_google_map_panel.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../core/widgets/mashwar_worksite_icons.dart';
import '../../data/models/board_ad_model.dart';
import '../../data/models/booking_model.dart';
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
import '../../state/parcels_provider.dart';
import '../../state/rides_provider.dart';
import '../../state/worksite_provider.dart';
import '../account/account_extra_screens.dart';
import '../auth/id_verification_screen.dart';
import '../board/make_offer_sheet.dart';
import '../driver/driver_onboarding_screens.dart';
import '../driver/driver_rides_management_screens.dart';
import '../driver/publish_ride_screen.dart';
import '../main_nav_shell.dart';
import '../parcel/parcel_tracking_screen.dart';
import '../parcel/send_parcel_screen.dart';
import '../ride_details/ride_details_screen.dart';
import '../safety/safety_screens.dart';
import '../trip/active_trip_screen.dart';
import '../trips/trips_and_parcels_hub_screen.dart';
import '../worksite/create_work_request_screen.dart';
import '../worksite/work_request_details_screen.dart';
import '../worksite/work_requests_feed_screen.dart';
import 'city_search_modal.dart';

/// MASHWAR Flagship Home Screen — Human-crafted, calm, high-utility Saudi Arabia workspace.
///
/// Designed around two clear modes (`أحتاج خدمة` | `أقدم خدمة`) and three core
/// pillars (`رحلة مشتركة` · `إرسال طرد` · `طلبات وتوريد`), adapting the
/// workspace below the route card immediately to what the user selected.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const String _selectedLocationPrefKey = 'mashwar_user_selected_location';

  bool _isProvideMode = false; // false = Need a Service, true = Offer a Service
  int? _selectedHeroMode; // null = none selected yet; 0 = Trips, 1 = Parcels, 2 = Supply
  double _swapTurns = 0.0;
  bool _dismissedOnboardingChecklist = false;
  String? _userSelectedLocation;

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

  // Visual design tokens — Saudi Executive palette (light + dark adaptive)
  static const Color _pageCanvasLight = Color(0xFFF5F7FB);
  static const Color _pageCanvasDark = Color(0xFF0A1626);
  static const Color _cardSurfaceDark = Color(0xFF132238);
  static const Color _royalNavy = Color(0xFF0A2240);
  static const Color _saudiGold = Color(0xFFF5A524);
  static const Color _emeraldMintBg = Color(0xFFE6F7F1);
  static const Color _emeraldPin = Color(0xFF0D9488);
  static const Color _chipSlateLight = Color(0xFFEDF2F7);
  static const Color _chipSlateDark = Color(0xFF1E324B);

  static const Color _heroTopBg = Color(0xFF071A26);
  static const Color _heroBottomBg = Color(0xFF0C2536);

  static const Color _inkDark = Color(0xFF0A2240);
  static const Color _mutedSlate = Color(0xFF64748B);
  static const Color _cardBorder = Color(0xFFE6EDF2);
  static const Color _subtleSurface = Color(0xFFF8FAFC);

  static const Color _tealAccent = Color(0xFF0D9488);
  static const Color _tealDeepText = Color(0xFF0F766E);
  static const Color _tealSoftBg = Color(0xFFEBF7F5);
  static const Color _tealSoftBorder = Color(0xFFCFECE7);

  static const Color _saudiEmerald = Color(0xFF006C35);
  static const Color _saudiEmeraldSoft = Color(0xFFE6F4EC);
  static const Color _amberPrimary = Color(0xFFF5A524);
  static const Color _amberTop = Color(0xFFF8B334);
  static const Color _amberIcon = Color(0xFFD9820B);

  Color _canvasBg(bool isDark) => isDark ? _pageCanvasDark : _pageCanvasLight;
  Color _surfaceBg(bool isDark) => isDark ? _cardSurfaceDark : Colors.white;
  Color _primaryInk(bool isDark) => isDark ? Colors.white : _royalNavy;
  Color _secondaryInk(bool isDark) =>
      isDark ? const Color(0xFF94A3B8) : _mutedSlate;
  Color _subtleChipBg(bool isDark) =>
      isDark ? _chipSlateDark : _chipSlateLight;
  Color _subtleBorder(bool isDark) =>
      isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE8EEF5);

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
    if (fromHub?.id == 'jeddah' || cleanFrom == 'جدة') {
      return 'الرياض';
    }
    if (fromHub?.id == 'riyadh' || cleanFrom == 'الرياض') {
      return 'الدمام';
    }
    return 'جدة';
  }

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
      final rawGov = auth?.user.governorate?.trim();
      if (rawGov != null && rawGov.isNotEmpty && _userSelectedLocation == null) {
        final cleanGov = KsaCityNormalizer.normalizeCity(rawGov);
        setState(() => _userSelectedLocation = cleanGov);
      }
      _loadSavedUserLocation();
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

  List<BoxShadow> get _softCardShadow => [
        BoxShadow(
          color: _inkDark.withValues(alpha: 0.04),
          blurRadius: 12,
          offset: const Offset(0, 3),
        ),
      ];

  IconData _directionalChevron(bool isAr) =>
      isAr ? Icons.chevron_left_rounded : Icons.chevron_right_rounded;

  Future<void> _loadSavedUserLocation() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_selectedLocationPrefKey)?.trim();
      if (saved == null || saved.isEmpty) return;

      if (KsaCityNormalizer.isLegacyQatarLocation(saved)) {
        await prefs.setString(_selectedLocationPrefKey, '');
        if (!mounted) return;
        if (_userSelectedLocation != null &&
            KsaCityNormalizer.isLegacyQatarLocation(_userSelectedLocation!)) {
          setState(() => _userSelectedLocation = null);
        }
        return;
      }

      if (!mounted) return;
      if (_userSelectedLocation == null ||
          _userSelectedLocation!.trim().isEmpty) {
        setState(() => _userSelectedLocation = saved);
      }
    } catch (_) {
      // Ignore SharedPreferences errors in constrained test environments.
    }
  }

  Future<void> _persistSavedUserLocation(String location) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final clean = KsaCityNormalizer.normalizeCity(location).trim();
      await prefs.setString(_selectedLocationPrefKey, clean);
    } catch (_) {
      // Ignore SharedPreferences errors in constrained test environments.
    }
  }

  String _formatRouteLabel(
    BuildContext context,
    String from,
    String to,
    bool isAr,
  ) {
    final fromLabel = context.trCity(KsaCityNormalizer.normalizeCity(from));
    final toLabel = context.trCity(KsaCityNormalizer.normalizeCity(to));
    return isAr ? '$fromLabel ← $toLabel' : '$fromLabel → $toLabel';
  }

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
    required AdminProvider? admin,
    required SavedWorksite? activeSite,
    required bool isAr,
  }) {
    final from = rides.fromCity.trim();
    final to = rides.toCity.trim();
    final effectiveMode = _selectedHeroMode ?? 0;

    if (effectiveMode == 0) {
      final enabled = _isServicePillarEnabled(
        admin,
        const ['shared_seats', 'svc_shared_seats'],
      );
      if (!enabled) {
        _showServicePausedNotice(context, isAr);
        return;
      }
      if (_isProvideMode) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const PublishRideScreen()),
        );
      } else {
        rides.searchCorridor(from: from, to: to);
        board.setRouteFilter(from: from, to: to);
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const TripsAndParcelsHubScreen(initialTabIndex: 0),
          ),
        );
      }
    } else if (effectiveMode == 1) {
      final enabled = _isServicePillarEnabled(
        admin,
        const ['doc_parcel', 'svc_doc_parcel'],
      );
      if (!enabled) {
        _showServicePausedNotice(context, isAr);
        return;
      }
      if (_isProvideMode) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const TripsAndParcelsHubScreen(
              initialTabIndex: 1,
              initialRequestFilter: 2,
            ),
          ),
        );
      } else {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SendParcelScreen(
              initialFromCity: from.isNotEmpty ? from : null,
              initialToCity: to.isNotEmpty ? to : null,
            ),
          ),
        );
      }
    } else {
      final enabled = _isServicePillarEnabled(
        admin,
        const [
          'site_supply',
          'store_errand',
          'svc_site_supply',
          'svc_store_errand',
        ],
      );
      if (!enabled) {
        _showServicePausedNotice(context, isAr);
        return;
      }
      if (_isProvideMode) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const WorkRequestsFeedScreen()),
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
  }

  void _openExploreDestination(BuildContext context) {
    if (!MainNavShell.switchToTab(context, 1)) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => _selectedHeroMode == 2
              ? const WorkRequestsFeedScreen()
              : TripsAndParcelsHubScreen(
                  initialTabIndex: _isProvideMode ? 1 : 0,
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
    final activeSupplyCount = worksite.publicOpenRequests.length;
    final activeTripsCount = rides.publicActiveRides.length;

    final myRecentSupply = uid == null
        ? const <WorkRequest>[]
        : allLoaded
            .where((r) => r.requesterId == uid || r.assignedProviderId == uid)
            .toList();

    final unreadCount = worksite.unreadNotificationsCount;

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
        : (activeSite?.municipality ?? 'الرياض');
    final rawPreviewHub =
        rides.toCity.trim().isNotEmpty ? rides.toCity.trim() : 'جدة';
    final previewHub = _resolveDistinctCorridorDestination(
      corridorFrom,
      rawPreviewHub,
    );

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: _canvasBg(isDark),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 840;
          final isUltraCompact = constraints.maxWidth < 360;
          final hPad = isWide
              ? AppDimens.space32
              : (isUltraCompact ? 12.0 : 16.0);
          final maxContentWidth = isWide ? 1120.0 : 740.0;

          return RefreshIndicator(
            color: _saudiGold,
            backgroundColor: _surfaceBg(isDark),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. FULL-BLEED RIYADH TWILIGHT HERO + FLOATING OVERLAPPING MODE SWITCHER
                  _buildObsidianNavyHero(
                    context: context,
                    unreadCount: unreadCount,
                    liveActiveTotal: activeTripsCount + activeSupplyCount,
                    isAr: isAr,
                    isDark: isDark,
                    isWide: isWide,
                    isUltraCompact: isUltraCompact,
                    hPad: hPad,
                    maxContentWidth: maxContentWidth,
                  ),

                  // 2. SAUDI EXECUTIVE LIGHT/DARK WORKSPACE
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      hPad,
                      isUltraCompact ? 14 : 18,
                      hPad,
                      28,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxContentWidth),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (admin != null &&
                                admin.broadcastBanner.isEnabled) ...[
                              _buildBroadcastBanner(admin, isAr),
                              const SizedBox(height: 14),
                            ],

                            // 2A. Section Title (اختر خدمتك) + Emerald City Pill
                            _buildLightBodyServiceHeader(
                              context: context,
                              rides: rides,
                              board: board,
                              isAr: isAr,
                              isDark: isDark,
                            ),
                            const SizedBox(height: 12),

                            // 2B. 3 Equal Elevated Service Cards
                            _buildThreeServiceSelectorRow(
                              context: context,
                              admin: admin,
                              isAr: isAr,
                              isDark: isDark,
                              isWide: isWide,
                              isUltraCompact: isUltraCompact,
                            ),
                            const SizedBox(height: 18),

                            // 3. PROGRESSIVE DISCLOSURE WORKSPACE:
                            //    - When user selects one of the 3 services -> show tailored Route/CTA + Service Details
                            //    - When none selected yet -> show Upcoming Trips, Saudi Promo Banner & Below-the-fold Trust
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 260),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              child: _selectedHeroMode != null
                                  ? Column(
                                      key: ValueKey(
                                        'home_selected_${_isProvideMode ? "p" : "r"}_$_selectedHeroMode',
                                      ),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        _buildUnifiedRouteCtaCard(
                                          context: context,
                                          rides: rides,
                                          board: board,
                                          admin: admin,
                                          activeSite: activeSite,
                                          isAr: isAr,
                                          isWide: isWide,
                                          isUltraCompact: isUltraCompact,
                                        ),
                                        const SizedBox(height: 20),
                                        if (_isProvideMode)
                                          _buildProviderHub(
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
                                          )
                                        else ...[
                                          _buildContextualDiscoverySection(
                                            context: context,
                                            rides: rides,
                                            activeSite: activeSite,
                                            isAr: isAr,
                                            isWide: isWide,
                                            isUltraCompact: isUltraCompact,
                                          ),
                                          const SizedBox(height: 16),
                                          _buildCompactRoutePreviewCard(
                                            context: context,
                                            corridorFrom: corridorFrom,
                                            previewHub: previewHub,
                                            isAr: isAr,
                                            isUltraCompact: isUltraCompact,
                                          ),
                                        ],
                                      ],
                                    )
                                  : Column(
                                      key: ValueKey(
                                        'home_overview_${_isProvideMode ? "p" : "r"}',
                                      ),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (_isProvideMode)
                                          _buildProviderHub(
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
                                          )
                                        else ...[
                                          // 3A. Upcoming Trips ("رحلاتك القادمة")
                                          _buildMyNextTripSection(
                                            context: context,
                                            rides: rides,
                                            parcels: parcels,
                                            myRecentSupply: myRecentSupply,
                                            uid: uid,
                                            isAr: isAr,
                                            isDark: isDark,
                                            isUltraCompact: isUltraCompact,
                                          ),
                                          const SizedBox(height: 16),

                                          // 3B. Saudi Promo Banner Card ("مشوار أقرب لك")
                                          _buildSaudiPromoBannerCard(
                                            context: context,
                                            isAr: isAr,
                                            isUltraCompact: isUltraCompact,
                                          ),
                                          const SizedBox(height: 20),

                                          // 3C. Below-the-fold Platform Trust Overview
                                          _buildPlatformOverviewCard(
                                            isAr: isAr,
                                            isWide: isWide,
                                            isUltraCompact: isUltraCompact,
                                          ),
                                          const SizedBox(height: 14),

                                          // 3D. Below-the-fold "مشوارك فرصة" Card
                                          _buildOpportunityBanner(
                                            isAr: isAr,
                                            isUltraCompact: isUltraCompact,
                                          ),

                                          // 3E. Compact Dismissible Onboarding Strip (only if signed in & incomplete)
                                          if (showOnboardingChecklist) ...[
                                            const SizedBox(height: 14),
                                            _buildCompactOnboardingStrip(
                                              context: context,
                                              hasPhone: hasPhone,
                                              hasGovernorate: hasGovernorate,
                                              hasEmergencyContact:
                                                  hasEmergencyContact,
                                              hasIdSubmitted: hasIdSubmitted,
                                              completedSteps:
                                                  completedSetupSteps,
                                              isAr: isAr,
                                              isUltraCompact: isUltraCompact,
                                            ),
                                          ],
                                        ],
                                      ],
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ===========================================================================
  // 1. FULL-BLEED RIYADH TWILIGHT HERO + FLOATING OVERLAPPING MODE SWITCHER
  // ===========================================================================

  Widget _buildObsidianNavyHero({
    required BuildContext context,
    required int unreadCount,
    required int liveActiveTotal,
    required bool isAr,
    required bool isDark,
    required bool isWide,
    required bool isUltraCompact,
    required double hPad,
    required double maxContentWidth,
  }) {
    final btnSize = isUltraCompact ? 38.0 : 42.0;
    final heroHeight = isWide ? 332.0 : (isUltraCompact ? 290.0 : 304.0);
    const switcherOverlap = 28.0;
    final canvasBg = _canvasBg(isDark);

    return SizedBox(
      width: double.infinity,
      height: heroHeight + switcherOverlap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Canvas background behind the overlapping mode switcher
          Positioned.fill(
            child: ColoredBox(color: canvasBg),
          ),

          // Full-bleed Riyadh twilight hero
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: heroHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/saudi_skyline_hero.jpg',
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  errorBuilder: (_, __, ___) => Image.asset(
                    'assets/images/doha_skyline_hero.jpg',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [_heroTopBg, _heroBottomBg],
                        ),
                      ),
                    ),
                  ),
                ),

                // Atmospheric deep navy gradient overlay so white typography pops cleanly
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.30, 0.62, 1.0],
                        colors: [
                          const Color(0xFF061529).withValues(alpha: 0.72),
                          const Color(0xFF081B33).withValues(alpha: 0.24),
                          const Color(0xFF071A33).withValues(alpha: 0.68),
                          const Color(0xFF061529).withValues(alpha: 0.90),
                        ],
                      ),
                    ),
                  ),
                ),

                // Subtle translucent white/gold route-arc curve + glowing golden map pin
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _HeroRouteArcPainter(isRtl: isAr),
                    ),
                  ),
                ),

                // Sweeping curved bottom arch with warm Saudi gold wave accent
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: -1,
                  height: 54,
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _HeroBottomArchPainter(
                        canvasColor: canvasBg,
                        goldColor: _saudiGold,
                        isRtl: isAr,
                      ),
                    ),
                  ),
                ),

                // Foreground content inside Hero
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      hPad,
                      isUltraCompact ? 6 : 10,
                      hPad,
                      isUltraCompact ? 42 : 48,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxContentWidth),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Top Bar: Official BrandLogo (start) + Frosted Bell (end)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: BrandLogo(
                                    fontSize: isUltraCompact ? 19 : 22,
                                    isLight: true,
                                    showEnglish: true,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _buildDarkGlassActionBtn(
                                  key: const ValueKey(
                                    'home_notifications_bell_btn',
                                  ),
                                  tooltip: isAr ? 'الإشعارات' : 'Notifications',
                                  size: btnSize,
                                  icon: unreadCount > 0
                                      ? Icons.notifications_active_outlined
                                      : Icons.notifications_none_rounded,
                                  badgeCount: unreadCount,
                                  badgeColor: const Color(0xFFEF4444),
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const NotificationsCenterScreen(),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),

                            // Hero Copy: Headline + Subtitle + Short Golden Accent Underline
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  isAr
                                      ? 'وين مشوارك اليوم؟'
                                      : "Where's your MASHWAR today?",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.largeTitle(
                                    color: Colors.white,
                                  ).copyWith(
                                    fontSize:
                                        isUltraCompact ? 22 : (isWide ? 32 : 26),
                                    fontWeight: FontWeight.w900,
                                    height: 1.18,
                                    shadows: const [
                                      Shadow(
                                        color: Color(0x88000000),
                                        blurRadius: 12,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  isAr
                                      ? 'اطلب خدمة أو استكشف من خياراتك'
                                      : 'Request a service or explore your options',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySecondary(
                                    color: Colors.white.withValues(alpha: 0.90),
                                  ).copyWith(
                                    fontSize: isUltraCompact ? 12.5 : 14,
                                    fontWeight: FontWeight.w500,
                                    shadows: const [
                                      Shadow(
                                        color: Color(0x66000000),
                                        blurRadius: 8,
                                        offset: Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 9),
                                Container(
                                  width: 56,
                                  height: 3.5,
                                  decoration: BoxDecoration(
                                    color: _saudiGold,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Floating Overlapping Mode Switcher Pill straddling the curved arch
          Positioned(
            left: hPad,
            right: hPad,
            bottom: 0,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxContentWidth),
                child: _buildBelowHeroModeSwitcher(
                  isAr: isAr,
                  isDark: isDark,
                  isUltraCompact: isUltraCompact,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDarkGlassActionBtn({
    required Key key,
    required String tooltip,
    required double size,
    required IconData icon,
    required int badgeCount,
    required Color badgeColor,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: key,
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: const Color(0xFF0A1A2E).withValues(alpha: 0.62),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                    width: 1,
                  ),
                ),
                child: Icon(icon, color: Colors.white, size: size * 0.50),
              ),
              if (badgeCount > 0)
                PositionedDirectional(
                  top: 1,
                  end: 1,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: badgeColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF0A1A2E),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBelowHeroModeSwitcher({
    required bool isAr,
    required bool isDark,
    required bool isUltraCompact,
  }) {
    return Container(
      key: const ValueKey('home_marketplace_mode_switch'),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: _surfaceBg(isDark),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _subtleBorder(isDark)),
        boxShadow: [
          BoxShadow(
            color: _royalNavy.withValues(alpha: isDark ? 0.35 : 0.09),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildHeroModePill(
              key: const ValueKey('home_mode_request'),
              label: isAr ? 'أطلب خدمة' : 'Request Service',
              icon: Icons.near_me_rounded,
              wrapIconInCircleWhenSelected: true,
              selected: !_isProvideMode,
              isDark: isDark,
              isUltraCompact: isUltraCompact,
              onTap: () {
                if (_isProvideMode) {
                  setState(() => _isProvideMode = false);
                }
              },
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _buildHeroModePill(
              key: const ValueKey('home_mode_provide'),
              label: isAr ? 'أقدم خدمة' : 'Offer Service',
              icon: Icons.directions_car_filled_rounded,
              wrapIconInCircleWhenSelected: false,
              selected: _isProvideMode,
              isDark: isDark,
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
    );
  }

  Widget _buildHeroModePill({
    required Key key,
    required String label,
    required IconData icon,
    required bool wrapIconInCircleWhenSelected,
    required bool selected,
    required bool isDark,
    required bool isUltraCompact,
    required VoidCallback onTap,
  }) {
    final activeBg = isDark ? const Color(0xFF17365E) : _royalNavy;
    final inactiveInk = _primaryInk(isDark);

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 46,
          padding: EdgeInsets.symmetric(horizontal: isUltraCompact ? 8 : 14),
          decoration: BoxDecoration(
            color: selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: _royalNavy.withValues(alpha: 0.22),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (selected && wrapIconInCircleWhenSelected)
                Container(
                  width: isUltraCompact ? 20 : 22,
                  height: isUltraCompact ? 20 : 22,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: isUltraCompact ? 12 : 13.5,
                    color: _royalNavy,
                  ),
                )
              else
                Icon(
                  icon,
                  size: isUltraCompact ? 16 : 18,
                  color: selected ? Colors.white : inactiveInk,
                ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(
                    color: selected ? Colors.white : inactiveInk,
                  ).copyWith(
                    fontSize: isUltraCompact ? 12.5 : 14,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 2. CLEAN LIGHT ACTION SHEET (ABOVE THE FOLD)
  // ===========================================================================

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
        ? AppColors.danger.withValues(alpha: 0.4)
        : (isWarning ? AppColors.gold.withValues(alpha: 0.4) : _cardBorder);
    final accentColor = isUrgent
        ? AppColors.danger
        : (isWarning ? AppColors.goldDark : _inkDark);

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
            isUrgent ? Icons.warning_amber_rounded : Icons.campaign_rounded,
            size: 18,
            color: accentColor,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTypography.body(
                color: isUrgent ? AppColors.danger : _inkDark,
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

  Widget _buildLightBodyServiceHeader({
    required BuildContext context,
    required RidesProvider rides,
    required BoardProvider board,
    required bool isAr,
    required bool isDark,
  }) {
    final sectionTitle = _isProvideMode
        ? (isAr ? 'استفد من رحلتك' : 'Monetize your trip')
        : (isAr ? 'اختر خدمتك' : 'Choose your service');
    final hasChosenLocation =
        _userSelectedLocation != null && _userSelectedLocation!.trim().isNotEmpty;
    final displayedCity = hasChosenLocation
        ? context.trCity(_userSelectedLocation!)
        : (isAr ? 'الرياض' : 'Riyadh');

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Row(
            children: [
              Container(
                width: 4,
                height: 20,
                decoration: BoxDecoration(
                  color: _saudiGold,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  sectionTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.title(color: _primaryInk(isDark)).copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: isDark
              ? _emeraldPin.withValues(alpha: 0.18)
              : _emeraldMintBg,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            key: const ValueKey('home_saved_worksite_chip'),
            borderRadius: BorderRadius.circular(999),
            onTap: () async {
              final picked = await Navigator.of(context).push<String>(
                MaterialPageRoute(
                  fullscreenDialog: true,
                  builder: (_) => CitySearchModal(
                    title: isAr ? 'اختر موقعك الحالي' : 'Select Your Location',
                    initialValue: _userSelectedLocation ?? 'الرياض',
                  ),
                ),
              );
              if (picked != null && picked.trim().isNotEmpty && mounted) {
                final clean = KsaCityNormalizer.normalizeCity(picked.trim());
                setState(() => _userSelectedLocation = clean);
                _persistSavedUserLocation(clean);
                rides.setRoute(from: clean);
                board.setRouteFilter(from: clean);
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    size: 14.5,
                    color: _emeraldPin,
                  ),
                  const SizedBox(width: 4),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 118),
                    child: Text(
                      displayedCity,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label(
                        color: isDark ? const Color(0xFF5EEAD4) : _tealDeepText,
                      ).copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    _directionalChevron(isAr),
                    size: 15,
                    color: isDark ? const Color(0xFF5EEAD4) : _emeraldPin,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildThreeServiceSelectorRow({
    required BuildContext context,
    required AdminProvider? admin,
    required bool isAr,
    required bool isDark,
    required bool isWide,
    required bool isUltraCompact,
  }) {
    final tripsEnabled = _isServicePillarEnabled(
      admin,
      const ['shared_seats', 'svc_shared_seats'],
    );
    final parcelsEnabled = _isServicePillarEnabled(
      admin,
      const ['doc_parcel', 'svc_doc_parcel'],
    );
    final supplyEnabled = _isServicePillarEnabled(
      admin,
      const [
        'site_supply',
        'store_errand',
        'svc_site_supply',
        'svc_store_errand',
      ],
    );

    final modes = <({
      int index,
      Key key,
      IconData icon,
      IconData selectedIcon,
      Color iconColor,
      Color blobColor,
      String title,
      String subtitle,
      bool enabled,
    })>[
      (
        index: 0,
        key: const ValueKey('home_hero_mode_trips'),
        icon: Icons.directions_car_outlined,
        selectedIcon: Icons.directions_car_rounded,
        iconColor: isDark ? const Color(0xFF93C5FD) : _royalNavy,
        blobColor: isDark ? const Color(0xFF1B2F4A) : const Color(0xFFEAF1FB),
        title: _isProvideMode
            ? (isAr ? 'رحلة مشتركة' : 'Publish Ride')
            : (isAr ? 'رحلة مشتركة' : 'Shared Ride'),
        subtitle: _isProvideMode
            ? (isAr ? 'اعرض مقاعدك' : 'Offer seats')
            : (isAr ? 'احجز مقعداً' : 'Book a seat'),
        enabled: tripsEnabled,
      ),
      (
        index: 1,
        key: const ValueKey('home_hero_mode_parcels'),
        icon: Icons.inventory_2_outlined,
        selectedIcon: Icons.inventory_2_rounded,
        iconColor: isDark ? _saudiGold : _amberIcon,
        blobColor: isDark ? const Color(0xFF3A2B14) : const Color(0xFFFEF5E7),
        title: _isProvideMode
            ? (isAr ? 'توصيل طرود' : 'Carry Parcels')
            : (isAr ? 'إرسال طرود' : 'Send Parcels'),
        subtitle: _isProvideMode
            ? (isAr ? 'وصّل على طريقك' : 'Earn on route')
            : (isAr ? 'مع مشوار موثوق' : 'Trusted courier'),
        enabled: parcelsEnabled,
      ),
      (
        index: 2,
        key: const ValueKey('home_hero_mode_supply'),
        icon: Icons.local_shipping_outlined,
        selectedIcon: Icons.local_shipping_rounded,
        iconColor: isDark ? const Color(0xFF5EEAD4) : _emeraldPin,
        blobColor: isDark ? const Color(0xFF103531) : const Color(0xFFE6F7F4),
        title: _isProvideMode
            ? (isAr ? 'عروض التوريد' : 'Supply Offers')
            : (isAr ? 'طلبات وتوريد' : 'Supply & Orders'),
        subtitle: _isProvideMode
            ? (isAr ? 'نفّذ طلبات' : 'Fulfill orders')
            : (isAr ? 'شراء وتوصيل' : 'Buy & deliver'),
        enabled: supplyEnabled,
      ),
    ];

    return IntrinsicHeight(
      child: Row(
        key: const ValueKey('home_hero_three_icons_row'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < modes.length; i++) ...[
            Expanded(
              child: _buildServiceSelectorTile(
                mode: modes[i],
                selected: _selectedHeroMode == modes[i].index,
                isAr: isAr,
                isDark: isDark,
                isWide: isWide,
                isUltraCompact: isUltraCompact,
                onTap: () {
                  if (!modes[i].enabled) {
                    _showServicePausedNotice(context, isAr);
                    return;
                  }
                  setState(() {
                    _selectedHeroMode =
                        _selectedHeroMode == modes[i].index ? null : modes[i].index;
                  });
                },
              ),
            ),
            if (i < modes.length - 1) SizedBox(width: isUltraCompact ? 7 : 10),
          ],
        ],
      ),
    );
  }

  Widget _buildServiceSelectorTile({
    required ({
      int index,
      Key key,
      IconData icon,
      IconData selectedIcon,
      Color iconColor,
      Color blobColor,
      String title,
      String subtitle,
      bool enabled,
    }) mode,
    required bool selected,
    required bool isAr,
    required bool isDark,
    required bool isWide,
    required bool isUltraCompact,
    required VoidCallback onTap,
  }) {
    final showSelected = selected && mode.enabled;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: mode.key,
        onTap: onTap,
        child: Opacity(
          opacity: mode.enabled ? 1.0 : 0.65,
          child: AnimatedScale(
            scale: showSelected ? 1.02 : 1.0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(
                horizontal: isUltraCompact ? 6 : 9,
                vertical: isUltraCompact ? 11 : 14,
              ),
              decoration: BoxDecoration(
                color: _surfaceBg(isDark),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: showSelected
                      ? (isDark ? _saudiGold : _royalNavy)
                      : _subtleBorder(isDark),
                  width: showSelected ? 1.8 : 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _royalNavy.withValues(
                      alpha: showSelected
                          ? (isDark ? 0.38 : 0.12)
                          : (isDark ? 0.25 : 0.05),
                    ),
                    blurRadius: showSelected ? 16 : 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: isUltraCompact ? 46 : (isWide ? 58 : 54),
                    height: isUltraCompact ? 42 : (isWide ? 50 : 48),
                    decoration: BoxDecoration(
                      color: mode.blobColor,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      showSelected ? mode.selectedIcon : mode.icon,
                      size: isUltraCompact ? 22 : (isWide ? 26 : 24),
                      color: mode.enabled
                          ? mode.iconColor
                          : _secondaryInk(isDark),
                    ),
                  ),
                  SizedBox(height: isUltraCompact ? 8 : 10),
                  Text(
                    mode.title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(color: _primaryInk(isDark))
                        .copyWith(
                      fontSize: isUltraCompact ? 11.5 : (isWide ? 14 : 13),
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  if (!mode.enabled)
                    Text(
                      isAr ? 'متوقف مؤقتاً' : 'Paused',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label(color: AppColors.warning)
                          .copyWith(fontSize: 9.5, fontWeight: FontWeight.w700),
                    )
                  else
                    Text(
                      mode.subtitle,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label(
                        color: _secondaryInk(isDark),
                      ).copyWith(
                        fontSize: isUltraCompact ? 10 : 11,
                        fontWeight: FontWeight.w500,
                        height: 1.2,
                      ),
                    ),
                  SizedBox(height: isUltraCompact ? 8 : 10),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: showSelected
                          ? (isDark ? _saudiGold : _royalNavy)
                          : _subtleChipBg(isDark),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _directionalChevron(isAr),
                      size: 16,
                      color: showSelected
                          ? (isDark ? _royalNavy : Colors.white)
                          : _primaryInk(isDark),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUnifiedRouteCtaCard({
    required BuildContext context,
    required RidesProvider rides,
    required BoardProvider board,
    required AdminProvider? admin,
    required SavedWorksite? activeSite,
    required bool isAr,
    required bool isWide,
    required bool isUltraCompact,
  }) {
    final hasFrom = rides.fromCity.trim().isNotEmpty;
    final hasTo = rides.toCity.trim().isNotEmpty;
    final fromDisplay = hasFrom
        ? context.trCity(rides.fromCity)
        : (isAr ? 'الرياض' : 'Riyadh');
    final toDisplay =
        hasTo ? context.trCity(rides.toCity) : (isAr ? 'جدة' : 'Jeddah');

    final effectiveMode = _selectedHeroMode ?? 0;
    final String ctaLabel;
    if (_isProvideMode) {
      if (effectiveMode == 0) {
        ctaLabel = isAr ? 'انشر رحلتك' : 'Publish Your Trip';
      } else if (effectiveMode == 1) {
        ctaLabel = isAr ? 'تصفح الطرود المتاحة' : 'Browse Open Parcels';
      } else {
        ctaLabel = isAr ? 'تصفح طلبات التوريد' : 'Browse Supply Requests';
      }
    } else {
      if (effectiveMode == 0) {
        ctaLabel = isAr ? 'ابحث عن رحلة' : 'Find a Trip';
      } else if (effectiveMode == 1) {
        ctaLabel = isAr ? 'أرسل طردك الآن' : 'Send Your Parcel';
      } else {
        ctaLabel = isAr ? 'إنشاء طلب توريد' : 'Create Supply Request';
      }
    }

    final amberCtaButton = Container(
      height: 50,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_amberTop, _amberPrimary],
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: _amberPrimary.withValues(alpha: 0.24),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: const ValueKey('home_hero_action_btn'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => _triggerHeroAction(
            context: context,
            rides: rides,
            board: board,
            admin: admin,
            activeSite: activeSite,
            isAr: isAr,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                ctaLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.button(color: _inkDark).copyWith(
                  fontSize: isUltraCompact ? 14.5 : 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Container(
      padding: EdgeInsets.all(isUltraCompact ? 12 : (isWide ? 18 : 15)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder),
        boxShadow: _softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: _buildUnifiedRouteRow(
                    key: const ValueKey('home_hero_from_field'),
                    label: isAr ? 'من' : 'From',
                    value: fromDisplay,
                    pinIcon: Icons.radio_button_checked_rounded,
                    pinColor: _tealAccent,
                    mapBgColor: _tealSoftBg,
                    mapPinKey: const ValueKey('home_hero_from_map_btn'),
                    mapPinTooltip: isAr ? 'اختر على الخريطة' : 'Pick on Map',
                    onTap: () => _pickHeroCity(
                      context: context,
                      rides: rides,
                      board: board,
                      isFrom: true,
                      isAr: isAr,
                    ),
                    onPickOnMap: () => _pickHeroOnMap(
                      context: context,
                      rides: rides,
                      board: board,
                      isFrom: true,
                      isAr: isAr,
                    ),
                    outlined: true,
                  ),
                ),
                const SizedBox(width: 10),
                _buildSwapButton(rides, board),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildUnifiedRouteRow(
                    key: const ValueKey('home_hero_to_field'),
                    label: isAr ? 'إلى' : 'To',
                    value: toDisplay,
                    pinIcon: Icons.location_on_rounded,
                    pinColor: _amberIcon,
                    mapBgColor: AppTheme.gulfAmberSurface,
                    mapPinKey: const ValueKey('home_hero_to_map_btn'),
                    mapPinTooltip: isAr ? 'اختر على الخريطة' : 'Pick on Map',
                    onTap: () => _pickHeroCity(
                      context: context,
                      rides: rides,
                      board: board,
                      isFrom: false,
                      isAr: isAr,
                    ),
                    onPickOnMap: () => _pickHeroOnMap(
                      context: context,
                      rides: rides,
                      board: board,
                      isFrom: false,
                      isAr: isAr,
                    ),
                    outlined: true,
                  ),
                ),
                if (rides.hasCorridorQuery) ...[
                  const SizedBox(width: 6),
                  IconButton(
                    key: const ValueKey('home_hero_clear_route_btn'),
                    tooltip: isAr ? 'مسح المسار' : 'Clear route',
                    icon: const Icon(
                      Icons.close_rounded,
                      color: _mutedSlate,
                      size: 20,
                    ),
                    onPressed: () {
                      rides.clearRoute();
                      board.clearRouteFilter();
                    },
                  ),
                ],
                const SizedBox(width: 12),
                SizedBox(width: 216, child: amberCtaButton),
              ],
            )
          else ...[
            _buildUnifiedRouteRow(
              key: const ValueKey('home_hero_from_field'),
              label: isAr ? 'من' : 'From',
              value: fromDisplay,
              pinIcon: Icons.radio_button_checked_rounded,
              pinColor: _tealAccent,
              mapBgColor: _tealSoftBg,
              mapPinKey: const ValueKey('home_hero_from_map_btn'),
              mapPinTooltip: isAr ? 'اختر على الخريطة' : 'Pick on Map',
              onTap: () => _pickHeroCity(
                context: context,
                rides: rides,
                board: board,
                isFrom: true,
                isAr: isAr,
              ),
              onPickOnMap: () => _pickHeroOnMap(
                context: context,
                rides: rides,
                board: board,
                isFrom: true,
                isAr: isAr,
              ),
            ),
            SizedBox(
              height: 34,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: _cardBorder,
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(end: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (rides.hasCorridorQuery) ...[
                            Material(
                              color: _subtleSurface,
                              shape: const CircleBorder(
                                side: BorderSide(color: _cardBorder),
                              ),
                              child: InkWell(
                                key: const ValueKey(
                                  'home_hero_clear_route_btn',
                                ),
                                customBorder: const CircleBorder(),
                                onTap: () {
                                  rides.clearRoute();
                                  board.clearRouteFilter();
                                },
                                child: const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 15,
                                    color: _mutedSlate,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          _buildSwapButton(rides, board),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _buildUnifiedRouteRow(
              key: const ValueKey('home_hero_to_field'),
              label: isAr ? 'إلى' : 'To',
              value: toDisplay,
              pinIcon: Icons.location_on_rounded,
              pinColor: _amberIcon,
              mapBgColor: AppTheme.gulfAmberSurface,
              mapPinKey: const ValueKey('home_hero_to_map_btn'),
              mapPinTooltip: isAr ? 'اختر على الخريطة' : 'Pick on Map',
              onTap: () => _pickHeroCity(
                context: context,
                rides: rides,
                board: board,
                isFrom: false,
                isAr: isAr,
              ),
              onPickOnMap: () => _pickHeroOnMap(
                context: context,
                rides: rides,
                board: board,
                isFrom: false,
                isAr: isAr,
              ),
            ),
            const SizedBox(height: 10),
            _buildQuickSaudiCorridorsStrip(
              rides: rides,
              board: board,
              isAr: isAr,
            ),
            const SizedBox(height: 12),
            amberCtaButton,
          ],
          if (isWide) ...[
            const SizedBox(height: 10),
            _buildQuickSaudiCorridorsStrip(
              rides: rides,
              board: board,
              isAr: isAr,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUnifiedRouteRow({
    required Key key,
    required String label,
    required String value,
    required IconData pinIcon,
    required Color pinColor,
    required Color mapBgColor,
    required Key mapPinKey,
    required String mapPinTooltip,
    required VoidCallback onTap,
    required VoidCallback onPickOnMap,
    bool outlined = false,
  }) {
    return Material(
      color: outlined ? _subtleSurface : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: outlined ? 12 : 4,
            vertical: outlined ? 8 : 5,
          ),
          decoration: outlined
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _cardBorder),
                )
              : null,
          child: Row(
            children: [
              Icon(pinIcon, color: pinColor, size: 19),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label(color: _mutedSlate).copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.title(color: _inkDark).copyWith(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        height: 1.22,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: mapPinTooltip,
                child: Material(
                  color: mapBgColor,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    key: mapPinKey,
                    borderRadius: BorderRadius.circular(10),
                    onTap: onPickOnMap,
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      child: Icon(
                        Icons.pin_drop_outlined,
                        size: 16.5,
                        color: pinColor,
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
  }

  Widget _buildSwapButton(RidesProvider rides, BoardProvider board) {
    return Material(
      color: _subtleSurface,
      shape: const CircleBorder(
        side: BorderSide(color: _cardBorder, width: 1.0),
      ),
      child: InkWell(
        key: const ValueKey('home_route_swap_btn'),
        customBorder: const CircleBorder(),
        onTap: () {
          setState(() => _swapTurns += 0.5);
          rides.swapLocations();
          board.setRouteFilter(from: rides.fromCity, to: rides.toCity);
        },
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: AnimatedRotation(
            turns: _swapTurns,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: const Icon(
              Icons.swap_vert_rounded,
              size: 18,
              color: _tealAccent,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickSaudiCorridorsStrip({
    required RidesProvider rides,
    required BoardProvider board,
    required bool isAr,
  }) {
    const presets = <(String, String, String, String)>[
      ('الرياض', 'الدمام', 'Riyadh', 'Dammam'),
      ('جدة', 'مكة المكرمة', 'Jeddah', 'Makkah'),
      ('الرياض', 'الدرعية', 'Riyadh', 'Diriyah'),
      ('الدمام', 'الخبر', 'Dammam', 'Khobar'),
      ('الرياض', 'مطار الملك خالد', 'Riyadh', 'King Khalid Airport'),
    ];
    final currentFrom = rides.fromCity.trim();
    final currentTo = rides.toCity.trim();

    return SizedBox(
      height: 30,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: presets.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, idx) {
          final p = presets[idx];
          final isSelected = currentFrom == p.$1 && currentTo == p.$2;
          final label = isAr ? '${p.$1} ← ${p.$2}' : '${p.$3} → ${p.$4}';
          return Material(
            color: isSelected ? _tealSoftBg : _subtleSurface,
            borderRadius: BorderRadius.circular(15),
            child: InkWell(
              key: ValueKey('home_quick_corridor_$idx'),
              borderRadius: BorderRadius.circular(15),
              onTap: () {
                rides.searchCorridor(from: p.$1, to: p.$2);
                board.setRouteFilter(from: p.$1, to: p.$2);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: isSelected ? _tealAccent : _cardBorder,
                  ),
                ),
                child: Text(
                  label,
                  style: AppTypography.label(
                    color: isSelected ? _tealDeepText : _mutedSlate,
                  ).copyWith(
                    fontSize: 11.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ===========================================================================
  // 3A. REQUEST MODE — MY NEXT TRIP ("رحلتي القادمة")
  // ===========================================================================

  Widget _buildMyNextTripSection({
    required BuildContext context,
    required RidesProvider rides,
    required ParcelsProvider parcels,
    required List<WorkRequest> myRecentSupply,
    required String? uid,
    required bool isAr,
    required bool isDark,
    required bool isUltraCompact,
  }) {
    final now = DateTime.now();

    // 1. User's own active published ride
    final activePublished = rides.myPublishedRides
        .where((r) => (r.isActive || r.isInTransit) && !r.isExpiredAt(now))
        .toList();

    // 2. User's active passenger booking
    BookingModel? activeBooking;
    RideModel? activeBookingRide;
    for (final b in rides.passengerBookings) {
      if (b.status == BookingStatus.active ||
          b.status == BookingStatus.confirmed ||
          b.status == BookingStatus.pending) {
        final parent = rides.rideById(b.rideId);
        if (parent != null &&
            parent.status != 'completed' &&
            parent.status != 'cancelled') {
          activeBooking = b;
          activeBookingRide = parent;
          break;
        }
      }
    }

    // 3. User's active parcel
    ParcelModel? activeParcel;
    if (uid != null && uid.isNotEmpty) {
      for (final p in parcels.parcels) {
        final isMine = p.senderId == uid || p.driverId == uid;
        if (!isMine) continue;
        if (p.isCancelled ||
            p.declinedByCarrier ||
            p.status == ParcelStatusStep.delivered ||
            p.isExpiredAt(now)) {
          continue;
        }
        activeParcel = p;
        break;
      }
    }

    // 4. User's active supply request
    WorkRequest? activeSupplyReq;
    for (final r in myRecentSupply) {
      if (!WorkRequestStatusMachine.isTerminal(r.status) &&
          !r.isExpiredAt(now)) {
        activeSupplyReq = r;
        break;
      }
    }

    IconData cardIcon = Icons.schedule_rounded;
    String? statusCaption;
    late final String routeTitle;
    String? subtitleText;
    late final VoidCallback onCardTap;
    bool isEmptyPrompt = false;

    if (activePublished.isNotEmpty) {
      final ride = activePublished.first;
      cardIcon = Icons.directions_car_outlined;
      statusCaption = ride.isInTransit
          ? (isAr ? 'قيد التنفيذ' : 'In Progress')
          : (isAr ? 'رحلتك المنشورة' : 'Published Trip');
      routeTitle =
          _formatRouteLabel(context, ride.fromCity, ride.toCity, isAr);
      final pendingCount = rides.allPendingDriverBookings
          .where((b) => b.rideId == ride.id)
          .length;
      subtitleText = pendingCount > 0
          ? (isAr
              ? '$pendingCount طلب حجز بانتظار تأكيدك'
              : '$pendingCount booking request(s) awaiting review')
          : (isAr
              ? '${ride.departureDate} · ${ride.departureTime} · ${ride.remainingSeats} مقاعد شاغرة'
              : '${ride.departureDate} · ${ride.departureTime} · ${ride.remainingSeats} seats left');
      onCardTap = () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ride.isInTransit
                ? ActiveTripScreen(
                    ride: ride,
                    initialPhase: TripTrackingPhase.inTransit,
                  )
                : DriverRequestsScreen(ride: ride),
          ),
        );
      };
    } else if (activeBooking != null && activeBookingRide != null) {
      final booking = activeBooking;
      final ride = activeBookingRide;
      cardIcon = Icons.airline_seat_recline_normal_rounded;
      statusCaption = booking.status == BookingStatus.active
          ? (isAr ? 'قيد التنفيذ' : 'In Progress')
          : (booking.status == BookingStatus.confirmed
              ? (isAr ? 'حجز مؤكد' : 'Confirmed')
              : (isAr ? 'بانتظار التأكيد' : 'Pending Approval'));
      routeTitle =
          _formatRouteLabel(context, ride.fromCity, ride.toCity, isAr);
      subtitleText = isAr
          ? '${booking.seats} مقعد · ${ride.departureDate} · ${ride.departureTime}'
          : '${booking.seats} seat(s) · ${ride.departureDate} · ${ride.departureTime}';
      onCardTap = () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ActiveTripScreen(
              ride: ride,
              initialPhase: booking.status == BookingStatus.active
                  ? TripTrackingPhase.inTransit
                  : TripTrackingPhase.preTrip,
            ),
          ),
        );
      };
    } else if (activeParcel != null) {
      final parcel = activeParcel;
      final ep = _resolveParcelCorridorEndpoints(parcel);
      cardIcon = Icons.inventory_2_outlined;
      statusCaption = isAr ? 'طرد نشط' : 'Active Parcel';
      routeTitle = _formatRouteLabel(context, ep.from, ep.to, isAr);
      subtitleText = parcel.description.trim().isNotEmpty
          ? parcel.description.trim()
          : (isAr ? 'تابع حالة استلام وتسليم الطرد' : 'Track parcel delivery');
      onCardTap = () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ParcelTrackingScreen(parcel: parcel),
          ),
        );
      };
    } else if (activeSupplyReq != null) {
      final req = activeSupplyReq;
      cardIcon = Icons.shopping_bag_outlined;
      statusCaption = req.status.label(isArabic: isAr);
      routeTitle = KsaCityNormalizer.normalizeRoute(req.title);
      subtitleText = _formatRouteLabel(
        context,
        req.pickupLocation,
        req.dropoffWorksite,
        isAr,
      );
      onCardTap = () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => WorkRequestDetailsScreen(requestId: req.id),
          ),
        );
      };
    } else {
      isEmptyPrompt = true;
      cardIcon = Icons.event_available_outlined;
      routeTitle = isAr
          ? 'لا توجد رحلة أو طلب نشط حالياً'
          : 'No active trip or order right now';
      subtitleText = isAr
          ? 'اكتشف الخدمات وابدأ رحلتك الآن'
          : 'Explore services and start your trip now';
      onCardTap = () => _openExploreDestination(context);
    }

    final iconCircleBg = isEmptyPrompt
        ? (isDark ? _chipSlateDark : const Color(0xFFEEF2F7))
        : (isDark ? _emeraldPin.withValues(alpha: 0.2) : _emeraldMintBg);
    final iconColor = isEmptyPrompt
        ? _primaryInk(isDark)
        : (isDark ? const Color(0xFF5EEAD4) : _emeraldPin);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 20,
              decoration: BoxDecoration(
                color: _saudiGold,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isAr ? 'رحلاتك القادمة' : 'Your Upcoming Trips',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.title(color: _primaryInk(isDark)).copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Material(
          color: _surfaceBg(isDark),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            key: const ValueKey('home_next_trip_card'),
            borderRadius: BorderRadius.circular(20),
            onTap: onCardTap,
            child: Container(
              padding: EdgeInsets.all(isUltraCompact ? 13 : 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _subtleBorder(isDark)),
                boxShadow: [
                  BoxShadow(
                    color: _royalNavy.withValues(alpha: isDark ? 0.28 : 0.05),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: iconCircleBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      cardIcon,
                      color: iconColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!isEmptyPrompt && statusCaption != null) ...[
                          Text(
                            statusCaption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.label(
                              color: isDark
                                  ? const Color(0xFF5EEAD4)
                                  : _emeraldPin,
                            ).copyWith(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        Text(
                          routeTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.title(color: _primaryInk(isDark))
                              .copyWith(
                            fontSize: isUltraCompact ? 13.5 : 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitleText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall(
                            color: _secondaryInk(isDark),
                          ).copyWith(
                            fontSize: isUltraCompact ? 11.5 : 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: isDark ? _chipSlateDark : const Color(0xFFEEF2F7),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _directionalChevron(isAr),
                      color: _primaryInk(isDark),
                      size: 18,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 3B. REQUEST MODE — SMART CONTEXTUAL INSTANT DISCOVERY
  // ===========================================================================

  Widget _buildContextualDiscoverySection({
    required BuildContext context,
    required RidesProvider rides,
    required SavedWorksite? activeSite,
    required bool isAr,
    required bool isWide,
    required bool isUltraCompact,
  }) {
    return Container(
      key: const ValueKey('home_contextual_discovery_section'),
      child: _selectedHeroMode == 1
          ? _buildParcelTravelersDiscovery(
              context: context,
              rides: rides,
              isAr: isAr,
              isUltraCompact: isUltraCompact,
            )
          : _selectedHeroMode == 2
              ? _buildSupplyQuickGridDiscovery(
                  context: context,
                  activeSite: activeSite,
                  isAr: isAr,
                  isUltraCompact: isUltraCompact,
                )
              : _buildSharedTripsDiscovery(
                  context: context,
                  rides: rides,
                  isAr: isAr,
                  isUltraCompact: isUltraCompact,
                ),
    );
  }

  Widget _buildSharedTripsDiscovery({
    required BuildContext context,
    required RidesProvider rides,
    required bool isAr,
    required bool isUltraCompact,
  }) {
    final topTrips = rides.filteredRides.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeaderRow(
          title: isAr ? 'رحلات متاحة الآن' : 'Available Trips Now',
          actionLabel: isAr ? 'عرض الكل' : 'View All',
          onActionTap: () => _openExploreDestination(context),
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: Curves.easeOutCubic,
          child: rides.isLoading && topTrips.isEmpty
              ? const MashwarListSkeleton(
                  key: ValueKey('home_trips_loading_skeleton'),
                  count: 2,
                  lines: 2,
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: NeverScrollableScrollPhysics(),
                )
              : topTrips.isEmpty
                  ? KeyedSubtree(
                      key: const ValueKey('home_trips_empty_state'),
                      child: _buildMinimalEmptyDiscoveryCard(
                        icon: Icons.directions_car_outlined,
                        title: isAr
                            ? 'لا توجد رحلات مطابقة على هذا المسار حالياً'
                            : 'No matching trips on this route right now',
                        subtitle: isAr
                            ? 'استكشف جميع المسارات المفتوحة أو اطلب مقعداً على طريقك'
                            : 'Explore all open corridors or post a seat request',
                        actionLabel: isAr ? 'استكشف المسارات' : 'Explore Routes',
                        onAction: () => _openExploreDestination(context),
                      ),
                    )
                  : Column(
                      key: const ValueKey('home_trips_list_content'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < topTrips.length; i++) ...[
                          _buildCleanRideDiscoveryCard(
                            context: context,
                            ride: topTrips[i],
                            isParcelMode: false,
                            isAr: isAr,
                            isUltraCompact: isUltraCompact,
                          ),
                          if (i < topTrips.length - 1)
                            const SizedBox(height: 10),
                        ],
                      ],
                    ),
        ),
      ],
    );
  }

  Widget _buildParcelTravelersDiscovery({
    required BuildContext context,
    required RidesProvider rides,
    required bool isAr,
    required bool isUltraCompact,
  }) {
    final parcelRides =
        rides.filteredRides.where((r) => r.acceptsParcels).take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeaderRow(
          title: isAr
              ? 'مسافرون يقبلون الطرود على طريقك'
              : 'Travelers Accepting Parcels',
          actionLabel: isAr ? 'عرض الكل' : 'View All',
          onActionTap: () => _openExploreDestination(context),
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: Curves.easeOutCubic,
          child: rides.isLoading && parcelRides.isEmpty
              ? const MashwarListSkeleton(
                  key: ValueKey('home_parcels_loading_skeleton'),
                  count: 2,
                  lines: 2,
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: NeverScrollableScrollPhysics(),
                )
              : parcelRides.isEmpty
                  ? KeyedSubtree(
                      key: const ValueKey('home_parcels_empty_state'),
                      child: _buildMinimalEmptyDiscoveryCard(
                        icon: Icons.inventory_2_outlined,
                        title: isAr
                            ? 'لا يوجد مسافرون يقبلون الطرود على هذا المسار حالياً'
                            : 'No travelers accepting parcels on this route yet',
                        subtitle: isAr
                            ? 'أنشئ طلب إرسال طرد ليستقبله المسافرون المتجهون لوجهتك'
                            : 'Create an open parcel request for travelers heading your way',
                        actionLabel:
                            isAr ? 'إرسال طلب طرد' : 'Post Parcel Request',
                        onAction: () {
                          final from = rides.fromCity.trim();
                          final to = rides.toCity.trim();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => SendParcelScreen(
                                initialFromCity: from.isNotEmpty ? from : null,
                                initialToCity: to.isNotEmpty ? to : null,
                              ),
                            ),
                          );
                        },
                      ),
                    )
                  : Column(
                      key: const ValueKey('home_parcels_list_content'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < parcelRides.length; i++) ...[
                          _buildCleanRideDiscoveryCard(
                            context: context,
                            ride: parcelRides[i],
                            isParcelMode: true,
                            isAr: isAr,
                            isUltraCompact: isUltraCompact,
                          ),
                          if (i < parcelRides.length - 1)
                            const SizedBox(height: 10),
                        ],
                      ],
                    ),
        ),
      ],
    );
  }

  Widget _buildCleanRideDiscoveryCard({
    required BuildContext context,
    required RideModel ride,
    required bool isParcelMode,
    required bool isAr,
    required bool isUltraCompact,
  }) {
    final routeText =
        _formatRouteLabel(context, ride.fromCity, ride.toCity, isAr);
    final priceValue = isParcelMode ? ride.parcelPrice : ride.pricePerSeat;
    final priceUnit = isParcelMode
        ? (isAr ? 'طرد' : 'parcel')
        : (isAr ? 'مقعد' : 'seat');
    final metaLine = isParcelMode
        ? '${ride.departureDate} · ${ride.departureTime}'
        : (isAr
            ? '${ride.departureDate} · ${ride.departureTime} · ${ride.remainingSeats} مقاعد متاحة'
            : '${ride.departureDate} · ${ride.departureTime} · ${ride.remainingSeats} seats left');

    void openTarget() {
      if (isParcelMode) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => SendParcelScreen(ride: ride)),
        );
      } else {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => RideDetailsScreen(ride: ride)),
        );
      }
    }

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: isParcelMode
            ? ValueKey('home_parcel_carrier_${ride.id}')
            : ValueKey('home_live_trip_${ride.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: openTarget,
        child: Container(
          padding: EdgeInsets.all(isUltraCompact ? 12 : 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _cardBorder),
            boxShadow: _softCardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Row 1: Crisp Route + Bold SAR Price
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          routeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.title(color: _inkDark).copyWith(
                            fontSize: isUltraCompact ? 14.5 : 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          metaLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              AppTypography.bodySmall(color: _mutedSlate).copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        isAr ? '$priceValue ر.س' : '$priceValue SAR',
                        style: AppTypography.title(color: _inkDark).copyWith(
                          fontSize: isUltraCompact ? 15 : 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '/ $priceUnit',
                        style: AppTypography.label(color: _mutedSlate).copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1, thickness: 1, color: _cardBorder),
              ),
              // Row 2: Driver Identity + Single Focused Action Button
              Row(
                children: [
                  MashwarUserAvatar(
                    avatarUrl: null,
                    fullName: ride.driverName,
                    size: 30,
                    borderWidth: 1,
                    borderColor: _cardBorder,
                    autoCommunityPortrait: true,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            ride.driverName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body(color: _inkDark).copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (ride.isVerified) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified_rounded,
                            size: 15,
                            color: _tealAccent,
                          ),
                        ],
                        if (ride.driverRating > 0) ...[
                          const SizedBox(width: 6),
                          Text(
                            '${ride.driverRating.toStringAsFixed(1)} ★',
                            style: AppTypography.label(color: _mutedSlate)
                                .copyWith(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: isParcelMode
                        ? ValueKey('home_trip_parcel_${ride.id}')
                        : ValueKey('home_book_trip_${ride.id}'),
                    style: FilledButton.styleFrom(
                      backgroundColor: _inkDark,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(0, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: EdgeInsets.symmetric(
                        horizontal: isUltraCompact ? 12 : 16,
                        vertical: 7,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: openTarget,
                    child: Text(
                      isParcelMode
                          ? (isAr ? 'أرسل معه' : 'Send With')
                          : (isAr ? 'احجز' : 'Book'),
                      style: AppTypography.label(color: Colors.white).copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSupplyQuickGridDiscovery({
    required BuildContext context,
    required SavedWorksite? activeSite,
    required bool isAr,
    required bool isUltraCompact,
  }) {
    final items = <({
      Key key,
      String categoryId,
      String title,
      String subtitle,
    })>[
      (
        key: const ValueKey('home_quick_category_electrical'),
        categoryId: 'electrical',
        title: isAr ? 'كهرباء وكابلات' : 'Electrical & Cables',
        subtitle: isAr ? 'قواطع وإنارة وكابلات' : 'Breakers, wire & lighting',
      ),
      (
        key: const ValueKey('home_quick_category_plumbing'),
        categoryId: 'plumbing',
        title: isAr ? 'سباكة وتكييف' : 'Plumbing & HVAC',
        subtitle: isAr ? 'مواسير ومحابس وقطع' : 'Pipes, valves & fittings',
      ),
      (
        key: const ValueKey('home_quick_category_tools_ppe'),
        categoryId: 'tools',
        title: isAr ? 'أدوات ومعدات' : 'Tools & Equipment',
        subtitle: isAr ? 'عدد ومستلزمات مواقع' : 'Hardware & site gear',
      ),
      (
        key: const ValueKey('home_quick_category_general'),
        categoryId: 'general_site_supply',
        title: isAr ? 'مشتريات وطلبات خاصة' : 'Custom Purchases',
        subtitle: isAr ? 'شراء من متجر وتوصيل' : 'Store pickup & delivery',
      ),
    ];

    Widget buildGridTile(
      ({
        Key key,
        String categoryId,
        String title,
        String subtitle,
      }) item,
    ) {
      return Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: item.key,
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => CreateWorkRequestScreen(
                  initialSavedWorksite: activeSite,
                  initialSupplyCategory: item.categoryId,
                ),
              ),
            );
          },
          child: Container(
            padding: EdgeInsets.all(isUltraCompact ? 11 : 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _cardBorder),
              boxShadow: _softCardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    MashwarCategoryIcon(
                      category: item.categoryId,
                      size: isUltraCompact ? 30 : 34,
                      showSurface: true,
                    ),
                    Icon(
                      _directionalChevron(isAr),
                      size: 18,
                      color: _mutedSlate,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(color: _inkDark).copyWith(
                    fontSize: isUltraCompact ? 12.5 : 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label(color: _mutedSlate).copyWith(
                    fontSize: isUltraCompact ? 10.5 : 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      key: const ValueKey('home_worksite_supply_card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeaderRow(
          title: isAr ? 'اختر فئة الطلب السريع' : 'Quick Supply Categories',
          actionLabel:
              isAr ? 'تصفح الطلبات المفتوحة' : 'Browse Open Requests',
          actionKey: const ValueKey('home_browse_open_supply_btn'),
          onActionTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const WorkRequestsFeedScreen(),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: buildGridTile(items[0])),
              const SizedBox(width: 10),
              Expanded(child: buildGridTile(items[1])),
            ],
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: buildGridTile(items[2])),
              const SizedBox(width: 10),
              Expanded(child: buildGridTile(items[3])),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMinimalEmptyDiscoveryCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
        boxShadow: _softCardShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _subtleSurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: _mutedSlate),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(color: _inkDark).copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall(color: _mutedSlate).copyWith(
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: _inkDark,
              side: const BorderSide(color: _cardBorder),
              minimumSize: const Size(0, 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: onAction,
            child: Text(
              actionLabel,
              style: AppTypography.label(color: _inkDark).copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3C. COMPACT LIVE ROUTE PREVIEW CARD
  // ===========================================================================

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

  Widget _buildSaudiPromoBannerCard({
    required BuildContext context,
    required bool isAr,
    required bool isUltraCompact,
  }) {
    return Container(
      key: const ValueKey('home_promo_posters_carousel'),
      height: 132,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _royalNavy.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: _royalNavy,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('home_saudi_promo_banner'),
          onTap: () {
            if (_isProvideMode) {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PublishRideScreen()),
              );
            } else {
              _openExploreDestination(context);
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/home_hero_mobility.jpg',
                fit: BoxFit.cover,
                alignment: Alignment.center,
                errorBuilder: (_, __, ___) => Image.asset(
                  'assets/images/saudi_skyline_hero.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const ColoredBox(
                    color: _royalNavy,
                  ),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: isAr
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      end: isAr ? Alignment.centerLeft : Alignment.centerRight,
                      stops: const [0.0, 0.58, 1.0],
                      colors: [
                        const Color(0xFF061529).withValues(alpha: 0.90),
                        const Color(0xFF0A2240).withValues(alpha: 0.70),
                        const Color(0xFF0A2240).withValues(alpha: 0.34),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        const Color(0xFF061529).withValues(alpha: 0.62),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isUltraCompact ? 13 : 16,
                  vertical: 14,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _saudiGold,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              isAr ? 'مشوار أقرب لك' : 'MASHWAR closer to you',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.label(color: _royalNavy)
                                  .copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isAr
                                    ? 'شارك مشوارك اليومي في السعودية'
                                    : 'Share your daily trip in Saudi Arabia',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.title(color: Colors.white)
                                    .copyWith(
                                  fontSize: isUltraCompact ? 14 : 15.5,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                isAr
                                    ? 'مع مشوار .. رحلتك أسهل وأوفر'
                                    : 'With MASHWAR, your trip is easier & smarter',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySecondary(
                                  color: Colors.white.withValues(alpha: 0.88),
                                ).copyWith(
                                  fontSize: isUltraCompact ? 11.5 : 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        _directionalChevron(isAr),
                        size: 22,
                        color: _royalNavy,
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

  Widget _buildPlatformOverviewCard({
    required bool isAr,
    required bool isWide,
    required bool isUltraCompact,
  }) {
    final highlights = <({
      IconData icon,
      Color color,
      Color bg,
      String title,
      String subtitle,
    })>[
      (
        icon: Icons.verified_user_outlined,
        color: _saudiEmerald,
        bg: _saudiEmeraldSoft,
        title: isAr ? 'توثيق يدوي حقيقي' : 'Manual ID Verification',
        subtitle: isAr
            ? 'مراجعة فعلية لمستندات السائقين والمنفذين قبل تفعيل التوثيق'
            : 'Every verified badge is manually reviewed by MASHWAR Ops',
      ),
      (
        icon: Icons.qr_code_2_rounded,
        color: _amberIcon,
        bg: AppTheme.gulfAmberSurface,
        title: isAr ? 'تسليم آمن برمز OTP' : 'OTP Handover Security',
        subtitle: isAr
            ? 'أكواد تحقق لحظية وتتبع مباشر للرحلات والطرود حتى التسليم'
            : 'Live tracking and handover codes from pickup to delivery',
      ),
      (
        icon: Icons.chat_bubble_outline_rounded,
        color: const Color(0xFF0284C7),
        bg: const Color(0xFFE0F2FE),
        title: isAr ? 'تواصل مباشر وشفافية' : 'Direct Chat & Fair Pricing',
        subtitle: isAr
            ? 'تواصل فوري داخل التطبيق واتفاق واضح بدون عمولات خفية'
            : 'In-app messaging with clear terms and zero hidden fees',
      ),
    ];

    Widget buildItem(
      ({
        IconData icon,
        Color color,
        Color bg,
        String title,
        String subtitle,
      }) item,
    ) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: item.bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(item.icon, size: 19, color: item.color),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(color: _inkDark).copyWith(
                    fontSize: isUltraCompact ? 13 : 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySecondary(color: _mutedSlate)
                      .copyWith(fontSize: 12, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Container(
      key: const ValueKey('home_platform_overview_card'),
      padding: EdgeInsets.all(isUltraCompact ? 14 : 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder),
        boxShadow: _softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: _saudiEmerald,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  isAr ? 'لماذا مشوار السعودية؟' : 'Why MASHWAR Saudi Arabia?',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.title(color: _inkDark).copyWith(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < highlights.length; i++) ...[
                  Expanded(child: buildItem(highlights[i])),
                  if (i < highlights.length - 1) const SizedBox(width: 16),
                ],
              ],
            )
          else
            Column(
              children: [
                for (var i = 0; i < highlights.length; i++) ...[
                  buildItem(highlights[i]),
                  if (i < highlights.length - 1) ...[
                    const SizedBox(height: 12),
                    const Divider(height: 1, color: Color(0xFFEEF2F6)),
                    const SizedBox(height: 12),
                  ],
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildCompactRoutePreviewCard({
    required BuildContext context,
    required String corridorFrom,
    required String previewHub,
    required bool isAr,
    required bool isUltraCompact,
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
    final routeTitle = _formatRouteLabel(context, corridorFrom, previewHub, isAr);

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

    return Material(
      key: const ValueKey('home_corridor_map_card'),
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: launchLiveMap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isUltraCompact ? 12 : 14,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _cardBorder),
            boxShadow: _softCardShadow,
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _tealSoftBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.map_outlined,
                  color: _tealAccent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      routeTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body(color: _inkDark).copyWith(
                        fontSize: isUltraCompact ? 13 : 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      isAr
                          ? '$distText · $etaText · معاينة المسار التفاعلية'
                          : '$distText · $etaText · Live route preview',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label(color: _mutedSlate).copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                key: const ValueKey('home_open_gmaps_btn'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _inkDark,
                  backgroundColor: _subtleSurface,
                  side: const BorderSide(color: _cardBorder),
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: EdgeInsets.symmetric(
                    horizontal: isUltraCompact ? 9 : 12,
                    vertical: 7,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: launchLiveMap,
                icon: const Icon(
                  Icons.my_location_rounded,
                  size: 14.5,
                  color: _tealAccent,
                ),
                label: Text(
                  isAr ? 'الخريطة' : 'Live Map',
                  style: AppTypography.label(color: _inkDark).copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 3D & 3E. OPPORTUNITY BANNER & COMPACT ONBOARDING STRIP
  // ===========================================================================

  Widget _buildOpportunityBanner({
    required bool isAr,
    required bool isUltraCompact,
  }) {
    return Material(
      color: _tealSoftBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const ValueKey('home_opportunity_banner'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _isProvideMode = true),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isUltraCompact ? 12 : 15,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _tealSoftBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.route_rounded,
                  color: _tealAccent,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isAr ? 'مشوارك فرصة' : 'Your Trip Is an Opportunity',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.title(color: _inkDark).copyWith(
                        fontSize: isUltraCompact ? 14 : 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      isAr
                          ? 'استفد من المساحة الفارغة في سيارتك'
                          : 'Earn from empty space in your car',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall(color: _tealDeepText)
                          .copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                _directionalChevron(isAr),
                color: _tealAccent,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactOnboardingStrip({
    required BuildContext context,
    required bool hasPhone,
    required bool hasGovernorate,
    required bool hasEmergencyContact,
    required bool hasIdSubmitted,
    required int completedSteps,
    required bool isAr,
    required bool isUltraCompact,
  }) {
    late final String nextStepText;
    late final VoidCallback onCompleteStep;

    if (!hasPhone) {
      nextStepText =
          isAr ? 'إضافة رقم الجوال السعودي' : 'Add Saudi mobile number';
      onCompleteStep = () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const EditProfileScreen()),
        );
      };
    } else if (!hasGovernorate) {
      nextStepText =
          isAr ? 'تحديد البلدية والمنطقة' : 'Set municipality & area';
      onCompleteStep = () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const EditProfileScreen()),
        );
      };
    } else if (!hasEmergencyContact) {
      nextStepText =
          isAr ? 'حفظ جهة اتصال الطوارئ' : 'Add emergency contact';
      onCompleteStep = () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const EmergencyContactsScreen()),
        );
      };
    } else {
      nextStepText =
          isAr ? 'توثيق الهوية الوطنية / الإقامة' : 'Verify National ID / Iqama';
      onCompleteStep = () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const IdVerificationScreen(isOnboarding: false),
          ),
        );
      };
    }

    return Container(
      key: const ValueKey('home_onboarding_checklist_card'),
      padding: EdgeInsets.symmetric(
        horizontal: isUltraCompact ? 11 : 14,
        vertical: 11,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
        boxShadow: _softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _tealSoftBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  size: 18,
                  color: _tealAccent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onCompleteStep,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isAr
                            ? 'أكمل إعداد حسابك ($completedSteps/4)'
                            : 'Complete account setup ($completedSteps/4)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.body(color: _inkDark).copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        nextStepText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(color: _mutedSlate).copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: _tealAccent,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: onCompleteStep,
                child: Text(
                  isAr ? 'إكمال' : 'Complete',
                  style: AppTypography.label(color: _tealAccent).copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('home_onboarding_dismiss_btn'),
                tooltip: isAr ? 'إخفاء' : 'Dismiss',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 17,
                  color: _mutedSlate,
                ),
                onPressed: () =>
                    setState(() => _dismissedOnboardingChecklist = true),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: completedSteps / 4.0,
              minHeight: 4,
              backgroundColor: _subtleSurface,
              valueColor: const AlwaysStoppedAnimation<Color>(_tealAccent),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 4. PROVIDE MODE HUB ("أقدم خدمة" — ZERO EARNINGS CALCULATOR BLOAT)
  // ===========================================================================

  ({String from, String to}) _resolveParcelCorridorEndpoints(
    ParcelModel parcel,
  ) {
    final fromRaw =
        KsaCityNormalizer.normalizeCity(parcel.fromCity?.trim() ?? '').trim();
    final toRaw =
        KsaCityNormalizer.normalizeCity(parcel.toCity?.trim() ?? '').trim();
    if (fromRaw.isNotEmpty && toRaw.isNotEmpty) {
      return (from: fromRaw, to: toRaw);
    }
    final normalizedRoute = KsaCityNormalizer.normalizeRoute(parcel.route);
    final parts = normalizedRoute
        .split(RegExp(r'←|→|↔|—|-'))
        .map((s) => KsaCityNormalizer.normalizeCity(s).trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return (from: parts.first, to: parts.last);
    }
    return (
      from: fromRaw.isNotEmpty ? fromRaw : 'الرياض',
      to: toRaw.isNotEmpty ? toRaw : 'الدمام',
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

    final pendingRideRequestsCount = nextRide == null
        ? 0
        : rides.allPendingDriverBookings
            .where((b) => b.rideId == nextRide.id)
            .length;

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
      selectedPillar: _selectedHeroMode ?? 0,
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
        // 1. Compact Verification Banner (strictly hidden once verified)
        if (!auth.user.isVerified) ...[
          _buildProviderVerificationGateBanner(
            context: context,
            user: auth.user,
            isAr: isAr,
            isUltraCompact: isUltraCompact,
          ),
          const SizedBox(height: 16),
        ],

        // 2. Your Next Published Trip ("رحلتك المنشورة القادمة")
        _buildProviderNextTripCard(
          context: context,
          nextRide: nextRide,
          pendingRequestsCount: pendingRideRequestsCount,
          isAr: isAr,
          isUltraCompact: isUltraCompact,
          onPublishTrip: openPublishRide,
        ),
        const SizedBox(height: 20),

        // 3. Matching Opportunities on Your Route ("طلبات متوافقة مع طريقك الآن")
        _buildProviderOpportunitiesSection(
          context: context,
          opportunities: opportunities,
          corridorFrom: effectiveFrom,
          corridorTo: effectiveTo,
          isAr: isAr,
          isUltraCompact: isUltraCompact,
        ),
      ],
    );
  }

  Widget _buildProviderVerificationGateBanner({
    required BuildContext context,
    required UserModel user,
    required bool isAr,
    required bool isUltraCompact,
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
            ? 'سيتم تفعيل استقبال الطلبات فور اعتماد مستنداتك.'
            : 'Provider privileges activate as soon as review completes.')
        : (isAr
            ? 'وثّق هويتك الوطنية وبيانات المركبة لقبول الركاب والطرود والطلبات.'
            : 'Verify your National ID & vehicle details to accept requests.');

    return Container(
      key: const ValueKey('home_provider_verification_banner'),
      padding: EdgeInsets.all(isUltraCompact ? 12 : 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _amberPrimary.withValues(alpha: 0.55),
          width: 1.0,
        ),
        boxShadow: _softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.gulfAmberSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  color: _amberIcon,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body(color: _inkDark).copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall(color: _mutedSlate)
                          .copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                key: const ValueKey('home_provider_verify_qid_btn'),
                style: FilledButton.styleFrom(
                  backgroundColor: _inkDark,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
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
                child: Text(
                  isAr ? 'توثيق الحساب' : 'Verify Account',
                  style: AppTypography.label(color: Colors.white).copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              OutlinedButton(
                key: const ValueKey('home_provider_verify_driver_btn'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _inkDark,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: _cardBorder),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const DriverVerificationStepsScreen(),
                    ),
                  );
                },
                child: Text(
                  isAr ? 'بيانات المركبة' : 'Driver Setup',
                  style: AppTypography.label(color: _inkDark).copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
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
    required int pendingRequestsCount,
    required bool isAr,
    required bool isUltraCompact,
    required VoidCallback onPublishTrip,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeaderRow(
          title:
              isAr ? 'رحلتك المنشورة القادمة' : 'Your Next Published Trip',
          actionLabel: nextRide != null
              ? (isAr ? 'رحلة جديدة' : 'New Trip')
              : null,
          actionKey: nextRide != null
              ? const ValueKey('home_provider_publish_another_btn')
              : null,
          onActionTap: nextRide != null ? onPublishTrip : null,
        ),
        const SizedBox(height: 8),
        if (nextRide == null)
          Container(
            key: const ValueKey('home_provider_next_trip_card'),
            padding: EdgeInsets.all(isUltraCompact ? 13 : 15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _cardBorder),
              boxShadow: _softCardShadow,
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: _tealSoftBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.add_road_rounded,
                    color: _tealAccent,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr
                            ? 'لا توجد رحلة منشورة حالياً'
                            : 'No active published trip yet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.body(color: _inkDark).copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAr
                            ? 'انشر مسارك اليومي لاستقبال الركاب والطرود'
                            : 'Publish your route to receive seat & parcel requests',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall(color: _mutedSlate)
                            .copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const ValueKey('home_provider_publish_trip_cta'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _inkDark,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: EdgeInsets.symmetric(
                      horizontal: isUltraCompact ? 11 : 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: onPublishTrip,
                  child: Text(
                    isAr ? 'انشر رحلتك' : 'Publish Your Trip',
                    style: AppTypography.label(color: Colors.white).copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            key: const ValueKey('home_provider_next_trip_card'),
            padding: EdgeInsets.all(isUltraCompact ? 13 : 15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _cardBorder),
              boxShadow: _softCardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _formatRouteLabel(
                          context,
                          nextRide.fromCity,
                          nextRide.toCity,
                          isAr,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.title(color: _inkDark).copyWith(
                          fontSize: isUltraCompact ? 15 : 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: pendingRequestsCount > 0
                            ? AppTheme.gulfAmberSurface
                            : _tealSoftBg,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        pendingRequestsCount > 0
                            ? (isAr
                                ? '$pendingRequestsCount طلب بانتظارك'
                                : '$pendingRequestsCount pending')
                            : (nextRide.isInTransit
                                ? (isAr ? 'جارية الآن' : 'In Transit')
                                : (isAr ? 'نشطة' : 'Active')),
                        style: AppTypography.label(
                          color: pendingRequestsCount > 0
                              ? _amberIcon
                              : _tealDeepText,
                        ).copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  isAr
                      ? '${nextRide.departureDate} · ${nextRide.departureTime} · ${nextRide.remainingSeats} مقاعد شاغرة · ${nextRide.pricePerSeat} ر.س/مقعد'
                      : '${nextRide.departureDate} · ${nextRide.departureTime} · ${nextRide.remainingSeats} seats left · ${nextRide.pricePerSeat} SAR/seat',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall(color: _mutedSlate).copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.icon(
                    key: const ValueKey('home_provider_manage_requests_btn'),
                    style: FilledButton.styleFrom(
                      backgroundColor: _inkDark,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(0, 38),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => nextRide.isInTransit
                              ? ActiveTripScreen(
                                  ride: nextRide,
                                  initialPhase: TripTrackingPhase.inTransit,
                                )
                              : DriverRequestsScreen(ride: nextRide),
                        ),
                      );
                    },
                    icon: const Icon(Icons.inbox_rounded, size: 16),
                    label: Text(
                      isAr ? 'إدارة الطلبات' : 'Manage Requests',
                      style: AppTypography.label(color: Colors.white).copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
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
    required int selectedPillar,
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
          typeBadge: isAr ? 'طرد' : 'Parcel',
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
          typeBadge: isAr ? 'توريد' : 'Supply',
          title:
              req.title.trim().isNotEmpty ? req.title.trim() : req.description,
          fromCity: fromLoc,
          toCity: toLoc,
          metaText: req.municipality,
          assessment: assessment,
          workRequest: req,
        ),
      );
    }

    // 3. Open customer board requests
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

    // Filter cleanly according to _selectedHeroMode
    List<_ProviderOpportunityItem> filtered;
    if (selectedPillar == 1) {
      filtered = items
          .where((i) => i.kind == RouteOpportunityKind.parcel)
          .toList();
    } else if (selectedPillar == 2) {
      filtered = items
          .where((i) => i.kind == RouteOpportunityKind.worksiteSupply)
          .toList();
    } else {
      final tripAndParcel = items
          .where(
            (i) =>
                i.kind == RouteOpportunityKind.sharedRide ||
                i.kind == RouteOpportunityKind.parcel,
          )
          .toList();
      filtered = tripAndParcel.isNotEmpty ? tripAndParcel : items;
    }

    filtered.sort((a, b) {
      if (a.assessment.isOnRoute != b.assessment.isOnRoute) {
        return a.assessment.isOnRoute ? -1 : 1;
      }
      if (selectedPillar == 0 && a.kind != b.kind) {
        if (a.kind == RouteOpportunityKind.sharedRide) return -1;
        if (b.kind == RouteOpportunityKind.sharedRide) return 1;
      }
      final detourCmp =
          a.assessment.extraMinutes.compareTo(b.assessment.extraMinutes);
      if (detourCmp != 0) return detourCmp;
      return b.assessment.netPayoutQar.compareTo(a.assessment.netPayoutQar);
    });

    return filtered.take(4).toList();
  }

  Widget _buildProviderOpportunitiesSection({
    required BuildContext context,
    required List<_ProviderOpportunityItem> opportunities,
    required String corridorFrom,
    required String corridorTo,
    required bool isAr,
    required bool isUltraCompact,
  }) {
    final corridorText =
        _formatRouteLabel(context, corridorFrom, corridorTo, isAr);

    return Column(
      key: const ValueKey('home_provider_opportunities_section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeaderRow(
          title: isAr
              ? 'طلبات متوافقة مع طريقك الآن'
              : 'Matching Requests on Your Route',
          actionLabel: isAr ? 'استكشف الكل' : 'Explore All',
          actionKey: const ValueKey('home_provider_explore_all_btn'),
          onActionTap: () => _openExploreDestination(context),
        ),
        const SizedBox(height: 2),
        Text(
          corridorText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.label(color: _mutedSlate).copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        if (opportunities.isEmpty)
          _buildMinimalEmptyDiscoveryCard(
            icon: Icons.travel_explore_rounded,
            title: isAr
                ? 'لا توجد طلبات مفتوحة مطابقة حالياً على هذا المسار'
                : 'No matching open requests on this route right now',
            subtitle: isAr
                ? 'تصفح جميع الطلبات المفتوحة في المملكة عبر تبويب استكشف'
                : 'Browse all open requests across Saudi Arabia in Explore',
            actionLabel: isAr ? 'استكشف الكل' : 'Explore All',
            onAction: () => _openExploreDestination(context),
          )
        else
          for (var i = 0; i < opportunities.length; i++) ...[
            _buildProviderOpportunityCard(
              context: context,
              item: opportunities[i],
              isAr: isAr,
              isUltraCompact: isUltraCompact,
            ),
            if (i < opportunities.length - 1) const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _buildProviderOpportunityCard({
    required BuildContext context,
    required _ProviderOpportunityItem item,
    required bool isAr,
    required bool isUltraCompact,
  }) {
    final assessment = item.assessment;
    final IconData typeIcon;
    final Color typeColor;
    final Color typeSurface;

    switch (item.kind) {
      case RouteOpportunityKind.sharedRide:
        typeIcon = Icons.airline_seat_recline_normal_rounded;
        typeColor = _tealAccent;
        typeSurface = _tealSoftBg;
        break;
      case RouteOpportunityKind.parcel:
        typeIcon = Icons.inventory_2_outlined;
        typeColor = _amberIcon;
        typeSurface = AppTheme.gulfAmberSurface;
        break;
      case RouteOpportunityKind.worksiteSupply:
        typeIcon = Icons.shopping_bag_outlined;
        typeColor = _tealAccent;
        typeSurface = _tealSoftBg;
        break;
    }

    final bool isDirectAccept = item.parcel != null;
    final String ctaText = isDirectAccept
        ? (isAr ? 'قبول' : 'Accept')
        : (isAr ? 'قدّم عرضك' : 'Make Offer');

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

    final routeLine =
        _formatRouteLabel(context, item.fromCity, item.toCity, isAr);
    final payoutLabel = isAr
        ? '+${assessment.netPayoutQar.round()} ر.س'
        : '+${assessment.netPayoutQar.round()} SAR';
    final detourInfo =
        '${assessment.matchLabel(isAr)} · ${assessment.detourLabel(isAr)}';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: ValueKey('provider_opp_${item.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: handleTap,
        child: Container(
          padding: EdgeInsets.all(isUltraCompact ? 12 : 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _cardBorder),
            boxShadow: _softCardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: typeSurface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(typeIcon, size: 18, color: typeColor),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          routeLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.body(color: _inkDark).copyWith(
                            fontSize: isUltraCompact ? 13.5 : 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall(color: _mutedSlate)
                              .copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    payoutLabel,
                    style: AppTypography.title(color: _tealDeepText).copyWith(
                      fontSize: isUltraCompact ? 14 : 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.metaText.trim().isNotEmpty
                          ? '$detourInfo · ${item.metaText}'
                          : detourInfo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label(color: _mutedSlate).copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _inkDark,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(0, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: EdgeInsets.symmetric(
                        horizontal: isUltraCompact ? 12 : 14,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: handleTap,
                    child: Text(
                      ctaText,
                      style: AppTypography.label(color: Colors.white).copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // SHARED HELPERS & MODALS
  // ===========================================================================

  Widget _buildSectionHeaderRow({
    required String title,
    String? actionLabel,
    Key? actionKey,
    VoidCallback? onActionTap,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.title(color: _inkDark).copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (actionLabel != null && onActionTap != null) ...[
          const SizedBox(width: 8),
          TextButton(
            key: actionKey,
            style: TextButton.styleFrom(
              foregroundColor: _tealDeepText,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: onActionTap,
            child: Text(
              actionLabel,
              style: AppTypography.label(color: _tealDeepText).copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ],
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

/// Paints the subtle translucent white/gold route-arc curve and glowing golden
/// map pin floating in the upper quadrant of the Riyadh twilight hero.
class _HeroRouteArcPainter extends CustomPainter {
  const _HeroRouteArcPainter({required this.isRtl});

  final bool isRtl;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    double tx(double ratio) => isRtl ? w * ratio : w * (1.0 - ratio);

    // Translucent sweeping route arc curve
    final arcPath = Path()
      ..moveTo(tx(0.0), h * 0.54)
      ..quadraticBezierTo(tx(0.24), h * 0.26, tx(0.56), h * 0.56);

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        begin: isRtl ? Alignment.centerLeft : Alignment.centerRight,
        end: isRtl ? Alignment.centerRight : Alignment.centerLeft,
        colors: [
          Colors.white.withValues(alpha: 0.06),
          Colors.white.withValues(alpha: 0.34),
          const Color(0xFFF5A524).withValues(alpha: 0.26),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawPath(arcPath, arcPaint);

    // Subtle secondary glow halo under the arc
    final arcGlowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..color = Colors.white.withValues(alpha: 0.06)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawPath(arcPath, arcGlowPaint);

    // Glowing golden map pin floating cleanly on the left upper quadrant (RTL)
    final pinCenter = Offset(tx(0.30), h * 0.36);

    // Outer warm golden glow
    final glowPaint = Paint()
      ..color = const Color(0xFFF5A524).withValues(alpha: 0.32)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawCircle(pinCenter, 13, glowPaint);

    // Pin teardrop silhouette
    final pinPath = Path();
    const r = 8.2;
    pinPath.addOval(Rect.fromCircle(center: pinCenter, radius: r));
    pinPath.moveTo(pinCenter.dx - r * 0.72, pinCenter.dy + r * 0.52);
    pinPath.quadraticBezierTo(
      pinCenter.dx - r * 0.22,
      pinCenter.dy + r * 1.48,
      pinCenter.dx,
      pinCenter.dy + r * 1.92,
    );
    pinPath.quadraticBezierTo(
      pinCenter.dx + r * 0.22,
      pinCenter.dy + r * 1.48,
      pinCenter.dx + r * 0.72,
      pinCenter.dy + r * 0.52,
    );
    pinPath.close();

    final pinFill = Paint()
      ..color = const Color(0xFFF5A524)
      ..style = PaintingStyle.fill;
    canvas.drawPath(pinPath, pinFill);

    // Inner dark-navy dot
    final dotPaint = Paint()
      ..color = const Color(0xFF0A2240)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(pinCenter, 3.0, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _HeroRouteArcPainter oldDelegate) =>
      oldDelegate.isRtl != isRtl;
}

/// Paints the sweeping curved bottom arch transitioning smoothly into the page
/// canvas, accented with a sleek warm Saudi gold wave ribbon on the edge.
class _HeroBottomArchPainter extends CustomPainter {
  const _HeroBottomArchPainter({
    required this.canvasColor,
    required this.goldColor,
    required this.isRtl,
  });

  final Color canvasColor;
  final Color goldColor;
  final bool isRtl;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Warm Saudi gold wave ribbon peeking along the left edge (RTL) / right edge (LTR)
    final goldPath = Path();
    if (isRtl) {
      goldPath
        ..moveTo(0, h * 0.14)
        ..quadraticBezierTo(w * 0.12, h * 0.10, w * 0.24, h * 0.54)
        ..lineTo(0, h * 0.68)
        ..close();
    } else {
      goldPath
        ..moveTo(w, h * 0.14)
        ..quadraticBezierTo(w * 0.88, h * 0.10, w * 0.76, h * 0.54)
        ..lineTo(w, h * 0.68)
        ..close();
    }
    canvas.drawPath(
      goldPath,
      Paint()
        ..color = goldColor
        ..style = PaintingStyle.fill,
    );

    // Sweeping convex bottom arch into the page canvas
    final archPath = Path()
      ..moveTo(0, h * 0.52)
      ..quadraticBezierTo(w * 0.50, -h * 0.02, w, h * 0.52)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      archPath,
      Paint()
        ..color = canvasColor
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _HeroBottomArchPainter oldDelegate) =>
      oldDelegate.canvasColor != canvasColor ||
      oldDelegate.goldColor != goldColor ||
      oldDelegate.isRtl != isRtl;
}
