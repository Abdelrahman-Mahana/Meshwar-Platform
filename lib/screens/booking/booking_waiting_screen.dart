import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../data/models/booking_model.dart';
import '../../data/models/ride_model.dart';
import '../../state/rides_provider.dart';
import 'booking_result_screen.dart';

class BookingWaitingScreen extends StatefulWidget {
  const BookingWaitingScreen({
    super.key,
    required this.ride,
    required this.seatsCount,
    required this.totalPrice,
  });

  final RideModel ride;
  final int seatsCount;
  final int totalPrice;

  @override
  State<BookingWaitingScreen> createState() => _BookingWaitingScreenState();
}

class _BookingWaitingScreenState extends State<BookingWaitingScreen> {
  static const Color _saudiCanvasLight = Color(0xFFF4F7FB);
  static const Color _saudiCanvasDark = Color(0xFF0A1626);
  static const Color _saudiSurfaceLight = Color(0xFFFFFFFF);
  static const Color _saudiSurfaceDark = Color(0xFF13263E);
  static const Color _saudiNavy = Color(0xFF0A2240);
  static const Color _saudiGold = Color(0xFFF5A524);
  static const Color _saudiBorderLight = Color(0xFFDCE4EE);
  static const Color _saudiBorderDark = Color(0xFF213A58);

  int _secondsLeft = 28 * 60 + 40;
  Timer? _countdownTimer;
  bool _isTimedOut = false;
  bool _isRefreshing = false;
  bool _hasNavigated = false;

  /// Booking ids already cancelled when this screen opened (stale attempts on
  /// the same ride) — they must not be mistaken for a fresh driver decline.
  Set<String>? _staleCancelledBookingIds;

  void _cancelTimers() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft > 0) {
        setState(() => _secondsLeft--);
      } else {
        setState(() => _isTimedOut = true);
        _cancelTimers();
      }
    });
  }

  @override
  void dispose() {
    _cancelTimers();
    super.dispose();
  }

  RideModel? _findTrackedRide(RidesProvider? rides) {
    if (rides == null) return null;
    if (rides.activeBooking?.id == widget.ride.id) {
      return rides.activeBooking;
    }
    for (final r in rides.bookedRides) {
      if (r.id == widget.ride.id) return r;
    }
    for (final r in rides.allRides) {
      if (r.id == widget.ride.id) return r;
    }
    return null;
  }

  /// Watches the passenger's LIVE booking for this ride and transitions:
  /// `confirmed`/`active` -> confirmed result, `cancelled` -> declined result.
  void _checkBookingStatusAndTransition(RidesProvider? rides) {
    if (rides == null) return;
    _staleCancelledBookingIds ??= rides.passengerBookings
        .where((b) =>
            b.rideId == widget.ride.id && b.status == BookingStatus.cancelled)
        .map((b) => b.id)
        .toSet();
    if (_hasNavigated || _isTimedOut) return;
    final booking = rides.bookingForRide(widget.ride.id);
    if (booking == null) return;
    final isConfirmed = booking.status == BookingStatus.confirmed ||
        booking.status == BookingStatus.active;
    final isRejected = booking.status == BookingStatus.cancelled &&
        !(_staleCancelledBookingIds?.contains(booking.id) ?? false);
    if (!isConfirmed && !isRejected) return;

    final tracked = _findTrackedRide(rides) ?? widget.ride;
    _hasNavigated = true;
    _cancelTimers();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MashwarPageRoute(
          builder: (_) => BookingResultScreen(
            ride: tracked,
            isConfirmed: isConfirmed,
            totalPrice: widget.totalPrice,
          ),
        ),
      );
    });
  }

  Future<void> _handleRefreshStatus(bool isAr) async {
    if (_isRefreshing) return;
    final rides = context.read<RidesProvider?>();
    if (rides == null) return;
    setState(() => _isRefreshing = true);
    try {
      await rides.loadRides();
      if (!mounted) return;
      _checkBookingStatusAndTransition(rides);
      if (!_hasNavigated) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'لا يزال الطلب بانتظار رد السائق — تم تحديث الحالة'
                  : 'Still waiting for driver response — status refreshed',
            ),
            backgroundColor: AppColors.navy,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  void _handleCancelRequest(bool isAr) {
    _cancelTimers();
    final rides = context.read<RidesProvider?>();
    rides?.cancelBooking(
      bookingId: rides.bookingForRide(widget.ride.id)?.id,
      reason: 'passenger_cancelled',
    );
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).popUntil((route) => route.isFirst);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          isAr ? 'تم إلغاء طلب الحجز بنجاح' : 'Booking request cancelled',
        ),
      ),
    );
  }

  String get _formattedTime {
    final m = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final s = (_secondsLeft % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final rides = Provider.of<RidesProvider?>(context);
    _checkBookingStatusAndTransition(rides);

    if (_isTimedOut) {
      return _buildTimedOutView(isAr);
    }

    final driverFirstName = widget.ride.driverName.trim().isNotEmpty
        ? widget.ride.driverName.trim().split(' ').first
        : (isAr ? 'المسافر' : 'Driver');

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
          isAr ? 'طلب حجز قيد التأكيد' : 'Booking Pending',
          style: AppTypography.title(color: titleColor).copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(start: 10),
          child: IconButton(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            tooltip: isAr ? 'إغلاق' : 'Close',
            icon: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: canvasBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Icon(
                Icons.close_rounded,
                color: titleColor,
                size: 18,
              ),
            ),
            onPressed: () {
              _cancelTimers();
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.space20,
                vertical: AppDimens.space16,
              ),
              child: MashwarFadeSlideIn(
                duration: const Duration(milliseconds: 260),
                child: Column(
                  children: [
                    // Executive Countdown Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppDimens.space24),
                      decoration: BoxDecoration(
                        color: surfaceBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: borderColor,
                          width: AppDimens.borderWidth,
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
                        children: [
                          Container(
                            width: 100,
                            height: 100,
                            decoration: BoxDecoration(
                              color: canvasBg,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _saudiGold,
                                width: 2.5,
                              ),
                            ),
                            child: Center(
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    _formattedTime,
                                    style: AppTypography.title(
                                      color: titleColor,
                                    ).copyWith(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppDimens.space16),
                          Text(
                            isAr
                                ? 'بانتظار رد $driverFirstName'
                                : "Waiting for $driverFirstName's response",
                            textAlign: TextAlign.center,
                            style: AppTypography.largeTitle(color: titleColor)
                                .copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isAr
                                ? 'سنبلغك فور قبول الطلب وإصدار رمز الصعود QR و OTP. في حال انتهاء المهلة يُلغى الطلب تلقائياً.'
                                : 'We will notify you as soon as they confirm and issue your QR & OTP pass. Request expires automatically if unanswered.',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodySecondary(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppDimens.space16),

                    // Ride Info Summary Card
                    Container(
                      padding: const EdgeInsets.all(AppDimens.space16),
                      decoration: BoxDecoration(
                        color: surfaceBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: borderColor,
                          width: AppDimens.borderWidth,
                        ),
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
                              border: Border.all(
                                color: borderColor,
                                width: AppDimens.borderWidth,
                              ),
                            ),
                            child: MashwarRouteTimeline(
                              from: context.trCity(widget.ride.fromCity),
                              to: context.trCity(widget.ride.toCity),
                              compact: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildRow(
                            isAr ? 'الموعد' : 'Schedule',
                            '${context.trDate(widget.ride.departureDate)} · ${widget.ride.departureTime}',
                          ),
                          Divider(
                            height: 20,
                            color: borderColor,
                          ),
                          _buildRow(
                            isAr ? 'المسافر' : 'Driver',
                            widget.ride.driverName,
                          ),
                          Divider(
                            height: 20,
                            color: borderColor,
                          ),
                          _buildRow(
                            isAr ? 'المقاعد والإجمالي' : 'Seats & Total',
                            '${widget.seatsCount} · ${widget.totalPrice} ${isAr ? "ر.س" : "SAR"}',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppDimens.space24),
                    MashwarButton(
                      key: const ValueKey('booking_waiting_refresh_btn'),
                      text: isAr ? 'تحديث حالة الطلب' : 'Refresh Booking Status',
                      isLoading: _isRefreshing,
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      onPressed: () => _handleRefreshStatus(isAr),
                    ),
                    const SizedBox(height: 10),
                    MashwarButton(
                      key: const ValueKey('booking_waiting_cancel_btn'),
                      text: isAr ? 'إلغاء الطلب' : 'Cancel Request',
                      variant: MashwarButtonVariant.secondary,
                      onPressed: () => _handleCancelRequest(isAr),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTimedOutView(bool isAr) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

    return Scaffold(
      backgroundColor: canvasBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimens.space24),
          child: Column(
            children: [
              const Spacer(flex: 3),
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: _saudiGold.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _saudiGold.withValues(alpha: 0.4),
                    width: 1.5,
                  ),
                ),
                child: const Icon(
                  Icons.timer_off_outlined,
                  size: 38,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: AppDimens.space16),
              Text(
                isAr ? 'انتهت مهلة الانتظار' : 'Time Expired',
                style: AppTypography.largeTitle(color: titleColor)
                    .copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                isAr
                    ? 'لم يتمكن المسافر من الرد خلال المهلة المحددة. يمكنك اختيار رحلة أخرى متاحة فوراً.'
                    : "Driver didn't respond in time. Try finding another available ride.",
                textAlign: TextAlign.center,
                style: AppTypography.bodySecondary(),
              ),
              const Spacer(flex: 4),
              MashwarButton(
                text: isAr ? 'البحث عن رحلة أخرى' : 'Search other rides',
                onPressed: () {
                  final rides = context.read<RidesProvider?>();
                  rides?.cancelBooking(
                    bookingId: rides.bookingForRide(widget.ride.id)?.id,
                    reason: 'passenger_cancelled',
                  );
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
              ),
              const SizedBox(height: AppDimens.space24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTypography.label(color: AppColors.textSecondary)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppTypography.body(),
          ),
        ),
      ],
    );
  }
}
