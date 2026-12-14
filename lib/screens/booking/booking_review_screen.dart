import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/alert_banner.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../data/models/ride_model.dart';
import '../../state/auth_provider.dart';
import '../../state/rides_provider.dart';
import 'booking_waiting_screen.dart';

class BookingReviewScreen extends StatefulWidget {
  const BookingReviewScreen({
    super.key,
    required this.ride,
    this.initialSeats = 1,
    this.hasPriceChanged = false,
  });

  final RideModel ride;
  final int initialSeats;
  final bool hasPriceChanged;

  @override
  State<BookingReviewScreen> createState() => _BookingReviewScreenState();
}

class _BookingReviewScreenState extends State<BookingReviewScreen> {
  static const Color _saudiCanvasLight = Color(0xFFF4F7FB);
  static const Color _saudiCanvasDark = Color(0xFF0A1626);
  static const Color _saudiSurfaceLight = Color(0xFFFFFFFF);
  static const Color _saudiSurfaceDark = Color(0xFF13263E);
  static const Color _saudiNavy = Color(0xFF0A2240);
  static const Color _saudiGold = Color(0xFFF5A524);
  static const Color _saudiBorderLight = Color(0xFFDCE4EE);
  static const Color _saudiBorderDark = Color(0xFF213A58);

  late int _seats;
  late String _paymentMethod;
  bool _isLoading = false;
  bool _showSeatsWarning = false;

  int get _maxSeats => math.max(1, widget.ride.remainingSeats);

  RideModel _resolveLiveRide(RidesProvider? rides) {
    if (rides == null) return widget.ride;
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
  void initState() {
    super.initState();
    _seats = widget.initialSeats.clamp(1, _maxSeats);
    final currentMethod =
        context.read<AuthProvider?>()?.selectedPaymentMethod ?? 'cash';
    _paymentMethod =
        currentMethod == 'bank_transfer_manual' ? 'bank_transfer_manual' : 'cash';
  }

  void _handleIncrement(RideModel liveRide) {
    if (_seats >= liveRide.remainingSeats) {
      setState(() => _showSeatsWarning = true);
    } else {
      final nextSeats = _seats + 1;
      setState(() {
        _seats = nextSeats;
        _showSeatsWarning = false;
      });
      context.read<RidesProvider?>()?.setSeatsCount(nextSeats);
    }
  }

  void _handleDecrement() {
    if (_seats > 1) {
      final nextSeats = _seats - 1;
      setState(() {
        _seats = nextSeats;
        _showSeatsWarning = false;
      });
      context.read<RidesProvider?>()?.setSeatsCount(nextSeats);
    }
  }

  void _selectPaymentMethod(String method) {
    setState(() => _paymentMethod = method);
    context.read<AuthProvider?>()?.setSelectedPaymentMethod(method);
  }

  Future<void> _submitBooking() async {
    if (_isLoading) return;
    final ridesProvider = context.read<RidesProvider?>();
    final authProvider = context.read<AuthProvider?>();
    final liveRide = _resolveLiveRide(ridesProvider);
    final currentUid = authProvider?.user.id.trim() ?? '';
    final isOwnRide =
        currentUid.isNotEmpty && liveRide.driverId?.trim() == currentUid;
    if (isOwnRide ||
        liveRide.isFull ||
        liveRide.isExpiredAt() ||
        liveRide.status != 'active') {
      return;
    }

    final int effectiveSeats =
        _seats.clamp(1, math.max(1, liveRide.remainingSeats)).toInt();
    setState(() {
      _seats = effectiveSeats;
      _isLoading = true;
    });

    final isAr = context.isArabic;
    final messenger = ScaffoldMessenger.maybeOf(context);
    authProvider?.setSelectedPaymentMethod(_paymentMethod);
    ridesProvider?.setSeatsCount(effectiveSeats);
    final ok = ridesProvider != null
        ? await ridesProvider.bookRide(liveRide, seats: effectiveSeats)
        : true;

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (!ok) {
      final errDetail = ridesProvider.lastError?.trim();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            errDetail != null && errDetail.isNotEmpty
                ? (isAr
                    ? 'تعذّر إتمام الحجز: $errDetail'
                    : 'Booking failed: $errDetail')
                : (isAr
                    ? 'تعذّر إتمام الحجز. تحقق من توفر المقاعد وحاول مجدداً.'
                    : 'Failed to complete booking. Please check seat availability and retry.'),
          ),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final unitPrice = widget.hasPriceChanged
        ? liveRide.pricePerSeat + 10
        : liveRide.pricePerSeat;
    final total = effectiveSeats * unitPrice;
    Navigator.of(context).pushReplacement(
      MashwarPageRoute(
        builder: (_) => BookingWaitingScreen(
          ride: liveRide,
          seatsCount: effectiveSeats,
          totalPrice: total,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ridesProvider = context.watch<RidesProvider?>();
    final authProvider = context.watch<AuthProvider?>();
    final liveRide = _resolveLiveRide(ridesProvider);
    final currentUid = authProvider?.user.id.trim() ?? '';
    final isOwnRide =
        currentUid.isNotEmpty && liveRide.driverId?.trim() == currentUid;
    final isExpired = liveRide.isExpiredAt();
    final isNotActive = liveRide.status != 'active';
    final isFull = liveRide.isFull;
    final canBook = !isOwnRide && !isExpired && !isNotActive && !isFull;

    final int effectiveSeats = isFull
        ? _seats
        : _seats.clamp(1, math.max(1, liveRide.remainingSeats)).toInt();
    final unitPrice = widget.hasPriceChanged
        ? liveRide.pricePerSeat + 10
        : liveRide.pricePerSeat;
    final total = effectiveSeats * unitPrice;
    final isAr = context.isArabic;

    String? blockedReason;
    AlertBannerType blockedBannerType = AlertBannerType.warning;
    if (isOwnRide) {
      blockedReason = isAr
          ? 'لا يمكنك حجز مقعد في رحلتك الخاصة'
          : 'You cannot book a seat on your own trip';
      blockedBannerType = AlertBannerType.info;
    } else if (isNotActive) {
      blockedReason = liveRide.status == 'cancelled'
          ? (isAr
              ? 'قام المسافر بإلغاء هذه الرحلة ولم تعد متاحة للحجز'
              : 'The traveler cancelled this ride — booking is closed')
          : (isAr
              ? 'هذه الرحلة انطلقت أو اكتملت ولم تعد متاحة للحجز'
              : 'This ride is already in progress or completed');
      blockedBannerType = AlertBannerType.danger;
    } else if (isExpired) {
      blockedReason = isAr
          ? 'انتهى موعد انطلاق هذه الرحلة ولم تعد متاحة للحجز'
          : 'This ride\'s departure time has passed and it is no longer bookable';
      blockedBannerType = AlertBannerType.danger;
    } else if (isFull) {
      blockedReason = isAr
          ? 'اكتملت مقاعد هذه الرحلة بالكامل'
          : 'All seats on this ride are now full';
      blockedBannerType = AlertBannerType.warning;
    }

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
          isAr ? 'مراجعة الحجز' : 'Booking Review',
          style: AppTypography.title(color: titleColor).copyWith(
            fontSize: 18,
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
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppDimens.space16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (blockedReason != null) ...[
                          AlertBanner(
                            key: const ValueKey('booking_blocked_banner'),
                            message: blockedReason,
                            type: blockedBannerType,
                          ),
                          const SizedBox(height: AppDimens.space12),
                        ],
                        if (widget.hasPriceChanged) ...[
                          AlertBanner(
                            message: isAr
                                ? 'تم تعديل السعر من ${liveRide.pricePerSeat} إلى $unitPrice ر.س. يرجى المراجعة قبل المتابعة'
                                : 'Price changed from ${liveRide.pricePerSeat} to $unitPrice SAR. Review before confirming',
                            type: AlertBannerType.warning,
                          ),
                          const SizedBox(height: AppDimens.space12),
                        ],
                        if (_showSeatsWarning && canBook) ...[
                          AlertBanner(
                            message: isAr
                                ? 'المتاح في الرحلة ${liveRide.remainingSeats} ${liveRide.remainingSeats == 1 ? "مقعد فقط" : "مقاعد فقط"}'
                                : 'Only ${liveRide.remainingSeats} ${liveRide.remainingSeats == 1 ? "seat" : "seats"} remaining on this ride',
                            type: AlertBannerType.warning,
                          ),
                          const SizedBox(height: AppDimens.space12),
                        ],

                        // Trip & Traveler Route Card
                        MashwarFadeSlideIn(
                          duration: const Duration(milliseconds: 240),
                          offsetY: 10,
                          child: Container(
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
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    MashwarUserAvatar(
                                      avatarUrl: null,
                                      fullName: widget.ride.driverName,
                                      size: 46,
                                      borderWidth: 1.5,
                                      borderColor: borderColor,
                                      autoCommunityPortrait: true,
                                      showVerifiedBadge: widget.ride.isVerified,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            context.trRoute(
                                              '${widget.ride.fromCity} ← ${widget.ride.toCity}',
                                            ),
                                            style: AppTypography.title(
                                              color: titleColor,
                                            ).copyWith(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${widget.ride.driverName} · ${context.trDate(widget.ride.departureDate)} · ${widget.ride.departureTime}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.bodySmall(),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _saudiGold.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: _saudiGold.withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          isAr
                                              ? 'يتطلب موافقة الكابتن'
                                              : 'Approval Required',
                                          style: AppTypography.label(
                                            color: isDark
                                                ? _saudiGold
                                                : AppColors.goldDark,
                                          ).copyWith(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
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
                                    from: widget.ride.pickupPoint,
                                    to: widget.ride.dropoffPoint,
                                    compact: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppDimens.space16),

                        // Seats Counter Card
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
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
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isAr ? 'عدد المقاعد' : 'Number of Seats',
                                      style: AppTypography.body(color: titleColor)
                                          .copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      isAr
                                          ? 'المتاح: ${liveRide.remainingSeats} · $unitPrice ر.س للمقعد'
                                          : 'Available: ${liveRide.remainingSeats} · $unitPrice SAR / seat',
                                      style: AppTypography.bodySmall(),
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                children: [
                                  _buildCounterButton(
                                    buttonKey: const ValueKey(
                                      'booking_seats_decrement_btn',
                                    ),
                                    icon: Icons.remove_rounded,
                                    enabled: canBook && effectiveSeats > 1,
                                    onTap: _handleDecrement,
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                    ),
                                    child: Text(
                                      '$effectiveSeats',
                                      key: const ValueKey(
                                        'booking_seats_count_text',
                                      ),
                                      style: AppTypography.title(
                                        color: titleColor,
                                      ).copyWith(fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                  _buildCounterButton(
                                    buttonKey: const ValueKey(
                                      'booking_seats_increment_btn',
                                    ),
                                    icon: Icons.add_rounded,
                                    enabled: canBook,
                                    onTap: () => _handleIncrement(liveRide),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppDimens.space16),

                        // Payment Method Selection Card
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
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr ? 'وسيلة الدفع' : 'Payment Method',
                                style: AppTypography.body(color: titleColor)
                                    .copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 10),
                              _buildPaymentOptionTile(
                                optionKey:
                                    const ValueKey('booking_payment_cash'),
                                value: 'cash',
                                icon: Icons.payments_outlined,
                                title: isAr
                                    ? 'نقداً عند الالتقاء (Cash)'
                                    : 'Cash at Pickup',
                                subtitle: isAr
                                    ? 'تسوية مباشرة مع المسافر بعد التحقق برمز OTP / QR'
                                    : 'Pay traveler directly upon OTP / QR boarding check',
                              ),
                              const SizedBox(height: 8),
                              _buildPaymentOptionTile(
                                optionKey:
                                    const ValueKey('booking_payment_transfer'),
                                value: 'bank_transfer_manual',
                                icon: Icons.account_balance_outlined,
                                title: isAr
                                    ? 'تحويل بنكي / فوري مباشر'
                                    : 'Direct Bank / Instant Transfer',
                                subtitle: isAr
                                    ? 'تحويل مباشر بين الطرفين عند الصعود والالتقاء'
                                    : 'Direct peer-to-peer transfer at meetup',
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                child: Divider(
                                  height: 1,
                                  color: borderColor,
                                ),
                              ),
                              _buildRow(
                                isAr ? 'تفصيل المقاعد' : 'Seat Breakdown',
                                '$effectiveSeats × $unitPrice ${isAr ? "ر.س" : "SAR"}',
                              ),
                              const SizedBox(height: 8),
                              _buildRow(
                                isAr ? 'الإجمالي المستحق' : 'Total Contribution',
                                '$total ${isAr ? "ر.س" : "SAR"}',
                                isBold: true,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppDimens.space16),

                        // Security & OTP + QR Trust note
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.tealSurface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.teal.withValues(alpha: 0.3),
                              width: AppDimens.borderWidth,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.verified_user_rounded,
                                color: AppColors.teal,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  isAr
                                      ? 'أمان مؤكد: ستحصل فوراً على رمز QR قابل للمسح وكود OTP من 4 أرقام لتأكيد ركوبك، مع اتجاهات نقطة الالتقاء على Google Maps.'
                                      : 'Verified Handover: Receive a scannable QR pass and 4-digit OTP code to confirm boarding, plus Google Maps pickup directions.',
                                  style: AppTypography.bodySmall(
                                    color: _saudiNavy,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Sticky Bottom CTA Container
                Container(
                  padding: const EdgeInsets.fromLTRB(
                    AppDimens.space16,
                    12,
                    AppDimens.space16,
                    AppDimens.space16,
                  ),
                  decoration: BoxDecoration(
                    color: surfaceBg,
                    border: Border(
                      top: BorderSide(
                        color: borderColor,
                        width: AppDimens.borderWidth,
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
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MashwarButton(
                        key: const ValueKey('booking_confirm_submit_btn'),
                        text: isOwnRide
                            ? (isAr ? 'رحلتك الخاصة' : 'Your Own Trip')
                            : isExpired
                                ? (isAr ? 'انتهى موعد الرحلة' : 'Ride Expired')
                                : isNotActive
                                    ? (isAr
                                        ? 'الرحلة مغلقة للحجز'
                                        : 'Booking Closed')
                                    : isFull
                                        ? (isAr
                                            ? 'المقاعد مكتملة'
                                            : 'Seats Full')
                                        : (isAr
                                            ? 'إرسال طلب الحجز للموافقة · $total ر.س'
                                            : 'Send Booking Request · $total SAR'),
                        isLoading: _isLoading,
                        onPressed: canBook ? _submitBooking : null,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _paymentMethod == 'bank_transfer_manual'
                            ? (isAr
                                ? 'تحويل مباشر للسائق عند الالتقاء · إلغاء مجاني قبل الموعد'
                                : 'Direct transfer at pickup · Free cancellation before departure')
                            : (isAr
                                ? 'الدفع نقداً للسائق بعد الركوب · إلغاء مجاني قبل الموعد'
                                : 'Pay cash to driver after boarding · Free cancellation'),
                        style: AppTypography.label(
                          color: AppColors.textSecondary,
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
    );
  }

  Widget _buildPaymentOptionTile({
    required Key optionKey,
    required String value,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final isSelected = _paymentMethod == value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

    return InkWell(
      key: optionKey,
      borderRadius: BorderRadius.circular(16),
      onTap: () => _selectPaymentMethod(value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? canvasBg : surfaceBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? _saudiNavy : borderColor,
            width: isSelected
                ? AppDimens.borderWidthFocused
                : AppDimens.borderWidth,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: titleColor),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.body(color: titleColor).copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: AppTypography.bodySmall(),
                  ),
                ],
              ),
            ),
            Icon(
              isSelected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              size: 20,
              color: isSelected ? _saudiNavy : AppColors.textSecondary,
            ),
          ],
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
                ? AppTypography.title(color: AppColors.navy)
                    .copyWith(fontSize: 16.5)
                : AppTypography.body(),
          ),
        ),
      ],
    );
  }

  Widget _buildCounterButton({
    required Key buttonKey,
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

    return Material(
      key: buttonKey,
      color: enabled ? surfaceBg : canvasBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: borderColor,
          width: AppDimens.borderWidth,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(
            icon,
            size: 20,
            color: enabled ? titleColor : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
