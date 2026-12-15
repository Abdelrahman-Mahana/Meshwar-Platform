import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/alert_banner.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../core/widgets/mashwar_worksite_icons.dart';
import '../../data/models/ride_model.dart';
import '../../data/models/user_model.dart';
import '../../services/mashwar_call_launcher.dart';
import '../../state/auth_provider.dart';
import '../../state/rides_provider.dart';
import '../booking/booking_review_screen.dart';
import '../chat/chat_screen.dart';
import '../parcel/send_parcel_screen.dart';
import 'widgets/ride_route_map_view.dart';

enum RideDetailsState {
  available,
  full,
  cancelled,
  ladiesOnly,
  error,
}

class RideDetailsScreen extends StatefulWidget {
  const RideDetailsScreen({
    super.key,
    required this.ride,
    this.initialState = RideDetailsState.available,
  });

  final RideModel ride;
  final RideDetailsState initialState;

  @override
  State<RideDetailsScreen> createState() => _RideDetailsScreenState();
}

class _RideDetailsScreenState extends State<RideDetailsScreen> {
  static const Color _saudiCanvasLight = Color(0xFFF4F7FB);
  static const Color _saudiCanvasDark = Color(0xFF0A1626);
  static const Color _saudiSurfaceLight = Color(0xFFFFFFFF);
  static const Color _saudiSurfaceDark = Color(0xFF13263E);
  static const Color _saudiNavy = Color(0xFF0A2240);
  static const Color _saudiGold = Color(0xFFF5A524);
  static const Color _saudiBorderLight = Color(0xFFDCE4EE);
  static const Color _saudiBorderDark = Color(0xFF213A58);

  RideModel _resolveLiveRide(RidesProvider rides) {
    final id = widget.ride.id;
    for (final r in rides.allRides) {
      if (r.id == id) return r;
    }
    for (final r in rides.myPublishedRides) {
      if (r.id == id) return r;
    }
    for (final r in rides.bookedRides) {
      if (r.id == id) return r;
    }
    return widget.ride;
  }

  @override
  Widget build(BuildContext context) {
    final rides = context.watch<RidesProvider>();
    final auth = context.watch<AuthProvider>();
    final isAr = context.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

    if (widget.initialState == RideDetailsState.error) {
      return _buildErrorView(isAr);
    }

    final liveRide = _resolveLiveRide(rides);
    final currentUid = auth.user.id.trim();
    final isOwnRide =
        currentUid.isNotEmpty && liveRide.driverId?.trim() == currentUid;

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
          isAr ? 'تفاصيل الرحلة والطرود' : 'Trip & Parcel Details',
          style: AppTypography.title(color: titleColor).copyWith(
            fontSize: 17.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        leading: Padding(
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
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: IconButton(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              tooltip: isAr ? 'مشاركة الرحلة' : 'Share Trip',
              icon: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: canvasBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Icon(
                  Icons.share_outlined,
                  color: titleColor,
                  size: 18,
                ),
              ),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isAr
                          ? 'تم نسخ رابط الرحلة: رفيقك ${liveRide.fromCity} إلى ${liveRide.toCity}'
                          : 'Trip link copied: RAFEEQAK ${liveRide.fromCity} to ${liveRide.toCity}',
                    ),
                    backgroundColor: AppColors.emerald,
                  ),
                );
              },
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 840;
            if (isWide) {
              return _buildWideLayout(
                context,
                rides,
                liveRide,
                auth,
                isOwnRide,
                isAr,
              );
            }
            return _buildMobileLayout(
              context,
              rides,
              liveRide,
              auth,
              isOwnRide,
              isAr,
            );
          },
        ),
      ),
    );
  }

  Widget _buildWideLayout(
    BuildContext context,
    RidesProvider rides,
    RideModel liveRide,
    AuthProvider auth,
    bool isOwnRide,
    bool isAr,
  ) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.space24,
            vertical: AppDimens.space20,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RideRouteMapView(ride: liveRide),
                      const SizedBox(height: AppDimens.space16),
                      _buildTripDetailsContainer(context, liveRide, isAr),
                      const SizedBox(height: AppDimens.space16),
                      _buildCoPassengersCard(isAr),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppDimens.space24),
              Expanded(
                flex: 5,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildStatusBanners(liveRide, auth, isOwnRide, isAr),
                      _buildDriverHeaderCard(context, liveRide, isOwnRide, isAr),
                      const SizedBox(height: AppDimens.space16),
                      _buildSafetyAndShareCard(
                        context,
                        isAr,
                        isDriverVerified: liveRide.isVerified,
                      ),
                      const SizedBox(height: AppDimens.space16),
                      Container(
                        padding: const EdgeInsets.all(AppDimens.space20),
                        decoration: BoxDecoration(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? _saudiSurfaceDark
                              : _saudiSurfaceLight,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                    ? _saudiBorderDark
                                    : _saudiBorderLight,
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
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    isAr ? 'مساهمة المقعد' : 'Seat Contribution',
                                    style: AppTypography.title(
                                      color: Theme.of(context).brightness ==
                                              Brightness.dark
                                          ? Colors.white
                                          : _saudiNavy,
                                    ).copyWith(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _saudiGold.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: _saudiGold.withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '${liveRide.pricePerSeat} ${isAr ? "ر.س" : "SAR"}',
                                      style: AppTypography.title(
                                        color: Theme.of(context).brightness ==
                                                Brightness.dark
                                            ? _saudiGold
                                            : _saudiNavy,
                                      ).copyWith(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 20,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isAr
                                  ? 'المتبقي ${liveRide.remainingSeats} مقاعد متاحة${liveRide.acceptsParcels ? " · توصيل الطرود: ${liveRide.parcelPrice} ر.س" : ""}'
                                  : '${liveRide.remainingSeats} seats left${liveRide.acceptsParcels ? " · Parcels: ${liveRide.parcelPrice} SAR" : ""}',
                              style: AppTypography.bodySmall(
                                color: AppColors.textSecondary,
                              ).copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildDualActionButtons(
                              context,
                              rides,
                              liveRide,
                              auth,
                              isOwnRide,
                              isAr,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              isAr
                                  ? 'الدفع نقداً أو بتحويل مباشر مع المسافر · إلغاء مجاني قبل الموعد'
                                  : 'Cash or direct transfer on handover · Free cancellation prior to departure',
                              style: AppTypography.bodySmall(
                                color: AppColors.textSecondary,
                              ).copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileLayout(
    BuildContext context,
    RidesProvider rides,
    RideModel liveRide,
    AuthProvider auth,
    bool isOwnRide,
    bool isAr,
  ) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.space16,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RideRouteMapView(ride: liveRide),
                    const SizedBox(height: AppDimens.space16),
                    _buildStatusBanners(liveRide, auth, isOwnRide, isAr),
                    _buildDriverHeaderCard(context, liveRide, isOwnRide, isAr),
                    const SizedBox(height: AppDimens.space16),
                    _buildTripDetailsContainer(context, liveRide, isAr),
                    const SizedBox(height: AppDimens.space16),
                    _buildCoPassengersCard(isAr),
                    const SizedBox(height: AppDimens.space16),
                    _buildSafetyAndShareCard(
                      context,
                      isAr,
                      isDriverVerified: liveRide.isVerified,
                    ),
                    const SizedBox(height: AppDimens.space24),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? _saudiSurfaceDark
                    : _saudiSurfaceLight,
                border: Border(
                  top: BorderSide(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? _saudiBorderDark
                        : _saudiBorderLight,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: _saudiNavy.withValues(alpha: 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: _buildDualActionButtons(
                context,
                rides,
                liveRide,
                auth,
                isOwnRide,
                isAr,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBanners(
    RideModel liveRide,
    AuthProvider auth,
    bool isOwnRide,
    bool isAr,
  ) {
    final isCancelled =
        widget.initialState == RideDetailsState.cancelled ||
            liveRide.status == 'cancelled';
    final isNotActive = !isCancelled && liveRide.status != 'active';
    final isExpired = liveRide.isExpiredAt();
    final isFull =
        widget.initialState == RideDetailsState.full || liveRide.isFull;
    final isLadiesOnly =
        widget.initialState == RideDetailsState.ladiesOnly ||
            (liveRide.isLadiesOnly && auth.user.gender != UserGender.female);

    if (isCancelled) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppDimens.space12),
        child: AlertBanner(
          message: isAr
              ? 'قام المسافر بإلغاء هذه الرحلة'
              : 'The traveler cancelled this ride',
          type: AlertBannerType.danger,
        ),
      );
    } else if (isNotActive) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppDimens.space12),
        child: AlertBanner(
          message: isAr
              ? 'هذه الرحلة قيد التنفيذ أو مكتملة ولم تعد متاحة للحجز'
              : 'This ride is already in transit or completed',
          type: AlertBannerType.warning,
        ),
      );
    } else if (isExpired) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppDimens.space12),
        child: AlertBanner(
          message: isAr
              ? 'انتهى موعد انطلاق هذه الرحلة ولم تعد متاحة للحجز'
              : 'This ride\'s departure time has passed',
          type: AlertBannerType.danger,
        ),
      );
    } else if (isOwnRide) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppDimens.space12),
        child: AlertBanner(
          message: isAr
              ? 'هذه رحلتك المنشورة — يمكنك إدارتها من قسم نشاطي'
              : 'This is your published trip — manage it from My Activity',
          type: AlertBannerType.info,
        ),
      );
    } else if (isFull) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppDimens.space12),
        child: AlertBanner(
          message: isAr
              ? 'اكتملت مقاعد الركاب في هذه الرحلة'
              : 'Passenger seats are full for this ride',
          type: AlertBannerType.warning,
        ),
      );
    } else if (isLadiesOnly) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppDimens.space12),
        child: AlertBanner(
          message: isAr
              ? 'مقاعد هذه الرحلة مخصصة للسيدات فقط'
              : 'Seats on this ride are for female passengers only',
          type: AlertBannerType.info,
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildDriverHeaderCard(
    BuildContext context,
    RideModel liveRide,
    bool isOwnRide,
    bool isAr,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

    return MashwarFadeSlideIn(
      duration: const Duration(milliseconds: 280),
      offsetY: 10,
      child: MashwarSectionCard(
        borderRadius: 20,
        backgroundColor: surfaceBg,
        borderColor: borderColor,
        child: Column(
          children: [
            Row(
              children: [
                MashwarUserAvatar(
                  avatarUrl: null,
                  fullName: liveRide.driverName,
                  size: 52,
                  borderWidth: 1.5,
                  borderColor: borderColor,
                  autoCommunityPortrait: true,
                  showVerifiedBadge: liveRide.isVerified,
                ),
                const SizedBox(width: AppDimens.space12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              liveRide.driverName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.title(color: titleColor)
                                  .copyWith(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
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
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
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
                                    '${liveRide.driverRating}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: titleColor,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        liveRide.driverCar,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall(
                          color: AppColors.textSecondary,
                        ).copyWith(fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                liveRide.isVerified
                    ? MashwarBadge(
                        type: BadgeType.verified,
                        customLabel: isAr ? 'مسافر موثق' : 'Verified',
                      )
                    : MashwarBadge(
                        type: BadgeType.pending,
                        customLabel:
                            isAr ? 'غير موثق بعد' : 'Not yet verified',
                      ),
              ],
            ),
            if (!isOwnRide) ...[
              const SizedBox(height: 14),
              MashwarCommunicationBar(
                chatLabel: isAr ? 'محادثة المسافر' : 'Chat Traveler',
                callLabel: isAr ? 'اتصال' : 'Call',
                onChat: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(
                        driverName: liveRide.driverName,
                        driverCar: liveRide.driverCar,
                        driverPhone: liveRide.driverPhone,
                        tripRoute: context.trRoute(
                          '${liveRide.fromCity} ← ${liveRide.toCity}',
                        ),
                        recipientId: liveRide.driverId,
                        contextType: 'ride',
                        contextId: liveRide.id,
                        isPeerVerified: liveRide.isVerified,
                      ),
                    ),
                  );
                },
                onCall: () {
                  MashwarCallLauncher.callPeer(
                    context,
                    peerId: liveRide.driverId ?? '',
                    peerName: liveRide.driverName,
                    peerPhone: liveRide.driverPhone,
                    contextType: 'ride',
                    contextId: liveRide.id,
                    tripRoute: context.trRoute(
                      '${liveRide.fromCity} ← ${liveRide.toCity}',
                    ),
                    isAr: isAr,
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTripDetailsContainer(
    BuildContext context,
    RideModel liveRide,
    bool isAr,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

    return MashwarFadeSlideIn(
      duration: const Duration(milliseconds: 320),
      offsetY: 12,
      child: MashwarSectionCard(
        borderRadius: 20,
        backgroundColor: surfaceBg,
        borderColor: borderColor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: canvasBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: MashwarRouteTimeline(
                from: liveRide.pickupPoint,
                to: liveRide.dropoffPoint,
                trailingTop: liveRide.departureTime,
              ),
            ),
            const SizedBox(height: 12),
            _buildDetailRow(
              label: isAr ? 'موعد الانطلاق' : 'Departure Schedule',
              value:
                  '${context.trDate(liveRide.departureDate)} · ${liveRide.departureTime} (± 15 ${isAr ? "د" : "mins"})',
            ),
            if (liveRide.stopoverCity != null &&
                liveRide.stopoverCity!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              _buildDetailRow(
                label: isAr ? 'محطة المرور' : 'Stopover City',
                value: context.trCity(liveRide.stopoverCity!),
              ),
            ],
            if (liveRide.notes != null &&
                liveRide.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              _buildDetailRow(
                label: isAr ? 'ملاحظات المسافر' : 'Traveler Notes',
                value: liveRide.notes!,
              ),
            ],
            if (liveRide.acceptsParcels) ...[
              Divider(height: 22, color: borderColor),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: canvasBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    const MashwarServicePillarIcon(
                      pillar: MashwarServicePillar.routeParcels,
                      size: 36,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr
                                ? 'يقبل توصيل طرود أو أغراض على طريقه'
                                : 'Accepts Parcels & Items Along Route',
                            style: AppTypography.body(color: titleColor).copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            isAr
                                ? 'رسوم التوصيل: ${liveRide.parcelPrice} ر.س · محمي بكود استلام وتسليم OTP'
                                : 'Delivery fee: ${liveRide.parcelPrice} SAR · OTP-protected handover',
                            style: AppTypography.label(
                              color: AppColors.teal,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDualActionButtons(
    BuildContext context,
    RidesProvider rides,
    RideModel liveRide,
    AuthProvider auth,
    bool isOwnRide,
    bool isAr,
  ) {
    final isCancelled =
        widget.initialState == RideDetailsState.cancelled ||
            liveRide.status == 'cancelled';
    final isNotActive = !isCancelled && liveRide.status != 'active';
    final isExpired = liveRide.isExpiredAt();
    final isFull =
        widget.initialState == RideDetailsState.full || liveRide.isFull;
    final isLadiesOnly =
        widget.initialState == RideDetailsState.ladiesOnly ||
            (liveRide.isLadiesOnly && auth.user.gender != UserGender.female);

    if (isCancelled) {
      return MashwarButton(
        text: isAr ? 'ابحث عن رحلة أخرى' : 'Find another ride',
        onPressed: () => Navigator.of(context).pop(),
      );
    }

    if (isNotActive || isExpired || isOwnRide) {
      return MashwarButton(
        key: const ValueKey('ride_details_book_seat_btn'),
        text: isOwnRide
            ? (isAr ? 'رحلتك الخاصة' : 'Your Own Trip')
            : isExpired
                ? (isAr ? 'انتهى موعد الرحلة' : 'Ride Expired')
                : (isAr ? 'الرحلة مغلقة للحجز' : 'Booking Closed'),
        onPressed: null,
      );
    }

    final parcelBtn = liveRide.acceptsParcels
        ? OutlinedButton.icon(
            key: const ValueKey('ride_details_send_parcel_btn'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _saudiNavy,
              backgroundColor: Colors.white,
              side: const BorderSide(
                color: _saudiBorderLight,
                width: 1.2,
              ),
              minimumSize: const Size(double.infinity, 48),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SendParcelScreen(ride: liveRide),
                ),
              );
            },
            icon: const Icon(
              Icons.inventory_2_outlined,
              size: 18,
              color: _saudiNavy,
            ),
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                isAr
                    ? 'أرسل طرداً / طلباً مع هذا المسافر (${liveRide.parcelPrice} ر.س)'
                    : 'Send a Parcel / Item with Traveler (${liveRide.parcelPrice} SAR)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _saudiNavy,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          )
        : null;

    if (isFull) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MashwarButton(
            key: const ValueKey('ride_details_book_seat_btn'),
            text: isAr ? 'المقاعد مكتملة' : 'Seats Full',
            onPressed: null,
          ),
          if (parcelBtn != null) ...[
            const SizedBox(height: 10),
            parcelBtn,
          ],
        ],
      );
    }

    if (isLadiesOnly) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MashwarButton(
            key: const ValueKey('ride_details_book_seat_btn'),
            text: isAr ? 'المقاعد للسيدات فقط' : 'Seats Ladies Only',
            onPressed: null,
          ),
          if (parcelBtn != null) ...[
            const SizedBox(height: 10),
            parcelBtn,
          ],
        ],
      );
    }

    final seatBtn = MashwarButton(
      key: const ValueKey('ride_details_book_seat_btn'),
      text: isAr
          ? 'حجز مقعد في الرحلة · ${liveRide.pricePerSeat} ر.س'
          : 'Book a Seat · ${liveRide.pricePerSeat} SAR',
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => BookingReviewScreen(ride: liveRide),
          ),
        );
      },
    );

    if (parcelBtn == null) {
      return seatBtn;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        seatBtn,
        const SizedBox(height: 10),
        parcelBtn,
      ],
    );
  }

  Widget _buildErrorView(bool isAr) {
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
        leading: Padding(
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
        ),
        title: Text(
          isAr ? 'تفاصيل الرحلة' : 'Ride Details',
          style: AppTypography.title(color: titleColor)
              .copyWith(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimens.space24),
          child: Column(
            children: [
              const Spacer(flex: 3),
              const Icon(
                Icons.error_outline_rounded,
                size: 64,
                color: AppColors.danger,
              ),
              const SizedBox(height: AppDimens.space16),
              Text(
                isAr ? 'تعذر تحميل الرحلة' : 'Could not load ride',
                style: AppTypography.largeTitle(),
              ),
              const SizedBox(height: AppDimens.space8),
              Text(
                isAr
                    ? 'قد تكون هذه الرحلة محذوفة أو ملغاة'
                    : 'This ride may have been removed or cancelled',
                textAlign: TextAlign.center,
                style: AppTypography.bodySecondary(),
              ),
              const Spacer(flex: 4),
              MashwarButton(
                text: isAr ? 'ابحث عن رحلة أخرى' : 'Find another ride',
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: AppDimens.space24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow({
    required String label,
    required String value,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.label(color: AppColors.navy).copyWith(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTypography.bodySecondary(color: AppColors.textPrimary)
              .copyWith(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ],
    );
  }

  Widget _buildCoPassengersCard(bool isAr) {
    final openSeats = widget.ride.remainingSeats.clamp(0, 4);
    final bookedSeats = (4 - openSeats).clamp(0, 4);
    final isLadies = widget.ride.isLadiesOnly;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

    return MashwarSectionCard(
      borderRadius: 20,
      backgroundColor: surfaceBg,
      borderColor: borderColor,
      padding: const EdgeInsets.all(AppDimens.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.group_outlined,
                size: 18,
                color: titleColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr
                      ? 'من يسافر معك في نفس الرحلة؟'
                      : 'Who is traveling with you?',
                  style: AppTypography.title(color: titleColor).copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.tealSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    isAr
                        ? '$bookedSeats محجوز · $openSeats متاح'
                        : '$bookedSeats Booked · $openSeats Open',
                    style: AppTypography.label(color: AppColors.teal)
                        .copyWith(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildSeatPill(
                  title: bookedSeats >= 1
                      ? (isAr ? 'مقعد محجوز #1' : 'Reserved Seat #1')
                      : (isAr ? 'مقعد متاح' : 'Open Seat'),
                  subtitle: bookedSeats >= 1
                      ? (isAr ? 'حجز مؤكد' : 'Booked passenger')
                      : (isAr ? 'متاح للحجز الآن' : 'Available now'),
                  isOccupied: bookedSeats >= 1,
                  icon: bookedSeats >= 1
                      ? Icons.person_rounded
                      : Icons.airline_seat_recline_normal_rounded,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildSeatPill(
                  title: bookedSeats >= 2
                      ? (isAr ? 'مقعد محجوز #2' : 'Reserved Seat #2')
                      : (isAr ? 'مقعد متاح' : 'Open Seat'),
                  subtitle: bookedSeats >= 2
                      ? (isLadies
                          ? (isAr ? 'حجز سيدات' : 'Ladies booking')
                          : (isAr ? 'حجز مؤكد' : 'Booked passenger'))
                      : (isAr ? 'متاح للحجز' : 'Available'),
                  isOccupied: bookedSeats >= 2,
                  icon: bookedSeats >= 2
                      ? Icons.person_rounded
                      : Icons.airline_seat_recline_normal_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildSeatPill(
                  title: bookedSeats >= 3
                      ? (isAr ? 'مقعد محجوز #3' : 'Reserved Seat #3')
                      : (isAr ? 'مقعد متاح لك' : 'Available Seat'),
                  subtitle: bookedSeats >= 3
                      ? (isAr ? 'حجز مؤكد' : 'Booked passenger')
                      : (isAr ? 'متاح للحجز الآن' : 'Available now'),
                  isOccupied: bookedSeats >= 3,
                  icon: bookedSeats >= 3
                      ? Icons.person_rounded
                      : Icons.airline_seat_recline_normal_rounded,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildSeatPill(
                  title: bookedSeats >= 4
                      ? (isAr ? 'مقعد محجوز #4' : 'Reserved Seat #4')
                      : (isAr ? 'مقعد إضافي' : 'Extra Seat'),
                  subtitle: bookedSeats >= 4
                      ? (isAr ? 'حجز مؤكد' : 'Booked passenger')
                      : (isAr ? 'متاح للحجز' : 'Available'),
                  isOccupied: bookedSeats >= 4,
                  icon: bookedSeats >= 4
                      ? Icons.person_rounded
                      : Icons.airline_seat_recline_normal_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSeatPill({
    required String title,
    required String subtitle,
    required bool isOccupied,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isOccupied ? AppColors.slateBg : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.slateBorder),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: isOccupied ? AppColors.navy : AppColors.tealSurface,
            child: Icon(
              icon,
              size: 14,
              color: isOccupied ? Colors.white : AppColors.teal,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: AppColors.navy,
                    fontFamily: 'Cairo',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color:
                        isOccupied ? AppColors.textSecondary : AppColors.teal,
                    fontWeight:
                        isOccupied ? FontWeight.w500 : FontWeight.w700,
                    fontFamily: 'Cairo',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSafetyAndShareCard(
    BuildContext context,
    bool isAr, {
    required bool isDriverVerified,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

    return MashwarSectionCard(
      borderRadius: 20,
      backgroundColor: surfaceBg,
      borderColor: borderColor,
      padding: const EdgeInsets.all(AppDimens.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isDriverVerified
                    ? Icons.shield_outlined
                    : Icons.info_outline_rounded,
                size: 18,
                color: isDriverVerified ? AppColors.teal : AppColors.warning,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr ? 'الأمان وضمان السفر' : 'Safety & Ride Guarantee',
                  style: AppTypography.title(color: titleColor).copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isDriverVerified
                ? (isAr
                    ? 'هوية المسافر وبيانات المركبة موثقة، وجميع الطرود المرسلة على الطريق محمية بكود الاستلام والتسليم OTP.'
                    : 'Traveler identity and vehicle details are verified, and all route parcels use OTP handover codes.')
                : (isAr
                    ? 'هوية المسافر غير موثقة بعد من الإدارة. تحقق من تفاصيل الرحلة واستخدم كود الاستلام والتسليم OTP عند إرسال الطرود.'
                    : 'Traveler identity is not yet verified by Rafeeqak Ops. Review trip details carefully and use OTP handover codes for route parcels.'),
            style: AppTypography.bodySmall(color: AppColors.textSecondary)
                .copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: titleColor,
              backgroundColor: surfaceBg,
              side: BorderSide(color: borderColor, width: 1.0),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: Icon(
              Icons.share_outlined,
              size: 16,
              color: titleColor,
            ),
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                isAr
                    ? 'مشاركة تفاصيل الرحلة مع عائلتك'
                    : 'Share Trip Details with Family',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    isAr
                        ? 'تم نسخ رسالة تفاصيل الرحلة لمشاركتها'
                        : 'Trip details copied for sharing',
                  ),
                  backgroundColor: _saudiNavy,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
