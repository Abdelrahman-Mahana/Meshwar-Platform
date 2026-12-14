import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_environment.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_embedded_google_map.dart';
import '../../core/widgets/mashwar_google_map_panel.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../data/models/booking_model.dart';
import '../../data/models/ride_model.dart';
import '../../data/services/google_maps_service.dart';
import '../../state/auth_provider.dart';
import '../../state/rides_provider.dart';
import '../booking/booking_waiting_screen.dart';
import '../booking/cancellation_sheet.dart';
import '../../services/mashwar_call_launcher.dart';
import '../chat/chat_screen.dart';
import '../ride_details/widgets/ride_route_map_view.dart';
import '../safety/safety_screens.dart';
import 'rate_trip_screen.dart';

enum TripTrackingPhase {
  preTrip, // قبل الرحلة
  inTransit, // أثناء الرحلة
  completed, // مكتمل
}

class ActiveTripScreen extends StatefulWidget {
  @visibleForTesting
  static Future<bool> Function(Uri uri)? debugUrlLauncher;

  const ActiveTripScreen({
    super.key,
    required this.ride,
    this.initialPhase,
  });

  final RideModel ride;
  final TripTrackingPhase? initialPhase;

  @override
  State<ActiveTripScreen> createState() => _ActiveTripScreenState();
}

class _ActiveTripScreenState extends State<ActiveTripScreen> {
  static const Color _saudiCanvasLight = Color(0xFFF4F7FB);
  static const Color _saudiCanvasDark = Color(0xFF0A1626);
  static const Color _saudiSurfaceLight = Color(0xFFFFFFFF);
  static const Color _saudiSurfaceDark = Color(0xFF13263E);
  static const Color _saudiNavy = Color(0xFF0A2240);
  static const Color _saudiGold = Color(0xFFF5A524);
  static const Color _saudiBorderLight = Color(0xFFDCE4EE);
  static const Color _saudiBorderDark = Color(0xFF213A58);

  late TripTrackingPhase _phase;

  Widget _buildRoundedBackButton(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 10),
      child: IconButton(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        icon: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: canvasBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: titleColor,
            size: 17,
          ),
        ),
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _phase = widget.initialPhase ??
        (widget.ride.status == 'completed'
            ? TripTrackingPhase.completed
            : TripTrackingPhase.preTrip);
  }

  RideModel _resolveLiveRide(BuildContext context) {
    final rides = Provider.of<RidesProvider?>(context);
    if (rides == null) return widget.ride;
    for (final candidate in [
      ...rides.bookedRides,
      ...rides.allRides,
      ...rides.myPublishedRides,
    ]) {
      if (candidate.id == widget.ride.id) {
        return candidate;
      }
    }
    return widget.ride;
  }

  static String _normalizeDialPhone(String raw) {
    final compact = raw.replaceAll(RegExp(r'[\s\-\(\)]'), '').trim();
    if (compact.isEmpty) return '+966552345678';
    if (compact.startsWith('+')) return compact;
    if (compact.startsWith('00966')) return '+${compact.substring(2)}';
    if (compact.length == 10 && compact.startsWith('05')) {
      return '+966${compact.substring(1)}';
    }
    if (compact.length == 9 && compact.startsWith('5')) {
      return '+966$compact';
    }
    if (compact.length == 8 && RegExp(r'^[3567][0-9]{7}$').hasMatch(compact)) {
      return '+966$compact';
    }
    return compact;
  }

  String _buildGoogleMapsDirectionsUrl(RideModel ride) {
    final origin = ride.pickupPoint.trim().isNotEmpty
        ? '${ride.pickupPoint.trim()}, ${ride.fromCity.trim()}, Saudi Arabia'
        : '${ride.fromCity.trim()}, Saudi Arabia';
    final destination = ride.dropoffPoint.trim().isNotEmpty
        ? '${ride.dropoffPoint.trim()}, ${ride.toCity.trim()}, Saudi Arabia'
        : '${ride.toCity.trim()}, Saudi Arabia';
    final buffer = StringBuffer(
      'https://www.google.com/maps/dir/?api=1'
      '&origin=${Uri.encodeComponent(origin)}'
      '&destination=${Uri.encodeComponent(destination)}',
    );
    if (ride.stopoverCity != null && ride.stopoverCity!.trim().isNotEmpty) {
      buffer.write(
        '&waypoints=${Uri.encodeComponent('${ride.stopoverCity!.trim()}, Saudi Arabia')}',
      );
    }
    buffer.write('&travelmode=driving');
    return buffer.toString();
  }

  Future<void> _callDriver(
    BuildContext context,
    RideModel ride,
    bool isAr,
  ) async {
    final override = ActiveTripScreen.debugUrlLauncher;
    if (override != null) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      final dialPath = _normalizeDialPhone(ride.driverPhone);
      final uri = Uri(scheme: 'tel', path: dialPath);
      bool launched = false;
      try {
        launched = await override(uri);
      } catch (_) {
        launched = false;
      }
      if (!launched) {
        messenger?.showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تعذّر فتح تطبيق الهاتف تلقائياً. اتصل بالسائق على $dialPath'
                  : 'Dialer unavailable on this device. Call driver at $dialPath',
            ),
            backgroundColor: AppColors.navy,
          ),
        );
      }
      return;
    }

    await MashwarCallLauncher.callPeer(
      context,
      peerId: ride.driverId ?? '',
      peerName: ride.driverName,
      peerPhone: ride.driverPhone,
      contextType: 'trip',
      contextId: ride.id,
      tripRoute: '${ride.fromCity} ← ${ride.toCity}',
      isAr: isAr,
    );
  }

  Future<void> _openGoogleMapsNavigation(
    BuildContext context,
    RideModel ride,
    bool isAr,
  ) async {
    final override = ActiveTripScreen.debugUrlLauncher;
    if (override != null) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      final url = _buildGoogleMapsDirectionsUrl(ride);
      final uri = Uri.parse(url);
      bool launched = false;
      try {
        launched = await override(uri);
      } catch (_) {
        launched = false;
      }

      if (!launched) {
        await Clipboard.setData(ClipboardData(text: url));
        messenger?.showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تم نسخ رابط الملاحة في Google Maps إلى الحافظة'
                  : 'Google Maps navigation link copied to clipboard',
            ),
            backgroundColor: AppColors.navy,
          ),
        );
      }
      return;
    }

    final effectiveOrigin =
        ride.pickupPoint.trim().isNotEmpty ? ride.pickupPoint : ride.fromCity;
    final effectiveDest =
        ride.dropoffPoint.trim().isNotEmpty ? ride.dropoffPoint : ride.toCity;
    await openMashwarInAppMap(
      context,
      origin: effectiveOrigin,
      destination: effectiveDest,
      stopover: ride.stopoverCity,
      vehicleMode: MashwarMapVehicleMode.trip,
      showTraffic: true,
      enableGps: true,
      navigationMode: true,
      titleAr: 'مسار الرحلة · ${ride.fromCity} ← ${ride.toCity}',
      titleEn: 'Trip Route · ${ride.fromCity} → ${ride.toCity}',
    );
  }

  /// Derives the furthest phase implied by LIVE ride/booking state so the
  /// passenger screen advances automatically when the driver starts/ends the trip.
  TripTrackingPhase? _livePhaseFor(RideModel ride, BookingModel? booking) {
    if (ride.status == 'completed' ||
        booking?.status == BookingStatus.completed) {
      return TripTrackingPhase.completed;
    }
    if (ride.status == 'in_transit' || booking?.status == BookingStatus.active) {
      return TripTrackingPhase.inTransit;
    }
    return null;
  }

  void _completeTrip(BuildContext context, RideModel ride) {
    final rides = Provider.of<RidesProvider?>(context, listen: false);
    final uid = Provider.of<AuthProvider?>(context, listen: false)?.user.id ?? '';
    final isDriver = uid.isNotEmpty && ride.driverId == uid;
    final isLive =
        AppEnvironment.isFirebaseRuntimeActive && !AppEnvironment.useDevMocks;

    if (isDriver) {
      // Driver-owned ride: completes ride + bookings and notifies passengers.
      rides?.completeRide(ride.id);
      setState(() => _phase = TripTrackingPhase.completed);
      return;
    }
    if (!isLive) {
      // Local dev-mock only: keep the in-memory demo flow completing locally.
      rides?.completeRide(ride.id, fallbackRide: ride);
      setState(() => _phase = TripTrackingPhase.completed);
      return;
    }

    // Live passenger: `completeRide` is driver-only — never call it. The driver
    // ends the trip; the passenger simply proceeds to rate it.
    setState(() => _phase = TripTrackingPhase.completed);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RateTripScreen(
          rideId: ride.id,
          driverName: ride.driverName,
          route: context.trRoute('${ride.fromCity} ← ${ride.toCity}'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final ride = _resolveLiveRide(context);
    final liveBooking =
        Provider.of<RidesProvider?>(context)?.bookingForRide(ride.id);
    if (liveBooking != null &&
        (liveBooking.status == BookingStatus.pending ||
            liveBooking.status == BookingStatus.cancelled)) {
      return _buildApprovalGateView(context, ride, liveBooking, isAr);
    }
    final livePhase = _livePhaseFor(ride, liveBooking);
    if (livePhase != null && livePhase.index > _phase.index) {
      _phase = livePhase;
    }
    switch (_phase) {
      case TripTrackingPhase.preTrip:
        return _buildPreTripView(context, ride, isAr);
      case TripTrackingPhase.inTransit:
        return _buildInTransitView(context, ride, isAr);
      case TripTrackingPhase.completed:
        return _buildCompletedView(context, ride, isAr);
    }
  }

  Widget _buildApprovalGateView(
    BuildContext context,
    RideModel ride,
    BookingModel booking,
    bool isAr,
  ) {
    final isDeclined = booking.status == BookingStatus.cancelled;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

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
          isDeclined
              ? (isAr ? 'الطلب مرفوض' : 'Request Declined')
              : (isAr ? 'بانتظار موافقة الكابتن' : 'Awaiting Approval'),
          style: AppTypography.title(color: titleColor)
              .copyWith(fontWeight: FontWeight.w800),
        ),
        leading: _buildRoundedBackButton(context),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimens.space16),
              child: MashwarFadeSlideIn(
                duration: const Duration(milliseconds: 240),
                child: Container(
                  key: const ValueKey('active_trip_approval_gate_card'),
                  padding: const EdgeInsets.all(AppDimens.space20),
                  decoration: BoxDecoration(
                    color: surfaceBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isDeclined ? AppColors.danger : borderColor,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _saudiNavy.withValues(alpha: 0.05),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: isDeclined
                              ? AppColors.dangerBg
                              : AppColors.goldSurface,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isDeclined
                              ? Icons.block_rounded
                              : Icons.hourglass_top_rounded,
                          color: isDeclined
                              ? AppColors.danger
                              : AppColors.goldDark,
                          size: 32,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isDeclined
                          ? (isAr
                              ? 'تم رفض طلب الحجز لهذه الرحلة'
                              : 'Booking Request Declined')
                          : (isAr
                              ? 'التتبع المباشر مغلق حتى موافقة الكابتن'
                              : 'Live Tracking Locked Until Approved'),
                      textAlign: TextAlign.center,
                      style: AppTypography.title().copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isDeclined
                          ? (isAr
                              ? 'لا يمكن بدء التتبع المباشر أو التواصل لطلب مرفوض أو ملغي.'
                              : 'Live tracking and trip handover details are unavailable for declined or cancelled bookings.')
                          : (isAr
                              ? 'يُفتح التتبع المباشر والخريطة ورمز الصعود تلقائياً بمجرد قبول الكابتن لطلبك.'
                              : 'Live map tracking, boarding pass, and trip actions will unlock as soon as the driver approves your request.'),
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySecondary(),
                    ),
                    const SizedBox(height: 16),
                    _buildRow(
                      isAr ? 'المسار' : 'Route',
                      context.trRoute('${ride.fromCity} ← ${ride.toCity}'),
                    ),
                    const SizedBox(height: 20),
                    if (!isDeclined)
                      MashwarButton(
                        key: const ValueKey('active_trip_gate_waiting_btn'),
                        text: isAr
                            ? 'متابعة انتظار الموافقة'
                            : 'Open Waiting Status',
                        onPressed: () {
                          Navigator.of(context).pushReplacement(
                            MashwarPageRoute(
                              builder: (_) => BookingWaitingScreen(
                                ride: ride,
                                seatsCount: booking.seats,
                                totalPrice: booking.totalPrice,
                              ),
                            ),
                          );
                        },
                      )
                    else
                      MashwarButton(
                        key: const ValueKey('active_trip_gate_back_btn'),
                        text: isAr ? 'رجوع' : 'Go Back',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                  ],
                ),
              ),
            ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDriverIdentityCard(RideModel ride, bool isAr) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: _saudiNavy.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          MashwarUserAvatar(
            key: const ValueKey('active_trip_driver_avatar'),
            avatarUrl: null,
            fullName: ride.driverName,
            size: 48,
            borderWidth: 1.5,
            borderColor: borderColor,
            autoCommunityPortrait: true,
            showVerifiedBadge: ride.isVerified,
          ),
          const SizedBox(width: 12),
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
                        style: AppTypography.body(color: titleColor)
                            .copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _saudiGold.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _saudiGold.withValues(alpha: 0.35),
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
                          const SizedBox(width: 2),
                          Text(
                            ride.driverRating.toStringAsFixed(1),
                            style: AppTypography.label(color: titleColor)
                                .copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  ride.driverCar,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySecondary(),
                ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey('active_trip_quick_call_btn'),
            tooltip: isAr ? 'اتصل بالسائق' : 'Call Driver',
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.tealSurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.phone_in_talk_rounded,
                color: AppColors.teal,
                size: 20,
              ),
            ),
            onPressed: () => _callDriver(context, ride, isAr),
          ),
        ],
      ),
    );
  }

  Widget _buildGoogleMapsButton(BuildContext context, RideModel ride, bool isAr) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        key: const ValueKey('active_trip_open_gmaps_btn'),
        style: OutlinedButton.styleFrom(
          foregroundColor: titleColor,
          backgroundColor: surfaceBg,
          side: BorderSide(color: borderColor, width: 1.2),
          minimumSize: const Size(double.infinity, AppDimens.minTouchTarget),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: () => _openGoogleMapsNavigation(context, ride, isAr),
        icon: const Icon(Icons.map_outlined, size: 18, color: AppColors.teal),
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            isAr ? 'تكبير خريطة الملاحة داخل التطبيق' : 'Open Live Map In-App',
            style: AppTypography.button(color: titleColor).copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  // Phase 1: قبل الرحلة
  Widget _buildPreTripView(BuildContext context, RideModel ride, bool isAr) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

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
          isAr ? 'الحجز وتفاصيل الرحلة' : 'Booking & Trip',
          style: AppTypography.title(color: titleColor)
              .copyWith(fontWeight: FontWeight.w800),
        ),
        leading: _buildRoundedBackButton(context),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: TextButton(
              key: const ValueKey('active_trip_live_tab_btn'),
              onPressed: () =>
                  setState(() => _phase = TripTrackingPhase.inTransit),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  isAr ? 'التتبع المباشر' : 'Live Map',
                  style: AppTypography.label(color: AppColors.teal)
                      .copyWith(fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.space16,
                vertical: AppDimens.space12,
              ),
              child: MashwarFadeSlideIn(
                duration: const Duration(milliseconds: 260),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${context.trDate(ride.departureDate)}${isAr ? "، " : ", "}${context.trDate(ride.departureTime)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySecondary(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        MashwarBadge(
                          type: BadgeType.confirmed,
                          customLabel: isAr ? 'مؤكد' : 'Confirmed',
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Executive Navy Countdown Banner
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [_saudiNavy, Color(0xFF173D61)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: _saudiNavy.withValues(alpha: 0.16),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAr ? 'تبدأ الرحلة خلال' : 'Trip starts in',
                                  style: AppTypography.label(
                                    color: AppColors.gold,
                                  ).copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isAr ? '3 ساعات' : '3 Hours',
                                  style: AppTypography.largeTitle(
                                    color: Colors.white,
                                  ).copyWith(fontSize: 26),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  context.trRoute(
                                    '${ride.fromCity} ← ${ride.toCity}',
                                  ),
                                  style: AppTypography.bodySmall(
                                    color: Colors.white.withValues(alpha: 0.85),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          MashwarAssetArt(
                            assetPath: 'assets/images/driver_promo.jpg',
                            width: 68,
                            height: 68,
                            fit: BoxFit.cover,
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Driver Card with MashwarUserAvatar
                    _buildDriverIdentityCard(ride, isAr),
                    const SizedBox(height: 12),

                    // Route Timeline Card
                    Container(
                      padding: const EdgeInsets.all(AppDimens.space16),
                      decoration: BoxDecoration(
                        color: surfaceBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: borderColor),
                        boxShadow: [
                          BoxShadow(
                            color: _saudiNavy.withValues(alpha: 0.04),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: canvasBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: borderColor),
                            ),
                            child: MashwarRouteTimeline(
                              from: ride.pickupPoint.isNotEmpty
                                  ? ride.pickupPoint
                                  : ride.fromCity,
                              to: ride.dropoffPoint.isNotEmpty
                                  ? ride.dropoffPoint
                                  : ride.toCity,
                              compact: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildRow(
                            isAr ? 'تكلفة المقعد' : 'Seat Fare',
                            '${ride.pricePerSeat} ${isAr ? "ر.س" : "SAR"}',
                            isBold: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Live MASHWAR GPS & Turn-by-Turn Map Preview (Pre-Trip)
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: surfaceBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: borderColor),
                        boxShadow: [
                          BoxShadow(
                            color: _saudiNavy.withValues(alpha: 0.04),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: MashwarEmbeddedGoogleMap(
                        key: const ValueKey('active_trip_pretrip_embedded_gmap'),
                        origin: ride.pickupPoint.trim().isNotEmpty
                            ? ride.pickupPoint
                            : ride.fromCity,
                        destination: ride.dropoffPoint.trim().isNotEmpty
                            ? ride.dropoffPoint
                            : ride.toCity,
                        stopover: ride.stopoverCity,
                        vehicleMode: MashwarMapVehicleMode.trip,
                        showTraffic: true,
                        enableGps: true,
                        navigationMode: true,
                        height: 260,
                        borderRadius: 14,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 1-Tap In-App Google Maps Navigation Button
                    _buildGoogleMapsButton(context, ride, isAr),
                    const SizedBox(height: 12),

                    // Start Live Tracking CTA
                    MashwarButton(
                      key: const ValueKey('active_trip_start_live_btn'),
                      text: isAr
                          ? 'بدء تتبع الرحلة المباشر'
                          : 'Start Live Trip Tracking',
                      icon: const Icon(
                        Icons.navigation_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                      onPressed: () =>
                          setState(() => _phase = TripTrackingPhase.inTransit),
                    ),
                    const SizedBox(height: 12),

                    // Communication Bar
                    MashwarCommunicationBar(
                      chatLabel: isAr ? 'محادثة شات' : 'Chat',
                      callLabel: isAr ? 'اتصل بالسائق' : 'Call Driver',
                      shareLabel: isAr ? 'مشاركة الرحلة' : 'Share Ride',
                      onChat: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ChatScreen(
                              driverName: ride.driverName,
                              driverCar: ride.driverCar,
                              driverPhone: ride.driverPhone,
                              tripRoute: context.trRoute(
                                '${ride.fromCity} ← ${ride.toCity}',
                              ),
                              recipientId: ride.driverId,
                              contextType: 'ride',
                              contextId: ride.id,
                            ),
                          ),
                        );
                      },
                      onCall: () => _callDriver(context, ride, isAr),
                      onShare: () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => ShareTripSheet(ride: ride),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        key: const ValueKey('active_trip_cancel_btn'),
                        onPressed: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => CancellationSheet(
                              onCancelled: () {
                                Provider.of<RidesProvider?>(
                                  context,
                                  listen: false,
                                )?.cancelBooking(
                                  bookingId: Provider.of<RidesProvider?>(
                                    context,
                                    listen: false,
                                  )?.bookingForRide(widget.ride.id)?.id,
                                  reason: 'passenger_cancelled',
                                );
                              },
                            ),
                          );
                        },
                        child: Text(
                          isAr ? 'إلغاء الحجز' : 'Cancel Booking',
                          style: AppTypography.button(color: AppColors.danger)
                              .copyWith(fontSize: 14),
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

  // Phase 2: أثناء الرحلة
  Widget _buildInTransitView(BuildContext context, RideModel ride, bool isAr) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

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
          isAr ? 'رحلتك الآن' : 'Your Ride Now',
          style: AppTypography.title(color: titleColor)
              .copyWith(fontWeight: FontWeight.w800),
        ),
        leading: _buildRoundedBackButton(context),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.space16,
                vertical: AppDimens.space12,
              ),
              child: MashwarFadeSlideIn(
                duration: const Duration(milliseconds: 240),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RideRouteMapView(
                      ride: ride,
                      enableGps: true,
                      navigationMode: true,
                    ),
                    const SizedBox(height: 12),

                    // 1-Tap Google Maps Navigation Button
                    _buildGoogleMapsButton(context, ride, isAr),
                    const SizedBox(height: 12),

                    // Driver Card with MashwarUserAvatar
                    _buildDriverIdentityCard(ride, isAr),
                    const SizedBox(height: 12),

                    // ETA & Distance Card
                    Container(
                      padding: const EdgeInsets.all(AppDimens.space16),
                      decoration: BoxDecoration(
                        color: surfaceBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: borderColor),
                        boxShadow: [
                          BoxShadow(
                            color: _saudiNavy.withValues(alpha: 0.04),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    isAr
                                        ? 'الوقت المتوقع للوصول'
                                        : 'Estimated Arrival',
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.label(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    isAr ? '8:45 ص' : '8:45 AM',
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.title(
                                      color: AppColors.teal,
                                    ).copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 32,
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            color: borderColor,
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    isAr
                                        ? 'المسافة المتبقية'
                                        : 'Distance Remaining',
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.label(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    isAr ? '42 كم' : '42 km',
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.title(
                                      color: titleColor,
                                    ).copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Emergency SOS Strip
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.dangerBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.danger.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.shield_outlined,
                            color: AppColors.danger,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isAr
                                  ? 'طوارئ: مشاركة خط السير المباشر أو طلب نجدة 911'
                                  : 'Emergency SOS: Share live route or call 911',
                              style: AppTypography.label(color: _saudiNavy),
                            ),
                          ),
                          TextButton(
                            key: const ValueKey('active_trip_sos_btn'),
                            onPressed: () {
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.white,
                                shape: const RoundedRectangleBorder(
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(24),
                                  ),
                                ),
                                builder: (_) => const EmergencySosSheet(),
                              );
                            },
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                isAr ? 'SOS طوارئ' : 'SOS',
                                style:
                                    AppTypography.label(color: AppColors.danger)
                                        .copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                  MashwarCommunicationBar(
                    chatLabel: isAr ? 'محادثة شات' : 'Chat',
                    callLabel: isAr ? 'اتصل بالسائق' : 'Call Driver',
                    shareLabel: isAr ? 'مشاركة المسار' : 'Share Trip',
                    onChat: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                            driverName: ride.driverName,
                            driverCar: ride.driverCar,
                            driverPhone: ride.driverPhone,
                            tripRoute: context.trRoute(
                              '${ride.fromCity} ← ${ride.toCity}',
                            ),
                            recipientId: ride.driverId,
                            contextType: 'ride',
                            contextId: ride.id,
                          ),
                        ),
                      );
                    },
                    onCall: () => _callDriver(context, ride, isAr),
                    onShare: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => ShareTripSheet(ride: ride),
                      );
                    },
                  ),
                  const SizedBox(height: 14),

                  // Complete Trip CTA -> updates RidesProvider & transitions to completed
                  MashwarButton(
                    key: const ValueKey('active_trip_complete_btn'),
                    text: isAr
                        ? 'وصلت بالسلامة · إنهاء الرحلة'
                        : 'Arrived Safely · Complete Trip',
                    icon: const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 18,
                      color: Colors.white,
                    ),
                    onPressed: () => _completeTrip(context, ride),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Phase 3: الرحلة اكتملت
  Widget _buildCompletedView(BuildContext context, RideModel ride, bool isAr) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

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
          isAr ? 'ملخص الرحلة المكتملة' : 'Completed Trip',
          style: AppTypography.title(color: titleColor)
              .copyWith(fontWeight: FontWeight.w800),
        ),
        leading: _buildRoundedBackButton(context),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(AppDimens.space24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 48).clamp(0.0, 2000.0),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: MashwarFadeSlideIn(
                    duration: const Duration(milliseconds: 260),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: AppColors.tealSurface,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.teal.withValues(alpha: 0.35),
                              width: 1.5,
                            ),
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: AppColors.teal,
                            size: 40,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          isAr ? 'وصلت بالسلامة!' : 'Arrived Safely!',
                          style: AppTypography.largeTitle(),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isAr
                              ? 'رحلتك مع ${ride.driverName.split(' ').first} اكتملت بنجاح.'
                              : 'Your ride with ${ride.driverName.split(' ').first} has completed successfully.',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySecondary(),
                        ),
                        const SizedBox(height: 20),

                        // Completed Trip Summary Card
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppDimens.space16),
                          decoration: BoxDecoration(
                            color: surfaceBg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: borderColor),
                            boxShadow: [
                              BoxShadow(
                                color: _saudiNavy.withValues(alpha: 0.04),
                                blurRadius: 14,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  MashwarUserAvatar(
                                    avatarUrl: null,
                                    fullName: ride.driverName,
                                    size: 42,
                                    borderWidth: 1.5,
                                    borderColor: AppColors.slateBorder,
                                    autoCommunityPortrait: true,
                                    showVerifiedBadge: ride.isVerified,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          ride.driverName,
                                          style: AppTypography.body(
                                            color: AppColors.navy,
                                          ).copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          ride.driverCar,
                                          style: AppTypography.bodySmall(),
                                        ),
                                      ],
                                    ),
                                  ),
                                  MashwarBadge(
                                    type: BadgeType.verified,
                                    customLabel: isAr ? 'مكتملة' : 'Completed',
                                  ),
                                ],
                              ),
                              const Divider(
                                height: 24,
                                color: AppColors.slateBorder,
                              ),
                              _buildRow(
                                isAr ? 'المسار' : 'Route',
                                context.trRoute(
                                  '${ride.fromCity} ← ${ride.toCity}',
                                ),
                              ),
                              const Divider(
                                height: 20,
                                color: AppColors.slateBorder,
                              ),
                              _buildRow(
                                isAr ? 'الإجمالي' : 'Total',
                                '${ride.pricePerSeat} ${isAr ? "ر.س نقداً" : "SAR Cash"}',
                                isBold: true,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        MashwarButton(
                          key: const ValueKey('active_trip_rate_btn'),
                          text: isAr
                              ? 'تقييم السائق والمشوار'
                              : 'Rate Driver & Trip',
                          icon: const Icon(
                            Icons.star_rounded,
                            color: AppColors.gold,
                            size: 20,
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => RateTripScreen(
                                  rideId: ride.id,
                                  driverName: ride.driverName,
                                  route: context.trRoute(
                                    '${ride.fromCity} ← ${ride.toCity}',
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        MashwarButton(
                          text: isAr ? 'احجز رحلة أخرى' : 'Book Another Ride',
                          variant: MashwarButtonVariant.secondary,
                          onPressed: () => Navigator.of(context)
                              .popUntil((route) => route.isFirst),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ReportIssueScreen(),
                              ),
                            );
                          },
                          child: Text(
                            isAr ? 'أبلّغ عن مشكلة' : 'Report an issue',
                            style: AppTypography.bodySecondary(
                              color: AppColors.danger,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(String label, String value, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTypography.label(color: AppColors.textSecondary)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: isBold
                ? AppTypography.body().copyWith(fontWeight: FontWeight.w700)
                : AppTypography.body(),
          ),
        ),
      ],
    );
  }
}
