import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/config/app_environment.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_dimens.dart';
import '../core/constants/app_typography.dart';
import '../core/localization/app_strings.dart';
import '../core/widgets/brand_logo.dart';
import '../core/widgets/mashwar_animations.dart';
import '../core/widgets/mashwar_badge.dart';
import '../core/widgets/mashwar_button.dart';
import '../core/widgets/mashwar_user_avatar.dart';
import '../core/widgets/mashwar_worksite_icons.dart';
import '../data/models/board_ad_model.dart';
import '../data/models/booking_model.dart';
import '../data/models/parcel_model.dart';
import '../data/models/ride_model.dart';
import '../data/models/user_model.dart';
import '../data/models/worksite_models.dart';
import '../state/auth_provider.dart';
import '../state/board_provider.dart';
import '../state/chat_provider.dart';
import '../state/parcels_provider.dart';
import '../state/rides_provider.dart';
import '../state/settings_provider.dart';
import '../state/worksite_provider.dart';
import 'account/account_extra_screens.dart';
import 'account/legal_and_backend_screens.dart';
import 'auth/id_verification_screen.dart';
import 'auth/welcome_screen.dart';
import 'board/board_extra_screens.dart';
import 'board/make_offer_sheet.dart';
import 'booking/booking_result_screen.dart';
import 'booking/booking_waiting_screen.dart';
import 'chat/chat_screen.dart';
import 'chat/messages_inbox_screen.dart';
import 'driver/driver_rides_management_screens.dart';
import 'driver/publish_ride_screen.dart';
import 'home/home_screen.dart';
import 'parcel/parcel_tracking_screen.dart';
import 'parcel/send_parcel_screen.dart';
import 'safety/safety_screens.dart';
import 'settings/settings_screen.dart';
import 'trip/active_trip_screen.dart';
import 'trips/trips_and_parcels_hub_screen.dart';
import 'vehicle/vehicle_registration_screen.dart';
import 'wallet/wallet_screen.dart';
import 'worksite/create_work_request_screen.dart';
import 'worksite/provider_profile_screen.dart';
import 'worksite/work_request_details_screen.dart';
import 'worksite/work_requests_feed_screen.dart';

/// Clean 5-Tab International Navigation Shell for MASHWAR:
/// 1. `الرئيسية` / `Home` (`HomeScreen`)
/// 2. `استكشف` / `Explore` (Unified Trips & Parcels + Supply & Tasks hub)
/// 3. `نشاطي` / `My Activity` (Unified multi-service activity hub)
/// 4. `الرسائل` / `Messages` (`MessagesInboxScreen`)
/// 5. `حسابي` / `Account` (Clean international account hub)
class MainNavShell extends StatefulWidget {
  const MainNavShell({
    super.key,
    this.enableLiveClockTicker,
    this.nowBuilder,
  });

  /// Optional override for tests. When `null`, a 30s live clock ticker runs
  /// automatically in real Firebase runtime (`isFirebaseRuntimeActive && !useDevMocks`
  /// with an initialized `Firebase.apps`).
  final bool? enableLiveClockTicker;

  /// Optional clock source for deterministic widget tests (`binding.clock.now`).
  final DateTime Function()? nowBuilder;

  static bool switchToTab(BuildContext context, int tabIndex) {
    final state = context.findAncestorStateOfType<_MainNavShellState>();
    if (state == null) return false;
    state.setTab(tabIndex);
    return true;
  }

  @override
  State<MainNavShell> createState() => _MainNavShellState();
}

class _MainNavShellState extends State<MainNavShell> {
  int _currentIndex = 0;

  // Unified Explore Tab state (0 = Trips & Parcels, 1 = Supply & Tasks)
  int _exploreSectionIndex = 0;

  // Unified Activity Tab state
  bool _isActiveOrders = true;
  int _activityServiceFilter = 0; // 0 = All, 1 = Trips, 2 = Parcels, 3 = Supply

  WorksiteProvider? _fallbackWorksiteProvider;
  RidesProvider? _fallbackRidesProvider;
  ParcelsProvider? _fallbackParcelsProvider;
  BoardProvider? _fallbackBoardProvider;
  Timer? _activityClockTimer;
  String? _lastSyncedUid;
  Set<String> _lastSyncedClosedRideIds = const <String>{};
  Set<String> _lastSyncedClosedParcelIds = const <String>{};
  Set<String> _lastSyncedPermanentlyClosedRideIds = const <String>{};

  static bool get _hasInitializedFirebaseApp {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  bool get _shouldRunLiveClockTicker {
    if (widget.enableLiveClockTicker != null) {
      return widget.enableLiveClockTicker!;
    }
    return AppEnvironment.isFirebaseRuntimeActive &&
        !AppEnvironment.useDevMocks &&
        _hasInitializedFirebaseApp;
  }

  Future<void> _refreshMyActivityData({
    required WorksiteProvider? worksite,
    required RidesProvider? rides,
    required ParcelsProvider? parcels,
    required BoardProvider? board,
    required String? uid,
  }) async {
    final cleanUid = (uid != null && uid.trim().isNotEmpty) ? uid.trim() : null;
    await Future.wait([
      if (rides != null) rides.loadRides(),
      if (rides != null && cleanUid != null)
        rides.loadDriverBookings(driverId: cleanUid),
      if (parcels != null) parcels.loadParcels(),
      if (board != null)
        () async {
          await board.loadBoardAds();
          await Future.wait([
            board.loadMySentOffers(),
            board.refreshIncomingOfferCountsForMyAds(),
          ]);
        }(),
      if (worksite != null) worksite.loadRequests(),
      if (worksite != null)
        worksite.loadMySubmittedOffers(providerId: cleanUid),
      if (worksite != null) worksite.loadNotifications(),
    ]);
  }

  void setTab(int index) {
    if (!mounted) return;
    final nextIndex = index.clamp(0, 4);
    final wasOnActivity = _currentIndex == 2;
    setState(() => _currentIndex = nextIndex);
    if (nextIndex == 2 && !wasOnActivity) {
      final auth = context.read<AuthProvider?>();
      final ws = context.read<WorksiteProvider?>() ?? _fallbackWorksiteProvider;
      final rides = context.read<RidesProvider?>() ?? _fallbackRidesProvider;
      final parcels =
          context.read<ParcelsProvider?>() ?? _fallbackParcelsProvider;
      final board = context.read<BoardProvider?>() ?? _fallbackBoardProvider;
      final uid = ws?.currentUserId ??
          ((auth != null && auth.user.id.isNotEmpty) ? auth.user.id : null);
      unawaited(
        _refreshMyActivityData(
          worksite: ws,
          rides: rides,
          parcels: parcels,
          board: board,
          uid: uid,
        ),
      );
    } else if (nextIndex == 3) {
      context.read<ChatProvider?>()?.refresh();
    }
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

  ParcelsProvider _resolveParcels(BuildContext context) {
    final provided = context.watch<ParcelsProvider?>();
    if (provided != null) return provided;
    return _fallbackParcelsProvider ??= ParcelsProvider();
  }

  BoardProvider _resolveBoard(BuildContext context) {
    final provided = context.watch<BoardProvider?>();
    if (provided != null) return provided;
    return _fallbackBoardProvider ??= BoardProvider();
  }

  void _syncUserSessionData({
    required WorksiteProvider? ws,
    required RidesProvider? rides,
    required ParcelsProvider? parcels,
    required BoardProvider? board,
    required String cleanUid,
    required bool isInitialMount,
  }) {
    if (isInitialMount) {
      rides?.loadRides();
      parcels?.loadParcels();
      if (board != null) {
        unawaited(
          () async {
            await board.loadBoardAds();
            await Future.wait([
              board.loadMySentOffers(),
              board.refreshIncomingOfferCountsForMyAds(),
            ]);
          }(),
        );
      }
      if (ws != null &&
          ws.allLoadedRequests.isEmpty &&
          !ws.isLoading &&
          !ws.hasError) {
        ws.loadRequests();
      }
    }

    if (cleanUid.isNotEmpty) {
      rides?.loadDriverBookings(driverId: cleanUid);
    }
    if (ws != null) {
      ws.loadMySubmittedOffers(
        providerId: cleanUid.isNotEmpty ? cleanUid : null,
      );
      ws.loadNotifications();
      if (cleanUid.isNotEmpty && ws.providerProfile == null) {
        ws.loadProviderProfile(cleanUid);
        ws.loadSavedWorksites(cleanUid);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    if (_shouldRunLiveClockTicker) {
      _activityClockTimer = Timer.periodic(
        const Duration(seconds: 30),
        (timer) {
          if (!mounted) {
            timer.cancel();
            return;
          }
          setState(() {});
        },
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _lastSyncedUid != null) return;
      final ws = context.read<WorksiteProvider?>();
      final rides = context.read<RidesProvider?>();
      final parcels = context.read<ParcelsProvider?>();
      final board = context.read<BoardProvider?>();
      final auth = context.read<AuthProvider?>();

      final cleanUid = (ws?.currentUserId ?? auth?.user.id ?? '').trim();
      _lastSyncedUid = cleanUid;
      _syncUserSessionData(
        ws: ws,
        rides: rides,
        parcels: parcels,
        board: board,
        cleanUid: cleanUid,
        isInitialMount: true,
      );
    });
  }

  @override
  void dispose() {
    _activityClockTimer?.cancel();
    _activityClockTimer = null;
    _fallbackWorksiteProvider?.dispose();
    _fallbackRidesProvider?.dispose();
    _fallbackParcelsProvider?.dispose();
    _fallbackBoardProvider?.dispose();
    super.dispose();
  }

  static const Color _saudiCanvasLight = Color(0xFFF4F7FB);
  static const Color _saudiCanvasDark = Color(0xFF0A1626);
  static const Color _saudiSurfaceLight = Color(0xFFFFFFFF);
  static const Color _saudiSurfaceDark = Color(0xFF13263E);
  static const Color _saudiNavy = Color(0xFF0A2240);
  static const Color _saudiGold = Color(0xFFF5A524);
  static const Color _saudiBorder = Color(0xFFDCE4EE);
  static const Color _saudiBorderDark = Color(0xFF1E3A5F);
  static const Color _navActiveTeal = Color(0xFF0D9488);
  static const Color _navActivePillBg = Color(0xFFEBF7F5);
  static const Color _navInactiveSlate = Color(0xFF64748B);
  static const Color _navTopBorder = Color(0xFFDCE4EE);

  Widget _buildIconWithBadge(
    IconData icon, {
    required Color color,
    int badgeCount = 0,
  }) {
    final iconWidget = Icon(icon, size: 22, color: color);
    if (badgeCount <= 0) return iconWidget;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        iconWidget,
        PositionedDirectional(
          top: -5,
          end: -7,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: _navActiveTeal,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white, width: 1.2),
            ),
            constraints: const BoxConstraints(minWidth: 15),
            child: Text(
              badgeCount > 9 ? '9+' : '$badgeCount',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNavIconPill(
    IconData icon, {
    bool active = false,
    int badgeCount = 0,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 2),
      padding: EdgeInsets.symmetric(
        horizontal: active ? 14 : 8,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: active ? _navActivePillBg : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: _buildIconWithBadge(
        icon,
        color: active ? _navActiveTeal : _navInactiveSlate,
        badgeCount: badgeCount,
      ),
    );
  }

  Widget _buildAccountNavIcon({
    required UserModel user,
    required bool active,
    required int badgeCount,
    bool pillStyle = false,
  }) {
    final hasCustomAvatar =
        user.avatarUrl != null && user.avatarUrl!.trim().isNotEmpty;
    Widget coreIcon;
    if (hasCustomAvatar) {
      coreIcon = MashwarUserAvatar(
        avatarUrl: user.avatarUrl,
        fullName: user.fullName.isNotEmpty ? user.fullName : 'م',
        size: 24,
        borderWidth: active ? 1.8 : 1.2,
        borderColor: active ? _navActiveTeal : AppColors.slateBorder,
      );
      if (badgeCount > 0) {
        coreIcon = Stack(
          clipBehavior: Clip.none,
          children: [
            coreIcon,
            PositionedDirectional(
              top: -4,
              end: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: _navActiveTeal,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 1.2),
                ),
                constraints: const BoxConstraints(minWidth: 15),
                child: Text(
                  badgeCount > 9 ? '9+' : '$badgeCount',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ],
        );
      }
    } else {
      coreIcon = _buildIconWithBadge(
        active ? Icons.person_rounded : Icons.person_outline_rounded,
        color: active ? _navActiveTeal : _navInactiveSlate,
        badgeCount: badgeCount,
      );
    }

    if (!pillStyle) return coreIcon;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 2),
      padding: EdgeInsets.symmetric(
        horizontal: active ? 14 : 8,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: active ? _navActivePillBg : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: coreIcon,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final settings = context.watch<SettingsProvider>();
    final worksite = _resolveWorksite(context, auth);
    final rides = _resolveRides(context);
    final parcels = _resolveParcels(context);
    final board = _resolveBoard(context);
    final chat = context.watch<ChatProvider?>();
    final isAr = settings.isArabic;

    final activeSyncUid = (worksite.currentUserId ?? auth.user.id).trim();
    if (_lastSyncedUid != null && _lastSyncedUid != activeSyncUid) {
      _lastSyncedUid = activeSyncUid;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _syncUserSessionData(
          ws: worksite,
          rides: rides,
          parcels: parcels,
          board: board,
          cleanUid: activeSyncUid,
          isInitialMount: false,
        );
      });
    }

    final closedRideIds = rides.closedOrFullRideIds;
    final closedParcelIds = parcels.closedOrMatchedParcelIds;
    final permanentlyClosedRideIds = rides.permanentlyClosedRideIds;
    if (!setEquals(closedRideIds, _lastSyncedClosedRideIds) ||
        !setEquals(closedParcelIds, _lastSyncedClosedParcelIds) ||
        !setEquals(
          permanentlyClosedRideIds,
          _lastSyncedPermanentlyClosedRideIds,
        )) {
      _lastSyncedClosedRideIds = closedRideIds;
      _lastSyncedClosedParcelIds = closedParcelIds;
      _lastSyncedPermanentlyClosedRideIds = permanentlyClosedRideIds;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        board.syncLinkedCatalogStates(
          closedRideIds: rides.closedOrFullRideIds,
          closedParcelIds: parcels.closedOrMatchedParcelIds,
          permanentlyClosedRideIds: rides.permanentlyClosedRideIds,
        );
      });
    }

    final missingParcelRideIds = parcels.parcels
        .where((p) =>
            p.status == ParcelStatusStep.requested &&
            !p.isCancelled &&
            !p.declinedByCarrier &&
            !p.isDisputed &&
            p.rideId != null &&
            p.rideId!.trim().isNotEmpty &&
            rides.rideById(p.rideId!) == null)
        .map((p) => p.rideId!.trim())
        .toSet();
    if (missingParcelRideIds.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(rides.hydrateRidesByIds(missingParcelRideIds));
      });
    }

    final now = (widget.nowBuilder ?? DateTime.now)();
    final currentUid = worksite.currentUserId?.trim().isNotEmpty == true
        ? worksite.currentUserId!.trim()
        : (auth.user.id.trim().isNotEmpty ? auth.user.id.trim() : null);
    final unreadMessagesCount =
        currentUid == null ? 0 : (chat?.totalUnreadCount ?? 0);
    // Account tab never shows a notification badge; notifications live solely on Home's top bell.
    const accountTotalBadgeCount = 0;
    final supplyAttentionCount = currentUid == null
        ? 0
        : worksite.allLoadedRequests.where((r) {
            if (WorkRequestStatusMachine.isTerminal(r.status)) return false;
            if ((r.status == WorkRequestStatus.open ||
                    r.status == WorkRequestStatus.offerReceived ||
                    r.status == WorkRequestStatus.offerSelected) &&
                (r.assignedProviderId == null ||
                    r.assignedProviderId!.trim().isEmpty) &&
                r.isExpiredAt(now)) {
              return false;
            }
            if (r.requesterId == currentUid) {
              return (r.status == WorkRequestStatus.offerReceived &&
                      r.offerCount > 0) ||
                  r.status == WorkRequestStatus.deliveredPendingConfirmation;
            }
            if (r.assignedProviderId?.trim() == currentUid) {
              return r.status == WorkRequestStatus.deliveredPendingConfirmation;
            }
            return false;
          }).length;
    final activeParcelsAttention = currentUid == null
        ? 0
        : parcels.parcels.where((p) {
            if (p.driverId?.trim() != currentUid) return false;
            if (p.status != ParcelStatusStep.requested) return false;
            if (p.isCancelled ||
                p.declinedByCarrier ||
                p.isDisputed ||
                parcels.isParcelDisputed(p.id) ||
                p.isExpiredAt(now)) {
              return false;
            }
            final rid = p.rideId?.trim();
            if (rid != null && rid.isNotEmpty) {
              final lr = rides.rideById(rid);
              if (lr != null && (lr.status != 'active' || lr.isExpiredAt(now))) {
                return false;
              }
            }
            return true;
          }).length;
    final driverPendingAttention = currentUid == null
        ? 0
        : rides.allPendingDriverBookings.where((b) {
            final r = rides.rideById(b.rideId);
            return r != null && r.status == 'active' && !r.isExpiredAt(now);
          }).length;
    final boardPendingAttention = currentUid == null
        ? 0
        : board.myAds.fold<int>(0, (sum, ad) {
            if (!ad.isOpenForOffers ||
                ad.isExpiredAt(now) ||
                board.isLinkedCatalogClosed(ad)) {
              return sum;
            }
            final lRideId = ad.linkedRideId?.trim();
            if (lRideId != null &&
                lRideId.isNotEmpty &&
                closedRideIds.contains(lRideId)) {
              return sum;
            }
            final lParcelId = ad.linkedParcelId?.trim();
            if (lParcelId != null &&
                lParcelId.isNotEmpty &&
                closedParcelIds.contains(lParcelId)) {
              return sum;
            }
            return sum + board.pendingOffersCountForAd(ad.id);
          });
    final activityBadgeCount = supplyAttentionCount +
        activeParcelsAttention +
        driverPendingAttention +
        boardPendingAttention;

    final pages = <Widget>[
      const HomeScreen(),
      _buildUnifiedExploreTab(isAr: isAr),
      _buildUnifiedActivityTab(
        context: context,
        worksite: worksite,
        rides: rides,
        parcels: parcels,
        board: board,
        auth: auth,
        isAr: isAr,
        now: now,
      ),
      _currentIndex == 3
          ? const MessagesInboxScreen(embeddedInTab: true)
          : const SizedBox.shrink(),
      _buildInternationalAccountTab(
        context: context,
        worksite: worksite,
        rides: rides,
        parcels: parcels,
        board: board,
        auth: auth,
        settings: settings,
      ),
    ];

    final safeIndex = _currentIndex.clamp(0, pages.length - 1);

    final railDestinations = <NavigationRailDestination>[
      NavigationRailDestination(
        icon: const Icon(Icons.home_outlined),
        selectedIcon: const Icon(Icons.home_rounded),
        label: Text(isAr ? 'الرئيسية' : 'Home'),
      ),
      NavigationRailDestination(
        icon: const Icon(Icons.explore_outlined),
        selectedIcon: const Icon(Icons.explore_rounded),
        label: Text(isAr ? 'استكشف' : 'Explore'),
      ),
      NavigationRailDestination(
        icon: _buildIconWithBadge(
          Icons.assignment_outlined,
          color: _navInactiveSlate,
          badgeCount: activityBadgeCount,
        ),
        selectedIcon: _buildIconWithBadge(
          Icons.assignment_rounded,
          color: _navActiveTeal,
          badgeCount: activityBadgeCount,
        ),
        label: Text(isAr ? 'نشاطي' : 'My Activity'),
      ),
      NavigationRailDestination(
        icon: _buildIconWithBadge(
          Icons.chat_bubble_outline_rounded,
          color: _navInactiveSlate,
          badgeCount: unreadMessagesCount,
        ),
        selectedIcon: _buildIconWithBadge(
          Icons.chat_bubble_rounded,
          color: _navActiveTeal,
          badgeCount: unreadMessagesCount,
        ),
        label: Text(isAr ? 'الرسائل' : 'Messages'),
      ),
      NavigationRailDestination(
        icon: _buildAccountNavIcon(
          user: auth.user,
          active: false,
          badgeCount: accountTotalBadgeCount,
        ),
        selectedIcon: _buildAccountNavIcon(
          user: auth.user,
          active: true,
          badgeCount: accountTotalBadgeCount,
        ),
        label: Text(isAr ? 'حسابي' : 'Account'),
      ),
    ];

    final bottomItems = <BottomNavigationBarItem>[
      BottomNavigationBarItem(
        icon: _buildNavIconPill(Icons.home_outlined),
        activeIcon: _buildNavIconPill(Icons.home_rounded, active: true),
        label: isAr ? 'الرئيسية' : 'Home',
      ),
      BottomNavigationBarItem(
        icon: _buildNavIconPill(Icons.explore_outlined),
        activeIcon: _buildNavIconPill(Icons.explore_rounded, active: true),
        label: isAr ? 'استكشف' : 'Explore',
      ),
      BottomNavigationBarItem(
        icon: _buildNavIconPill(
          Icons.assignment_outlined,
          badgeCount: activityBadgeCount,
        ),
        activeIcon: _buildNavIconPill(
          Icons.assignment_rounded,
          active: true,
          badgeCount: activityBadgeCount,
        ),
        label: isAr ? 'نشاطي' : 'My Activity',
      ),
      BottomNavigationBarItem(
        icon: _buildNavIconPill(
          Icons.chat_bubble_outline_rounded,
          badgeCount: unreadMessagesCount,
        ),
        activeIcon: _buildNavIconPill(
          Icons.chat_bubble_rounded,
          active: true,
          badgeCount: unreadMessagesCount,
        ),
        label: isAr ? 'الرسائل' : 'Messages',
      ),
      BottomNavigationBarItem(
        icon: _buildAccountNavIcon(
          user: auth.user,
          active: false,
          badgeCount: accountTotalBadgeCount,
          pillStyle: true,
        ),
        activeIcon: _buildAccountNavIcon(
          user: auth.user,
          active: true,
          badgeCount: accountTotalBadgeCount,
          pillStyle: true,
        ),
        label: isAr ? 'حسابي' : 'Account',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 840;
        final isExtended = constraints.maxWidth >= 1140;

        if (isWide) {
          return Scaffold(
            backgroundColor: AppColors.slateBg,
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: safeIndex,
                  onDestinationSelected: setTab,
                  extended: isExtended,
                  minWidth: 84,
                  minExtendedWidth: 236,
                  backgroundColor: Colors.white,
                  indicatorColor: _navActivePillBg,
                  indicatorShape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  selectedIconTheme:
                      const IconThemeData(color: _navActiveTeal, size: 22),
                  unselectedIconTheme: const IconThemeData(
                      color: _navInactiveSlate, size: 21),
                  selectedLabelTextStyle: AppTypography.body().copyWith(
                    fontWeight: FontWeight.w700,
                    color: _navActiveTeal,
                    fontSize: 12.5,
                  ),
                  unselectedLabelTextStyle: AppTypography.bodySecondary(
                    color: _navInactiveSlate,
                  ).copyWith(fontSize: 12.5, fontWeight: FontWeight.w500),
                  leading: Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: 20,
                      horizontal: isExtended ? 16 : 8,
                    ),
                    child: isExtended
                        ? const BrandLogo(fontSize: 24, showEnglish: true)
                        : const MashwarPinIcon(size: 32),
                  ),
                  trailing: Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(
                            bottom: 20, left: 12, right: 12),
                        child: isExtended
                            ? OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.navy,
                                  backgroundColor: Colors.white,
                                  side: const BorderSide(
                                      color: AppColors.slateBorder),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 10),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => settings.toggleLanguage(),
                                icon: const Icon(Icons.language_rounded,
                                    size: 18),
                                label: Text(
                                  isAr ? 'English' : 'العربية',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              )
                            : IconButton(
                                tooltip: isAr ? 'English' : 'العربية',
                                icon: const Icon(Icons.language_rounded,
                                    color: AppColors.navy),
                                onPressed: () => settings.toggleLanguage(),
                              ),
                      ),
                    ),
                  ),
                  destinations: railDestinations,
                ),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: AppColors.slateBorder,
                ),
                Expanded(
                  child: IndexedStack(
                    index: safeIndex,
                    children: pages,
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          body: IndexedStack(
            index: safeIndex,
            children: pages,
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: const Border(
                top: BorderSide(color: _navTopBorder, width: 1.0),
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF071A26).withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: BottomNavigationBar(
              currentIndex: safeIndex,
              onTap: setTab,
              selectedLabelStyle: AppTypography.label(color: _navActiveTeal)
                  .copyWith(fontWeight: FontWeight.w700, fontSize: 11),
              unselectedLabelStyle: AppTypography.label(color: _navInactiveSlate)
                  .copyWith(fontWeight: FontWeight.w500, fontSize: 11),
              selectedItemColor: _navActiveTeal,
              unselectedItemColor: _navInactiveSlate,
              backgroundColor: Colors.white,
              elevation: 0,
              type: BottomNavigationBarType.fixed,
              items: bottomItems,
            ),
          ),
        );
      },
    );
  }

  // ===========================================================================
  // TAB 2: استكشف / Explore (Unified Trips & Parcels + Supply & Tasks Hub)
  // ===========================================================================
  Widget _buildUnifiedExploreTab({required bool isAr}) {
    return Column(
      children: [
        Container(
          color: Colors.white,
          child: SafeArea(
            bottom: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  bottom: BorderSide(color: _navTopBorder, width: 1),
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const MashwarPinIcon(size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isAr ? 'استكشف' : 'Explore',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.title(color: AppColors.navy)
                                  .copyWith(
                                fontSize: 19.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildExploreSegmentButton(
                                key: const ValueKey(
                                    'explore_tab_trips_parcels'),
                                label: isAr
                                    ? 'الرحلات والطرود'
                                    : 'Trips & Parcels',
                                icon: Icons.route_rounded,
                                selected: _exploreSectionIndex == 0,
                                onTap: () =>
                                    setState(() => _exploreSectionIndex = 0),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: _buildExploreSegmentButton(
                                key:
                                    const ValueKey('explore_tab_supply_tasks'),
                                label:
                                    isAr ? 'التوريد والمهام' : 'Supply & Tasks',
                                icon: Icons.shopping_bag_outlined,
                                selected: _exploreSectionIndex == 1,
                                onTap: () =>
                                    setState(() => _exploreSectionIndex = 1),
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
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _exploreSectionIndex,
            children: const [
              TripsAndParcelsHubScreen(embeddedInTab: true),
              WorkRequestsFeedScreen(embeddedInTab: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildExploreSegmentButton({
    required Key key,
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: const Color(0xFF071A26).withValues(alpha: 0.06),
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
                color: selected ? _navActiveTeal : _navInactiveSlate,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label(
                    color: selected ? AppColors.navy : _navInactiveSlate,
                  ).copyWith(
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 12.5,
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
  // TAB 3: نشاطي / My Activity (Unified Multi-Service Hub)
  // ===========================================================================
  Widget _buildUnifiedActivityTab({
    required BuildContext context,
    required WorksiteProvider worksite,
    required RidesProvider rides,
    required ParcelsProvider parcels,
    required BoardProvider board,
    required AuthProvider auth,
    required bool isAr,
    required DateTime now,
  }) {
    final authUid = auth.user.id.trim().isNotEmpty
        ? auth.user.id.trim()
        : (worksite.currentUserId?.trim() ?? '');
    final worksiteUid =
        (worksite.currentUserId != null &&
                worksite.currentUserId!.trim().isNotEmpty)
            ? worksite.currentUserId!.trim()
            : authUid;
    final uid = authUid.isNotEmpty
        ? authUid
        : (worksiteUid.isNotEmpty ? worksiteUid : null);
    final cleanUid = authUid;

    // 1. Trips (Booked & Published Rides + Ride Route Ads)
    final tripRideMap = <String, ({RideModel ride, bool isPublished})>{};
    for (final r in rides.myPublishedRides) {
      tripRideMap[r.id] = (ride: r, isPublished: true);
    }
    if (cleanUid.isNotEmpty) {
      for (final r in rides.allRides) {
        if (r.driverId?.trim() == cleanUid) {
          tripRideMap.putIfAbsent(r.id, () => (ride: r, isPublished: true));
        }
      }
    }
    for (final r in rides.bookedRides) {
      tripRideMap.putIfAbsent(r.id, () => (ride: r, isPublished: false));
    }
    // Hydrate passenger booking parent rides via rides.rideById (including cancelled/completed)
    for (final b in rides.passengerBookings) {
      final rid = b.rideId.trim();
      if (rid.isEmpty || tripRideMap.containsKey(rid)) continue;
      final parentRide = rides.rideById(rid);
      if (parentRide != null) {
        tripRideMap[parentRide.id] = (ride: parentRide, isPublished: false);
      }
    }

    bool isTripPastForEntry(({RideModel ride, bool isPublished}) e) {
      final r = e.ride;
      if (r.status == 'completed' ||
          r.status == 'cancelled' ||
          r.isStaleInTransitAt(now)) {
        return true;
      }
      if (e.isPublished) {
        return r.status == 'active' && r.isExpiredAt(now);
      }
      final b = rides.bookingForRide(r.id);
      if (b?.status == BookingStatus.cancelled ||
          b?.status == BookingStatus.completed) {
        return true;
      }
      if (b?.status == BookingStatus.pending &&
          (r.isExpiredAt(now) ||
              r.status == 'in_transit' ||
              r.status == 'completed' ||
              r.status == 'cancelled')) {
        return true;
      }
      if (r.status == 'active' && r.isExpiredAt(now)) {
        return true;
      }
      return false;
    }

    final activeTripRides =
        tripRideMap.values.where((e) => !isTripPastForEntry(e)).toList();
    final completedTripRides =
        tripRideMap.values.where(isTripPastForEntry).toList();

    // Standalone fallback cards for passenger bookings whose parent ride is missing
    final orphanBookingsByKey = <String, BookingModel>{};
    for (final b in rides.passengerBookings) {
      if (tripRideMap.containsKey(b.rideId.trim())) continue;
      final key = b.rideId.trim().isNotEmpty ? b.rideId.trim() : b.id;
      final prev = orphanBookingsByKey[key];
      if (prev == null || b.createdAt.isAfter(prev.createdAt)) {
        orphanBookingsByKey[key] = b;
      }
    }
    bool isStandaloneBookingPast(BookingModel b) {
      if (b.status == BookingStatus.cancelled ||
          b.status == BookingStatus.completed) {
        return true;
      }
      if (b.status == BookingStatus.pending &&
          now.difference(b.createdAt.toLocal()) > const Duration(hours: 24)) {
        return true;
      }
      return false;
    }

    final activeStandaloneBookings = orphanBookingsByKey.values
        .where((b) => !isStandaloneBookingPast(b))
        .toList();
    final pastStandaloneBookings =
        orphanBookingsByKey.values.where(isStandaloneBookingPast).toList();

    bool isAdAuthor(BoardAdModel a) {
      if (a.authorId != null && a.authorId!.trim().isNotEmpty) {
        return a.isOwnedBy(cleanUid);
      }
      return board.myAds.any((m) => m.id == a.id);
    }

    bool isAcceptedOffererOnAd(BoardAdModel a) {
      final os = (a.myOfferStatus ?? '').trim().toLowerCase();
      if (os == 'accepted') return true;
      return cleanUid.isNotEmpty && a.acceptedOffererId?.trim() == cleanUid;
    }

    final closedRideIdsNow = rides.closedOrFullRideIds;
    final closedParcelIdsNow = parcels.closedOrMatchedParcelIds;
    bool isAdLinkedCatalogClosedNow(BoardAdModel a) {
      if (board.isLinkedCatalogClosed(a)) return true;
      final lRideId = a.linkedRideId?.trim();
      if (lRideId != null && lRideId.isNotEmpty) {
        if (closedRideIdsNow.contains(lRideId)) return true;
        final lr = rides.rideById(lRideId);
        if (lr != null && !lr.isPubliclyBookableAt(now)) return true;
      }
      final lParcelId = a.linkedParcelId?.trim();
      if (lParcelId != null && lParcelId.isNotEmpty) {
        if (closedParcelIdsNow.contains(lParcelId)) return true;
      }
      return false;
    }

    bool isBoardAdActiveForUser(BoardAdModel a) {
      if (a.status == BoardAdStatus.completed ||
          a.status == BoardAdStatus.cancelled ||
          a.status == BoardAdStatus.expired ||
          a.isExpiredAt(now)) {
        return false;
      }
      final linkedClosed = isAdLinkedCatalogClosedNow(a);
      if (isAdAuthor(a)) {
        if (linkedClosed && a.status != BoardAdStatus.matched) {
          return false;
        }
        return true;
      }
      if (isAcceptedOffererOnAd(a)) {
        return true;
      }
      if (linkedClosed) {
        return false;
      }
      if (a.acceptedOffererId != null &&
          a.acceptedOffererId!.trim().isNotEmpty) {
        return false;
      }
      final os = (a.myOfferStatus ?? '').trim().toLowerCase();
      if (os == 'rejected' || os == 'declined' || os == 'withdrawn') {
        return false;
      }
      return a.status == BoardAdStatus.active ||
          a.status == BoardAdStatus.offerSent;
    }

    bool isRideBoardType(BoardAdType t) =>
        t == BoardAdType.rideRequest ||
        t == BoardAdType.rideOffer ||
        t == BoardAdType.localTrip;

    bool isParcelBoardType(BoardAdType t) =>
        t == BoardAdType.parcelRequest || t == BoardAdType.errandService;

    bool isSupplyBoardType(BoardAdType t) => t == BoardAdType.goodsDelivery;

    final representedParcelIds = parcels.parcels.map((p) => p.id.trim()).toSet();

    bool shouldHidePureMirroredAuthorAd(BoardAdModel a) {
      if (!isAdAuthor(a)) return false;
      final lRideId = a.linkedRideId?.trim() ?? '';
      final lParcelId = a.linkedParcelId?.trim() ?? '';
      final primaryRepresented =
          (lRideId.isNotEmpty && tripRideMap.containsKey(lRideId)) ||
              (lParcelId.isNotEmpty && representedParcelIds.contains(lParcelId));
      if (!primaryRepresented) return false;
      final hasOwnBoardOffersOrMatch = a.status == BoardAdStatus.matched ||
          board.pendingOffersCountForAd(a.id) > 0 ||
          (a.acceptedOffererId != null &&
              a.acceptedOffererId!.trim().isNotEmpty);
      return !hasOwnBoardOffersOrMatch;
    }

    List<BoardAdModel> collectMyAdsForPredicate(
      bool Function(BoardAdType) matchesType,
    ) {
      final byId = <String, BoardAdModel>{};
      for (final a in board.myAds) {
        if (matchesType(a.type) &&
            a.id.isNotEmpty &&
            !shouldHidePureMirroredAuthorAd(a)) {
          byId[a.id] = a;
        }
      }
      for (final a in board.mySentOffers) {
        if (matchesType(a.type) && a.id.isNotEmpty) {
          byId.putIfAbsent(a.id, () => a);
        }
      }
      if (cleanUid.isNotEmpty) {
        for (final a in board.allAds) {
          if (matchesType(a.type) &&
              a.id.isNotEmpty &&
              (a.isOwnedBy(cleanUid) ||
                  a.acceptedOffererId?.trim() == cleanUid) &&
              !shouldHidePureMirroredAuthorAd(a)) {
            byId.putIfAbsent(a.id, () => a);
          }
        }
      }
      return byId.values.toList();
    }

    final myRideAds = collectMyAdsForPredicate(isRideBoardType);
    final activeRideAds = myRideAds.where(isBoardAdActiveForUser).toList();
    final completedRideAds =
        myRideAds.where((a) => !isBoardAdActiveForUser(a)).toList();

    // 2. Parcels (Tracked Parcels with OTP + Parcel Route Ads)
    bool isParcelDisputed(ParcelModel p) =>
        p.isDisputed || parcels.isParcelDisputed(p.id);

    bool isParcelLinkedRideClosed(ParcelModel p) {
      if (p.status != ParcelStatusStep.requested ||
          p.isCancelled ||
          p.declinedByCarrier ||
          isParcelDisputed(p)) {
        return false;
      }
      final rid = p.rideId?.trim();
      if (rid == null || rid.isEmpty) return false;
      final lr = rides.rideById(rid);
      if (lr == null) return false;
      return lr.status != 'active' || lr.isExpiredAt(now);
    }

    bool isExpiredUnacceptedParcel(ParcelModel p) =>
        p.status == ParcelStatusStep.requested &&
        !p.isCancelled &&
        !p.declinedByCarrier &&
        !isParcelDisputed(p) &&
        (p.isExpiredAt(now) || isParcelLinkedRideClosed(p));

    final activeParcels = parcels.parcels
        .where((p) =>
            p.status != ParcelStatusStep.delivered &&
            !p.isCancelled &&
            !p.declinedByCarrier &&
            !isExpiredUnacceptedParcel(p))
        .toList();
    final completedParcels = parcels.parcels
        .where((p) =>
            p.status == ParcelStatusStep.delivered ||
            p.isCancelled ||
            p.declinedByCarrier ||
            isExpiredUnacceptedParcel(p))
        .toList();

    final myParcelAds = collectMyAdsForPredicate(isParcelBoardType);
    final activeParcelAds = myParcelAds.where(isBoardAdActiveForUser).toList();
    final completedParcelAds =
        myParcelAds.where((a) => !isBoardAdActiveForUser(a)).toList();

    final mySupplyAds = collectMyAdsForPredicate(isSupplyBoardType);
    final activeSupplyAds = mySupplyAds.where(isBoardAdActiveForUser).toList();
    final completedSupplyAds =
        mySupplyAds.where((a) => !isBoardAdActiveForUser(a)).toList();

    // 3. Supply & Tasks (WorkRequests — Requester, Assigned Runner & Submitted Offers)
    final submittedOfferRequestIds =
        worksite.mySubmittedOffers.map((o) => o.requestId).toSet();
    final ownedSupply = worksiteUid.isEmpty
        ? const <WorkRequest>[]
        : (worksite.currentUserId != null &&
                worksite.currentUserId!.trim().isNotEmpty
            ? worksite.myActivityWorkRequests
            : worksite.allLoadedRequests
                .where((r) =>
                    r.requesterId == worksiteUid ||
                    r.assignedProviderId?.trim() == worksiteUid ||
                    submittedOfferRequestIds.contains(r.id))
                .toList());

    bool isExpiredUnassignedWorkRequest(WorkRequest r) =>
        (r.status == WorkRequestStatus.open ||
            r.status == WorkRequestStatus.offerReceived ||
            r.status == WorkRequestStatus.offerSelected) &&
        (r.assignedProviderId == null || r.assignedProviderId!.trim().isEmpty) &&
        r.isExpiredAt(now);

    bool isWorkRequestActiveForUser(WorkRequest r) {
      if (WorkRequestStatusMachine.isTerminal(r.status) ||
          isExpiredUnassignedWorkRequest(r)) {
        return false;
      }
      final isRequester = r.requesterId == worksiteUid;
      final isAssigned = r.assignedProviderId != null &&
          r.assignedProviderId!.trim() == worksiteUid;
      if (isRequester || isAssigned) {
        return true;
      }
      final assignedToOther = r.assignedProviderId != null &&
          r.assignedProviderId!.trim().isNotEmpty &&
          r.assignedProviderId!.trim() != worksiteUid;
      if (assignedToOther) {
        return false;
      }
      final myOffer = worksite.myOfferForRequest(r.id);
      if (r.status == WorkRequestStatus.offerSelected) {
        final selectedId = r.selectedOfferId?.trim() ?? '';
        return myOffer != null &&
            ((selectedId.isNotEmpty && myOffer.id == selectedId) ||
                myOffer.isSelected);
      }
      final offerStatus = (myOffer?.status ?? '').trim().toLowerCase();
      return (offerStatus == 'pending' ||
              offerStatus == 'accepted' ||
              myOffer?.isSelected == true) &&
          (r.assignedProviderId == null ||
              r.assignedProviderId!.trim().isEmpty);
    }

    final activeSupply = ownedSupply.where(isWorkRequestActiveForUser).toList();
    final completedSupply =
        ownedSupply.where((r) => !isWorkRequestActiveForUser(r)).toList();

    // Live "Needs Your Action" counts (aligned with bottom-nav badge & scoped to filter)
    final includeTrips =
        _activityServiceFilter == 0 || _activityServiceFilter == 1;
    final includeParcels =
        _activityServiceFilter == 0 || _activityServiceFilter == 2;
    final includeSupply =
        _activityServiceFilter == 0 || _activityServiceFilter == 3;

    final pendingRideReqs = (!includeTrips || cleanUid.isEmpty)
        ? 0
        : rides.allPendingDriverBookings.where((b) {
            final r = tripRideMap[b.rideId]?.ride ?? rides.rideById(b.rideId);
            return r != null && r.status == 'active' && !r.isExpiredAt(now);
          }).length;
    final pendingParcelReqs = (!includeParcels || cleanUid.isEmpty)
        ? 0
        : activeParcels
            .where((p) =>
                p.driverId?.trim() == cleanUid &&
                p.status == ParcelStatusStep.requested &&
                !isParcelDisputed(p) &&
                !isParcelLinkedRideClosed(p))
            .length;

    final scopedActiveAuthorBoardAds = <BoardAdModel>[
      if (includeTrips) ...activeRideAds.where(isAdAuthor),
      if (includeParcels) ...activeParcelAds.where(isAdAuthor),
      if (includeSupply) ...activeSupplyAds.where(isAdAuthor),
    ]
        .where((a) => a.isOpenForOffers && !isAdLinkedCatalogClosedNow(a))
        .toList();

    final pendingBoardOffers = cleanUid.isEmpty
        ? 0
        : scopedActiveAuthorBoardAds.fold<int>(
            0,
            (sum, ad) => sum + board.pendingOffersCountForAd(ad.id),
          );

    final pendingWorksiteReqs = (!includeSupply || worksiteUid.isEmpty)
        ? 0
        : activeSupply.where((r) {
            if (r.requesterId == worksiteUid) {
              return (r.status == WorkRequestStatus.offerReceived &&
                      r.offerCount > 0) ||
                  r.status == WorkRequestStatus.deliveredPendingConfirmation;
            }
            if (r.assignedProviderId?.trim() == worksiteUid) {
              return r.status == WorkRequestStatus.deliveredPendingConfirmation;
            }
            return false;
          }).length;
    final actionNeededCount = pendingRideReqs +
        pendingParcelReqs +
        pendingBoardOffers +
        pendingWorksiteReqs;

    // Assemble cards for current filter & segment
    final activeCards = <Widget>[];
    final completedCards = <Widget>[];

    if (includeTrips) {
      for (final entry in activeTripRides) {
        activeCards.add(
          _buildTripActivityCard(
            context: context,
            rides: rides,
            ride: entry.ride,
            isPublished: entry.isPublished,
            isAr: isAr,
            now: now,
          ),
        );
      }
      for (final orphan in activeStandaloneBookings) {
        activeCards.add(
          _buildStandaloneBookingActivityCard(
            context: context,
            rides: rides,
            booking: orphan,
            isAr: isAr,
            now: now,
          ),
        );
      }
      for (final ad in activeRideAds) {
        activeCards.add(
          _buildRouteAdActivityCard(
            context: context,
            board: board,
            ad: ad,
            uid: uid,
            isAr: isAr,
            now: now,
            isLinkedClosed: isAdLinkedCatalogClosedNow(ad),
          ),
        );
      }
      for (final entry in completedTripRides) {
        completedCards.add(
          _buildTripActivityCard(
            context: context,
            rides: rides,
            ride: entry.ride,
            isPublished: entry.isPublished,
            isAr: isAr,
            now: now,
          ),
        );
      }
      for (final orphan in pastStandaloneBookings) {
        completedCards.add(
          _buildStandaloneBookingActivityCard(
            context: context,
            rides: rides,
            booking: orphan,
            isAr: isAr,
            now: now,
          ),
        );
      }
      for (final ad in completedRideAds) {
        completedCards.add(
          _buildRouteAdActivityCard(
            context: context,
            board: board,
            ad: ad,
            uid: uid,
            isAr: isAr,
            now: now,
            isLinkedClosed: isAdLinkedCatalogClosedNow(ad),
          ),
        );
      }
    }

    if (includeParcels) {
      for (final p in activeParcels) {
        activeCards.add(
          _buildParcelActivityCard(
            context: context,
            parcels: parcels,
            auth: auth,
            parcel: p,
            uid: uid,
            isAr: isAr,
            now: now,
            isLinkedRideClosed: isParcelLinkedRideClosed(p),
          ),
        );
      }
      for (final ad in activeParcelAds) {
        activeCards.add(
          _buildRouteAdActivityCard(
            context: context,
            board: board,
            ad: ad,
            uid: uid,
            isAr: isAr,
            now: now,
            isLinkedClosed: isAdLinkedCatalogClosedNow(ad),
          ),
        );
      }
      for (final p in completedParcels) {
        completedCards.add(
          _buildParcelActivityCard(
            context: context,
            parcels: parcels,
            auth: auth,
            parcel: p,
            uid: uid,
            isAr: isAr,
            now: now,
            isLinkedRideClosed: isParcelLinkedRideClosed(p),
          ),
        );
      }
      for (final ad in completedParcelAds) {
        completedCards.add(
          _buildRouteAdActivityCard(
            context: context,
            board: board,
            ad: ad,
            uid: uid,
            isAr: isAr,
            now: now,
            isLinkedClosed: isAdLinkedCatalogClosedNow(ad),
          ),
        );
      }
    }

    if (includeSupply) {
      for (final req in activeSupply) {
        activeCards.add(
          _buildSupplyActivityCard(
            context: context,
            worksite: worksite,
            req: req,
            uid: worksiteUid,
            isAr: isAr,
            now: now,
          ),
        );
      }
      for (final ad in activeSupplyAds) {
        activeCards.add(
          _buildRouteAdActivityCard(
            context: context,
            board: board,
            ad: ad,
            uid: uid,
            isAr: isAr,
            now: now,
            isLinkedClosed: isAdLinkedCatalogClosedNow(ad),
          ),
        );
      }
      for (final req in completedSupply) {
        completedCards.add(
          _buildSupplyActivityCard(
            context: context,
            worksite: worksite,
            req: req,
            uid: worksiteUid,
            isAr: isAr,
            now: now,
          ),
        );
      }
      for (final ad in completedSupplyAds) {
        completedCards.add(
          _buildRouteAdActivityCard(
            context: context,
            board: board,
            ad: ad,
            uid: uid,
            isAr: isAr,
            now: now,
            isLinkedClosed: isAdLinkedCatalogClosedNow(ad),
          ),
        );
      }
    }

    final displayedActiveCount = activeCards.length;
    final displayedCompletedCount = completedCards.length;

    final shownCards = _isActiveOrders
        ? <Widget>[
            if (actionNeededCount > 0 && activeCards.isNotEmpty)
              _buildActionNeededBanner(
                context: context,
                board: board,
                eligibleBoardAds: scopedActiveAuthorBoardAds,
                activeSupply: activeSupply,
                cleanUid: worksiteUid,
                pendingRideReqs: pendingRideReqs,
                pendingParcelReqs: pendingParcelReqs,
                pendingBoardOffers: pendingBoardOffers,
                pendingWorksiteReqs: pendingWorksiteReqs,
                isAr: isAr,
              ),
            ...activeCards,
          ]
        : completedCards;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;

    return Scaffold(
      backgroundColor: canvasBg,
      appBar: AppBar(
        backgroundColor: surfaceBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: _saudiNavy.withValues(alpha: isDark ? 0.45 : 0.08),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Center(child: MashwarPinIcon(size: 18)),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                isAr ? 'نشاطي' : 'My Activity',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.title(
                  color: isDark ? Colors.white : _saudiNavy,
                ).copyWith(
                  fontSize: 19.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: IconButton(
              tooltip: isAr ? 'تحديث' : 'Refresh',
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              icon: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: canvasBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: worksite.isLoading
                    ? const Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _navActiveTeal,
                          ),
                        ),
                      )
                    : Icon(
                        Icons.refresh_rounded,
                        size: 19,
                        color: isDark ? Colors.white : _saudiNavy,
                      ),
              ),
              onPressed: worksite.isLoading
                  ? null
                  : () async {
                      await _refreshMyActivityData(
                        worksite: worksite,
                        rides: rides,
                        parcels: parcels,
                        board: board,
                        uid: uid,
                      );
                    },
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Executive Header: Active/Completed Segment + Animated Filter Pills
                Container(
                  color: surfaceBg,
                  padding: const EdgeInsets.fromLTRB(
                      AppDimens.space16, 8, AppDimens.space16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: canvasBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                key: const ValueKey('activity_segment_active'),
                                onTap: () =>
                                    setState(() => _isActiveOrders = true),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOutCubic,
                                  constraints: const BoxConstraints(minHeight: 44),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: _isActiveOrders
                                        ? _saudiNavy
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(13),
                                    boxShadow: _isActiveOrders
                                        ? [
                                            BoxShadow(
                                              color: _saudiNavy
                                                  .withValues(alpha: 0.16),
                                              blurRadius: 10,
                                              offset: const Offset(0, 3),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Center(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        isAr
                                            ? 'النشطة والجارية ($displayedActiveCount)'
                                            : 'Active ($displayedActiveCount)',
                                        maxLines: 1,
                                        style: AppTypography.bodySecondary(
                                          color: _isActiveOrders
                                              ? Colors.white
                                              : _navInactiveSlate,
                                        ).copyWith(
                                          fontWeight: _isActiveOrders
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: GestureDetector(
                                key: const ValueKey(
                                    'activity_segment_completed'),
                                onTap: () =>
                                    setState(() => _isActiveOrders = false),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOutCubic,
                                  constraints: const BoxConstraints(minHeight: 44),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: !_isActiveOrders
                                        ? _saudiNavy
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(13),
                                    boxShadow: !_isActiveOrders
                                        ? [
                                            BoxShadow(
                                              color: _saudiNavy
                                                  .withValues(alpha: 0.16),
                                              blurRadius: 10,
                                              offset: const Offset(0, 3),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Center(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        isAr
                                            ? 'المكتملة والسابقة ($displayedCompletedCount)'
                                            : 'Completed ($displayedCompletedCount)',
                                        maxLines: 1,
                                        style: AppTypography.bodySecondary(
                                          color: !_isActiveOrders
                                              ? Colors.white
                                              : _navInactiveSlate,
                                        ).copyWith(
                                          fontWeight: !_isActiveOrders
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildActivityFilterPill(
                              key: const ValueKey('activity_filter_all'),
                              index: 0,
                              label: isAr ? 'الكل' : 'All',
                              icon: Icons.apps_rounded,
                            ),
                            const SizedBox(width: 8),
                            _buildActivityFilterPill(
                              key: const ValueKey('activity_filter_trips'),
                              index: 1,
                              label: isAr ? 'الرحلات' : 'Trips',
                              icon: Icons.directions_car_outlined,
                            ),
                            const SizedBox(width: 8),
                            _buildActivityFilterPill(
                              key: const ValueKey('activity_filter_parcels'),
                              index: 2,
                              label: isAr ? 'الطرود' : 'Parcels',
                              icon: Icons.inventory_2_outlined,
                            ),
                            const SizedBox(width: 8),
                            _buildActivityFilterPill(
                              key: const ValueKey('activity_filter_supply'),
                              index: 3,
                              label: isAr ? 'التوريد' : 'Supply',
                              icon: Icons.fact_check_outlined,
                            ),
                            const SizedBox(width: 8),
                            _buildActivityCompletedQuickPill(
                              isAr: isAr,
                              completedCount: displayedCompletedCount,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: borderColor),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutCubic,
                    child: (shownCards.isEmpty &&
                            (worksite.isLoading ||
                                rides.isLoading ||
                                parcels.isLoading ||
                                board.isLoading))
                        ? const MashwarListSkeleton(
                            key: ValueKey('activity_loading_skeleton'),
                            count: 4,
                            padding: EdgeInsets.all(AppDimens.space16),
                          )
                        : KeyedSubtree(
                            key: ValueKey(
                              '${_isActiveOrders}_$_activityServiceFilter',
                            ),
                            child: RefreshIndicator(
                              color: _navActiveTeal,
                              onRefresh: () async {
                                await _refreshMyActivityData(
                                  worksite: worksite,
                                  rides: rides,
                                  parcels: parcels,
                                  board: board,
                                  uid: uid,
                                );
                              },
                              child: shownCards.isEmpty
                                  ? _buildEmptyActivityState(context, auth, isAr)
                                  : ListView.separated(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      padding: const EdgeInsets.all(
                                        AppDimens.space16,
                                      ),
                                      itemCount: shownCards.length,
                                      separatorBuilder: (_, __) =>
                                          const SizedBox(height: 12),
                                      itemBuilder: (_, idx) =>
                                          MashwarFadeSlideIn(
                                        duration: Duration(
                                          milliseconds:
                                              220 + (idx * 35).clamp(0, 175),
                                        ),
                                        offsetY: 10,
                                        child: shownCards[idx],
                                      ),
                                    ),
                            ),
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

  Widget _buildActivityFilterPill({
    required Key key,
    required int index,
    required String label,
    required IconData icon,
  }) {
    final selected = _activityServiceFilter == index;
    return MashwarPressable(
      key: key,
      borderRadius: BorderRadius.circular(16),
      onTap: () => setState(() => _activityServiceFilter = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? _saudiNavy : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? _saudiNavy : _saudiBorder,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: _saudiNavy.withValues(alpha: 0.14),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? _saudiGold : _navInactiveSlate,
            ),
            const SizedBox(width: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: AppTypography.label(
                  color: selected ? Colors.white : _saudiNavy,
                ).copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityCompletedQuickPill({
    required bool isAr,
    required int completedCount,
  }) {
    final selected = !_isActiveOrders;
    return MashwarPressable(
      key: const ValueKey('activity_filter_completed'),
      borderRadius: BorderRadius.circular(16),
      onTap: () => setState(() => _isActiveOrders = !_isActiveOrders),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? _navActiveTeal : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? _navActiveTeal : _saudiBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              size: 16,
              color: selected ? Colors.white : _navActiveTeal,
            ),
            const SizedBox(width: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                isAr ? 'المكتملة' : 'Completed',
                style: AppTypography.label(
                  color: selected ? Colors.white : _saudiNavy,
                ).copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyActivityState(
    BuildContext context,
    AuthProvider auth,
    bool isAr,
  ) {
    final firstName = auth.user.fullName.trim().isNotEmpty
        ? auth.user.fullName.trim().split(RegExp(r'\s+')).first
        : '';
    return LayoutBuilder(
      builder: (context, emptyConstraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppDimens.space24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight:
                  (emptyConstraints.maxHeight - 48).clamp(0.0, double.infinity),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: MashwarFadeSlideIn(
                  child: MashwarSectionCard(
                    key: const ValueKey('activity_empty_state_card'),
                    padding: const EdgeInsets.all(AppDimens.space24),
                    borderRadius: 20,
                    borderColor: _saudiBorder,
                    child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const MashwarTrustEmblem(
                        type: MashwarTrustType.liveCorridor,
                        size: 46,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _isActiveOrders
                            ? (firstName.isNotEmpty
                                ? (isAr
                                    ? 'أهلاً بك، $firstName — لا توجد أنشطة جارية بعد'
                                    : 'Welcome, $firstName — No Active Items Yet')
                                : (isAr
                                    ? 'لا توجد أنشطة جارية في هذا القسم'
                                    : 'No Active Items in This Category'))
                            : (isAr
                                ? 'لا يوجد سجل مكتمل بعد'
                                : 'No Completed History Yet'),
                        textAlign: TextAlign.center,
                        style: AppTypography.title().copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _isActiveOrders
                            ? (isAr
                                ? 'ابدأ أول نشاط لك في رفيقك: انشر رحلة بمقاعد شاغرة، أرسل طرداً مع مسافر، أو أنشئ طلب شراء وتوريد موثّق.'
                                : 'Start your first RAFEEQAK journey: publish a trip, send a parcel along a route, or create a verified supply request.')
                            : (isAr
                                ? 'ستظهر هنا جميع رحلاتك وطرودك وطلبات التوريد المكتملة مع فواتيرها وسجلها فور إتمامها.'
                                : 'Your completed trips, delivered parcels, and fulfilled supply requests will appear here automatically.'),
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySecondary()
                            .copyWith(fontSize: 13, height: 1.45),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          ElevatedButton.icon(
                            key: const ValueKey(
                              'activity_empty_publish_trip_btn',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _saudiNavy,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const PublishRideScreen(),
                                ),
                              );
                            },
                            icon: const Icon(Icons.add_road_rounded, size: 16),
                            label: Text(
                              isAr ? 'انشر رحلة' : 'Publish Trip',
                            ),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey(
                              'activity_empty_send_parcel_btn',
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: _saudiNavy,
                              side: const BorderSide(color: _saudiBorder),
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const SendParcelScreen(),
                                ),
                              );
                            },
                            icon: const Icon(Icons.inventory_2_outlined,
                                size: 16),
                            label: Text(
                              isAr ? 'أرسل طرداً' : 'Send Parcel',
                            ),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('activity_empty_supply_btn'),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: _saudiNavy,
                              side: const BorderSide(color: _saudiBorder),
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const CreateWorkRequestScreen(),
                                ),
                              );
                            },
                            icon: const Icon(Icons.add_task_rounded, size: 16),
                            label: Text(
                              isAr ? 'طلب توريد' : 'Supply Request',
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
          ),
        );
      },
    );
  }

  ButtonStyle get _activityPrimaryBtnStyle => ElevatedButton.styleFrom(
        backgroundColor: _saudiNavy,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: AppTypography.label(color: Colors.white).copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
      );

  ButtonStyle get _activitySecondaryBtnStyle => OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: _saudiNavy,
        side: const BorderSide(color: _saudiBorder),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: AppTypography.label(color: _saudiNavy).copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
      );

  Widget _buildActivityCategoryTag(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _navTopBorder),
      ),
      child: Text(
        label,
        style: AppTypography.label(color: AppColors.textSecondary).copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 11.5,
        ),
      ),
    );
  }

  bool _isPassengerCancelledReason(String? rawReason) {
    final r = (rawReason ?? '').trim().toLowerCase();
    if (r.isEmpty) return false;
    if (r.contains('reject') ||
        r.contains('decline') ||
        r == 'no_show' ||
        r.contains('رفض')) {
      return false;
    }
    return r.contains('passenger') ||
        r.contains('user') ||
        r.contains('cancel') ||
        r.contains('إلغاء') ||
        r.contains('الغاء');
  }

  Future<void> _confirmCancelPublishedRide({
    required BuildContext context,
    required RidesProvider rides,
    required RideModel ride,
    required bool isAr,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(
          isAr ? 'إلغاء الرحلة المنشورة؟' : 'Cancel Published Trip?',
        ),
        content: Text(
          isAr
              ? 'سيتم إلغاء هذه الرحلة وإشعار أي ركاب مرتبطين بها فوراً.'
              : 'This trip will be cancelled and any booked passengers will be notified.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text(isAr ? 'تراجع' : 'Keep Trip'),
          ),
          TextButton(
            key: ValueKey('confirm_cancel_trip_${ride.id}'),
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: Text(
              isAr ? 'تأكيد الإلغاء' : 'Cancel Trip',
              style: const TextStyle(
                color: Color(0xFFB91C1C),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ok = await rides.cancelRide(ride.id, reason: 'driver_cancelled');
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (isAr
                  ? 'تم إلغاء الرحلة ونقلها إلى السجل'
                  : 'Trip cancelled and moved to Past')
              : (rides.lastError ??
                  (isAr ? 'تعذّر إلغاء الرحلة' : 'Failed to cancel trip')),
        ),
        backgroundColor: ok ? AppColors.navy : const Color(0xFFB91C1C),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmCancelBoardAd({
    required BuildContext context,
    required BoardProvider board,
    required BoardAdModel ad,
    required bool isAr,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(isAr ? 'إلغاء الإعلان؟' : 'Cancel Ad?'),
        content: Text(
          isAr
              ? 'سيتم إغلاق هذا الإعلان وإلغاء أي عروض معلقة عليه.'
              : 'This ad will be cancelled and any pending offers will be closed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text(isAr ? 'تراجع' : 'Keep Ad'),
          ),
          TextButton(
            key: ValueKey('confirm_cancel_ad_${ad.id}'),
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: Text(
              isAr ? 'تأكيد الإلغاء' : 'Cancel Ad',
              style: const TextStyle(
                color: Color(0xFFB91C1C),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ok = await board.cancelMyAd(ad.id);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (isAr
                  ? 'تم إلغاء الإعلان ونقله إلى السجل'
                  : 'Ad cancelled and moved to Past')
              : (board.lastError ??
                  (isAr ? 'تعذّر إلغاء الإعلان' : 'Failed to cancel ad')),
        ),
        backgroundColor: ok ? AppColors.navy : const Color(0xFFB91C1C),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildStandaloneBookingActivityCard({
    required BuildContext context,
    required RidesProvider rides,
    required BookingModel booking,
    required bool isAr,
    required DateTime now,
  }) {
    final reason = (booking.cancellationReason ?? '').trim().toLowerCase();
    final isStalePending = booking.status == BookingStatus.pending &&
        now.difference(booking.createdAt.toLocal()) >
            const Duration(hours: 24);
    final isMissedReason =
        reason == 'ride_departed' || reason == 'ride_completed';
    final isCancelledByPassengerOrRide = reason == 'ride_cancelled' ||
        _isPassengerCancelledReason(booking.cancellationReason);

    BadgeType badgeType;
    String badgeLabel;
    if (booking.status == BookingStatus.completed) {
      badgeType = BadgeType.verified;
      badgeLabel = isAr ? 'مكتملة' : 'Completed';
    } else if (booking.status == BookingStatus.cancelled) {
      badgeType = BadgeType.rejected;
      if (isMissedReason) {
        badgeLabel = isAr ? 'منتهية الموعد' : 'Expired';
      } else if (isCancelledByPassengerOrRide) {
        badgeLabel = isAr ? 'ملغي' : 'Cancelled';
      } else {
        badgeLabel = isAr ? 'مرفوض' : 'Declined';
      }
    } else if (isStalePending) {
      badgeType = BadgeType.rejected;
      badgeLabel = isAr ? 'منتهية الموعد' : 'Expired';
    } else if (booking.status == BookingStatus.pending) {
      badgeType = BadgeType.pending;
      badgeLabel = isAr ? 'بانتظار الموافقة' : 'Pending';
    } else if (booking.status == BookingStatus.active) {
      badgeType = BadgeType.confirmed;
      badgeLabel = isAr ? 'جارية الآن' : 'In Transit';
    } else {
      badgeType = BadgeType.confirmed;
      badgeLabel = isAr ? 'مؤكد' : 'Confirmed';
    }

    final canCancelBooking = !isStalePending &&
        (booking.status == BookingStatus.pending ||
            booking.status == BookingStatus.confirmed);

    return Container(
      key: booking.status == BookingStatus.cancelled
          ? ValueKey('activity_declined_booking_${booking.id}')
          : ValueKey('activity_orphan_booking_${booking.id}'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _saudiBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              _buildActivityCategoryTag(
                booking.status == BookingStatus.confirmed ||
                        booking.status == BookingStatus.active ||
                        booking.status == BookingStatus.completed
                    ? (isAr ? 'مقعد محجوز' : 'Booked Seat')
                    : (isAr ? 'طلب حجز مقعد' : 'Seat Booking Request'),
              ),
              MashwarBadge(
                type: badgeType,
                customLabel: badgeLabel,
              ),
            ],
          ),
          const SizedBox(height: 10),
          MashwarRouteTimeline(
            from: context.trCity(booking.pickupLocation),
            to: context.trCity(booking.dropoffLocation),
            compact: true,
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                isAr
                    ? '${booking.seats} مقاعد · ${booking.totalPrice} ر.س'
                    : '${booking.seats} seats · ${booking.totalPrice} SAR',
                style: AppTypography.bodySecondary().copyWith(fontSize: 12.5),
              ),
              if (canCancelBooking)
                OutlinedButton(
                  key: ValueKey('activity_booking_cancel_${booking.id}'),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFFB91C1C),
                    side: const BorderSide(color: Color(0xFFFECACA)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () async {
                    await rides.cancelBooking(
                      bookingId: booking.id,
                      reason: 'passenger_cancelled',
                    );
                  },
                  child: Text(isAr ? 'إلغاء الحجز' : 'Cancel Booking'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionNeededBanner({
    required BuildContext context,
    required BoardProvider board,
    required List<BoardAdModel> eligibleBoardAds,
    required List<WorkRequest> activeSupply,
    required String cleanUid,
    required int pendingRideReqs,
    required int pendingParcelReqs,
    required int pendingBoardOffers,
    required int pendingWorksiteReqs,
    required bool isAr,
  }) {
    final total = pendingRideReqs +
        pendingParcelReqs +
        pendingBoardOffers +
        pendingWorksiteReqs;

    BoardAdModel? firstPendingBoardAd;
    for (final ad in eligibleBoardAds) {
      if (board.pendingOffersCountForAd(ad.id) > 0) {
        firstPendingBoardAd = ad;
        break;
      }
    }

    WorkRequest? firstPendingSupplyReq;
    for (final r in activeSupply) {
      final isReqAction = r.requesterId == cleanUid &&
          ((r.status == WorkRequestStatus.offerReceived && r.offerCount > 0) ||
              r.status == WorkRequestStatus.deliveredPendingConfirmation);
      final isRunnerAction = r.assignedProviderId?.trim() == cleanUid &&
          r.status == WorkRequestStatus.deliveredPendingConfirmation;
      if (isReqAction || isRunnerAction) {
        firstPendingSupplyReq = r;
        break;
      }
    }

    Widget buildChip({
      required Key key,
      required IconData icon,
      required String label,
      required VoidCallback onTap,
    }) {
      return OutlinedButton.icon(
        key: key,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.navy,
          backgroundColor: Colors.white,
          side: BorderSide(color: AppColors.gold.withValues(alpha: 0.55)),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 15, color: AppColors.navy),
        label: Text(
          label,
          style: AppTypography.label(color: AppColors.navy).copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      );
    }

    return Container(
      key: const ValueKey('activity_action_needed_banner'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.notification_important_rounded,
                  size: 18,
                  color: Color(0xFF92400E),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr
                          ? 'تحتاج إجراءك الآن ($total)'
                          : 'Needs Your Action ($total)',
                      style: AppTypography.body(color: AppColors.navy).copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAr
                          ? 'لديك طلبات أو عروض واردة بانتظار قبولك أو رفضك لفتح الخطوة التالية.'
                          : 'Incoming requests or offers are waiting for your explicit approval.',
                      style: AppTypography.bodySecondary().copyWith(
                        fontSize: 12,
                      ),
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
              if (pendingRideReqs > 0)
                buildChip(
                  key: const ValueKey('activity_action_chip_rides'),
                  icon: Icons.directions_car_outlined,
                  label: isAr
                      ? 'طلبات مقاعد ($pendingRideReqs)'
                      : 'Ride Requests ($pendingRideReqs)',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const DriverRequestsScreen(),
                      ),
                    );
                  },
                ),
              if (pendingParcelReqs > 0)
                buildChip(
                  key: const ValueKey('activity_action_chip_parcels'),
                  icon: Icons.inventory_2_outlined,
                  label: isAr
                      ? 'طلبات طرود ($pendingParcelReqs)'
                      : 'Parcel Requests ($pendingParcelReqs)',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const DriverRequestsScreen(),
                      ),
                    );
                  },
                ),
              if (pendingBoardOffers > 0)
                buildChip(
                  key: const ValueKey('activity_action_chip_board'),
                  icon: Icons.campaign_outlined,
                  label: isAr
                      ? 'عروض إعلاناتي ($pendingBoardOffers)'
                      : 'Board Offers ($pendingBoardOffers)',
                  onTap: () {
                    final targetAd = firstPendingBoardAd;
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => targetAd != null
                            ? BoardAdOffersScreen(ad: targetAd)
                            : const MyBoardAdsScreen(),
                      ),
                    );
                  },
                ),
              if (pendingWorksiteReqs > 0)
                buildChip(
                  key: const ValueKey('activity_action_chip_worksite'),
                  icon: Icons.fact_check_outlined,
                  label: isAr
                      ? 'عروض التوريد ($pendingWorksiteReqs)'
                      : 'Worksite Offers ($pendingWorksiteReqs)',
                  onTap: () {
                    final targetReq = firstPendingSupplyReq;
                    if (targetReq != null) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => WorkRequestDetailsScreen(
                            requestId: targetReq.id,
                          ),
                        ),
                      );
                    } else {
                      setState(() => _activityServiceFilter = 3);
                    }
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTripActivityCard({
    required BuildContext context,
    required RidesProvider rides,
    required RideModel ride,
    required bool isPublished,
    required bool isAr,
    required DateTime now,
  }) {
    final booking = !isPublished ? rides.bookingForRide(ride.id) : null;
    final isPending = !isPublished && booking?.status == BookingStatus.pending;
    final isDeclined =
        !isPublished && booking?.status == BookingStatus.cancelled;
    final isBookingCompleted =
        !isPublished && booking?.status == BookingStatus.completed;
    final isStaleInTransit = ride.isStaleInTransitAt(now);
    final isRideExpired =
        (ride.status == 'active' && ride.isExpiredAt(now)) || isStaleInTransit;
    final isPendingMissed = isPending &&
        (isRideExpired ||
            ride.isInTransit ||
            ride.isCompleted ||
            ride.isCancelled);
    final isTerminalOrExpiredTrip = ride.isCompleted ||
        isBookingCompleted ||
        ride.isCancelled ||
        isRideExpired ||
        isPendingMissed;
    final pendingCount =
        isPublished && !isTerminalOrExpiredTrip
            ? rides.pendingBookingsForRide(ride.id).length
            : 0;
    final confirmedCount =
        isPublished ? rides.confirmedBookingsForRide(ride.id).length : 0;

    void openDriverRequests() {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DriverRequestsScreen(ride: ride),
        ),
      );
    }

    void openDriverPreTrip() {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DriverPreTripScreen(ride: ride),
        ),
      );
    }

    void openDriverInTransit() {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DriverInTransitScreen(ride: ride),
        ),
      );
    }

    void openCardTarget() {
      if (isPublished) {
        if (ride.isCompleted || ride.isCancelled || isRideExpired) {
          return;
        }
        if (ride.isInTransit) {
          openDriverInTransit();
        } else if (pendingCount > 0) {
          openDriverRequests();
        } else {
          openDriverPreTrip();
        }
        return;
      }
      if (isDeclined && booking != null) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => BookingResultScreen(
              ride: ride,
              isConfirmed: false,
              totalPrice: booking.totalPrice,
            ),
          ),
        );
        return;
      }
      if (isTerminalOrExpiredTrip) {
        return;
      }
      if (isPending && booking != null) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => BookingWaitingScreen(
              ride: ride,
              seatsCount: booking.seats,
              totalPrice: booking.totalPrice,
            ),
          ),
        );
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ActiveTripScreen(ride: ride)),
      );
    }

    Widget statusBadge;
    if (isPublished) {
      if (ride.isCompleted) {
        statusBadge = MashwarBadge(
          type: BadgeType.verified,
          customLabel: isAr ? 'مكتملة' : 'Completed',
        );
      } else if (ride.isCancelled) {
        statusBadge = MashwarBadge(
          type: BadgeType.rejected,
          customLabel: isAr ? 'ملغاة' : 'Cancelled',
        );
      } else if (isRideExpired) {
        statusBadge = MashwarBadge(
          type: BadgeType.rejected,
          customLabel: isAr ? 'منتهية الموعد' : 'Expired',
        );
      } else if (ride.isInTransit) {
        statusBadge = MashwarBadge(
          type: BadgeType.confirmed,
          customLabel: isAr ? 'جارية الآن' : 'In Transit',
        );
      } else if (pendingCount > 0) {
        statusBadge = MashwarBadge(
          type: BadgeType.pending,
          customLabel: isAr
              ? 'طلب جديد ($pendingCount)'
              : '$pendingCount New Request(s)',
        );
      } else if (ride.remainingSeats <= 0) {
        statusBadge = MashwarBadge(
          type: BadgeType.confirmed,
          customLabel: isAr ? 'مكتمل المقاعد' : 'Full',
        );
      } else {
        statusBadge = MashwarBadge(
          type: BadgeType.confirmed,
          customLabel: ride.acceptsParcels
              ? (isAr
                  ? '${ride.remainingSeats} مقاعد · يقبل طرود'
                  : '${ride.remainingSeats} seats · Parcels')
              : (isAr
                  ? '${ride.remainingSeats} مقاعد'
                  : '${ride.remainingSeats} seats'),
        );
      }
    } else if (ride.isCompleted || isBookingCompleted) {
      statusBadge = MashwarBadge(
        type: BadgeType.verified,
        customLabel: isAr ? 'مكتملة' : 'Completed',
      );
    } else if (ride.isCancelled) {
      statusBadge = MashwarBadge(
        type: BadgeType.rejected,
        customLabel: isAr ? 'ملغاة' : 'Cancelled',
      );
    } else if (isDeclined) {
      final reason = (booking?.cancellationReason ?? '').trim().toLowerCase();
      final isMissed = reason == 'ride_departed' || reason == 'ride_completed';
      final isPassengerCancelled = reason == 'ride_cancelled' ||
          _isPassengerCancelledReason(booking?.cancellationReason);
      statusBadge = MashwarBadge(
        type: BadgeType.rejected,
        customLabel: isMissed
            ? (isAr ? 'منتهية الموعد' : 'Expired')
            : (isPassengerCancelled
                ? (isAr ? 'ملغي' : 'Cancelled')
                : (isAr ? 'مرفوض' : 'Declined')),
      );
    } else if (isRideExpired || isPendingMissed) {
      statusBadge = MashwarBadge(
        type: BadgeType.rejected,
        customLabel: isAr ? 'منتهية الموعد' : 'Expired',
      );
    } else if (ride.isInTransit) {
      statusBadge = MashwarBadge(
        type: BadgeType.confirmed,
        customLabel: isAr ? 'جارية الآن' : 'In Transit',
      );
    } else if (isPending) {
      statusBadge = MashwarBadge(
        type: BadgeType.pending,
        customLabel: isAr ? 'بانتظار الموافقة' : 'Pending',
      );
    } else {
      statusBadge = MashwarBadge(
        type: BadgeType.confirmed,
        customLabel: isAr ? 'مؤكد' : 'Confirmed',
      );
    }

    return MashwarHoverCard(
      key: ValueKey('activity_trip_${ride.id}'),
      borderRadius: BorderRadius.circular(20),
      borderColor: _saudiBorder,
      hoverBorderColor: _saudiNavy.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(18),
      onTap: openCardTarget,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MashwarServicePillarIcon(
                pillar: MashwarServicePillar.sharedTrips,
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
                    _buildActivityCategoryTag(
                      isPublished
                          ? (isAr
                              ? 'رحلتي المنشورة (كابتن)'
                              : 'My Published Trip')
                          : (isAr ? 'مقعد محجوز' : 'Booked Seat'),
                    ),
                    statusBadge,
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          MashwarRouteTimeline(
            from: context.trCity(ride.fromCity),
            to: context.trCity(ride.toCity),
            trailingTop: '${ride.departureDate} · ${ride.departureTime}',
            compact: true,
          ),
          if (isPublished && (pendingCount > 0 || confirmedCount > 0)) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: pendingCount > 0
                    ? const Color(0xFFFFFBEB)
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: pendingCount > 0
                      ? AppColors.gold.withValues(alpha: 0.45)
                      : _navTopBorder,
                ),
              ),
              child: Text(
                isAr
                    ? 'طلبات جديدة: $pendingCount · ركاب مؤكدون: $confirmedCount'
                    : 'New requests: $pendingCount · Confirmed: $confirmedCount',
                style: AppTypography.label(color: AppColors.navy).copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, color: _navTopBorder),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MashwarUserAvatar(
                    avatarUrl: null,
                    fullName: ride.driverName,
                    size: 28,
                    borderWidth: 1.2,
                    borderColor: AppColors.slateBorder,
                    autoCommunityPortrait: true,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${ride.driverName} · ${ride.pricePerSeat} ${isAr ? "ر.س" : "SAR"}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body(color: AppColors.navy)
                          .copyWith(fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  Builder(
                    builder: (btnCtx) {
                      final currentUid = Provider.of<AuthProvider?>(
                        btnCtx,
                        listen: false,
                      )?.user.id.trim();
                      final isOwnDriver = isPublished ||
                          (currentUid != null &&
                              currentUid.isNotEmpty &&
                              ride.driverId?.trim() == currentUid);
                      String? peerId;
                      String peerName = ride.driverName;
                      String? peerPhone = ride.driverPhone.trim().isNotEmpty
                          ? ride.driverPhone.trim()
                          : null;
                      if (isOwnDriver) {
                        final bookings = rides.confirmedBookingsForRide(ride.id);
                        final peerBooking =
                            bookings.isNotEmpty ? bookings.first : null;
                        final candidateId = peerBooking?.passengerId.trim();
                        if (peerBooking != null &&
                            candidateId != null &&
                            candidateId.isNotEmpty &&
                            candidateId != currentUid) {
                          peerId = candidateId;
                          peerName = peerBooking.passengerName.trim().isNotEmpty
                              ? peerBooking.passengerName.trim()
                              : (isAr ? 'الراكب' : 'Passenger');
                          peerPhone =
                              peerBooking.passengerPhone.trim().isNotEmpty
                                  ? peerBooking.passengerPhone.trim()
                                  : null;
                        } else {
                          return const SizedBox.shrink();
                        }
                      } else {
                        peerId = ride.driverId?.trim();
                        if (currentUid != null &&
                            currentUid.isNotEmpty &&
                            peerId == currentUid) {
                          return const SizedBox.shrink();
                        }
                      }
                      if (isPending ||
                          isDeclined ||
                          isTerminalOrExpiredTrip) {
                        return const SizedBox.shrink();
                      }
                      return OutlinedButton.icon(
                        style: _activitySecondaryBtnStyle,
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ChatScreen(
                                driverName: peerName,
                                driverCar: ride.driverCar,
                                driverPhone: peerPhone,
                                tripRoute: '${ride.fromCity} ← ${ride.toCity}',
                                recipientId: peerId,
                                contextType: 'ride',
                                contextId: ride.id,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 15,
                        ),
                        label: Text(isAr ? 'محادثة' : 'Chat'),
                      );
                    },
                  ),
                  if (isPublished &&
                      !ride.isCompleted &&
                      !ride.isCancelled &&
                      !isRideExpired) ...[
                    if (!ride.isInTransit)
                      OutlinedButton(
                        key: ValueKey('activity_trip_cancel_${ride.id}'),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFFB91C1C),
                          side: const BorderSide(color: Color(0xFFFECACA)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 9,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          textStyle: AppTypography.label(
                            color: const Color(0xFFB91C1C),
                          ).copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                        onPressed: () => _confirmCancelPublishedRide(
                          context: context,
                          rides: rides,
                          ride: ride,
                          isAr: isAr,
                        ),
                        child: Text(isAr ? 'إلغاء' : 'Cancel'),
                      ),
                    if (ride.isInTransit)
                      ElevatedButton(
                        key: ValueKey('activity_trip_primary_${ride.id}'),
                        style: _activityPrimaryBtnStyle,
                        onPressed: openDriverInTransit,
                        child: Text(
                          isAr ? 'متابعة الرحلة الجارية' : 'Manage In-Transit',
                        ),
                      )
                    else if (pendingCount > 0) ...[
                      OutlinedButton(
                        key: ValueKey('activity_trip_secondary_${ride.id}'),
                        style: _activitySecondaryBtnStyle,
                        onPressed: openDriverPreTrip,
                        child: Text(
                          isAr ? 'قائمة الركاب والانطلاق' : 'Pre-Trip',
                        ),
                      ),
                      ElevatedButton(
                        key: ValueKey('activity_trip_primary_${ride.id}'),
                        style: _activityPrimaryBtnStyle,
                        onPressed: openDriverRequests,
                        child: Text(
                          isAr
                              ? 'مراجعة الطلبات ($pendingCount)'
                              : 'Review Requests',
                        ),
                      ),
                    ] else ...[
                      OutlinedButton(
                        key: ValueKey('activity_trip_secondary_${ride.id}'),
                        style: _activitySecondaryBtnStyle,
                        onPressed: openDriverRequests,
                        child: Text(
                          isAr ? 'الطلبات الواردة' : 'Requests',
                        ),
                      ),
                      ElevatedButton(
                        key: ValueKey('activity_trip_primary_${ride.id}'),
                        style: _activityPrimaryBtnStyle,
                        onPressed: openDriverPreTrip,
                        child: Text(
                          isAr ? 'قائمة الركاب والانطلاق' : 'Pre-Trip Roster',
                        ),
                      ),
                    ],
                  ] else if (!isPublished &&
                      !isDeclined &&
                      !isTerminalOrExpiredTrip)
                    ElevatedButton(
                      key: ValueKey('activity_trip_primary_${ride.id}'),
                      style: _activityPrimaryBtnStyle,
                      onPressed: openCardTarget,
                      child: Text(
                        isPending
                            ? (isAr ? 'حالة الموافقة' : 'Approval Status')
                            : (isAr ? 'متابعة الرحلة' : 'Track Trip'),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildParcelActivityCard({
    required BuildContext context,
    required ParcelsProvider parcels,
    required AuthProvider auth,
    required ParcelModel parcel,
    required String? uid,
    required bool isAr,
    required DateTime now,
    required bool isLinkedRideClosed,
  }) {
    final cleanUid = (uid ?? auth.user.id).trim();
    final isCarrier = cleanUid.isNotEmpty &&
        parcel.driverId != null &&
        parcel.driverId!.trim() == cleanUid;
    final isDisputedParcel =
        parcel.isDisputed || parcels.isParcelDisputed(parcel.id);
    final isExpiredUnaccepted = parcel.status == ParcelStatusStep.requested &&
        !parcel.isCancelled &&
        !parcel.declinedByCarrier &&
        !isDisputedParcel &&
        (parcel.isExpiredAt(now) || isLinkedRideClosed);
    final isDeclinedOrCancelledOrExpired = parcel.isCancelled ||
        parcel.declinedByCarrier ||
        isExpiredUnaccepted;
    final isDelivered = parcel.status == ParcelStatusStep.delivered;
    final showOtpChips = !isCarrier &&
        !isDisputedParcel &&
        !isDeclinedOrCancelledOrExpired &&
        !isDelivered &&
        parcel.status.index >= ParcelStatusStep.accepted.index;
    final showSenderLockedOtpHint = !isCarrier &&
        !isDisputedParcel &&
        !isDeclinedOrCancelledOrExpired &&
        parcel.status == ParcelStatusStep.requested;
    final deliveryOtp = parcel.deliveryOtp ?? '';

    String roleCategoryLabel;
    if (isCarrier) {
      if (isDisputedParcel) {
        roleCategoryLabel =
            isAr ? 'شحنة قيد المراجعة (ناقل)' : 'Parcel Under Review';
      } else if (isDeclinedOrCancelledOrExpired) {
        roleCategoryLabel =
            isAr ? 'طلب طرد (بصفتك ناقلاً)' : 'Parcel Request (Carrier)';
      } else if (isDelivered) {
        roleCategoryLabel =
            isAr ? 'طرد تم توصيله (ناقل)' : 'Delivered Parcel';
      } else if (parcel.status == ParcelStatusStep.requested) {
        roleCategoryLabel =
            isAr ? 'طلب طرد وارد لك (ناقل)' : 'Incoming Parcel Request';
      } else {
        roleCategoryLabel =
            isAr ? 'طرد قيد النقل (بصفتك ناقلاً)' : 'Carrying Parcel';
      }
    } else {
      roleCategoryLabel = isAr ? 'طرد أرسلته' : 'Sent Parcel';
    }

    String parcelStatusLabel;
    if (isDisputedParcel) {
      parcelStatusLabel = isAr ? 'متنازع عليه' : 'Disputed';
    } else if (parcel.declinedByCarrier) {
      parcelStatusLabel = isAr ? 'مرفوض' : 'Declined';
    } else if (parcel.isCancelled) {
      parcelStatusLabel = isAr ? 'ملغي' : 'Cancelled';
    } else if (isExpiredUnaccepted) {
      parcelStatusLabel = isAr ? 'منتهي الموعد' : 'Expired';
    } else {
      switch (parcel.status) {
        case ParcelStatusStep.requested:
          parcelStatusLabel = isAr ? 'بانتظار الموافقة' : 'Pending';
          break;
        case ParcelStatusStep.accepted:
          parcelStatusLabel = isAr ? 'مقبول' : 'Accepted';
          break;
        case ParcelStatusStep.handedOver:
          parcelStatusLabel = isAr ? 'تم الاستلام' : 'Picked Up';
          break;
        case ParcelStatusStep.inTransit:
          parcelStatusLabel = isAr ? 'في الطريق' : 'In Transit';
          break;
        case ParcelStatusStep.delivered:
          parcelStatusLabel = isAr ? 'تم التسليم' : 'Delivered';
          break;
      }
    }

    void openParcelDetails() {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ParcelTrackingScreen(parcel: parcel),
        ),
      );
    }

    return MashwarHoverCard(
      key: ValueKey('activity_parcel_${parcel.id}'),
      borderRadius: BorderRadius.circular(20),
      borderColor: _saudiBorder,
      hoverBorderColor: _saudiNavy.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(18),
      onTap: openParcelDetails,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MashwarServicePillarIcon(
                pillar: MashwarServicePillar.routeParcels,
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
                    _buildActivityCategoryTag(roleCategoryLabel),
                    MashwarBadge(
                      type: isDisputedParcel || isDeclinedOrCancelledOrExpired
                          ? BadgeType.rejected
                          : (parcel.status == ParcelStatusStep.requested
                              ? BadgeType.pending
                              : (isDelivered
                                  ? BadgeType.verified
                                  : BadgeType.confirmed)),
                      customLabel: parcelStatusLabel,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            parcel.description,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.title(color: AppColors.navy).copyWith(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${context.trRoute(parcel.route)}${parcel.hasAssignedTraveler ? " · ${parcel.driverName}" : ""}',
            style: AppTypography.bodySecondary().copyWith(fontSize: 12.5),
          ),
          if (showSenderLockedOtpHint) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.slateBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.slateBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.lock_clock_outlined,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      isAr
                          ? 'رموز الاستلام والتسليم مقفلة حتى موافقة الناقل'
                          : 'OTP codes locked until carrier accepts',
                      style: AppTypography.label(
                        color: AppColors.textSecondary,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (showOtpChips) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: parcel.pickupOtp));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          isAr
                              ? 'تم نسخ كود الاستلام: ${parcel.pickupOtp}'
                              : 'Pickup OTP copied: ${parcel.pickupOtp}',
                        ),
                        backgroundColor: AppColors.teal,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.slateBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.slateBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.copy_rounded,
                          size: 13,
                          color: AppColors.navy,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isAr
                              ? 'كود الاستلام: ${parcel.pickupOtp}'
                              : 'Pickup OTP: ${parcel.pickupOtp}',
                          style: AppTypography.label(color: AppColors.navy)
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
                if (deliveryOtp.isNotEmpty)
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: deliveryOtp));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isAr
                                ? 'تم نسخ كود التسليم: $deliveryOtp'
                                : 'Delivery OTP copied: $deliveryOtp',
                          ),
                          backgroundColor: AppColors.teal,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.tealSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.teal.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.copy_rounded,
                            size: 13,
                            color: AppColors.teal,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isAr
                                ? 'كود التسليم: $deliveryOtp'
                                : 'Delivery OTP: $deliveryOtp',
                            style: AppTypography.label(color: AppColors.teal)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.slateBorder),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text(
                '${parcel.fee} ${isAr ? "ر.س" : "SAR"}',
                style: AppTypography.body(color: AppColors.navy)
                    .copyWith(fontWeight: FontWeight.w700, fontSize: 14.5),
              ),
              if (isDisputedParcel || isDelivered)
                OutlinedButton(
                  key: ValueKey(
                    isCarrier
                        ? 'activity_parcel_manage_${parcel.id}'
                        : 'activity_parcel_details_${parcel.id}',
                  ),
                  style: _activitySecondaryBtnStyle,
                  onPressed: openParcelDetails,
                  child: Text(isAr ? 'التفاصيل' : 'Details'),
                )
              else if (!isDeclinedOrCancelledOrExpired)
                if (isCarrier && parcel.status == ParcelStatusStep.requested)
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton(
                        key: ValueKey('activity_parcel_details_${parcel.id}'),
                        style: _activitySecondaryBtnStyle,
                        onPressed: openParcelDetails,
                        child: Text(isAr ? 'التفاصيل' : 'Details'),
                      ),
                      OutlinedButton(
                        key: ValueKey('activity_parcel_decline_${parcel.id}'),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFFB91C1C),
                          side: const BorderSide(color: Color(0xFFFECACA)),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          textStyle: AppTypography.label(
                            color: const Color(0xFFB91C1C),
                          ).copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.maybeOf(context);
                          final ok = await parcels.declineParcelRequest(
                            parcelId: parcel.id,
                          );
                          messenger?.showSnackBar(
                            SnackBar(
                              content: Text(
                                ok
                                    ? (isAr
                                        ? 'تم رفض طلب الطرد وإشعار المرسل'
                                        : 'Parcel request declined & sender notified')
                                    : (parcels.lastError ??
                                        (isAr
                                            ? 'تعذر رفض طلب الطرد'
                                            : 'Failed to decline parcel request')),
                              ),
                              backgroundColor: ok
                                  ? AppColors.navy
                                  : const Color(0xFFB91C1C),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        child: Text(isAr ? 'رفض' : 'Decline'),
                      ),
                      ElevatedButton(
                        key: ValueKey('activity_parcel_accept_${parcel.id}'),
                        style: _activityPrimaryBtnStyle,
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.maybeOf(context);
                          final ok = await parcels.acceptParcelRequest(
                            parcel.id,
                            driverName: auth.user.fullName,
                            driverId: cleanUid,
                          );
                          messenger?.showSnackBar(
                            SnackBar(
                              content: Text(
                                ok
                                    ? (isAr
                                        ? 'تم قبول الطرد بنجاح — يمكنك استلامه بكود OTP'
                                        : 'Parcel accepted — ready for OTP pickup')
                                    : (parcels.lastError ??
                                        (isAr
                                            ? 'تعذر قبول طلب الطرد'
                                            : 'Failed to accept parcel request')),
                              ),
                              backgroundColor: ok
                                  ? AppColors.teal
                                  : const Color(0xFFB91C1C),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        child: Text(isAr ? 'قبول' : 'Accept'),
                      ),
                    ],
                  )
                else if (isCarrier)
                  ElevatedButton.icon(
                    key: ValueKey('activity_parcel_manage_${parcel.id}'),
                    style: _activityPrimaryBtnStyle,
                    onPressed: openParcelDetails,
                    icon: const Icon(Icons.qr_code_scanner_rounded, size: 16),
                    label: Text(
                      parcel.status == ParcelStatusStep.delivered
                          ? (isAr ? 'التفاصيل' : 'Details')
                          : (isAr ? 'إدارة التسليم و OTP' : 'Manage Handover'),
                    ),
                  )
                else
                  ElevatedButton.icon(
                    style: _activityPrimaryBtnStyle,
                    onPressed: openParcelDetails,
                    icon: Icon(
                      parcel.status == ParcelStatusStep.requested
                          ? Icons.hourglass_top_rounded
                          : Icons.qr_code_rounded,
                      size: 16,
                    ),
                    label: Text(
                      parcel.status == ParcelStatusStep.requested
                          ? (isAr ? 'حالة الموافقة' : 'View Status')
                          : (isAr ? 'تتبع الطرد و OTP' : 'Track & OTP'),
                    ),
                  ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRouteAdActivityCard({
    required BuildContext context,
    required BoardProvider board,
    required BoardAdModel ad,
    required String? uid,
    required bool isAr,
    required DateTime now,
    required bool isLinkedClosed,
  }) {
    final cleanUid = (uid ?? '').trim();
    final isAuthor = (ad.authorId != null && ad.authorId!.trim().isNotEmpty)
        ? ad.isOwnedBy(cleanUid)
        : board.myAds.any((m) => m.id == ad.id);
    final pendingOffers = isAuthor ? board.pendingOffersCountForAd(ad.id) : 0;

    final offerStatus = (ad.myOfferStatus ?? '').trim().toLowerCase();
    final effectiveOfferStatus =
        offerStatus.isNotEmpty ? offerStatus : 'pending';
    final isAcceptedOfferer = !isAuthor &&
        (effectiveOfferStatus == 'accepted' ||
            (cleanUid.isNotEmpty && ad.acceptedOffererId?.trim() == cleanUid));
    final isCancelledAd = ad.status == BoardAdStatus.cancelled;
    final isMatchedDeal = !isCancelledAd &&
        ad.status == BoardAdStatus.matched &&
        (isAuthor || isAcceptedOfferer);
    final isCompletedDeal = !isCancelledAd &&
        ad.status == BoardAdStatus.completed &&
        (isAuthor || isAcceptedOfferer);
    final isExpiredAd = !isCancelledAd &&
        (ad.status == BoardAdStatus.expired || ad.isExpiredAt(now));
    final hasOtherAcceptedOfferer = !isAcceptedOfferer &&
        ad.acceptedOffererId != null &&
        ad.acceptedOffererId!.trim().isNotEmpty;
    final isClosedOffererAd = !isAuthor &&
        (effectiveOfferStatus == 'rejected' ||
            effectiveOfferStatus == 'declined' ||
            effectiveOfferStatus == 'withdrawn' ||
            isCancelledAd ||
            isExpiredAd ||
            isCompletedDeal ||
            (!isAcceptedOfferer && isLinkedClosed) ||
            hasOtherAcceptedOfferer ||
            (!isAcceptedOfferer &&
                (ad.status == BoardAdStatus.matched ||
                    ad.status == BoardAdStatus.completed)));

    void openAuthorOffers() {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => BoardAdOffersScreen(ad: ad),
        ),
      );
    }

    void openOfferSheet() {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => MakeOfferSheet(ad: ad),
      );
    }

    Widget statusBadge;
    if (isCancelledAd) {
      statusBadge = MashwarBadge(
        type: BadgeType.rejected,
        customLabel: isAr ? 'ملغي' : 'Cancelled',
      );
    } else if (isMatchedDeal) {
      statusBadge = MashwarBadge(
        type: BadgeType.confirmed,
        customLabel: isAr ? 'متطابق' : 'Matched',
      );
    } else if (isCompletedDeal) {
      statusBadge = MashwarBadge(
        type: BadgeType.verified,
        customLabel: isAr ? 'مكتمل' : 'Completed',
      );
    } else if (isAuthor) {
      if (ad.status == BoardAdStatus.completed) {
        statusBadge = MashwarBadge(
          type: BadgeType.verified,
          customLabel: isAr ? 'مكتمل' : 'Completed',
        );
      } else if (isExpiredAd) {
        statusBadge = MashwarBadge(
          type: BadgeType.rejected,
          customLabel: isAr ? 'منتهي الصلاحية' : 'Expired',
        );
      } else if (isLinkedClosed) {
        statusBadge = MashwarBadge(
          type: BadgeType.verified,
          customLabel: isAr ? 'مكتمل' : 'Completed',
        );
      } else if (pendingOffers > 0) {
        statusBadge = MashwarBadge(
          type: BadgeType.pending,
          customLabel: isAr
              ? '$pendingOffers عرض وارد'
              : '$pendingOffers Pending Offer(s)',
        );
      } else {
        statusBadge = MashwarBadge(
          type: BadgeType.confirmed,
          customLabel: ad.displaySubTag(isAr),
        );
      }
    } else if ((isExpiredAd || isLinkedClosed) &&
        !isAcceptedOfferer &&
        effectiveOfferStatus == 'pending' &&
        !hasOtherAcceptedOfferer &&
        ad.status != BoardAdStatus.matched &&
        ad.status != BoardAdStatus.completed) {
      statusBadge = MashwarBadge(
        type: BadgeType.rejected,
        customLabel: isAr ? 'منتهي الصلاحية' : 'Expired',
      );
    } else {
      final isOtherWinner = hasOtherAcceptedOfferer ||
          (!isAcceptedOfferer &&
              (ad.status == BoardAdStatus.matched ||
                  ad.status == BoardAdStatus.completed));
      final offerBadgeType = isAcceptedOfferer
          ? BadgeType.verified
          : (effectiveOfferStatus == 'rejected' ||
                  effectiveOfferStatus == 'declined' ||
                  effectiveOfferStatus == 'withdrawn' ||
                  isOtherWinner
              ? BadgeType.rejected
              : BadgeType.pending);
      final offerBadgeLabel = isAcceptedOfferer
          ? (isAr ? 'مقبول' : 'Accepted')
          : (effectiveOfferStatus == 'rejected' ||
                  effectiveOfferStatus == 'declined' ||
                  isOtherWinner
              ? (isAr ? 'مرفوض' : 'Declined')
              : (effectiveOfferStatus == 'withdrawn'
                  ? (isAr ? 'مسحوب' : 'Withdrawn')
                  : (isAr ? 'بانتظار الموافقة' : 'Pending')));
      statusBadge = MashwarBadge(
        type: offerBadgeType,
        customLabel: offerBadgeLabel,
      );
    }

    final bool isTerminalAuthorAd = isAuthor &&
        (ad.status == BoardAdStatus.completed ||
            isCancelledAd ||
            isExpiredAd ||
            (isLinkedClosed && !isMatchedDeal));
    final VoidCallback? cardTap = isAuthor
        ? (isTerminalAuthorAd ? null : openAuthorOffers)
        : (isClosedOffererAd ? null : openOfferSheet);

    return MashwarHoverCard(
      key: ValueKey('activity_ad_${ad.id}'),
      borderRadius: BorderRadius.circular(20),
      borderColor: _saudiBorder,
      hoverBorderColor: _saudiNavy.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(18),
      onTap: cardTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MashwarServicePillarIcon(
                pillar: MashwarServicePillar.sharedTrips,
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
                    _buildActivityCategoryTag(
                      isAuthor
                          ? (isAr ? 'إعلاني المنشور' : 'My Posted Ad')
                          : (isAr ? 'عرض مرسل مني' : 'My Sent Offer'),
                    ),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        statusBadge,
                        Text(
                          '${(!isAuthor ? ad.myOfferPrice : null) ?? ad.priceOrBudget} ${isAr ? "ر.س" : "SAR"}',
                          style: AppTypography.body(color: AppColors.navy)
                              .copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          MashwarRouteTimeline(
            from: context.trCity(ad.fromCity),
            to: context.trCity(ad.toCity),
            trailingTop: ad.timeText,
            compact: true,
          ),
          const SizedBox(height: 6),
          Text(
            ad.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySecondary().copyWith(fontSize: 12.5),
          ),
          if (isMatchedDeal) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: _navTopBorder),
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton(
                    key: ValueKey('activity_ad_details_${ad.id}'),
                    style: _activitySecondaryBtnStyle,
                    onPressed: isAuthor ? openAuthorOffers : openOfferSheet,
                    child: Text(isAr ? 'التفاصيل' : 'Details'),
                  ),
                  OutlinedButton.icon(
                    key: ValueKey('activity_ad_chat_${ad.id}'),
                    style: _activitySecondaryBtnStyle,
                    onPressed: () {
                      final peerName = isAuthor
                          ? (ad.acceptedOffererName ??
                              (isAr ? 'مقدم العرض' : 'Provider'))
                          : ad.authorName;
                      final peerId =
                          isAuthor ? ad.acceptedOffererId : ad.authorId;
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                            driverName: peerName,
                            driverCar: ad.displaySubTag(isAr),
                            tripRoute: '${ad.fromCity} ← ${ad.toCity}',
                            recipientId: peerId,
                            contextType: 'board',
                            contextId: ad.id,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 15,
                    ),
                    label: Text(isAr ? 'محادثة' : 'Chat'),
                  ),
                  ElevatedButton.icon(
                    key: ValueKey('activity_ad_complete_${ad.id}'),
                    style: _activityPrimaryBtnStyle,
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.maybeOf(context);
                      final ok = await board.completeMatchedAd(
                        ad.id,
                        peerUserId:
                            isAuthor ? ad.acceptedOffererId : ad.authorId,
                        adTitle: ad.route,
                      );
                      messenger?.showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? (isAr
                                    ? 'تم تأكيد التنفيذ ونقل الإعلان للسجل للطرفين'
                                    : 'Marked completed and moved to Past for both parties')
                                : (board.lastError ??
                                    (isAr
                                        ? 'تعذّر إتمام الاتفاق'
                                        : 'Failed to complete deal')),
                          ),
                          backgroundColor:
                              ok ? AppColors.teal : const Color(0xFFB91C1C),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    icon: const Icon(Icons.task_alt_rounded, size: 15),
                    label: Text(isAr ? 'تم التنفيذ' : 'Mark Completed'),
                  ),
                ],
              ),
            ),
          ] else if (isAuthor && !isTerminalAuthorAd) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.slateBorder),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton(
                    key: ValueKey('activity_ad_cancel_${ad.id}'),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFFB91C1C),
                      side: const BorderSide(color: Color(0xFFFECACA)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: AppTypography.label(
                        color: const Color(0xFFB91C1C),
                      ).copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                    onPressed: () => _confirmCancelBoardAd(
                      context: context,
                      board: board,
                      ad: ad,
                      isAr: isAr,
                    ),
                    child: Text(isAr ? 'إلغاء' : 'Cancel'),
                  ),
                  ElevatedButton(
                    key: ValueKey('activity_ad_review_${ad.id}'),
                    style: _activityPrimaryBtnStyle,
                    onPressed: openAuthorOffers,
                    child: Text(isAr ? 'مراجعة العروض' : 'Review Offers'),
                  ),
                ],
              ),
            ),
          ] else if (!isAuthor && !isClosedOffererAd) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.slateBorder),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (isAcceptedOfferer) ...[
                    OutlinedButton(
                      key: ValueKey('activity_ad_details_${ad.id}'),
                      style: _activitySecondaryBtnStyle,
                      onPressed: openOfferSheet,
                      child: Text(isAr ? 'التفاصيل' : 'Details'),
                    ),
                    ElevatedButton.icon(
                      key: ValueKey('activity_ad_chat_${ad.id}'),
                      style: _activityPrimaryBtnStyle,
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ChatScreen(
                              driverName: ad.authorName,
                              driverCar: ad.displaySubTag(isAr),
                              tripRoute: '${ad.fromCity} ← ${ad.toCity}',
                              recipientId: ad.authorId,
                              contextType: 'board',
                              contextId: ad.id,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 15,
                      ),
                      label: Text(isAr ? 'محادثة صاحب الإعلان' : 'Chat'),
                    ),
                  ] else
                    ElevatedButton(
                      key: ValueKey('activity_ad_offer_${ad.id}'),
                      style: _activityPrimaryBtnStyle,
                      onPressed: openOfferSheet,
                      child: Text(
                        isAr ? 'تعديل / متابعة عرضي' : 'View My Offer',
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSupplyActivityCard({
    required BuildContext context,
    required WorksiteProvider worksite,
    required WorkRequest req,
    required String? uid,
    required bool isAr,
    required DateTime now,
  }) {
    final cleanUid = (uid ?? '').trim();
    final isMyReq = cleanUid.isNotEmpty && req.requesterId == cleanUid;
    final isAssignedRunner =
        cleanUid.isNotEmpty && req.assignedProviderId?.trim() == cleanUid;
    final isOffererOnly = !isMyReq && !isAssignedRunner;
    final myOffer = isOffererOnly ? worksite.myOfferForRequest(req.id) : null;
    final myOfferStatus = (myOffer?.status ?? '').trim().toLowerCase();
    final isTerminal = WorkRequestStatusMachine.isTerminal(req.status);
    final isDisputedReq = req.status == WorkRequestStatus.disputed;
    final isExpiredUnassigned = (req.status == WorkRequestStatus.open ||
            req.status == WorkRequestStatus.offerReceived ||
            req.status == WorkRequestStatus.offerSelected) &&
        (req.assignedProviderId == null ||
            req.assignedProviderId!.trim().isEmpty) &&
        req.isExpiredAt(now);
    final selectedOfferId = req.selectedOfferId?.trim() ?? '';
    final isSelectedRunnerOffer = myOffer != null &&
        ((selectedOfferId.isNotEmpty && myOffer.id == selectedOfferId) ||
            myOffer.isSelected);
    final isPendingRunnerOffer = isOffererOnly &&
        !isTerminal &&
        !isExpiredUnassigned &&
        (req.assignedProviderId == null ||
            req.assignedProviderId!.trim().isEmpty) &&
        (req.status == WorkRequestStatus.offerSelected
            ? isSelectedRunnerOffer
            : (myOfferStatus == 'pending' ||
                myOfferStatus == 'accepted' ||
                isSelectedRunnerOffer));
    final isClosedRunnerOffer = isOffererOnly && !isPendingRunnerOffer;

    final areaLabel =
        AppStrings.translateCity(req.municipality, isArabic: isAr);
    final showHandoverReady = !isOffererOnly &&
        !isDisputedReq &&
        (req.status == WorkRequestStatus.deliveredPendingConfirmation ||
            (isMyReq &&
                (req.status == WorkRequestStatus.accepted ||
                    req.status == WorkRequestStatus.inProgress ||
                    req.status == WorkRequestStatus.pickedUp ||
                    req.status == WorkRequestStatus.inTransit)));

    final roleCategoryLabel = isMyReq
        ? (isAr ? 'طلب توريد خاص بي' : 'My Supply Request')
        : (isAssignedRunner
            ? (isAr ? 'مهمة توريد مسندة إليك' : 'Assigned Supply Job')
            : (isAr ? 'عرض توريد مرسل مني' : 'My Supply Offer'));

    Widget statusBadge;
    if (isExpiredUnassigned &&
        (isMyReq ||
            (isOffererOnly &&
                myOfferStatus != 'withdrawn' &&
                myOfferStatus != 'rejected' &&
                myOfferStatus != 'declined'))) {
      statusBadge = MashwarBadge(
        type: BadgeType.rejected,
        customLabel: isAr ? 'منتهي الموعد' : 'Expired',
      );
    } else if (isPendingRunnerOffer) {
      statusBadge = MashwarBadge(
        type: BadgeType.pending,
        customLabel: isAr ? 'بانتظار موافقة المقاول' : 'Pending',
      );
    } else if (isClosedRunnerOffer) {
      statusBadge = MashwarBadge(
        type: BadgeType.rejected,
        customLabel: myOfferStatus == 'withdrawn'
            ? (isAr ? 'مسحوب' : 'Withdrawn')
            : (req.status == WorkRequestStatus.cancelled
                ? (isAr ? 'ملغى' : 'Cancelled')
                : (isAr ? 'مرفوض' : 'Declined')),
      );
    } else if (isMyReq &&
        !isExpiredUnassigned &&
        req.status == WorkRequestStatus.offerReceived &&
        req.offerCount > 0) {
      statusBadge = MashwarBadge(
        type: BadgeType.pending,
        customLabel: isAr
            ? '${req.offerCount} عروض واردة'
            : '${req.offerCount} Offers',
      );
    } else {
      statusBadge = MashwarBadge(
        type: req.status == WorkRequestStatus.completed
            ? BadgeType.verified
            : (req.status == WorkRequestStatus.disputed ||
                    req.status == WorkRequestStatus.cancelled
                ? BadgeType.rejected
                : BadgeType.confirmed),
        customLabel: req.status.label(isArabic: isAr),
      );
    }

    String primaryBtnLabel;
    if (isDisputedReq) {
      primaryBtnLabel = isAr ? 'التفاصيل' : 'Details';
    } else if (isPendingRunnerOffer) {
      primaryBtnLabel = isAr ? 'متابعة عرضي' : 'View Offer';
    } else if (isMyReq &&
        !isExpiredUnassigned &&
        req.status == WorkRequestStatus.offerReceived &&
        req.offerCount > 0) {
      primaryBtnLabel =
          isAr ? 'مراجعة العروض (${req.offerCount})' : 'Review Offers';
    } else if (isAssignedRunner && !isTerminal) {
      primaryBtnLabel = isAr ? 'إدارة المهمة' : 'Manage Job';
    } else {
      primaryBtnLabel = isAr ? 'التفاصيل' : 'Details';
    }

    void openRequestDetails() {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => WorkRequestDetailsScreen(requestId: req.id),
        ),
      );
    }

    return MashwarHoverCard(
      key: ValueKey('activity_card_${req.id}'),
      borderRadius: BorderRadius.circular(20),
      borderColor: _saudiBorder,
      hoverBorderColor: _saudiNavy.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(18),
      onTap: isClosedRunnerOffer ? null : openRequestDetails,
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
                    _buildActivityCategoryTag(roleCategoryLabel),
                    statusBadge,
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            req.title,
            style: AppTypography.title(color: AppColors.navy).copyWith(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          MashwarRouteTimeline(
            from: req.pickupLocation,
            to: '${req.dropoffWorksite} · $areaLabel',
            compact: true,
          ),
          if (!isTerminal &&
              !isDisputedReq &&
              !isExpiredUnassigned &&
              !isOffererOnly) ...[
            const SizedBox(height: 10),
            MashwarWorksiteStatusStepper(
              status: req.status,
              isAr: isAr,
              compact: true,
            ),
          ],
          if (showHandoverReady) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: _navActivePillBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _navActiveTeal.withValues(alpha: 0.28),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    size: 16,
                    color: _navActiveTeal,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      req.status ==
                              WorkRequestStatus.deliveredPendingConfirmation
                          ? (isAr
                              ? (isMyReq
                                  ? 'وصل المزود — افتح التفاصيل لمشاركة رمز التسليم (6 خانات)'
                                  : 'جاهز للإغلاق — أدخل رمز التسليم المكون من 6 خانات')
                              : (isMyReq
                                  ? 'Handover ready — open details to share 6-char code'
                                  : 'Handover ready — enter 6-char code to complete'))
                          : (isAr
                              ? 'رمز التسليم السري نشط في تفاصيل الطلب'
                              : '6-char handover code active in request details'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label(color: AppColors.navy)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, color: _navTopBorder),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text(
                (myOffer != null
                        ? myOffer.proposedFeeMinor
                        : req.effectiveTotalMinor)
                    .format(isArabic: isAr),
                style: AppTypography.body(color: AppColors.navy)
                    .copyWith(fontWeight: FontWeight.w700, fontSize: 14.5),
              ),
              if (!isClosedRunnerOffer)
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (isMyReq)
                      OutlinedButton.icon(
                        key: ValueKey('activity_reorder_${req.id}'),
                        style: _activitySecondaryBtnStyle,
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
                        icon: const Icon(Icons.replay_rounded, size: 15),
                        label: Text(isAr ? 'إعادة طلب' : 'Quick Reorder'),
                      ),
                    ElevatedButton(
                      key: ValueKey('activity_details_${req.id}'),
                      style: _activityPrimaryBtnStyle,
                      onPressed: openRequestDetails,
                      child: Text(primaryBtnLabel),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // TAB 5: حسابي / Account (Clean International Account Hub)
  // ===========================================================================
  Widget _buildInternationalAccountTab({
    required BuildContext context,
    required WorksiteProvider worksite,
    required RidesProvider rides,
    required ParcelsProvider parcels,
    required BoardProvider board,
    required AuthProvider auth,
    required SettingsProvider settings,
  }) {
    final isAr = settings.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;
    final user = auth.user;
    final prov = worksite.providerProfile;
    final uid = worksite.currentUserId ?? user.id;

    final displayName = user.fullName.trim().isNotEmpty
        ? user.fullName.trim()
        : ((user.email != null && user.email!.isNotEmpty)
            ? user.email!
            : (isAr ? 'عضو رفيقك' : 'RAFEEQAK Member'));

    final contactParts = <String>[
      if (user.phone.trim().isNotEmpty) user.phone.trim(),
      if (user.email != null &&
          user.email!.trim().isNotEmpty &&
          user.email!.trim() != displayName)
        user.email!.trim(),
    ];
    final contactSubtitle = contactParts.join(' · ');

    final isVerifiedIdentity = worksite.isApprovedProvider ||
        user.isVerified ||
        user.idVerificationStatus == IdVerificationStatus.verified;
    final statusLabel = prov != null
        ? prov.approvalStatus.label(isArabic: isAr)
        : (isVerifiedIdentity
            ? (isAr ? 'هوية موثّقة' : 'Identity Verified')
            : (isAr ? 'عضو نشط' : 'Active Member'));

    final realRating =
        (prov != null && prov.rating > 0) ? prov.rating : user.rating;
    final myReqCount = uid.isEmpty
        ? 0
        : worksite.allLoadedRequests
            .where((r) => r.requesterId == uid)
            .length;
    final publishedTripsCount = rides.myPublishedRides.length;
    final parcelsCount = parcels.parcels.length;
    final walletLabel =
        '${user.walletBalance.toStringAsFixed(0)} ${isAr ? 'ر.س' : 'SAR'}';

    return Scaffold(
      backgroundColor: canvasBg,
      appBar: AppBar(
        backgroundColor: surfaceBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: borderColor),
        ),
        title: Text(
          isAr ? 'حسابي' : 'Account',
          style: AppTypography.title(
            color: isDark ? Colors.white : _saudiNavy,
          ).copyWith(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: IconButton(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              icon: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: canvasBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Icon(
                  Icons.settings_outlined,
                  color: isDark ? Colors.white : _saudiNavy,
                  size: 20,
                ),
              ),
              tooltip: isAr ? 'الإعدادات' : 'Settings',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
              },
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.space20,
                vertical: AppDimens.space16,
              ),
              child: MashwarFadeSlideIn(
                duration: const Duration(milliseconds: 260),
                offsetY: 8,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Executive Saudi Profile Hero Card (#0A2240 Navy Gradient)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: AlignmentDirectional.topStart,
                          end: AlignmentDirectional.bottomEnd,
                          colors: [
                            _saudiNavy,
                            Color(0xFF12345B),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _saudiGold.withValues(alpha: 0.28),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _saudiNavy.withValues(alpha: 0.18),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              MashwarUserAvatar(
                                key: const ValueKey('account_tab_avatar_btn'),
                                avatarUrl: user.avatarUrl,
                                fullName: displayName,
                                size: 64,
                                borderWidth: 2.0,
                                borderColor: _saudiGold.withValues(alpha: 0.75),
                                showCameraBadge: true,
                                onTap: () =>
                                    pickAndSaveCurrentUserAvatar(context),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            displayName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.title(
                                              color: Colors.white,
                                            ).copyWith(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        if (isVerifiedIdentity) ...[
                                          const SizedBox(width: 6),
                                          const Icon(
                                            Icons.verified_rounded,
                                            color: _navActiveTeal,
                                            size: 18,
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (contactSubtitle.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        contactSubtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.bodySecondary(
                                          color: Colors.white
                                              .withValues(alpha: 0.78),
                                        ).copyWith(fontSize: 12.5),
                                      ),
                                    ],
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 3.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isVerifiedIdentity
                                                ? _navActiveTeal
                                                    .withValues(alpha: 0.25)
                                                : Colors.white
                                                    .withValues(alpha: 0.12),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            border: Border.all(
                                              color: isVerifiedIdentity
                                                  ? _navActiveTeal
                                                      .withValues(alpha: 0.6)
                                                  : Colors.white
                                                      .withValues(alpha: 0.22),
                                            ),
                                          ),
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              statusLabel,
                                              style: AppTypography.label(
                                                color: Colors.white,
                                              ).copyWith(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 3.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _saudiGold
                                                .withValues(alpha: 0.18),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            border: Border.all(
                                              color: _saudiGold
                                                  .withValues(alpha: 0.45),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.star_rounded,
                                                size: 13,
                                                color: _saudiGold,
                                              ),
                                              const SizedBox(width: 3),
                                              Text(
                                                realRating > 0
                                                    ? realRating
                                                        .toStringAsFixed(1)
                                                    : '5.0',
                                                style: AppTypography.label(
                                                  color: Colors.white,
                                                ).copyWith(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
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
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => const WalletScreen(),
                                      ),
                                    );
                                  },
                                  child: Container(
                                    constraints:
                                        const BoxConstraints(minHeight: 44),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: _saudiGold
                                            .withValues(alpha: 0.42),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.account_balance_wallet_rounded,
                                          size: 16,
                                          color: _saudiGold,
                                        ),
                                        const SizedBox(width: 7),
                                        Flexible(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              walletLabel,
                                              style: AppTypography.label(
                                                color: Colors.white,
                                              ).copyWith(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  key: const ValueKey(
                                      'account_edit_profile_btn'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: _saudiNavy,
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
                                        builder: (_) =>
                                            const UserProfileScreen(),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 16,
                                  ),
                                  label: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      isAr ? 'تعديل الملف' : 'Edit Profile',
                                      style: AppTypography.label(
                                        color: _saudiNavy,
                                      ).copyWith(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Divider(
                            height: 1,
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: _buildStatColumn(
                                  '$publishedTripsCount',
                                  isAr ? 'رحلاتي' : 'Trips',
                                  onDark: true,
                                ),
                              ),
                              _buildStatDivider(onDark: true),
                              Expanded(
                                child: _buildStatColumn(
                                  '$parcelsCount',
                                  isAr ? 'طرودي' : 'Parcels',
                                  onDark: true,
                                ),
                              ),
                              _buildStatDivider(onDark: true),
                              Expanded(
                                child: _buildStatColumn(
                                  '$myReqCount',
                                  isAr ? 'التوريد' : 'Supply',
                                  onDark: true,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // 2. Group 1: التوثيق والمركبة / Verification & Vehicle
                    _buildAccountSectionLabel(
                      isAr ? 'التوثيق والمركبة' : 'Verification & Vehicle',
                    ),
                    _buildAccountGroupCard(
                      context,
                      [
                        _buildMenuItem(
                          key: const ValueKey('account_identity_tile'),
                          icon: Icons.verified_user_outlined,
                          iconColor: _navActiveTeal,
                          title: isAr
                              ? 'توثيق الهوية الوطنية / الإقامة'
                              : 'National ID / Iqama Verification',
                          badge: MashwarBadge(
                            type: isVerifiedIdentity
                                ? BadgeType.verified
                                : user.idVerificationStatus ==
                                        IdVerificationStatus.underReview
                                    ? BadgeType.underReview
                                    : user.idVerificationStatus ==
                                            IdVerificationStatus.rejected
                                        ? BadgeType.rejected
                                        : BadgeType.pending,
                            customLabel: isVerifiedIdentity
                                ? (isAr ? 'موثّق' : 'Verified')
                                : user.idVerificationStatus ==
                                        IdVerificationStatus.underReview
                                    ? (isAr ? 'قيد المراجعة' : 'Review')
                                    : user.idVerificationStatus ==
                                            IdVerificationStatus.rejected
                                        ? (isAr ? 'مرفوض' : 'Rejected')
                                        : (isAr ? 'غير موثّق' : 'Pending'),
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const IdVerificationScreen(
                                  isOnboarding: false,
                                ),
                              ),
                            );
                          },
                        ),
                        _buildMenuDivider(),
                        _buildMenuItem(
                          key: const ValueKey('account_vehicle_tile'),
                          icon: Icons.directions_car_filled_outlined,
                          iconColor: _saudiNavy,
                          title: isAr
                              ? 'بيانات مركبتي ورخص القيادة'
                              : 'My Vehicle & Driver Licenses',
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    const VehicleRegistrationScreen(),
                              ),
                            );
                          },
                        ),
                        _buildMenuDivider(),
                        _buildMenuItem(
                          key: const ValueKey('account_provider_profile_tile'),
                          icon: Icons.badge_outlined,
                          iconColor: _navActiveTeal,
                          title: isAr
                              ? 'ملف المزود والمواقع المحفوظة'
                              : 'Provider Profile & Saved Worksites',
                          badge: prov != null
                              ? MashwarBadge(
                                  type: prov.approvalStatus ==
                                          ProviderApprovalStatus.approved
                                      ? BadgeType.verified
                                      : (prov.approvalStatus ==
                                              ProviderApprovalStatus.rejected
                                          ? BadgeType.rejected
                                          : BadgeType.pending),
                                  customLabel:
                                      prov.approvalStatus.label(isArabic: isAr),
                                )
                              : null,
                          trailingText: prov == null &&
                                  worksite.savedWorksites.isNotEmpty
                              ? '${worksite.savedWorksites.length}'
                              : null,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ProviderProfileScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // 3. Group 2: المحفظة والأمان / Wallet & 911 Safety
                    _buildAccountSectionLabel(
                      isAr ? 'المحفظة والأمان' : 'Wallet & Safety',
                    ),
                    _buildAccountGroupCard(
                      context,
                      [
                        _buildMenuItem(
                          key: const ValueKey('account_wallet_tile'),
                          icon: Icons.account_balance_wallet_outlined,
                          iconColor: _navActiveTeal,
                          title: isAr
                              ? 'محفظة رفيقك وطرق الدفع'
                              : 'RAFEEQAK Wallet & Payments',
                          trailingText: walletLabel,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const WalletScreen(),
                              ),
                            );
                          },
                        ),
                        _buildMenuDivider(),
                        _buildMenuItem(
                          key: const ValueKey('account_safety_tile'),
                          icon: Icons.health_and_safety_outlined,
                          iconColor: AppColors.danger,
                          title: isAr
                              ? 'الأمان وجهات الطوارئ 911'
                              : 'Safety & 911 Emergency Contacts',
                          trailingText: isAr ? '911' : 'SOS',
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const EmergencyContactsScreen(),
                              ),
                            );
                          },
                        ),
                        _buildMenuDivider(),
                        _buildMenuItem(
                          key: const ValueKey('account_driver_rides_tile'),
                          icon: Icons.alt_route_rounded,
                          iconColor: _saudiNavy,
                          title: isAr
                              ? 'رحلاتي المنشورة'
                              : 'My Published Trips',
                          trailingText: publishedTripsCount > 0
                              ? '$publishedTripsCount'
                              : null,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const DriverRidesScreen(),
                              ),
                            );
                          },
                        ),
                        _buildMenuDivider(),
                        _buildMenuItem(
                          key: const ValueKey('account_board_ads_tile'),
                          icon: Icons.route_outlined,
                          iconColor: _saudiNavy,
                          title: isAr
                              ? 'طلبات السفر والطرود'
                              : 'Trip & Parcel Requests',
                          trailingText: board.myAds.isNotEmpty
                              ? '${board.myAds.length}'
                              : null,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const MyBoardAdsScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // 4. Group 3: الإعدادات والخصوصية / Settings, Help, Terms & Privacy
                    _buildAccountSectionLabel(
                      isAr ? 'الإعدادات والخصوصية' : 'Settings & Privacy',
                    ),
                    _buildAccountGroupCard(
                      context,
                      [
                        _buildMenuItem(
                          key: const ValueKey('account_settings_tile'),
                          icon: Icons.tune_rounded,
                          iconColor: _saudiNavy,
                          title: isAr
                              ? 'الإعدادات واللغة'
                              : 'Settings & Language',
                          trailingText: isAr ? 'العربية' : 'English',
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const SettingsScreen(),
                              ),
                            );
                          },
                        ),
                        _buildMenuDivider(),
                        _buildMenuItem(
                          key: const ValueKey('account_help_support_tile'),
                          icon: Icons.support_agent_rounded,
                          iconColor: _saudiNavy,
                          title: isAr ? 'المساعدة والدعم' : 'Help & Support',
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const HelpSupportScreen(),
                              ),
                            );
                          },
                        ),
                        _buildMenuDivider(),
                        _buildMenuItem(
                          key: const ValueKey('account_legal_tile'),
                          icon: Icons.description_outlined,
                          iconColor: _saudiNavy,
                          title: isAr
                              ? 'الشروط والخصوصية'
                              : 'Terms & Privacy',
                          onTap: () =>
                              _showPilotLegalDisclaimersSheet(context, isAr),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // 5. Group 4: تسجيل الخروج / Log Out (preserves mvp_logout_btn)
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton.icon(
                        key: const ValueKey('mvp_logout_btn'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.danger,
                          backgroundColor: surfaceBg,
                          side: BorderSide(
                            color: AppColors.danger.withValues(alpha: 0.30),
                            width: 1.0,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: auth.isLoading
                            ? null
                            : () async {
                                final navigator = Navigator.of(context);
                                if (mounted) {
                                  setState(() {
                                    _currentIndex = 0;
                                    _isActiveOrders = true;
                                    _activityServiceFilter = 0;
                                  });
                                }
                                await auth.logout();
                                if (!mounted) return;
                                navigator.pushAndRemoveUntil(
                                  MaterialPageRoute(
                                    builder: (_) => const WelcomeScreen(),
                                  ),
                                  (route) => false,
                                );
                              },
                        icon: auth.isLoading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.danger,
                                ),
                              )
                            : const Icon(
                                Icons.logout_rounded,
                                size: 18,
                                color: AppColors.danger,
                              ),
                        label: Text(
                          isAr ? 'تسجيل الخروج' : 'Log Out',
                          style: AppTypography.body(color: AppColors.danger)
                              .copyWith(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 6. Compact Legal Scope Caption
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () =>
                          _showPilotLegalDisclaimersSheet(context, isAr),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.info_outline_rounded,
                                size: 14,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                AppEnvironment.pilotScopeDisclaimer(
                                  isArabic: isAr,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySmall(
                                  color: const Color(0xFF64748B),
                                ).copyWith(fontSize: 11, height: 1.35),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccountSectionLabel(String text) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 6, end: 6, bottom: 8),
      child: Text(
        text,
        style: AppTypography.label(color: const Color(0xFF64748B)).copyWith(
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _buildAccountGroupCard(BuildContext context, List<Widget> children) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? _saudiSurfaceDark : _saudiSurfaceLight,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isDark ? _saudiBorderDark : _saudiBorder,
          width: 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }

  Widget _buildMenuDivider() {
    return const Divider(
      height: 1,
      thickness: 1,
      indent: 68,
      endIndent: 16,
      color: _saudiBorder,
    );
  }

  Widget _buildStatColumn(String value, String label, {bool onDark = false}) {
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: AppTypography.title(
              color: onDark ? Colors.white : _saudiNavy,
            ).copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: AppTypography.label(
              color: onDark
                  ? Colors.white.withValues(alpha: 0.72)
                  : AppColors.textSecondary,
            ).copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatDivider({bool onDark = false}) {
    return Container(
      width: 1,
      height: 26,
      color: onDark ? Colors.white.withValues(alpha: 0.16) : _saudiBorder,
    );
  }

  Widget _buildMenuItem({
    Key? key,
    required IconData icon,
    required Color iconColor,
    required String title,
    required VoidCallback onTap,
    Widget? badge,
    String? trailingText,
  }) {
    return ListTile(
      key: key,
      onTap: onTap,
      minVerticalPadding: 12,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: _saudiCanvasLight,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _saudiBorder.withValues(alpha: 0.85),
          ),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: AppTypography.body(color: _saudiNavy).copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badge != null) ...[
            badge,
            const SizedBox(width: 6),
          ],
          if (trailingText != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: _saudiCanvasLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _saudiBorder),
              ),
              child: Text(
                trailingText,
                style: AppTypography.label(color: _saudiNavy).copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          const Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: Color(0xFF94A3B8),
          ),
        ],
      ),
    );
  }

  void _showPilotLegalDisclaimersSheet(BuildContext context, bool isAr) {
    final notices = AppEnvironment.allLegalDisclaimers(isArabic: isAr);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppDimens.space20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isAr
                        ? 'الشروط القانونية والإفصاحات التنظيمية'
                        : 'Platform Scope & Legal Disclosures',
                    style: AppTypography.title().copyWith(fontSize: 18),
                  ),
                  const SizedBox(height: 12),
                  ...notices.map(
                    (n) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.slateBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.slateBorder),
                        ),
                        child: Text(
                          n,
                          style: AppTypography.bodySmall(color: AppColors.navy),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  MashwarButton(
                    text: isAr
                        ? 'عرض سياسة الخصوصية والشروط الكاملة'
                        : 'Open Full Legal & Privacy Terms',
                    variant: MashwarButtonVariant.secondary,
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const LegalComplianceScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
