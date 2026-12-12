import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_environment.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/utils/trip_stop_planner.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_google_map_panel.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../data/models/booking_model.dart';
import '../../data/models/parcel_model.dart';
import '../../data/models/ride_model.dart';
import '../../state/auth_provider.dart';
import '../../state/parcels_provider.dart';
import '../../state/rides_provider.dart';
import '../../state/settings_provider.dart';
import '../board/board_extra_screens.dart';
import '../chat/chat_screen.dart';
import '../safety/safety_screens.dart';
import 'publish_ride_screen.dart';

String _buildGoogleMapsDirectionsUrl({
  required String origin,
  required String destination,
}) {
  final encOrigin = Uri.encodeComponent('${origin.trim()}, Saudi Arabia');
  final encDest = Uri.encodeComponent('${destination.trim()}, Saudi Arabia');
  return 'https://www.google.com/maps/dir/?api=1&origin=$encOrigin&destination=$encDest&travelmode=driving';
}

Future<void> _launchExternalRouteMap(
  BuildContext context, {
  required String origin,
  required String destination,
  required bool isAr,
}) async {
  final cleanOrigin = origin.trim().isNotEmpty ? origin.trim() : 'الرياض';
  final cleanDest = destination.trim().isNotEmpty ? destination.trim() : 'الدمام';
  final override = EmergencySosSheet.debugUrlLauncher;
  if (override != null) {
    final url = _buildGoogleMapsDirectionsUrl(
      origin: cleanOrigin,
      destination: cleanDest,
    );
    await override(Uri.parse(url));
    return;
  }
  await openMashwarInAppMap(
    context,
    origin: cleanOrigin,
    destination: cleanDest,
    titleAr: 'مسار السائق · $cleanOrigin ← $cleanDest',
    titleEn: 'Driver Route · $cleanOrigin → $cleanDest',
  );
}

Future<void> _launchDialerCall(
  BuildContext context, {
  required String rawPhone,
  required String contactName,
  required bool isAr,
}) async {
  final digits = rawPhone.replaceAll(RegExp(r'[^0-9+]'), '');
  final dialable = digits.isEmpty
      ? '+966552345678'
      : (digits.startsWith('+')
          ? digits
          : (digits.length == 8 ? '+966$digits' : '+$digits'));
  final telUri = Uri(scheme: 'tel', path: dialable);
  bool launched = false;
  try {
    launched = await launchUrl(telUri, mode: LaunchMode.externalApplication);
  } catch (_) {
    launched = false;
  }
  if (!launched && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'جاري الاتصال بـ $contactName على $dialable'
              : 'Calling $contactName at $dialable',
        ),
        backgroundColor: AppColors.navy,
      ),
    );
  }
}

String _formatQarInteger(int value) {
  final raw = value.abs().toString();
  final buffer = StringBuffer();
  for (int i = 0; i < raw.length; i++) {
    final posFromEnd = raw.length - i;
    buffer.write(raw[i]);
    if (posFromEnd > 1 && posFromEnd % 3 == 1) {
      buffer.write(',');
    }
  }
  return value < 0 ? '-$buffer' : buffer.toString();
}

String _formatPlannerAmount(double value) {
  final roundedCents = (value * 100).round();
  if (roundedCents % 100 == 0) {
    return _formatQarInteger(roundedCents ~/ 100);
  }
  return value.toStringAsFixed(1);
}

class _DriverCombinedStopPlannerCard extends StatelessWidget {
  final CombinedJourneyPlan plan;
  final bool isAr;

  const _DriverCombinedStopPlannerCard({
    required this.plan,
    required this.isAr,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('driver_combined_stop_planner'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.teal.withValues(alpha: 0.30),
          width: 1.1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.tealSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.teal.withValues(alpha: 0.25),
                  ),
                ),
                child: const Icon(
                  Icons.alt_route_rounded,
                  color: AppColors.teal,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isAr
                      ? 'مخطط المحطات والأرباح المجمّعة'
                      : 'Combined Journey & Multi-Stop Planner',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.title().copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _buildSummaryPill(
                icon: Icons.event_seat_outlined,
                label: isAr
                    ? '${plan.acceptedPassengersSeats}/${plan.totalSeats} مقاعد · ${plan.acceptedParcelsCount} طرود'
                    : '${plan.acceptedPassengersSeats}/${plan.totalSeats} seats · ${plan.acceptedParcelsCount} parcels',
                bgColor: AppColors.slateBg,
                borderColor: AppColors.slateBorder,
                textColor: AppColors.navy,
              ),
              _buildSummaryPill(
                icon: Icons.schedule_rounded,
                label: isAr
                    ? '+${plan.totalExtraMinutes} دقيقة'
                    : '+${plan.totalExtraMinutes} min',
                bgColor: AppColors.goldSurface,
                borderColor: AppColors.gold.withValues(alpha: 0.45),
                textColor: AppColors.goldDark,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.slateBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.slateBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr ? 'إجمالي العائد' : 'Gross Earnings',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(
                          color: AppColors.textSecondary,
                        ).copyWith(fontSize: 11),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAr
                            ? '${_formatPlannerAmount(plan.grossEarningsQar)} ر.س'
                            : '${_formatPlannerAmount(plan.grossEarningsQar)} SAR',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.title(color: AppColors.navy)
                            .copyWith(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.tealSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.teal.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr ? 'الصافي بعد الرسوم' : 'Net Earnings',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(color: AppColors.teal)
                            .copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAr
                            ? '${_formatPlannerAmount(plan.netEarningsQar)} ر.س'
                            : '${_formatPlannerAmount(plan.netEarningsQar)} SAR',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.title(color: AppColors.teal)
                            .copyWith(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.slateBorder),
          const SizedBox(height: 10),
          ...List.generate(plan.stops.length, (idx) {
            final stop = plan.stops[idx];
            final isLast = idx == plan.stops.length - 1;
            final Color accent = stop.isTerminal
                ? AppColors.navy
                : (stop.isParcel ? AppColors.goldDark : AppColors.teal);
            final Color pillBg = stop.isTerminal
                ? AppColors.slateBg
                : (stop.isParcel
                    ? AppColors.goldSurface
                    : AppColors.tealSurface);
            final String typeTag = stop.isTerminal
                ? stop.statusLabel
                : (stop.isParcel
                    ? (isAr ? 'طرد' : 'Parcel')
                    : (isAr ? 'مقعد' : 'Seat'));

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: stop.isTerminal ? AppColors.navy : pillBg,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: accent.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        '${stop.order}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: stop.isTerminal ? Colors.white : accent,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                    if (!isLast)
                      Container(
                        width: 2,
                        height: 26,
                        color: AppColors.slateBorder,
                      ),
                  ],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                stop.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    AppTypography.body(color: AppColors.navy)
                                        .copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: pillBg,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Text(
                                typeTag,
                                style: AppTypography.label(color: accent)
                                    .copyWith(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                stop.isTerminal
                                    ? stop.subtitle
                                    : '${stop.subtitle} · ${stop.statusLabel}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySecondary().copyWith(
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                            if (stop.payoutQar > 0) ...[
                              const SizedBox(width: 6),
                              Text(
                                isAr
                                    ? '+${_formatPlannerAmount(stop.payoutQar)} ر.س'
                                    : '+${_formatPlannerAmount(stop.payoutQar)} SAR',
                                style: AppTypography.label(
                                  color: AppColors.teal,
                                ).copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSummaryPill({
    required IconData icon,
    required String label,
    required Color bgColor,
    required Color borderColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: textColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTypography.label(color: textColor).copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _RouteCompatibilityChipsWrap extends StatelessWidget {
  final TripDetourAssessment assessment;
  final bool isAr;

  const _RouteCompatibilityChipsWrap({
    required this.assessment,
    required this.isAr,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        _buildChip(
          icon: Icons.route_outlined,
          text: assessment.routeChip(isAr: isAr),
          bg: assessment.isOnRoute
              ? AppColors.tealSurface
              : AppColors.warningBg,
          border: assessment.isOnRoute
              ? AppColors.teal.withValues(alpha: 0.28)
              : AppColors.warning.withValues(alpha: 0.30),
          fg: assessment.isOnRoute ? AppColors.teal : AppColors.warning,
        ),
        _buildChip(
          icon: Icons.timer_outlined,
          text: assessment.detourChip(isAr: isAr),
          bg: AppColors.slateBg,
          border: AppColors.slateBorder,
          fg: AppColors.navy,
        ),
        _buildChip(
          icon: Icons.inventory_2_outlined,
          text: assessment.capacityChip(isAr: isAr),
          bg: assessment.fitsCapacity ? AppColors.sand : AppColors.dangerBg,
          border: assessment.fitsCapacity
              ? AppColors.slateBorder
              : AppColors.danger.withValues(alpha: 0.28),
          fg: assessment.fitsCapacity ? AppColors.navy : AppColors.danger,
        ),
      ],
    );
  }

  Widget _buildChip({
    required IconData icon,
    required String text,
    required Color bg,
    required Color border,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: fg),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppTypography.label(color: fg).copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _DriverAnalyticsSnapshot {
  final int monthlyEarningsQar;
  final int completedTrips;
  final int deliveredParcels;
  final double rating;
  final int fuelSavedPercent;

  const _DriverAnalyticsSnapshot({
    required this.monthlyEarningsQar,
    required this.completedTrips,
    required this.deliveredParcels,
    required this.rating,
    required this.fuelSavedPercent,
  });
}

// Page 45: رحلاتي كسائق (Driver Rides Dashboard)
class DriverRidesScreen extends StatefulWidget {
  const DriverRidesScreen({super.key});

  @override
  State<DriverRidesScreen> createState() => _DriverRidesScreenState();
}

class _DriverRidesScreenState extends State<DriverRidesScreen> {
  bool _isUpcoming = true;
  final Set<String> _completedRideIds = <String>{};
  final Set<String> _cancelledRideIds = <String>{};
  int _sessionCompletedEarningsQar = 0;

  _DriverAnalyticsSnapshot _computeAnalytics(BuildContext context, {bool listen = true}) {
    final rides = Provider.of<RidesProvider>(context, listen: listen);
    final parcels = Provider.of<ParcelsProvider?>(context, listen: listen);
    final auth = Provider.of<AuthProvider?>(context, listen: listen);

    final activeOrCompletedPublished = rides.myPublishedRides
        .where((r) => !_cancelledRideIds.contains(r.id) && r.status != 'cancelled')
        .toList();

    final publishedSeatAndParcelQar = activeOrCompletedPublished.fold<int>(
      0,
      (sum, r) {
        final seatsBooked = (4 - r.remainingSeats).clamp(1, 4);
        final parcelContribution = r.acceptsParcels ? r.parcelPrice : 0;
        return sum + (seatsBooked * r.pricePerSeat) + parcelContribution;
      },
    );

    final parcelList = parcels?.parcels ?? const <ParcelModel>[];
    final activeOrDeliveredParcels = parcelList
        .where(
          (p) =>
              p.status == ParcelStatusStep.delivered ||
              p.status == ParcelStatusStep.inTransit ||
              p.status == ParcelStatusStep.handedOver,
        )
        .toList();
    final parcelsFeeQar = activeOrDeliveredParcels.fold<int>(
      0,
      (sum, p) => sum + p.fee,
    );

    final providerCompletedCount = rides.allRides
        .where((r) => r.status == 'completed' || _completedRideIds.contains(r.id))
        .length;
    final userCompletedRides = auth?.user.completedRides ?? 0;
    final completedTrips = (userCompletedRides > 0
            ? userCompletedRides
            : providerCompletedCount) +
        _completedRideIds.length;

    final deliveredInProvider = parcelList
        .where((p) => p.status == ParcelStatusStep.delivered)
        .length;
    final userCompletedParcels = auth?.user.completedParcels ?? 0;
    final deliveredParcels = userCompletedParcels > deliveredInProvider
        ? userCompletedParcels
        : deliveredInProvider;

    final historicalTripsRevenue = completedTrips > activeOrCompletedPublished.length
        ? (completedTrips - activeOrCompletedPublished.length) * 65
        : 0;

    final totalMonthlyQar = publishedSeatAndParcelQar +
        parcelsFeeQar +
        historicalTripsRevenue +
        _sessionCompletedEarningsQar;

    double resolvedRating = auth?.user.rating ?? 0.0;
    if (resolvedRating <= 0 && rides.myPublishedRides.isNotEmpty) {
      final sumRatings = rides.myPublishedRides.fold<double>(
        0.0,
        (sum, r) => sum + r.driverRating,
      );
      resolvedRating = sumRatings / rides.myPublishedRides.length;
    }
    if (resolvedRating <= 0) {
      resolvedRating = 4.8;
    }

    final fuelSavedPct = (45 + (completedTrips * 2) + deliveredParcels).clamp(45, 86);

    return _DriverAnalyticsSnapshot(
      monthlyEarningsQar: totalMonthlyQar,
      completedTrips: completedTrips,
      deliveredParcels: deliveredParcels,
      rating: resolvedRating,
      fuelSavedPercent: fuelSavedPct,
    );
  }

  void _showDriverEarningsAnalyticsSheet(BuildContext context, bool isAr) {
    final rides = Provider.of<RidesProvider>(context, listen: false);
    final parcels = Provider.of<ParcelsProvider?>(context, listen: false);
    final auth = Provider.of<AuthProvider?>(context, listen: false);
    // Reference providers explicitly so analytics always reflect live state
    final _ = (rides.myPublishedRides.length, parcels?.parcels.length ?? 0, auth?.user.id);
    final stats = _computeAnalytics(context, listen: false);
    final formattedEarnings = _formatQarInteger(stats.monthlyEarningsQar);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimens.radiusBottomSheet),
        ),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppDimens.space24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MashwarSheetHeader(
                title: isAr
                    ? 'تقرير أرباح وإحصائيات السائق'
                    : 'Driver Earnings & Trip Analytics',
                subtitle: isAr
                    ? 'ملخص حي محسوب من رحلاتك المنشورة والطرود المسلمة'
                    : 'Live summary computed from your trips and delivered parcels',
                leadingIcon: Icons.bar_chart_rounded,
                onClose: () => Navigator.of(ctx).pop(),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(AppDimens.space16),
                decoration: BoxDecoration(
                  color: AppColors.tealSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.teal.withValues(alpha: 0.28),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr
                          ? 'إجمالي العوائد التشاركية المحسوبة'
                          : 'Computed Shared Mobility Earnings',
                      style: AppTypography.label(color: AppColors.teal).copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAr ? '$formattedEarnings ر.س' : '$formattedEarnings SAR',
                      key: const ValueKey('driver_analytics_earnings_value'),
                      style: AppTypography.largeTitle(color: AppColors.navy).copyWith(
                        fontSize: 27,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isAr
                          ? 'وفّرت نحو ${stats.fuelSavedPercent}% من تكاليف الوقود والتشغيل عبر مشاركة المقاعد والطرود.'
                          : 'Offset ~${stats.fuelSavedPercent}% of fuel & trip costs via shared seats and route parcels.',
                      style: AppTypography.bodySecondary().copyWith(fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricBox(
                      isAr ? 'الرحلات المكتملة' : 'Completed Trips',
                      '${stats.completedTrips}',
                      Icons.directions_car_filled_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricBox(
                      isAr ? 'الطرود المسلمة' : 'Parcels Delivered',
                      '${stats.deliveredParcels}',
                      Icons.inventory_2_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricBox(
                      isAr ? 'تقييم السائق' : 'Driver Rating',
                      '${stats.rating.toStringAsFixed(1)} ★',
                      Icons.star_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              MashwarButton(
                text: isAr ? 'حسناً' : 'Done',
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetricBox(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.slateBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.slateBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 19, color: AppColors.navy),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: AppTypography.title().copyWith(fontSize: 16),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.label(color: AppColors.textSecondary).copyWith(
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }

  void _confirmCancelRide(BuildContext context, RideModel ride, bool isAr) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimens.radiusBottomSheet),
        ),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimens.space24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MashwarSheetHeader(
                title: isAr ? 'إلغاء الرحلة المنشورة؟' : 'Cancel Published Trip?',
                subtitle: isAr
                    ? 'سيتم إشعار أي ركاب مهتمين بإلغاء المسار (${ride.fromCity} ← ${ride.toCity}).'
                    : 'Interested riders on (${ride.fromCity} → ${ride.toCity}) will be notified.',
                onClose: () => Navigator.of(ctx).pop(),
              ),
              const SizedBox(height: 18),
              MashwarButton(
                text: isAr ? 'تأكيد إلغاء الرحلة' : 'Confirm Trip Cancellation',
                variant: MashwarButtonVariant.danger,
                onPressed: () async {
                  final ridesProvider =
                      Provider.of<RidesProvider?>(this.context, listen: false);
                  final messenger = ScaffoldMessenger.maybeOf(this.context);
                  Navigator.of(ctx).pop();
                  final ok =
                      await ridesProvider?.cancelRide(ride.id) ?? true;
                  // A cancelled trip cannot carry the parcels already booked
                  // on it: they go back to the open pool instead of sitting in
                  // Accepted against a trip that no longer exists.
                  if (ok) {
                    final parcelsProvider = Provider.of<ParcelsProvider?>(
                      this.context,
                      listen: false,
                    );
                    await parcelsProvider?.releaseParcelsForRide(
                      ride.id,
                      reason: 'trip_cancelled',
                    );
                  }
                  if (!mounted) return;
                  if (ok) {
                    setState(() {
                      _cancelledRideIds.add(ride.id);
                    });
                    messenger?.showSnackBar(
                      SnackBar(
                        content: Text(
                          isAr
                              ? 'تم إلغاء الرحلة بنجاح'
                              : 'Trip cancelled successfully',
                        ),
                        backgroundColor: AppColors.danger,
                      ),
                    );
                  } else {
                    messenger?.showSnackBar(
                      SnackBar(
                        content: Text(
                          ridesProvider?.lastError ??
                              (isAr
                                  ? 'تعذّر إلغاء الرحلة'
                                  : 'Failed to cancel trip'),
                        ),
                        backgroundColor: AppColors.danger,
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 8),
              MashwarButton(
                text: isAr ? 'تراجع' : 'Keep Trip Active',
                variant: MashwarButtonVariant.secondary,
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final ridesProvider = context.watch<RidesProvider>();
    final analytics = _computeAnalytics(context);
    final formattedMonthly = _formatQarInteger(analytics.monthlyEarningsQar);

    final authUid = context.watch<AuthProvider?>()?.user.id.trim() ?? '';
    final now = DateTime.now();
    bool isDriverRidePast(RideModel r) =>
        r.status == 'completed' ||
        r.status == 'cancelled' ||
        (r.status == 'active' && r.isExpiredAt(now)) ||
        r.isStaleInTransitAt(now) ||
        _completedRideIds.contains(r.id) ||
        _cancelledRideIds.contains(r.id);

    final upcomingRides = ridesProvider.myPublishedRides
        .where((r) => !isDriverRidePast(r))
        .toList();

    final pastRides = <RideModel>[
      ...ridesProvider.myPublishedRides.where(isDriverRidePast),
      ...ridesProvider.allRides.where(
        (r) =>
            authUid.isNotEmpty &&
            r.driverId?.trim() == authUid &&
            isDriverRidePast(r) &&
            !ridesProvider.myPublishedRides.any((p) => p.id == r.id),
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.slateBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.slateBorder),
        ),
        leading: IconButton(
          tooltip: isAr ? 'رجوع' : 'Back',
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.navy,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isAr ? 'رحلاتي كسائق' : 'My Driver Trips',
          style: AppTypography.title(),
        ),
        actions: [
          IconButton(
            key: const ValueKey('driver_analytics_btn'),
            icon: const Icon(Icons.bar_chart_rounded, color: AppColors.navy),
            tooltip: isAr ? 'أرباحي وإحصائياتي' : 'Earnings & Analytics',
            onPressed: () => _showDriverEarningsAnalyticsSheet(context, isAr),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.space16),
              child: Column(
                children: [
                  // Driver Live Computed Earnings Summary Banner
                  MashwarFadeSlideIn(
                    child: InkWell(
                      key: const ValueKey('driver_earnings_banner'),
                      borderRadius: BorderRadius.circular(14),
                      onTap: () =>
                          _showDriverEarningsAnalyticsSheet(context, isAr),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.slateBorder),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.tealSurface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.teal.withValues(alpha: 0.25),
                                ),
                              ),
                              child: const Icon(
                                Icons.insights_rounded,
                                color: AppColors.teal,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isAr
                                        ? 'عوائدك المحسوبة: $formattedMonthly ر.س'
                                        : 'Computed Earnings: $formattedMonthly SAR',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.body(color: AppColors.navy)
                                        .copyWith(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  Text(
                                    isAr
                                        ? '${analytics.completedTrips} رحلة مكتملة · ${analytics.deliveredParcels} طرود · ${analytics.rating.toStringAsFixed(1)} ★'
                                        : '${analytics.completedTrips} trips · ${analytics.deliveredParcels} parcels · ${analytics.rating.toStringAsFixed(1)} ★',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.label(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.navy,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Segmented switch
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.slateBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _isUpcoming = true),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: _isUpcoming
                                    ? AppColors.navy
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                isAr
                                    ? 'قادمة (${upcomingRides.length})'
                                    : 'Upcoming (${upcomingRides.length})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.label(
                                  color:
                                      _isUpcoming ? Colors.white : AppColors.navy,
                                ).copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _isUpcoming = false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: !_isUpcoming
                                    ? AppColors.navy
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                isAr
                                    ? 'سابقة (${pastRides.length})'
                                    : 'Past (${pastRides.length})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.label(
                                  color: !_isUpcoming
                                      ? Colors.white
                                      : AppColors.navy,
                                ).copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppDimens.space14),

                  Expanded(
                    child: _isUpcoming
                        ? (upcomingRides.isEmpty
                            ? Center(
                                child: Text(
                                  isAr
                                      ? 'لا توجد رحلات قادمة حالياً. انشر رحلتك الجديدة أدناه.'
                                      : 'No upcoming driver trips. Post a new ride below.',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.bodySecondary(),
                                ),
                              )
                            : ListView.separated(
                                itemCount: upcomingRides.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, idx) {
                                  final ride = upcomingRides[idx];
                                  final isInTransit =
                                      ride.status == 'in_transit';
                                  return _buildTripCard(
                                    context: context,
                                    fromCity: context.trCity(ride.fromCity),
                                    toCity: context.trCity(ride.toCity),
                                    rawOrigin: ride.fromCity,
                                    rawDest: ride.toCity,
                                    date:
                                        '${context.trDate(ride.departureDate)} · ${ride.departureTime}',
                                    stats: isAr
                                        ? '${ride.remainingSeats} مقاعد متاحة · ${ride.pricePerSeat} ر.س/مقعد'
                                        : '${ride.remainingSeats} seats left · ${ride.pricePerSeat} SAR/seat',
                                    badge: isInTransit
                                        ? (isAr ? 'جارية الآن' : 'In Transit')
                                        : (isAr ? 'منشورة' : 'Open'),
                                    badgeType: isInTransit
                                        ? BadgeType.newBadge
                                        : BadgeType.success,
                                    isAr: isAr,
                                    onTap: isInTransit
                                        ? null
                                        : () {
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    DriverRequestsScreen(
                                                  ride: ride,
                                                ),
                                              ),
                                            );
                                          },
                                    onRoster: isInTransit
                                        ? null
                                        : () {
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    DriverPreTripScreen(
                                                  ride: ride,
                                                ),
                                              ),
                                            );
                                          },
                                    onFollow: isInTransit
                                        ? () {
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    DriverInTransitScreen(
                                                  ride: ride,
                                                ),
                                              ),
                                            );
                                          }
                                        : null,
                                    onReschedule: isInTransit
                                        ? null
                                        : () {
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    RescheduleRideScreen(
                                                  ride: ride,
                                                ),
                                              ),
                                            );
                                          },
                                    onCancel: isInTransit
                                        ? null
                                        : () => _confirmCancelRide(
                                              context,
                                              ride,
                                              isAr,
                                            ),
                                  );
                                },
                              ))
                        : (pastRides.isEmpty
                            ? Center(
                                child: Text(
                                  isAr
                                      ? 'لا توجد رحلات سابقة مسجلة'
                                      : 'No past trips recorded yet',
                                  style: AppTypography.bodySecondary(),
                                ),
                              )
                            : ListView.separated(
                                itemCount: pastRides.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (context, idx) {
                                  final ride = pastRides[idx];
                                  final isCancelled =
                                      ride.status == 'cancelled' ||
                                          _cancelledRideIds.contains(ride.id);
                                  final isExpired = !isCancelled &&
                                      ride.status == 'active' &&
                                      ride.isExpiredAt();
                                  return _buildTripCard(
                                    context: context,
                                    fromCity: context.trCity(ride.fromCity),
                                    toCity: context.trCity(ride.toCity),
                                    rawOrigin: ride.fromCity,
                                    rawDest: ride.toCity,
                                    date:
                                        '${context.trDate(ride.departureDate)} · ${ride.departureTime}',
                                    stats: isCancelled
                                        ? (isAr ? 'تم إلغاء الرحلة' : 'Cancelled')
                                        : isExpired
                                            ? (isAr
                                                ? 'انتهى موعد الانطلاق دون بدء الرحلة'
                                                : 'Departure time passed')
                                            : (isAr
                                                ? 'مكتملة بنجاح · ${ride.pricePerSeat} ر.س/مقعد'
                                                : 'Completed · ${ride.pricePerSeat} SAR/seat'),
                                    badge: isCancelled
                                        ? (isAr ? 'ملغاة' : 'Cancelled')
                                        : isExpired
                                            ? (isAr ? 'منتهية الموعد' : 'Expired')
                                            : (isAr ? 'مكتملة' : 'Completed'),
                                    badgeType: (isCancelled || isExpired)
                                        ? BadgeType.rejected
                                        : BadgeType.success,
                                    isAr: isAr,
                                  );
                                },
                              )),
                  ),

                  const SizedBox(height: 10),

                  // Publish CTA at bottom
                  MashwarButton(
                    key: const ValueKey('driver_publish_ride_btn'),
                    text: isAr ? 'انشر رحلة جديدة' : 'Post New Ride',
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PublishRideScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTripCard({
    required BuildContext context,
    required String fromCity,
    required String toCity,
    required String rawOrigin,
    required String rawDest,
    required String date,
    required String stats,
    required String badge,
    required BadgeType badgeType,
    required bool isAr,
    VoidCallback? onTap,
    VoidCallback? onRoster,
    VoidCallback? onFollow,
    VoidCallback? onReschedule,
    VoidCallback? onComplete,
    VoidCallback? onCancel,
  }) {
    return MashwarFadeSlideIn(
      offsetY: 8,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(AppDimens.space16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.slateBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: MashwarRouteTimeline(
                      from: fromCity,
                      to: toCity,
                      compact: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  MashwarBadge(type: badgeType, customLabel: badge),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                date,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySecondary().copyWith(fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                stats,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.label(color: AppColors.teal).copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.slateBorder),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (onTap != null)
                    SizedBox(
                      height: 36,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: onTap,
                        icon: const Icon(Icons.people_outline_rounded, size: 15),
                        label: Text(
                          isAr ? 'الطلبات' : 'Requests',
                          style: AppTypography.label(color: Colors.white)
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  if (onRoster != null)
                    SizedBox(
                      height: 36,
                      child: ElevatedButton.icon(
                        key: const ValueKey('driver_trip_roster_start_btn'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.teal,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: onRoster,
                        icon: const Icon(Icons.playlist_add_check_rounded,
                            size: 16),
                        label: Text(
                          isAr ? 'قائمة الركاب والانطلاق' : 'Roster & Start',
                          style: AppTypography.label(color: Colors.white)
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  if (onFollow != null)
                    SizedBox(
                      height: 36,
                      child: ElevatedButton.icon(
                        key: const ValueKey('driver_trip_follow_btn'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.teal,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: onFollow,
                        icon: const Icon(Icons.navigation_rounded, size: 16),
                        label: Text(
                          isAr ? 'متابعة الرحلة' : 'Follow Trip',
                          style: AppTypography.label(color: Colors.white)
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  SizedBox(
                    height: 36,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.navy,
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: AppColors.slateBorder),
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => _launchExternalRouteMap(
                        context,
                        origin: rawOrigin,
                        destination: rawDest,
                        isAr: isAr,
                      ),
                      icon: const Icon(
                        Icons.map_outlined,
                        size: 15,
                        color: AppColors.teal,
                      ),
                      label: Text(
                        isAr ? 'خريطة المسار' : 'Google Maps',
                        style: AppTypography.label(color: AppColors.navy)
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  if (onReschedule != null)
                    SizedBox(
                      height: 36,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.navy,
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: AppColors.slateBorder),
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: onReschedule,
                        icon: const Icon(
                          Icons.schedule_rounded,
                          size: 15,
                          color: AppColors.navy,
                        ),
                        label: Text(
                          isAr ? 'تعديل الموعد' : 'Reschedule',
                          style: AppTypography.label(color: AppColors.navy)
                              .copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  if (onComplete != null)
                    SizedBox(
                      height: 36,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.teal,
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: AppColors.slateBorder),
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: onComplete,
                        icon: const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 15,
                          color: AppColors.teal,
                        ),
                        label: Text(
                          isAr ? 'إتمام' : 'Complete',
                          style: AppTypography.label(color: AppColors.teal)
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  if (onCancel != null)
                    SizedBox(
                      height: 36,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.danger,
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: AppColors.slateBorder),
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: onCancel,
                        child: Text(
                          isAr ? 'إلغاء' : 'Cancel',
                          style: AppTypography.label(color: AppColors.danger)
                              .copyWith(fontWeight: FontWeight.w600),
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
}

// Page 46: طلبات الحجوزات والطرود للسائق (Incoming Driver Requests)
class DriverRequestsScreen extends StatefulWidget {
  final RideModel? ride;

  const DriverRequestsScreen({super.key, this.ride});

  @override
  State<DriverRequestsScreen> createState() => _DriverRequestsScreenState();
}

class _DriverRequestsScreenState extends State<DriverRequestsScreen> {
  int _tab = 0; // 0: حجوزات, 1: طرود
  bool _isLiveMode =
      AppEnvironment.isFirebaseRuntimeActive && !AppEnvironment.useDevMocks;

  late final List<Map<String, dynamic>> _rideRequests = _isLiveMode
      ? <Map<String, dynamic>>[]
      : [
          {
            'id': 'req_r1',
            'passenger': 'نورة العطية',
            'phone': '+966556123450',
            'route': 'الخبر ← الرياض',
            'fromCity': 'الخبر',
            'toCity': 'الرياض',
            'pickup': 'محطة مترو الخبر',
            'dropoff': 'مترو كافد',
            'seats': 1,
            'timeLeft': '24 د',
            'price': 25,
          },
          {
            'id': 'req_r2',
            'passenger': 'تميم الهاجري',
            'phone': '+966558234560',
            'route': 'الدمام ← الرياض',
            'fromCity': 'الدمام',
            'toCity': 'الرياض',
            'pickup': 'مدخل الدمام الرئيسي',
            'dropoff': 'برج الملقا',
            'seats': 2,
            'timeLeft': '11 د',
            'price': 70,
          },
        ];

  late final List<Map<String, dynamic>> _parcelRequests = _isLiveMode
      ? <Map<String, dynamic>>[]
      : [
          {
            'id': 'req_p1',
            'sender': 'حمد الكواري',
            'phone': '+966552345678',
            'fromCity': 'الرياض',
            'toCity': 'جدة',
            'desc': 'صغير · 2 كجم · أوراق رسمية مغلفة',
            'sizeCode': 'small',
            'weightKg': 2.0,
            'val': 300,
            'fee': 25,
          },
        ];

  bool _didRequestLiveBookings = false;

  /// Open parcels the driver dismissed from this list (session-local).
  final Set<String> _dismissedParcelIds = <String>{};

  /// Parcels accepted by this driver from this screen (covers dev-mock rows).
  final Set<String> _acceptedParcelIds = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _didRequestLiveBookings) return;
      _didRequestLiveBookings = true;
      final rides = Provider.of<RidesProvider?>(context, listen: false);
      final auth = Provider.of<AuthProvider?>(context, listen: false);
      if (rides != null) {
        rides.loadDriverBookings(driverId: auth?.user.id);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isLiveMode =
        AppEnvironment.isFirebaseRuntimeActive && !AppEnvironment.useDevMocks;
    if (_isLiveMode) {
      final rides = Provider.of<RidesProvider?>(context);
      final parcels = Provider.of<ParcelsProvider?>(context);
      final currentUid = _currentUidOf(context);
      final now = DateTime.now();
      final bookings = (rides?.driverBookings ?? const <BookingModel>[])
          .where((b) {
            if (widget.ride != null && b.rideId != widget.ride!.id) {
              return false;
            }
            if (b.status == BookingStatus.cancelled ||
                b.status == BookingStatus.completed) {
              return false;
            }
            final matchedRide = rides?.rideById(b.rideId);
            if (b.status == BookingStatus.pending) {
              return matchedRide != null &&
                  matchedRide.status == 'active' &&
                  !matchedRide.isExpiredAt(now);
            }
            if (matchedRide != null &&
                (matchedRide.isCompleted ||
                    matchedRide.isCancelled ||
                    matchedRide.isStaleInTransitAt(now))) {
              return false;
            }
            return true;
          })
          .toList();
      _rideRequests
        ..clear()
        ..addAll(
          bookings.map((b) {
            RideModel? matchedRide = rides?.rideById(b.rideId);
            if (matchedRide == null) {
              for (final r in [
                ...?rides?.myPublishedRides,
                ...?rides?.allRides,
              ]) {
                if (r.id == b.rideId) {
                  matchedRide = r;
                  break;
                }
              }
            }
            final fromCity = matchedRide?.fromCity ??
                (b.pickupLocation.isNotEmpty ? b.pickupLocation : 'الرياض');
            final toCity = matchedRide?.toCity ??
                (b.dropoffLocation.isNotEmpty ? b.dropoffLocation : 'جدة');
            return {
              'id': b.id,
              'rideId': b.rideId,
              'ride': matchedRide,
              'status': b.status.name,
              'passengerId': b.passengerId,
              'passenger': b.passengerName.isNotEmpty
                  ? b.passengerName
                  : 'راكب مشوار',
              'phone': b.passengerPhone,
              'route': '$fromCity ← $toCity',
              'fromCity': fromCity,
              'toCity': toCity,
              'pickup': b.pickupLocation.isNotEmpty ? b.pickupLocation : fromCity,
              'dropoff': b.dropoffLocation.isNotEmpty ? b.dropoffLocation : toCity,
              'seats': b.seats,
              'timeLeft': matchedRide?.departureTime ?? b.status.name,
              'price': b.totalPrice,
            };
          }),
        );
      final mergedPool = <String, ParcelModel>{
        for (final p in [
          ...?parcels?.openParcels,
          ...?parcels?.parcels,
        ])
          if (p.id.isNotEmpty) p.id: p,
      };
      _parcelRequests
        ..clear()
        ..addAll(
          mergedPool.values
              .where((p) {
                if (p.isCancelled ||
                    p.declinedByCarrier ||
                    p.isDisputed ||
                    (parcels?.isParcelDisputed(p.id) ?? false) ||
                    p.isExpiredAt(now) ||
                    _dismissedParcelIds.contains(p.id)) {
                  return false;
                }
                if (currentUid.isNotEmpty &&
                    p.senderId != null &&
                    p.senderId!.trim() == currentUid) {
                  return false;
                }
                if (p.status == ParcelStatusStep.requested) {
                  final rid = p.rideId?.trim();
                  if (rid != null && rid.isNotEmpty) {
                    final lr = rides?.rideById(rid);
                    if (lr != null &&
                        (lr.status != 'active' || lr.isExpiredAt(now))) {
                      return false;
                    }
                  }
                  return p.driverId == null ||
                      p.driverId!.trim().isEmpty ||
                      p.driverId!.trim() == currentUid;
                }
                return p.status == ParcelStatusStep.accepted &&
                    currentUid.isNotEmpty &&
                    p.driverId?.trim() == currentUid;
              })
              .map(
                (p) => {
                  'id': p.id,
                  'status': p.status.name,
                  'senderId': p.senderId ?? '',
                  'sender': p.senderName ?? '',
                  'phone': p.senderPhone ?? '',
                  'fromCity': p.fromCity ?? '',
                  'toCity': p.toCity ?? '',
                  'desc': '${p.size.name} · ${p.description}',
                  'sizeCode': p.size.name,
                  'weightKg': p.weightKg,
                  'receiverName': p.receiverName,
                  'val': p.estimatedValue,
                  'fee': p.fee,
                },
              ),
        );
    }
  }

  Future<void> _declineRequest(
    String id,
    String passengerName,
    bool isAr, {
    String? passengerId,
    String? route,
  }) async {
    final rides = Provider.of<RidesProvider?>(context, listen: false);
    final messenger = ScaffoldMessenger.maybeOf(context);
    bool ok = true;
    if (_isLiveMode && rides != null) {
      ok = await rides.respondToBooking(
        bookingId: id,
        status: 'rejected',
        passengerId: passengerId,
        rideTitle: route,
      );
    }
    if (!mounted) return;
    if (!ok) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            rides?.lastError ??
                (isAr ? 'تعذّر رفض الطلب' : 'Failed to decline booking'),
          ),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    setState(() {
      _rideRequests.removeWhere((r) => r['id'] == id);
    });
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم رفض طلب $passengerName'
              : 'Declined request from $passengerName',
        ),
        backgroundColor: AppColors.danger,
      ),
    );
  }

  /// Confirms a pending passenger (`pending -> confirmed`) and STAYS on the
  /// requests list so the driver can keep accepting passengers & parcels. The
  /// trip is only started explicitly from the Pre-Trip Roster.
  Future<void> _acceptRideRequest(Map<String, dynamic> item) async {
    final rides = Provider.of<RidesProvider?>(context, listen: false);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final isAr = context.read<SettingsProvider>().isArabic;
    final id = item['id'] as String;
    final passengerName = (item['passenger'] as String?) ?? '';
    final currentStatus = (item['status'] as String?) ?? 'pending';
    final alreadyConfirmed =
        currentStatus == 'confirmed' || currentStatus == 'active';
    if (alreadyConfirmed) {
      // Explicit "Manage / Roster" action on an already-confirmed passenger.
      _openPreTripRoster(item['ride'] as RideModel?);
      return;
    }
    if (_isLiveMode && rides != null) {
      final ok = await rides.respondToBooking(
        bookingId: id,
        status: 'confirmed',
        passengerId: item['passengerId'] as String?,
        rideTitle: item['route'] as String?,
      );
      if (!mounted) return;
      if (!ok) {
        messenger?.showSnackBar(
          SnackBar(
            content: Text(
              rides.lastError ??
                  (isAr ? 'تعذّر قبول الطلب' : 'Failed to accept booking'),
            ),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      }
    }
    setState(() {
      item['status'] = 'confirmed';
    });
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم تأكيد حجز $passengerName — يمكنك قبول باقي الركاب والانطلاق عند موعد الرحلة'
              : 'Confirmed $passengerName — keep accepting passengers and start when ready',
        ),
        backgroundColor: AppColors.teal,
      ),
    );
  }

  RideModel? _targetRide() {
    if (widget.ride != null) return widget.ride;
    for (final r in _rideRequests) {
      final status = r['status'] as String?;
      if ((status == 'confirmed' || status == 'active') &&
          r['ride'] is RideModel) {
        return r['ride'] as RideModel;
      }
    }
    return null;
  }

  void _openPreTripRoster(RideModel? ride) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DriverPreTripScreen(ride: ride ?? _targetRide()),
      ),
    );
  }

  Future<void> _acceptParcelItem(Map<String, dynamic> item) async {
    final parcels = Provider.of<ParcelsProvider?>(context, listen: false);
    final auth = Provider.of<AuthProvider?>(context, listen: false);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final isAr = context.read<SettingsProvider>().isArabic;
    final id = item['id'] as String;
    final senderName = (item['sender'] as String?) ?? '';
    final alreadyAccepted = (item['status'] as String?) == 'accepted';
    if (alreadyAccepted) return;

    bool ok = true;
    final knownToProvider = (parcels?.parcels.any((p) => p.id == id) ?? false) ||
        (parcels?.openParcels.any((p) => p.id == id) ?? false);
    if (parcels != null && (_isLiveMode || knownToProvider)) {
      ok = await parcels.acceptParcelRequest(
        id,
        driverName: auth?.user.fullName,
      );
      if (!mounted) return;
    }
    if (!ok) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            parcels?.lastError ??
                (isAr ? 'تعذّر قبول الطرد' : 'Failed to accept parcel'),
          ),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    setState(() {
      item['status'] = 'accepted';
      _acceptedParcelIds.add(id);
    });
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم قبول طرد ${senderName.isNotEmpty ? senderName : ''} — سيُضاف إلى قائمة الرحلة'
              : 'Parcel ${senderName.isNotEmpty ? 'from $senderName ' : ''}accepted — added to your trip roster',
        ),
        backgroundColor: AppColors.teal,
      ),
    );
  }

  Future<void> _declineParcelItem(Map<String, dynamic> item) async {
    final parcels = Provider.of<ParcelsProvider?>(context, listen: false);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final isAr = context.read<SettingsProvider>().isArabic;
    final id = item['id'] as String;

    final knownToProvider = (parcels?.parcels.any((p) => p.id == id) ?? false) ||
        (parcels?.openParcels.any((p) => p.id == id) ?? false);
    if (parcels != null && (_isLiveMode || knownToProvider)) {
      final ok = await parcels.declineParcelRequest(parcelId: id);
      if (!mounted) return;
      if (!ok) {
        messenger?.showSnackBar(
          SnackBar(
            content: Text(
              parcels.lastError ??
                  (isAr ? 'تعذّر رفض طلب الطرد' : 'Failed to decline parcel'),
            ),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      }
    }

    setState(() {
      _dismissedParcelIds.add(id);
      _parcelRequests.removeWhere((p) => p['id'] == id);
    });
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم رفض طلب الطرد وإشعار المرسل'
              : 'Parcel request declined & sender notified',
        ),
        backgroundColor: AppColors.navy,
      ),
    );
  }

  void _showPassengerDetails(BuildContext context, Map<String, dynamic> item) {
    final isAr = context.read<SettingsProvider>().isArabic;
    final passengerName = item['passenger'] as String;
    final phone = (item['phone'] as String?) ?? '+966556123450';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimens.radiusBottomSheet),
        ),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimens.space24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MashwarSheetHeader(
                title: isAr ? 'طلب حجز مقعد' : 'Seat Booking Request',
                subtitle: passengerName,
                onClose: () => Navigator.of(ctx).pop(),
              ),
              const SizedBox(height: 14),
              _buildDetailRow(isAr ? 'الراكب' : 'Passenger', passengerName),
              _buildDetailRow(
                isAr ? 'الصعود' : 'Pickup',
                item['pickup'] as String,
              ),
              _buildDetailRow(
                isAr ? 'النزول' : 'Dropoff',
                item['dropoff'] as String,
              ),
              _buildDetailRow(
                isAr ? 'المقاعد' : 'Seats',
                '${item['seats']}',
              ),
              _buildDetailRow(
                isAr ? 'السعر' : 'Price',
                '${item['price']} ${isAr ? "ر.س نقداً" : "SAR Cash"}',
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: MashwarButton(
                      text: ((item['status'] as String?) == 'confirmed' ||
                              (item['status'] as String?) == 'active')
                          ? (isAr ? 'قائمة الرحلة' : 'Trip Roster')
                          : (isAr ? 'قبول' : 'Accept'),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _acceptRideRequest(item);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: MashwarButton(
                      text: isAr ? 'اتصال' : 'Call',
                      variant: MashwarButtonVariant.secondary,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _launchDialerCall(
                          this.context,
                          rawPhone: phone,
                          contactName: passengerName,
                          isAr: isAr,
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: MashwarButton(
                      text: ((item['status'] as String?) == 'confirmed' ||
                              (item['status'] as String?) == 'active')
                          ? (isAr ? 'إلغاء' : 'Cancel')
                          : (isAr ? 'رفض' : 'Decline'),
                      variant: MashwarButtonVariant.subtleDanger,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _declineRequest(
                          item['id'] as String,
                          passengerName,
                          isAr,
                          passengerId: item['passengerId'] as String?,
                          route: item['route'] as String?,
                        );
                      },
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

  int _confirmedPassengerCount() => _rideRequests.where((r) {
        final s = r['status'] as String?;
        return s == 'confirmed' || s == 'active';
      }).length;

  int _acceptedParcelCount(BuildContext context) {
    final parcels = Provider.of<ParcelsProvider?>(context);
    final uid = _currentUidOf(context);
    final ids = <String>{..._acceptedParcelIds};
    if (parcels != null && uid.isNotEmpty) {
      for (final p in parcels.parcels) {
        if (p.driverId == uid &&
            !p.isCancelled &&
            !p.isDisputed &&
            (p.status == ParcelStatusStep.accepted ||
                p.status == ParcelStatusStep.handedOver ||
                p.status == ParcelStatusStep.inTransit)) {
          ids.add(p.id);
        }
      }
    }
    return ids.length;
  }

  RideModel _resolveReferenceRide(BuildContext context) {
    final rides = Provider.of<RidesProvider?>(context, listen: false);
    final auth = Provider.of<AuthProvider?>(context, listen: false);
    final explicit = widget.ride ?? _targetRide();
    if (explicit != null) {
      if (rides != null) {
        for (final r in [...rides.myPublishedRides, ...rides.allRides]) {
          if (r.id == explicit.id) return r;
        }
      }
      return explicit;
    }
    if (rides != null && rides.myPublishedRides.isNotEmpty) {
      final active = rides.myPublishedRides
          .where((r) => r.status == 'active' || r.status == 'in_transit');
      if (active.isNotEmpty) return active.first;
      return rides.myPublishedRides.first;
    }
    return RideModel(
      id: 'ride_driver_ref',
      driverId: auth?.user.id,
      driverName: (auth != null && auth.user.fullName.trim().isNotEmpty)
          ? auth.user.fullName
          : 'كابتن مشوار',
      driverCar: auth?.driverFormattedCar ?? 'Sedan',
      driverPhone: auth?.user.phone ?? '55123456',
      fromCity: 'الرياض',
      toCity: 'الدمام',
      pickupPoint: 'نقطة تجمع الرياض',
      dropoffPoint: 'مركز الدمام',
      departureTime: '08:00 ص',
      departureDate: 'اليوم',
      remainingSeats: 3,
      totalSeats: 4,
      pricePerSeat: 35,
      acceptsParcels: true,
      parcelPrice: 25,
    );
  }

  CombinedJourneyPlan _buildRequestsJourneyPlan(
    BuildContext context,
    RideModel refRide,
    bool isAr,
  ) {
    final rides = Provider.of<RidesProvider?>(context, listen: false);
    final parcels = Provider.of<ParcelsProvider?>(context, listen: false);
    final uid = _currentUidOf(context);

    final acceptedBookingsById = <String, BookingModel>{};
    if (_isLiveMode && rides != null) {
      final liveConfirmed = widget.ride != null
          ? rides.confirmedBookingsForRide(widget.ride!.id)
          : rides.driverBookings
              .where(
                (b) =>
                    b.status == BookingStatus.confirmed ||
                    b.status == BookingStatus.active,
              )
              .toList();
      for (final b in liveConfirmed) {
        acceptedBookingsById[b.id] = b;
      }
    }
    for (final r in _rideRequests) {
      final status = r['status'] as String?;
      final id = (r['id'] ?? '').toString();
      if ((status == 'confirmed' || status == 'active') &&
          id.isNotEmpty &&
          !acceptedBookingsById.containsKey(id)) {
        acceptedBookingsById[id] = BookingModel(
          id: id,
          rideId: (r['rideId'] as String?) ?? refRide.id,
          driverId: uid.isNotEmpty ? uid : refRide.driverId,
          passengerId: (r['passengerId'] as String?) ?? 'pass_$id',
          passengerName: (r['passenger'] as String?) ?? 'راكب مشوار',
          passengerPhone: (r['phone'] as String?) ?? '+966556123450',
          seats: (r['seats'] as num?)?.toInt() ?? 1,
          totalPrice: (r['price'] as num?)?.toInt() ?? refRide.pricePerSeat,
          pickupLocation:
              (r['pickup'] as String?) ?? (r['fromCity'] as String?) ?? refRide.fromCity,
          dropoffLocation:
              (r['dropoff'] as String?) ?? (r['toCity'] as String?) ?? refRide.toCity,
          status: status == 'active'
              ? BookingStatus.active
              : BookingStatus.confirmed,
          otpCode: '0000',
          createdAt: DateTime.now(),
        );
      }
    }

    final acceptedParcelsById = <String, ParcelModel>{};
    if (parcels != null && uid.isNotEmpty) {
      for (final p in parcels.parcels) {
        if (p.driverId == uid &&
            !p.isCancelled &&
            !p.isDisputed &&
            (p.status == ParcelStatusStep.accepted ||
                p.status == ParcelStatusStep.handedOver ||
                p.status == ParcelStatusStep.inTransit)) {
          acceptedParcelsById[p.id] = p;
        }
      }
    }
    for (final p in _parcelRequests) {
      final id = (p['id'] ?? '').toString();
      final isAcc =
          (p['status'] as String?) == 'accepted' || _acceptedParcelIds.contains(id);
      if (isAcc && id.isNotEmpty && !acceptedParcelsById.containsKey(id)) {
        final fromCity = (p['fromCity'] as String?) ?? refRide.fromCity;
        final toCity = (p['toCity'] as String?) ?? refRide.toCity;
        acceptedParcelsById[id] = ParcelModel(
          id: id,
          senderId: p['senderId'] as String?,
          senderName: p['sender'] as String?,
          senderPhone: p['phone'] as String?,
          driverId: uid.isNotEmpty ? uid : refRide.driverId,
          route: '$fromCity ← $toCity',
          fromCity: fromCity,
          toCity: toCity,
          description: (p['desc'] as String?) ?? 'طرد موثق',
          size: ParcelSize.small,
          weightKg: (p['weightKg'] as num?)?.toDouble() ?? 2.0,
          estimatedValue: (p['val'] as num?)?.toInt() ?? 200,
          receiverName: (p['receiverName'] as String?) ??
              (isAr ? 'المستلم' : 'Recipient'),
          receiverPhone: '+966551122330',
          fee: (p['fee'] as num?)?.toInt() ?? 25,
          pickupOtp: '4821',
          status: ParcelStatusStep.accepted,
        );
      }
    }

    return TripStopPlanner.buildCombinedJourneyPlan(
      ride: refRide,
      acceptedBookings: acceptedBookingsById.values.toList(),
      acceptedParcels: acceptedParcelsById.values.toList(),
      isAr: isAr,
    );
  }

  Widget _buildRosterSummaryBar(BuildContext context, bool isAr) {
    final confirmedCount = _confirmedPassengerCount();
    final acceptedParcelsCount = _acceptedParcelCount(context);
    return SafeArea(
      top: false,
      child: Container(
        key: const ValueKey('driver_requests_roster_bar'),
        padding: const EdgeInsets.fromLTRB(
          AppDimens.space16,
          AppDimens.space12,
          AppDimens.space16,
          AppDimens.space12,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          border: const Border(top: BorderSide(color: AppColors.slateBorder)),
          boxShadow: [
            BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: MashwarButton(
              key: const ValueKey('driver_requests_open_roster_btn'),
              text: isAr
                  ? 'قائمة الرحلة والانطلاق ($confirmedCount ركاب · $acceptedParcelsCount طرود)'
                  : 'Pre-Trip Roster & Start ($confirmedCount passengers · $acceptedParcelsCount parcels)',
              icon: const Icon(
                Icons.playlist_add_check_rounded,
                color: Colors.white,
                size: 20,
              ),
              onPressed: () => _openPreTripRoster(null),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTypography.bodySecondary()),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTypography.body(color: AppColors.navy).copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    // Watch providers so live confirmed bookings / accepted parcels rebuild the planner card
    Provider.of<RidesProvider?>(context);
    Provider.of<ParcelsProvider?>(context);
    final refRide = _resolveReferenceRide(context);
    final journeyPlan = _buildRequestsJourneyPlan(context, refRide, isAr);

    return Scaffold(
      backgroundColor: AppColors.slateBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.slateBorder),
        ),
        leading: IconButton(
          tooltip: isAr ? 'رجوع' : 'Back',
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.navy,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isAr ? 'الطلبات الواردة' : 'Incoming Requests',
          style: AppTypography.title(),
        ),
      ),
      bottomNavigationBar: _buildRosterSummaryBar(context, isAr),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.space16),
              child: Column(
                children: [
                  // Segment tabs
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.slateBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _tab = 0),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: _tab == 0
                                    ? AppColors.navy
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                isAr
                                    ? 'حجوزات (${_rideRequests.length})'
                                    : 'Bookings (${_rideRequests.length})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.label(
                                  color: _tab == 0 ? Colors.white : AppColors.navy,
                                ).copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _tab = 1),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: _tab == 1
                                    ? AppColors.navy
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                isAr
                                    ? 'طرود (${_parcelRequests.length})'
                                    : 'Parcels (${_parcelRequests.length})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.label(
                                  color: _tab == 1 ? Colors.white : AppColors.navy,
                                ).copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  Expanded(
                    child: _tab == 0
                        ? (_rideRequests.isEmpty && !journeyPlan.hasAcceptedItems
                            ? Center(
                                child: Text(
                                  isAr
                                      ? 'لا توجد طلبات حجز معلقة حالياً'
                                      : 'No pending booking requests',
                                  style: AppTypography.bodySecondary(),
                                ),
                              )
                            : ListView(
                                children: [
                                  if (journeyPlan.hasAcceptedItems)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 12),
                                      child: _DriverCombinedStopPlannerCard(
                                        plan: journeyPlan,
                                        isAr: isAr,
                                      ),
                                    ),
                                  if (_rideRequests.isEmpty)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 24,
                                      ),
                                      child: Center(
                                        child: Text(
                                          isAr
                                              ? 'لا توجد طلبات حجز معلقة حالياً'
                                              : 'No pending booking requests',
                                          style: AppTypography.bodySecondary(),
                                        ),
                                      ),
                                    ),
                                  ..._rideRequests.map((r) {
                                  final routeText = (r['route'] as String?) ?? '';
                                  final fromCity =
                                      (r['fromCity'] as String?) ?? 'الخبر';
                                  final toCity =
                                      (r['toCity'] as String?) ?? 'الرياض';
                                  final passengerName = r['passenger'] as String;
                                  final phone =
                                      (r['phone'] as String?) ?? '+966556123450';

                                  return MashwarFadeSlideIn(
                                    offsetY: 8,
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: AppColors.slateBorder,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              MashwarUserAvatar(
                                                avatarUrl: null,
                                                fullName: passengerName,
                                                size: 38,
                                                borderWidth: 1.0,
                                                borderColor: AppColors.slateBorder,
                                                autoCommunityPortrait: true,
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Text(
                                                  passengerName,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: AppTypography.title()
                                                      .copyWith(fontSize: 15.5),
                                                ),
                                              ),
                                              MashwarBadge(
                                                type: ((r['status'] as String?) ==
                                                            'confirmed' ||
                                                        (r['status'] as String?) ==
                                                            'active')
                                                    ? BadgeType.confirmed
                                                    : BadgeType.newBadge,
                                                customLabel: (r['status']
                                                            as String?) ==
                                                        'active'
                                                    ? (isAr ? 'جارٍ' : 'Active')
                                                    : (r['status'] as String?) ==
                                                            'confirmed'
                                                        ? (isAr
                                                            ? 'مؤكد'
                                                            : 'Confirmed')
                                                        : (isAr
                                                            ? 'جديد'
                                                            : 'New'),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          MashwarRouteTimeline(
                                            from: context.trCity(fromCity),
                                            to: context.trCity(toCity),
                                            compact: true,
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            '${r['seats']} ${isAr ? "مقعد" : "seat"} · ${isAr ? "الموعد" : "Departure"}: ${r['timeLeft']}',
                                            style: AppTypography.bodySecondary(),
                                          ),
                                          const SizedBox(height: 12),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                '${r['price']} ${isAr ? "ر.س" : "SAR"}',
                                                style: AppTypography.title(
                                                  color: AppColors.teal,
                                                ).copyWith(fontSize: 17),
                                              ),
                                              Flexible(
                                                child: Wrap(
                                                  spacing: 6,
                                                  runSpacing: 6,
                                                  crossAxisAlignment:
                                                      WrapCrossAlignment.center,
                                                  children: [
                                                    IconButton(
                                                      visualDensity:
                                                          VisualDensity.compact,
                                                      tooltip: isAr
                                                          ? 'فتح المسار في Google Maps'
                                                          : 'Open Route in Google Maps',
                                                      icon: const Icon(
                                                        Icons.map_outlined,
                                                        size: 19,
                                                        color: AppColors.teal,
                                                      ),
                                                      onPressed: () =>
                                                          _launchExternalRouteMap(
                                                        context,
                                                        origin: fromCity,
                                                        destination: toCity,
                                                        isAr: isAr,
                                                      ),
                                                    ),
                                                    IconButton(
                                                      visualDensity:
                                                          VisualDensity.compact,
                                                      tooltip: isAr
                                                          ? 'اتصال بالراكب'
                                                          : 'Call Passenger',
                                                      icon: const Icon(
                                                        Icons.phone_outlined,
                                                        size: 19,
                                                        color: AppColors.navy,
                                                      ),
                                                      onPressed: () =>
                                                          _launchDialerCall(
                                                        context,
                                                        rawPhone: phone,
                                                        contactName: passengerName,
                                                        isAr: isAr,
                                                      ),
                                                    ),
                                                    IconButton(
                                                      visualDensity:
                                                          VisualDensity.compact,
                                                      tooltip: isAr
                                                          ? 'محادثة الراكب'
                                                          : 'Chat Passenger',
                                                      icon: const Icon(
                                                        Icons
                                                            .chat_bubble_outline_rounded,
                                                        size: 19,
                                                        color: AppColors.navy,
                                                      ),
                                                      onPressed: () {
                                                        Navigator.of(context)
                                                            .push(
                                                          MaterialPageRoute(
                                                            builder: (_) =>
                                                                ChatScreen(
                                                              driverName:
                                                                  passengerName,
                                                              driverCar: isAr
                                                                  ? 'طلب حجز مقعد'
                                                                  : 'Seat Booking Request',
                                                              tripRoute: routeText,
                                                              driverPhone: phone,
                                                              recipientId: r['passengerId']
                                                                  as String?,
                                                              contextType: 'ride',
                                                              contextId: (r['rideId'] ??
                                                                      r['id'])
                                                                  as String?,
                                                            ),
                                                          ),
                                                        );
                                                      },
                                                    ),
                                                    OutlinedButton(
                                                      style: OutlinedButton
                                                          .styleFrom(
                                                        foregroundColor:
                                                            AppColors.navy,
                                                        backgroundColor:
                                                            Colors.white,
                                                        side: const BorderSide(
                                                          color: AppColors
                                                              .slateBorder,
                                                        ),
                                                        padding: const EdgeInsets
                                                            .symmetric(
                                                          horizontal: 12,
                                                          vertical: 8,
                                                        ),
                                                        shape:
                                                            RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(10),
                                                        ),
                                                      ),
                                                      onPressed: () =>
                                                          _declineRequest(
                                                        r['id'] as String,
                                                        passengerName,
                                                        isAr,
                                                        passengerId:
                                                            r['passengerId']
                                                                as String?,
                                                        route: routeText,
                                                      ),
                                                      child: Text(
                                                        ((r['status'] as String?) ==
                                                                    'confirmed' ||
                                                                (r['status']
                                                                        as String?) ==
                                                                    'active')
                                                            ? (isAr
                                                                ? 'إلغاء'
                                                                : 'Cancel')
                                                            : (isAr
                                                                ? 'رفض'
                                                                : 'Decline'),
                                                      ),
                                                    ),
                                                    ElevatedButton(
                                                      style: ElevatedButton
                                                          .styleFrom(
                                                        backgroundColor:
                                                            AppColors.navy,
                                                        foregroundColor:
                                                            Colors.white,
                                                        elevation: 0,
                                                        padding: const EdgeInsets
                                                            .symmetric(
                                                          horizontal: 14,
                                                          vertical: 8,
                                                        ),
                                                        shape:
                                                            RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(10),
                                                        ),
                                                      ),
                                                      onPressed: () =>
                                                          _showPassengerDetails(
                                                        context,
                                                        r,
                                                      ),
                                                      child: Text(
                                                        ((r['status'] as String?) ==
                                                                    'confirmed' ||
                                                                (r['status']
                                                                        as String?) ==
                                                                    'active')
                                                            ? (isAr
                                                                ? 'متابعة'
                                                                : 'Manage')
                                                            : (isAr
                                                                ? 'قبول'
                                                                : 'Accept'),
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
                                  );
                                }),
                                ],
                              ))
                        : (_parcelRequests.isEmpty && !journeyPlan.hasAcceptedItems
                            ? Center(
                                child: Text(
                                  isAr
                                      ? 'لا توجد طلبات طرود معلقة حالياً'
                                      : 'No pending parcel requests',
                                  style: AppTypography.bodySecondary(),
                                ),
                              )
                            : ListView(
                                children: [
                                  if (journeyPlan.hasAcceptedItems)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 12),
                                      child: _DriverCombinedStopPlannerCard(
                                        plan: journeyPlan,
                                        isAr: isAr,
                                      ),
                                    ),
                                  if (_parcelRequests.isEmpty)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 24,
                                      ),
                                      child: Center(
                                        child: Text(
                                          isAr
                                              ? 'لا توجد طلبات طرود معلقة حالياً'
                                              : 'No pending parcel requests',
                                          style: AppTypography.bodySecondary(),
                                        ),
                                      ),
                                    ),
                                  ..._parcelRequests.map((p) {
                                    final senderName = p['sender'] as String;
                                    final phone =
                                        (p['phone'] as String?) ?? '+966552345678';
                                    final fromCity =
                                        (p['fromCity'] as String?) ?? 'الرياض';
                                    final toCity =
                                        (p['toCity'] as String?) ?? 'جدة';
                                    final assessment =
                                        TripStopPlanner.assessItemForRide(
                                      ride: refRide,
                                      itemFrom: fromCity,
                                      itemTo: toCity,
                                      payoutQar:
                                          (p['fee'] as num?)?.toDouble() ?? 25.0,
                                      isParcel: true,
                                      itemWeightKg:
                                          (p['weightKg'] as num?)?.toDouble() ??
                                              2.0,
                                      parcelSizeCode: p['sizeCode'] as String?,
                                    );

                                    return MashwarFadeSlideIn(
                                      offsetY: 8,
                                      child: Container(
                                        margin: const EdgeInsets.only(bottom: 12),
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(14),
                                          border: Border.all(
                                            color: AppColors.slateBorder,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                MashwarUserAvatar(
                                                  avatarUrl: null,
                                                  fullName: senderName,
                                                  size: 38,
                                                  borderWidth: 1.0,
                                                  borderColor:
                                                      AppColors.slateBorder,
                                                  autoCommunityPortrait: true,
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Text(
                                                    senderName,
                                                    style: AppTypography.title()
                                                        .copyWith(fontSize: 15.5),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 10),
                                            MashwarRouteTimeline(
                                              from: context.trCity(fromCity),
                                              to: context.trCity(toCity),
                                              compact: true,
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              p['desc'] as String,
                                              style:
                                                  AppTypography.bodySecondary(),
                                            ),
                                            const SizedBox(height: 10),
                                            _RouteCompatibilityChipsWrap(
                                              assessment: assessment,
                                              isAr: isAr,
                                            ),
                                            const SizedBox(height: 12),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text(
                                                  '${p['fee']} ${isAr ? "ر.س" : "SAR"}',
                                                  style: AppTypography.title(
                                                    color: AppColors.teal,
                                                  ).copyWith(fontSize: 17),
                                                ),
                                                const SizedBox(width: 8),
                                                Flexible(
                                                  child: Wrap(
                                                    spacing: 6,
                                                    runSpacing: 6,
                                                    alignment: WrapAlignment.end,
                                                    crossAxisAlignment:
                                                        WrapCrossAlignment.center,
                                                    children: [
                                                    IconButton(
                                                      visualDensity:
                                                          VisualDensity.compact,
                                                      tooltip: isAr
                                                          ? 'فتح المسار في Google Maps'
                                                          : 'Open in Google Maps',
                                                      icon: const Icon(
                                                        Icons.map_outlined,
                                                        size: 19,
                                                        color: AppColors.teal,
                                                      ),
                                                      onPressed: () =>
                                                          _launchExternalRouteMap(
                                                        context,
                                                        origin: fromCity,
                                                        destination: toCity,
                                                        isAr: isAr,
                                                      ),
                                                    ),
                                                    IconButton(
                                                      visualDensity:
                                                          VisualDensity.compact,
                                                      tooltip: isAr
                                                          ? 'اتصال بالمرسل'
                                                          : 'Call Sender',
                                                      icon: const Icon(
                                                        Icons.phone_outlined,
                                                        size: 19,
                                                        color: AppColors.navy,
                                                      ),
                                                      onPressed: () =>
                                                          _launchDialerCall(
                                                        context,
                                                        rawPhone: phone,
                                                        contactName: senderName,
                                                        isAr: isAr,
                                                      ),
                                                    ),
                                                    IconButton(
                                                      visualDensity:
                                                          VisualDensity.compact,
                                                      tooltip: isAr
                                                          ? 'محادثة المرسل'
                                                          : 'Chat Sender',
                                                      icon: const Icon(
                                                        Icons
                                                            .chat_bubble_outline_rounded,
                                                        size: 19,
                                                        color: AppColors.navy,
                                                      ),
                                                      onPressed: () {
                                                        Navigator.of(context)
                                                            .push(
                                                          MaterialPageRoute(
                                                            builder: (_) =>
                                                                ChatScreen(
                                                              driverName:
                                                                  senderName,
                                                              driverCar: isAr
                                                                  ? 'طلب توصيل طرد'
                                                                  : 'Parcel Request',
                                                              tripRoute:
                                                                  '$fromCity ← $toCity',
                                                              driverPhone: phone,
                                                              recipientId:
                                                                  p['senderId']
                                                                      as String?,
                                                              contextType:
                                                                  'parcel',
                                                              contextId: p['id']
                                                                  as String?,
                                                            ),
                                                          ),
                                                        );
                                                      },
                                                    ),
                                                    if (p['status'] ==
                                                        'accepted')
                                                      MashwarBadge(
                                                        type:
                                                            BadgeType.confirmed,
                                                        customLabel: isAr
                                                            ? 'مقبول ✓'
                                                            : 'Accepted ✓',
                                                      )
                                                    else ...[
                                                      OutlinedButton(
                                                        key: ValueKey(
                                                          'driver_parcel_decline_${p['id']}',
                                                        ),
                                                        style: OutlinedButton
                                                            .styleFrom(
                                                          foregroundColor:
                                                              AppColors.danger,
                                                          backgroundColor:
                                                              Colors.white,
                                                          side: const BorderSide(
                                                            color: AppColors
                                                                .slateBorder,
                                                          ),
                                                          shape:
                                                              RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(10),
                                                          ),
                                                        ),
                                                        onPressed: () =>
                                                            _declineParcelItem(
                                                                p),
                                                        child: Text(
                                                          isAr
                                                              ? 'رفض'
                                                              : 'Decline',
                                                        ),
                                                      ),
                                                      ElevatedButton(
                                                        key: ValueKey(
                                                          'driver_parcel_accept_${p['id']}',
                                                        ),
                                                        style: ElevatedButton
                                                            .styleFrom(
                                                          backgroundColor:
                                                              AppColors.navy,
                                                          foregroundColor:
                                                              Colors.white,
                                                          elevation: 0,
                                                          shape:
                                                              RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(10),
                                                          ),
                                                        ),
                                                        onPressed: () =>
                                                            _acceptParcelItem(p),
                                                        child: Text(
                                                          isAr
                                                              ? 'قبول'
                                                              : 'Accept',
                                                        ),
                                                      ),
                                                    ],
                                                  ],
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
                              )),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Page 47: قائمة الركاب والطرود قبل ما تتحرك (Driver Pre-Trip Manifest)
//
// Shows the REAL confirmed passengers (live Firestore bookings, with boarding
// OTPs) and the carrier's own accepted parcels. The driver explicitly starts the
// trip from here (`active -> in_transit`) — accepting a passenger NEVER does.
class DriverPreTripScreen extends StatefulWidget {
  final RideModel? ride;

  const DriverPreTripScreen({super.key, this.ride});

  @override
  State<DriverPreTripScreen> createState() => _DriverPreTripScreenState();
}

class _DriverPreTripScreenState extends State<DriverPreTripScreen> {
  bool get _isLiveMode =>
      AppEnvironment.isFirebaseRuntimeActive && !AppEnvironment.useDevMocks;

  bool _isStarting = false;

  /// Dev-mock sample passengers (never used in live Firebase mode).
  late final List<Map<String, String>> _mockPassengers = _isLiveMode
      ? <Map<String, String>>[]
      : [
          {
            'id': 'p_1',
            'name': 'نورة العطية',
            'pickupAr': 'محطة مترو الخبر',
            'pickupEn': 'Khobar Metro Station',
            'phone': '+966556123450',
          },
          {
            'id': 'p_2',
            'name': 'تميم الهاجري',
            'pickupAr': 'مدخل الدمام الرئيسي',
            'pickupEn': 'Dammam Main Entrance',
            'phone': '+966558234560',
          },
        ];

  List<BookingModel> _liveBookings(RidesProvider? rides) {
    if (rides == null) return const <BookingModel>[];
    final rideId = widget.ride?.id ?? '';
    if (rideId.isNotEmpty) return rides.confirmedBookingsForRide(rideId);
    return rides.driverBookings
        .where((b) =>
            b.status == BookingStatus.confirmed ||
            b.status == BookingStatus.active)
        .toList();
  }

  RideModel? _resolveRide(RidesProvider? rides, List<BookingModel> bookings) {
    final base = widget.ride;
    if (rides == null) return base;
    final wantedId = base?.id ??
        (bookings.isNotEmpty ? bookings.first.rideId : '');
    if (wantedId.isEmpty) return base;
    for (final r in [...rides.myPublishedRides, ...rides.allRides]) {
      if (r.id == wantedId) return r;
    }
    return base;
  }

  List<ParcelModel> _carrierParcels(ParcelsProvider? parcels, String uid) {
    if (parcels == null || uid.isEmpty) return const <ParcelModel>[];
    return parcels.parcels
        .where((p) =>
            p.driverId == uid &&
            !p.isCancelled &&
            !p.isDisputed &&
            (p.status == ParcelStatusStep.accepted ||
                p.status == ParcelStatusStep.handedOver ||
                p.status == ParcelStatusStep.inTransit))
        .toList();
  }

  void _reportNoShow(
    BuildContext context, {
    required String name,
    required String routeLabel,
    BookingModel? booking,
    String? mockId,
  }) {
    final isAr = context.read<SettingsProvider>().isArabic;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimens.radiusBottomSheet),
        ),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimens.space24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MashwarSheetHeader(
                title: isAr ? '$name لم يحضر؟' : '$name did not show up?',
                onClose: () => Navigator.of(ctx).pop(),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.sand,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.slateBorder),
                ),
                child: Text(
                  isAr
                      ? 'متاح بعد 15 دقيقة من موعد الالتقاء. سيتم تسجيل عدم الحضور وإتاحة المقعد.'
                      : 'Available 15 mins past meetup time. Seat will be released immediately.',
                  style: AppTypography.bodySecondary().copyWith(fontSize: 12.5),
                ),
              ),
              const SizedBox(height: 18),
              MashwarButton(
                key: const ValueKey('driver_pretrip_confirm_no_show_btn'),
                text: isAr ? 'تأكيد: لم يحضر' : 'Confirm: No Show',
                variant: MashwarButtonVariant.danger,
                onPressed: () async {
                  final rides =
                      Provider.of<RidesProvider?>(this.context, listen: false);
                  final messenger = ScaffoldMessenger.maybeOf(this.context);
                  Navigator.of(ctx).pop();
                  bool ok = true;
                  if (booking != null && rides != null) {
                    ok = await rides.respondToBooking(
                      bookingId: booking.id,
                      status: 'cancelled',
                      reason: 'no_show',
                      passengerId: booking.passengerId,
                      rideTitle: routeLabel,
                    );
                  }
                  if (!mounted) return;
                  if (!ok) {
                    messenger?.showSnackBar(
                      SnackBar(
                        content: Text(
                          rides?.lastError ??
                              (isAr
                                  ? 'تعذّر تسجيل عدم الحضور'
                                  : 'Failed to record no-show'),
                        ),
                        backgroundColor: AppColors.danger,
                      ),
                    );
                    return;
                  }
                  if (mockId != null) {
                    setState(() {
                      _mockPassengers.removeWhere((p) => p['id'] == mockId);
                    });
                  }
                  messenger?.showSnackBar(
                    SnackBar(
                      content: Text(
                        isAr
                            ? 'تم تسجيل عدم حضور $name وإتاحة المقعد'
                            : 'Marked $name as no-show and released seat',
                      ),
                      backgroundColor: AppColors.danger,
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              MashwarButton(
                text: isAr ? 'رجوع' : 'Back',
                variant: MashwarButtonVariant.secondary,
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _verifyParcelPickup(
    BuildContext context,
    ParcelModel parcel,
    bool isAr,
  ) async {
    final parcels = Provider.of<ParcelsProvider?>(context, listen: false);
    if (parcels == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ok = await _showParcelOtpSheet(
      context,
      isAr: isAr,
      title: isAr ? 'استلام الطرد' : 'Parcel Pickup',
      subtitle: isAr
          ? 'اطلب رمز الاستلام المكون من 4 أرقام من المرسل'
          : 'Enter the 4-digit pickup code from the sender',
      confirmLabel: isAr ? 'تأكيد الاستلام' : 'Confirm Pickup',
      errorText: isAr
          ? 'رمز الاستلام غير صحيح. يرجى التأكد من المرسل'
          : 'Incorrect pickup code. Please verify with the sender',
      onSubmit: (code) => parcels.verifyPickupOtp(parcel.id, code),
    );
    if (ok == true) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'تم استلام الطرد بنجاح' : 'Parcel picked up successfully',
          ),
          backgroundColor: AppColors.teal,
        ),
      );
    }
  }

  Future<void> _startTrip({
    required bool isAr,
    required RideModel? targetRide,
  }) async {
    if (_isStarting) return;
    final rides = Provider.of<RidesProvider?>(context, listen: false);
    final parcels = Provider.of<ParcelsProvider?>(context, listen: false);
    final uid = _currentUidOf(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);

    RideModel? nextRide = targetRide;
    if (targetRide != null && rides != null) {
      if (targetRide.status != 'in_transit') {
        setState(() => _isStarting = true);
        final ok = await rides.startRide(targetRide.id);
        if (!mounted) return;
        setState(() => _isStarting = false);
        if (!ok) {
          messenger?.showSnackBar(
            SnackBar(
              content: Text(
                rides.lastError ??
                    (isAr ? 'تعذّر بدء الرحلة' : 'Failed to start the trip'),
              ),
              backgroundColor: AppColors.danger,
            ),
          );
          return;
        }
      }
      // Parcels already handed over to this carrier start moving with the ride.
      if (parcels != null && uid.isNotEmpty) {
        for (final p in parcels.parcels) {
          if (p.driverId == uid &&
              p.status == ParcelStatusStep.handedOver &&
              !p.isCancelled &&
              !p.isDisputed) {
            parcels.updateParcelStatus(p.id, ParcelStatusStep.inTransit);
          }
        }
      }
      nextRide = targetRide.copyWith(status: 'in_transit');
      for (final r in [...rides.myPublishedRides, ...rides.allRides]) {
        if (r.id == targetRide.id) {
          nextRide = r;
          break;
        }
      }
    } else if (targetRide == null && _isLiveMode) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'لا توجد رحلة محددة لبدء الانطلاق'
                : 'No ride selected to start',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'بدأت الرحلة — تم إشعار الركاب المؤكدين'
              : 'Trip started — confirmed passengers notified',
        ),
        backgroundColor: AppColors.teal,
      ),
    );
    navigator.pushReplacement(
      MaterialPageRoute(
        builder: (_) => DriverInTransitScreen(ride: nextRide),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final rides = Provider.of<RidesProvider?>(context);
    final parcelsProvider = Provider.of<ParcelsProvider?>(context);
    final uid = _currentUidOf(context);

    final bookings = _liveBookings(rides);
    final targetRide = _resolveRide(rides, bookings);
    final origin = targetRide?.fromCity ?? 'الرياض';
    final destination = targetRide?.toCity ?? 'الدمام';
    final routeLabel = '$origin ← $destination';
    final liveParcels = _carrierParcels(parcelsProvider, uid);
    final showMockPassengers = !_isLiveMode && bookings.isEmpty;
    final passengerCount =
        showMockPassengers ? _mockPassengers.length : bookings.length;
    final isInTransit = targetRide?.status == 'in_transit';

    final effectiveRide = targetRide ??
        RideModel(
          id: 'ride_pretrip_ref',
          driverId: uid.isNotEmpty ? uid : null,
          driverName: 'كابتن مشوار',
          driverCar: 'Sedan',
          driverPhone: '55123456',
          fromCity: origin,
          toCity: destination,
          pickupPoint: origin,
          dropoffPoint: destination,
          departureTime: '08:00 ص',
          departureDate: 'اليوم',
          remainingSeats: 2,
          totalSeats: 4,
          pricePerSeat: 35,
          acceptsParcels: true,
          parcelPrice: 25,
        );
    final effectiveBookings = bookings.isNotEmpty
        ? bookings
        : (showMockPassengers
            ? _mockPassengers
                .map(
                  (p) => BookingModel(
                    id: p['id']!,
                    rideId: effectiveRide.id,
                    driverId: uid.isNotEmpty ? uid : effectiveRide.driverId,
                    passengerId: 'mock_${p['id']}',
                    passengerName: p['name']!,
                    passengerPhone: p['phone']!,
                    seats: 1,
                    totalPrice: effectiveRide.pricePerSeat,
                    pickupLocation: isAr ? p['pickupAr']! : p['pickupEn']!,
                    dropoffLocation: destination,
                    status: BookingStatus.confirmed,
                    otpCode: '0000',
                    createdAt: DateTime.now(),
                  ),
                )
                .toList()
            : const <BookingModel>[]);
    final journeyPlan = TripStopPlanner.buildCombinedJourneyPlan(
      ride: effectiveRide,
      acceptedBookings: effectiveBookings,
      acceptedParcels: liveParcels,
      isAr: isAr,
    );

    return Scaffold(
      backgroundColor: AppColors.slateBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.slateBorder),
        ),
        leading: IconButton(
          tooltip: isAr ? 'رجوع' : 'Back',
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.navy,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isAr ? 'قائمة الرحلة' : 'Pre-Trip Manifest',
          style: AppTypography.title(),
        ),
        actions: [
          IconButton(
            key: const ValueKey('driver_pretrip_open_gmaps_btn'),
            tooltip: isAr
                ? 'فتح المسار في Google Maps'
                : 'Open Route in Google Maps',
            icon: const Icon(Icons.map_outlined, color: AppColors.navy),
            onPressed: () => _launchExternalRouteMap(
              context,
              origin: origin,
              destination: destination,
              isAr: isAr,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ListView(
                      children: [
                        if (journeyPlan.hasAcceptedItems) ...[
                          _DriverCombinedStopPlannerCard(
                            plan: journeyPlan,
                            isAr: isAr,
                          ),
                          const SizedBox(height: AppDimens.space16),
                        ],
                        Text(
                          isAr
                              ? 'الركاب ($passengerCount)'
                              : 'Passengers ($passengerCount)',
                          style: AppTypography.title().copyWith(fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        if (passengerCount == 0)
                          _buildEmptyCard(
                            isAr
                                ? 'لا يوجد ركاب مؤكدون حالياً في القائمة'
                                : 'No confirmed passengers in manifest',
                          )
                        else if (showMockPassengers)
                          ..._mockPassengers.map((p) {
                            final name = p['name']!;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _buildManifestItem(
                                title: name,
                                subtitle:
                                    isAr ? p['pickupAr']! : p['pickupEn']!,
                                phone: p['phone']!,
                                routeLabel: routeLabel,
                                onCall: () => _launchDialerCall(
                                  context,
                                  rawPhone: p['phone']!,
                                  contactName: name,
                                  isAr: isAr,
                                ),
                                onNoShow: () => _reportNoShow(
                                  context,
                                  name: name,
                                  routeLabel: routeLabel,
                                  mockId: p['id'],
                                ),
                                isAr: isAr,
                              ),
                            );
                          })
                        else
                          ...bookings.map((b) {
                            final name = b.passengerName.isNotEmpty
                                ? b.passengerName
                                : (isAr ? 'راكب مشوار' : 'MASHWAR Passenger');
                            final pickup = b.pickupLocation.isNotEmpty
                                ? b.pickupLocation
                                : origin;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _buildManifestItem(
                                title: name,
                                subtitle: pickup,
                                phone: b.passengerPhone,
                                routeLabel: routeLabel,
                                seats: b.seats,
                                otpCode: b.otpCode,
                                recipientId: b.passengerId,
                                contextId: b.rideId,
                                onCall: () => _launchDialerCall(
                                  context,
                                  rawPhone: b.passengerPhone,
                                  contactName: name,
                                  isAr: isAr,
                                ),
                                onNoShow: b.status == BookingStatus.active
                                    ? null
                                    : () => _reportNoShow(
                                          context,
                                          name: name,
                                          routeLabel: routeLabel,
                                          booking: b,
                                        ),
                                isAr: isAr,
                              ),
                            );
                          }),
                        const SizedBox(height: AppDimens.space16),
                        Text(
                          isAr
                              ? 'الطرود (${liveParcels.length})'
                              : 'Parcels (${liveParcels.length})',
                          style: AppTypography.title().copyWith(fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        if (liveParcels.isEmpty)
                          _buildEmptyCard(
                            isAr
                                ? 'لا توجد طرود مخصصة لهذه الرحلة حالياً'
                                : 'No parcels assigned to this trip yet',
                          )
                        else
                          ...liveParcels.map(
                            (p) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _buildParcelCard(context, p, isAr),
                            ),
                          ),
                        const SizedBox(height: 14),
                        MashwarButton(
                          text: isAr
                              ? 'فتح الملاحة عبر Google Maps'
                              : 'Open Route in Google Maps',
                          variant: MashwarButtonVariant.secondary,
                          icon: const Icon(
                            Icons.map_outlined,
                            color: AppColors.teal,
                            size: 18,
                          ),
                          onPressed: () => _launchExternalRouteMap(
                            context,
                            origin: origin,
                            destination: destination,
                            isAr: isAr,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Start Trip CTA — the ONLY place a ride is started.
                  MashwarButton(
                    key: const ValueKey('driver_start_trip_btn'),
                    text: isInTransit
                        ? (isAr ? 'متابعة الرحلة' : 'Continue Trip')
                        : (isAr ? 'بدأت الرحلة الآن' : 'Start Trip Now'),
                    isLoading: _isStarting,
                    onPressed: () =>
                        _startTrip(isAr: isAr, targetRide: targetRide),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyCard(String message) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.slateBorder),
      ),
      child: Text(message, style: AppTypography.bodySecondary()),
    );
  }

  Widget _buildParcelCard(BuildContext context, ParcelModel p, bool isAr) {
    final awaitingPickup = p.status == ParcelStatusStep.accepted;
    final inTransit = p.status == ParcelStatusStep.inTransit;
    final badgeLabel = awaitingPickup
        ? (isAr ? 'بانتظار الاستلام' : 'Awaiting pickup')
        : inTransit
            ? (isAr ? 'في الطريق' : 'In Transit')
            : (isAr ? 'في عهدتك' : 'With Driver');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.slateBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.slateBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.slateBorder),
                ),
                child: const Icon(
                  Icons.inventory_2_outlined,
                  color: AppColors.navy,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${p.description} · ${p.size.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body(color: AppColors.navy).copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    Text(
                      isAr
                          ? 'تسليم إلى ${p.receiverName}'
                          : 'Deliver to ${p.receiverName}',
                      style: AppTypography.bodySecondary(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              MashwarBadge(
                type: awaitingPickup ? BadgeType.newBadge : BadgeType.success,
                customLabel: badgeLabel,
              ),
            ],
          ),
          if (awaitingPickup) ...[
            const SizedBox(height: 12),
            MashwarButton(
              key: ValueKey('driver_parcel_pickup_otp_${p.id}'),
              text: isAr ? 'تأكيد الاستلام بالكود' : 'Verify Pickup OTP',
              height: 42,
              icon: const Icon(
                Icons.pin_outlined,
                color: Colors.white,
                size: 18,
              ),
              onPressed: () => _verifyParcelPickup(context, p, isAr),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildManifestItem({
    required String title,
    required String subtitle,
    required String phone,
    required String routeLabel,
    required VoidCallback onCall,
    required VoidCallback? onNoShow,
    required bool isAr,
    int? seats,
    String? otpCode,
    String? recipientId,
    String? contextId,
  }) {
    final hasOtp = otpCode != null && otpCode.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.slateBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              MashwarUserAvatar(
                avatarUrl: null,
                fullName: title,
                size: 38,
                borderWidth: 1.0,
                borderColor: AppColors.slateBorder,
                autoCommunityPortrait: true,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body(color: AppColors.navy).copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySecondary()
                          .copyWith(fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: isAr ? 'محادثة' : 'Chat',
                icon: const Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: AppColors.navy,
                  size: 19,
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(
                        driverName: title,
                        driverCar: subtitle,
                        tripRoute: routeLabel,
                        driverPhone: phone,
                        recipientId: recipientId,
                        contextType: recipientId != null ? 'ride' : null,
                        contextId: contextId,
                      ),
                    ),
                  );
                },
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: isAr ? 'اتصال' : 'Call',
                icon: const Icon(
                  Icons.phone_outlined,
                  color: AppColors.teal,
                  size: 19,
                ),
                onPressed: onCall,
              ),
            ],
          ),
          if (seats != null || hasOtp || onNoShow != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (seats != null)
                  MashwarBadge(
                    type: BadgeType.newBadge,
                    customLabel: isAr ? '$seats مقعد' : '$seats seat(s)',
                  ),
                if (hasOtp)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.tealSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.teal.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      isAr ? 'كود الصعود: $otpCode' : 'Boarding code: $otpCode',
                      style: AppTypography.label(color: AppColors.teal)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                if (onNoShow != null)
                  TextButton(
                    onPressed: onNoShow,
                    child: Text(
                      isAr ? 'لم يحضر' : 'No Show',
                      style: AppTypography.label(color: AppColors.danger)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// Page 48: الرحلة جارية للسائق وإدخال كود التسليم (Driver In-Transit & Parcel Handover)
class DriverInTransitScreen extends StatefulWidget {
  final RideModel? ride;

  const DriverInTransitScreen({super.key, this.ride});

  @override
  State<DriverInTransitScreen> createState() => _DriverInTransitScreenState();
}

class _DriverInTransitScreenState extends State<DriverInTransitScreen> {
  bool get _isLiveMode =>
      AppEnvironment.isFirebaseRuntimeActive && !AppEnvironment.useDevMocks;

  final Set<String> _deliveredParcelIds = <String>{};
  bool _isEnding = false;

  RideModel? _resolveRide(RidesProvider? rides) {
    final base = widget.ride;
    if (rides == null || base == null) return base;
    for (final r in [...rides.myPublishedRides, ...rides.allRides]) {
      if (r.id == base.id) return r;
    }
    return base;
  }

  /// REAL carrier parcels currently on board (plus ones delivered this session).
  List<ParcelModel> _onBoardParcels(ParcelsProvider? parcels, String uid) {
    if (parcels == null || uid.isEmpty) return const <ParcelModel>[];
    return parcels.parcels
        .where((p) =>
            p.driverId == uid &&
            !p.isCancelled &&
            !p.isDisputed &&
            (p.status == ParcelStatusStep.handedOver ||
                p.status == ParcelStatusStep.inTransit ||
                _deliveredParcelIds.contains(p.id)))
        .toList();
  }

  Future<void> _openDeliveryCodeSheet(
    BuildContext parentContext,
    ParcelModel parcel,
  ) async {
    final isAr = parentContext.read<SettingsProvider>().isArabic;
    final parcels = Provider.of<ParcelsProvider?>(
      parentContext,
      listen: false,
    );
    if (parcels == null) return;
    final messenger = ScaffoldMessenger.maybeOf(parentContext);
    final ok = await _showParcelOtpSheet(
      parentContext,
      isAr: isAr,
      title: isAr ? 'تسليم الطرد' : 'Parcel Handover',
      subtitle: isAr
          ? 'اطلب رمز التسليم المكون من 4 أرقام من المستلم'
          : 'Enter the 4-digit recipient delivery code',
      confirmLabel: isAr ? 'تأكيد التسليم' : 'Confirm Delivery',
      errorText: isAr
          ? 'رمز التسليم غير صحيح. يرجى التأكد من المستلم'
          : 'Incorrect delivery code. Please verify with recipient',
      onSubmit: (code) => parcels.verifyDeliveryOtp(parcel.id, code),
    );
    if (ok == true) {
      if (!mounted) return;
      setState(() => _deliveredParcelIds.add(parcel.id));
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم توثيق تسليم الطرد بنجاح!'
                : 'Parcel delivery verified and completed!',
          ),
          backgroundColor: AppColors.teal,
        ),
      );
    }
  }

  Future<void> _endTrip(bool isAr) async {
    if (_isEnding) return;
    final rides = Provider.of<RidesProvider?>(context, listen: false);
    final auth = Provider.of<AuthProvider?>(context, listen: false);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    final ride = _resolveRide(rides);

    if (ride != null && rides != null) {
      setState(() => _isEnding = true);
      // Marks the ride + confirmed/active bookings `completed` and notifies
      // passengers to rate the trip (persisted via the rides repository).
      final updated = rides.completeRide(ride.id);
      if (updated == null && _isLiveMode) {
        setState(() => _isEnding = false);
        messenger?.showSnackBar(
          SnackBar(
            content: Text(
              rides.lastError ??
                  (isAr ? 'تعذّر إنهاء الرحلة' : 'Failed to end the trip'),
            ),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      }
    } else if (_isLiveMode) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'لا توجد رحلة محددة لإنهائها' : 'No ride selected to end',
          ),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    // Local demo wallet credit is dev-mock only; live earnings are server-side.
    if (!_isLiveMode && auth != null && auth.isAuthenticated) {
      final earnedQar = (ride?.pricePerSeat ?? 35) * 2;
      auth.depositWalletFunds(
        amount: earnedQar.toDouble(),
        methodAr: 'عائد رحلة تشاركية',
        methodEn: 'Shared Trip Earning',
      );
    }
    navigator.pop();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم إنهاء الرحلة وإشعار الركاب لتقييمها'
              : 'Trip completed — passengers notified to rate',
        ),
        backgroundColor: AppColors.teal,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final rides = Provider.of<RidesProvider?>(context);
    final parcelsProvider = Provider.of<ParcelsProvider?>(context);
    final uid = _currentUidOf(context);
    final ride = _resolveRide(rides);
    final origin = ride?.fromCity ?? 'الرياض';
    final destination = ride?.toCity ?? 'الدمام';
    final parcels = _onBoardParcels(parcelsProvider, uid);
    final confirmedBookings = ride != null && rides != null
        ? rides.confirmedBookingsForRide(ride.id)
        : const <BookingModel>[];
    final onBoardPassengers = confirmedBookings.length;
    final effectiveRide = ride ??
        RideModel(
          id: 'ride_transit_ref',
          driverId: uid.isNotEmpty ? uid : null,
          driverName: 'كابتن مشوار',
          driverCar: 'Sedan',
          driverPhone: '55123456',
          fromCity: origin,
          toCity: destination,
          pickupPoint: origin,
          dropoffPoint: destination,
          departureTime: '08:00 ص',
          departureDate: 'اليوم',
          remainingSeats: 2,
          totalSeats: 4,
          pricePerSeat: 35,
          acceptsParcels: true,
          parcelPrice: 25,
          status: 'in_transit',
        );
    final journeyPlan = TripStopPlanner.buildCombinedJourneyPlan(
      ride: effectiveRide,
      acceptedBookings: confirmedBookings,
      acceptedParcels: parcels,
      isAr: isAr,
    );

    return Scaffold(
      backgroundColor: AppColors.slateBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.slateBorder),
        ),
        leading: IconButton(
          tooltip: isAr ? 'رجوع' : 'Back',
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.navy,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          isAr ? 'الرحلة جارية' : 'In Transit (Driver)',
          style: AppTypography.title(),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Live route & navigation card
                  Container(
                    padding: const EdgeInsets.all(AppDimens.space16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.slateBorder),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.tealSurface,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.navigation_rounded,
                                color: AppColors.teal,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isAr
                                        ? '${context.trCity(origin)} ← ${context.trCity(destination)}'
                                        : '${context.trCity(origin)} → ${context.trCity(destination)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.body(
                                      color: AppColors.navy,
                                    ).copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    isAr
                                        ? '$onBoardPassengers ركاب على متن الرحلة · ${parcels.length} طرود'
                                        : '$onBoardPassengers passengers on board · ${parcels.length} parcels',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.bodySecondary(),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            MashwarBadge(
                              type: BadgeType.active,
                              customLabel: isAr ? 'جارية' : 'Live',
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        MashwarButton(
                          key: const ValueKey('driver_transit_open_gmaps_btn'),
                          text: isAr
                              ? 'فتح الملاحة في Google Maps'
                              : 'Navigate in Google Maps',
                          variant: MashwarButtonVariant.secondary,
                          height: 42,
                          icon: const Icon(
                            Icons.map_outlined,
                            color: AppColors.teal,
                            size: 18,
                          ),
                          onPressed: () => _launchExternalRouteMap(
                            context,
                            origin: origin,
                            destination: destination,
                            isAr: isAr,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppDimens.space16),

                  // Combined Multi-Stop Planner + REAL parcels on board with Delivery OTP handover
                  Expanded(
                    child: ListView(
                      children: [
                        if (journeyPlan.hasAcceptedItems)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _DriverCombinedStopPlannerCard(
                              plan: journeyPlan,
                              isAr: isAr,
                            ),
                          ),
                        if (parcels.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.slateBorder),
                            ),
                            child: Text(
                              isAr
                                  ? 'لا توجد طرود للتسليم في هذه الرحلة'
                                  : 'No parcels to deliver on this trip',
                              style: AppTypography.bodySecondary(),
                            ),
                          )
                        else
                          ...parcels.map((p) => _buildDeliveryTile(p, isAr)),
                      ],
                    ),
                  ),

                  // End Trip CTA
                  MashwarButton(
                    key: const ValueKey('driver_end_trip_btn'),
                    text: isAr ? 'انتهت الرحلة' : 'End Trip',
                    isLoading: _isEnding,
                    onPressed: () => _endTrip(isAr),
                  ),
                  const SizedBox(height: 10),
                  MashwarButton(
                    text: isAr ? 'طوارئ SOS' : 'Emergency SOS',
                    variant: MashwarButtonVariant.subtleDanger,
                    onPressed: () {
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => const EmergencySosSheet(),
                      );
                    },
                  ),
                  const SizedBox(height: AppDimens.space8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeliveryTile(ParcelModel p, bool isAr) {
    final delivered =
        _deliveredParcelIds.contains(p.id) ||
            p.status == ParcelStatusStep.delivered;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.slateBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: delivered ? AppColors.tealSurface : AppColors.slateBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.slateBorder),
            ),
            child: Icon(
              delivered
                  ? Icons.check_circle_rounded
                  : Icons.inventory_2_outlined,
              color: delivered ? AppColors.teal : AppColors.navy,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr
                      ? 'طرد للتسليم: ${p.description} ← ${p.receiverName}'
                      : 'Parcel to deliver: ${p.description} → ${p.receiverName}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(color: AppColors.navy).copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                Text(
                  delivered
                      ? (isAr
                          ? 'تم التحقق من رمز التسليم ✓'
                          : 'Delivery OTP verified ✓')
                      : (isAr
                          ? 'اطلب الرمز عند الالتقاء'
                          : 'Verify recipient OTP code'),
                  style: AppTypography.bodySecondary(),
                ),
              ],
            ),
          ),
          if (delivered)
            MashwarBadge(
              type: BadgeType.success,
              customLabel: isAr ? 'تم التسليم' : 'Delivered',
            )
          else
            ElevatedButton(
              key: ValueKey('driver_parcel_delivery_otp_${p.id}'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => _openDeliveryCodeSheet(context, p),
              child: Text(isAr ? 'تسليم بالكود' : 'Delivery OTP'),
            ),
        ],
      ),
    );
  }
}

String _currentUidOf(BuildContext context) {
  final auth = Provider.of<AuthProvider?>(context, listen: false);
  return auth?.user.id ?? '';
}

/// Shared 4-digit OTP entry sheet used for parcel pickup and delivery
/// verification. Resolves `true` once [onSubmit] verifies the code.
Future<bool?> _showParcelOtpSheet(
  BuildContext parentContext, {
  required bool isAr,
  required String title,
  required String subtitle,
  required String confirmLabel,
  required String errorText,
  required Future<bool> Function(String code) onSubmit,
}) {
  final codeCtrl = TextEditingController();
  bool isError = false;
  bool isBusy = false;

  return showModalBottomSheet<bool>(
    context: parentContext,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppDimens.radiusBottomSheet),
      ),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (sheetContext, setSheetState) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(
              left: AppDimens.space24,
              right: AppDimens.space24,
              top: AppDimens.space16,
              bottom:
                  MediaQuery.of(sheetContext).viewInsets.bottom +
                      AppDimens.space24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MashwarSheetHeader(
                  title: title,
                  subtitle: subtitle,
                  onClose: () => Navigator.of(ctx).pop(false),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const ValueKey('driver_parcel_otp_field'),
                  controller: codeCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  textAlign: TextAlign.center,
                  onChanged: (_) {
                    if (isError) {
                      setSheetState(() => isError = false);
                    }
                  },
                  style: AppTypography.largeTitle().copyWith(
                    letterSpacing: 8,
                    fontSize: 24,
                  ),
                  decoration: InputDecoration(
                    hintText: '••••',
                    counterText: '',
                    filled: true,
                    fillColor: AppColors.slateBg,
                    errorText: isError ? errorText : null,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.slateBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppColors.navy,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                MashwarButton(
                  key: const ValueKey('driver_parcel_otp_confirm_btn'),
                  text: confirmLabel,
                  isLoading: isBusy,
                  onPressed: () async {
                    if (isBusy) return;
                    final entered = codeCtrl.text.replaceAll(' ', '').trim();
                    setSheetState(() => isBusy = true);
                    bool verified = false;
                    try {
                      verified = entered.isNotEmpty && await onSubmit(entered);
                    } catch (_) {
                      verified = false;
                    }
                    if (!ctx.mounted) return;
                    if (verified) {
                      Navigator.of(ctx).pop(true);
                    } else {
                      setSheetState(() {
                        isBusy = false;
                        isError = true;
                      });
                    }
                  },
                ),
                const SizedBox(height: 8),
                MashwarButton(
                  text: isAr ? 'رجوع' : 'Back',
                  variant: MashwarButtonVariant.secondary,
                  onPressed: () => Navigator.of(ctx).pop(false),
                ),
              ],
            ),
          ),
        );
      },
    ),
  ).whenComplete(() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      codeCtrl.dispose();
    });
  });
}
