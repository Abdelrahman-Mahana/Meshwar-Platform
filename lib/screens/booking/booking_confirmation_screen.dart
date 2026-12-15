import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_embedded_google_map.dart';
import '../../core/widgets/mashwar_google_map_panel.dart';
import '../../core/widgets/mashwar_handover_qr_panel.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../data/models/ride_model.dart';
import '../../data/services/google_maps_service.dart';
import '../../core/config/app_environment.dart';
import '../../data/models/booking_model.dart';
import '../../state/auth_provider.dart';
import '../../state/rides_provider.dart';
import '../../state/settings_provider.dart';
import '../../services/mashwar_call_launcher.dart';
import '../chat/chat_screen.dart';
import '../escrow/service_escrow_screen.dart';
import '../trip/active_trip_screen.dart';
import 'booking_waiting_screen.dart';
import 'cancellation_sheet.dart';

class BookingConfirmationScreen extends StatelessWidget {
  static const Color _saudiCanvasLight = Color(0xFFF4F7FB);
  static const Color _saudiCanvasDark = Color(0xFF0A1626);
  static const Color _saudiSurfaceLight = Color(0xFFFFFFFF);
  static const Color _saudiSurfaceDark = Color(0xFF13263E);
  static const Color _saudiNavy = Color(0xFF0A2240);
  static const Color _saudiGold = Color(0xFFF5A524);
  static const Color _saudiBorderLight = Color(0xFFDCE4EE);
  static const Color _saudiBorderDark = Color(0xFF213A58);

  const BookingConfirmationScreen({
    super.key,
    required this.ride,
    this.seatsCount = 1,
    this.totalPrice,
  });

  final RideModel ride;
  final int seatsCount;
  final int? totalPrice;

  /// Optional test hook for intercepting `tel:` and Google Maps `https:` launches.
  static Future<bool> Function(Uri uri)? debugUrlLauncher;

  /// Deterministic 4-digit boarding OTP seeded from [ride.id].
  static String handoverOtpForRide(RideModel ride) {
    int hash = 5912;
    for (final codeUnit in ride.id.codeUnits) {
      hash = ((hash * 31) + codeUnit) & 0x7FFFFFFF;
    }
    final fourDigits = 1000 + (hash % 9000);
    return '$fourDigits';
  }

  /// Boarding OTP shown on the pass: the REAL booking OTP when a booking exists
  /// (live Firestore booking), falling back to the deterministic ride hash only
  /// in local mock mode. Never invents a code in live mode.
  static String boardingOtpFor(RideModel ride, BookingModel? booking) {
    final real = booking?.otpCode.trim() ?? '';
    if (real.isNotEmpty) return real;
    final isLive =
        AppEnvironment.isFirebaseRuntimeActive && !AppEnvironment.useDevMocks;
    return isLive ? '----' : handoverOtpForRide(ride);
  }

  static String normalizeDialPhone(String rawPhone) {
    final trimmed = rawPhone.trim();
    final digits = trimmed.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.startsWith('+')) return digits;
    if (digits.length == 10 && digits.startsWith('05')) {
      return '+966${digits.substring(1)}';
    }
    if (digits.length == 9 && digits.startsWith('5')) return '+966$digits';
    if (digits.length == 8) return '+966$digits';
    return digits.isNotEmpty ? digits : '920004400';
  }

  static Uri buildPickupDirectionsUri(RideModel ride) {
    final pickupQuery = '${ride.pickupPoint}, ${ride.fromCity}, Saudi Arabia';
    return Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${Uri.encodeComponent(pickupQuery)}&travelmode=driving',
    );
  }

  Future<bool> _launchExternalUri(Uri uri) async {
    final override = debugUrlLauncher;
    if (override != null) {
      return override(uri);
    }
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  Future<void> _callDriver(BuildContext context, bool isAr) async {
    if (debugUrlLauncher != null) {
      final dialNumber = normalizeDialPhone(ride.driverPhone);
      final telUri = Uri(scheme: 'tel', path: dialNumber);
      final launched = await _launchExternalUri(telUri);
      if (!context.mounted) return;
      if (!launched) {
        try {
          await Clipboard.setData(ClipboardData(text: dialNumber));
        } catch (_) {}
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'رقم المسافر: $dialNumber (${ride.driverName}) — تم نسخه للاتصال المباشر'
                  : 'Driver number: $dialNumber (${ride.driverName}) — copied to clipboard',
            ),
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
      contextType: 'booking',
      contextId: ride.id,
      tripRoute: '${ride.fromCity} ← ${ride.toCity}',
      isAr: isAr,
    );
  }

  Future<void> _openGoogleMapsPickup(BuildContext context, bool isAr) async {
    final override = debugUrlLauncher;
    if (override != null) {
      final mapsUri = buildPickupDirectionsUri(ride);
      final launched = await override(mapsUri);
      if (!context.mounted) return;
      if (!launched) {
        try {
          await Clipboard.setData(ClipboardData(text: mapsUri.toString()));
        } catch (_) {}
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تم نسخ رابط اتجاهات نقطة الالتقاء على Google Maps'
                  : 'Google Maps pickup directions link copied to clipboard',
            ),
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
      titleAr: 'خريطة الالتقاء · ${ride.fromCity} ← ${ride.toCity}',
      titleEn: 'Pickup Map · ${ride.fromCity} → ${ride.toCity}',
    );
  }

  Future<void> _shareTripSummary(BuildContext context, bool isAr) async {
    final mapsUri = buildPickupDirectionsUri(ride);
    final summary = isAr
        ? 'رحلة رفيقك المؤكدة: ${ride.fromCity} ← ${ride.toCity} | المسافر: ${ride.driverName} (${ride.driverCar}) | نقطة الالتقاء: ${ride.pickupPoint} | الخريطة: $mapsUri'
        : 'Confirmed RAFEEQAK Trip: ${ride.fromCity} -> ${ride.toCity} | Driver: ${ride.driverName} (${ride.driverCar}) | Pickup: ${ride.pickupPoint} | Map: $mapsUri';
    try {
      await Clipboard.setData(ClipboardData(text: summary));
    } catch (_) {}
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم نسخ تفاصيل الرحلة ورابط الخريطة للمشاركة'
              : 'Trip details & Google Maps link copied to clipboard',
        ),
        backgroundColor: AppColors.teal,
      ),
    );
  }

  void _openCancellationSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CancellationSheet(
        onCancelled: () {
          final rides = context.read<RidesProvider?>();
          rides?.cancelBooking(bookingId: rides.bookingForRide(ride.id)?.id);
        },
      ),
    );
  }

  String _paymentLabel(String method, bool isAr) {
    switch (method) {
      case 'bank_transfer_manual':
      case 'fawran':
        return isAr ? 'تحويل بنكي / فوري مباشر' : 'Direct Bank Transfer';
      default:
        return isAr
            ? 'نقداً عند الالتقاء (مع OTP و QR)'
            : 'Cash at Pickup (with OTP & QR)';
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final auth = context.watch<AuthProvider>();
    final isAr = settings.isArabic;
    final methodLabel = _paymentLabel(auth.selectedPaymentMethod, isAr);
    final effectiveTotal = totalPrice ?? (ride.pricePerSeat * seatsCount);
    final liveBooking =
        context.watch<RidesProvider?>()?.bookingForRide(ride.id);
    if (liveBooking != null &&
        (liveBooking.status == BookingStatus.pending ||
            liveBooking.status == BookingStatus.cancelled)) {
      return _buildApprovalLockedScaffold(
        context: context,
        isAr: isAr,
        booking: liveBooking,
        effectiveTotal: effectiveTotal,
      );
    }
    final otpCode = boardingOtpFor(ride, liveBooking);
    final qrPayload = 'MASHWAR|RIDE|${ride.id}|$otpCode';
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
          isAr ? 'تأكيد الحجز وبطاقة الصعود' : 'Booking Confirmation',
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
                Icons.close_rounded,
                color: titleColor,
                size: 18,
              ),
            ),
            onPressed: () =>
                Navigator.of(context).popUntil((route) => route.isFirst),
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
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Hero Confirmation Header
                    Center(
                      child: Container(
                        width: 68,
                        height: 68,
                        decoration: const BoxDecoration(
                          color: AppColors.teal,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 38,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppDimens.space14),
                    Text(
                      isAr ? 'تم تأكيد حجزك' : 'Booking Confirmed',
                      textAlign: TextAlign.center,
                      style: AppTypography.largeTitle(),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAr
                          ? 'مقعدك محجوز — اعرض رمز QR أو كود OTP عند الالتقاء'
                          : 'Your seat is reserved — present QR or OTP at pickup',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySecondary(),
                    ),
                    const SizedBox(height: AppDimens.space20),

                    // Scannable QR + 4-Digit Boarding OTP Card
                    MashwarHandoverQrCard(
                      cardKey: const ValueKey('booking_handover_qr_card'),
                      qrKey: const ValueKey('booking_handover_qr_code'),
                      codeValueKey:
                          const ValueKey('booking_handover_otp_value'),
                      contingencyButtonKey:
                          const ValueKey('booking_handover_contingency_btn'),
                      title: isAr
                          ? 'رمز الصعود والتحقق (QR + كود OTP)'
                          : 'Boarding Pass (QR + 4-Digit OTP)',
                      subtitle: isAr
                          ? 'امسح رمز QR مع السائق عند نقطة الالتقاء أو شاركه الكود المكون من 4 أرقام لتوثيق بداية الرحلة بأمان.'
                          : 'Let the driver scan your QR code at pickup or share the 4-digit OTP to verify safe boarding.',
                      code: otpCode,
                      qrPayload: qrPayload,
                      isAr: isAr,
                      referenceId: ride.id,
                      accentColor: AppColors.navy,
                      surfaceColor: Colors.white,
                      borderColor: AppColors.slateBorder,
                    ),
                    const SizedBox(height: AppDimens.space16),

                    // Booking Details Card + 1-Tap Google Maps Pickup Directions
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
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              MashwarUserAvatar(
                                avatarUrl: null,
                                fullName: ride.driverName,
                                size: 46,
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
                                    Text(
                                      ride.driverName,
                                      style: AppTypography.body(
                                        color: titleColor,
                                      ).copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      ride.driverCar,
                                      style: AppTypography.bodySmall(),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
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
                                      size: 14,
                                      color: _saudiGold,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${ride.driverRating}',
                                      style: AppTypography.label(
                                        color: titleColor,
                                      ).copyWith(fontWeight: FontWeight.w800),
                                    ),
                                  ],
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
                              from: ride.pickupPoint,
                              to: ride.dropoffPoint,
                              compact: true,
                            ),
                          ),
                          const SizedBox(height: 10),
                          MashwarEmbeddedGoogleMap(
                            key: const ValueKey('booking_embedded_gmap'),
                            origin: ride.pickupPoint.trim().isNotEmpty
                                ? ride.pickupPoint
                                : ride.fromCity,
                            destination: ride.dropoffPoint.trim().isNotEmpty
                                ? ride.dropoffPoint
                                : ride.toCity,
                            stopover: ride.stopoverCity,
                            vehicleMode: MashwarMapVehicleMode.trip,
                            showTraffic: true,
                            height: 230,
                            borderRadius: 12,
                          ),
                          const SizedBox(height: 10),
                          MashwarButton(
                            key: const ValueKey('booking_open_gmaps_btn'),
                            height: 44,
                            variant: MashwarButtonVariant.secondary,
                            text: isAr
                                ? 'تكبير خريطة الالتقاء داخل التطبيق'
                                : 'View Pickup Map In-App',
                            icon: const Icon(
                              Icons.directions_rounded,
                              size: 18,
                              color: AppColors.navy,
                            ),
                            onPressed: () =>
                                _openGoogleMapsPickup(context, isAr),
                          ),
                          const SizedBox(height: 14),
                          _buildRow(
                            isAr ? 'الموعد' : 'Date & Time',
                            '${AppStrings.translateDate(ride.departureDate, isArabic: isAr)} · ${AppStrings.translateDate(ride.departureTime, isArabic: isAr)}',
                          ),
                          const Divider(
                            height: 20,
                            color: AppColors.slateBorder,
                          ),
                          _buildRow(
                            isAr ? 'رقم المسافر' : 'Driver Phone',
                            ride.driverPhone,
                          ),
                          const Divider(
                            height: 20,
                            color: AppColors.slateBorder,
                          ),
                          _buildRow(
                            isAr ? 'وسيلة الدفع' : 'Payment',
                            methodLabel,
                          ),
                          const Divider(
                            height: 20,
                            color: AppColors.slateBorder,
                          ),
                          _buildRow(
                            isAr ? 'الإجمالي' : 'Total Price',
                            '$effectiveTotal ${isAr ? "ر.س" : "SAR"}',
                            isBold: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppDimens.space16),

                    // Seamless 1-Tap Driver Communication Bar (Chat + Real tel: Call + Share)
                    MashwarCommunicationBar(
                      chatLabel: isAr ? 'محادثة السائق' : 'Chat Driver',
                      callLabel: isAr ? 'اتصال بالسائق' : 'Call Driver',
                      shareLabel: isAr ? 'مشاركة الرحلة' : 'Share Trip',
                      onChat: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ChatScreen(
                              driverName: ride.driverName,
                              driverCar: ride.driverCar,
                              driverPhone: ride.driverPhone,
                              tripRoute: AppStrings.translateRoute(
                                '${ride.fromCity} ← ${ride.toCity}',
                                isArabic: isAr,
                              ),
                              recipientId: ride.driverId,
                              contextType: 'ride',
                              contextId: ride.id,
                            ),
                          ),
                        );
                      },
                      onCall: () => _callDriver(context, isAr),
                      onShare: () => _shareTripSummary(context, isAr),
                    ),
                    const SizedBox(height: AppDimens.space16),

                    // Primary CTA: Active Trip Tracking
                    MashwarButton(
                      key: const ValueKey('booking_view_active_trip_btn'),
                      text: isAr
                          ? 'متابعة الرحلة الحية'
                          : 'View Active Trip',
                      onPressed: () {
                        Navigator.of(context).push(
                          MashwarPageRoute(
                            builder: (_) => ActiveTripScreen(ride: ride),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),

                    // Secondary CTA: Direct Settlement & Safety Center
                    MashwarButton(
                      variant: MashwarButtonVariant.secondary,
                      text: isAr
                          ? 'مركز التسوية المباشرة والتتبع الحي'
                          : 'Direct Settlement & Live Tracking',
                      icon: const Icon(
                        Icons.shield_outlined,
                        size: 18,
                        color: AppColors.navy,
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MashwarPageRoute(
                            builder: (_) => const ServiceEscrowScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),

                    // Cancel Booking via CancellationSheet -> RidesProvider.cancelBooking
                    Center(
                      child: TextButton(
                        key: const ValueKey('booking_cancel_btn'),
                        onPressed: () => _openCancellationSheet(context),
                        child: Text(
                          isAr ? 'إلغاء الحجز' : 'Cancel Booking',
                          style: AppTypography.button(color: AppColors.danger),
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
    );
  }

  Widget _buildApprovalLockedScaffold({
    required BuildContext context,
    required bool isAr,
    required BookingModel booking,
    required int effectiveTotal,
  }) {
    final isDeclined = booking.status == BookingStatus.cancelled;
    final accentColor = isDeclined ? AppColors.danger : AppColors.goldDark;
    final surfaceColor =
        isDeclined ? AppColors.dangerBg : AppColors.goldSurface;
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
              ? (isAr ? 'طلب الحجز مرفوض' : 'Booking Declined')
              : (isAr ? 'بانتظار موافقة الكابتن' : 'Awaiting Driver Approval'),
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
                Icons.close_rounded,
                color: titleColor,
                size: 18,
              ),
            ),
            onPressed: () =>
                Navigator.of(context).popUntil((route) => route.isFirst),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimens.space20),
              child: MashwarFadeSlideIn(
                duration: const Duration(milliseconds: 240),
                child: Container(
                  key: const ValueKey('booking_confirmation_approval_gate_card'),
                  padding: const EdgeInsets.all(AppDimens.space20),
                  decoration: BoxDecoration(
                    color: surfaceBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isDeclined ? AppColors.danger : borderColor,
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
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isDeclined
                              ? Icons.cancel_outlined
                              : Icons.hourglass_top_rounded,
                          color: accentColor,
                          size: 36,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppDimens.space16),
                    Text(
                      isDeclined
                          ? (isAr
                              ? 'تعذّر تأكيد الحجز — تم رفض الطلب'
                              : 'Booking Request Declined')
                          : (isAr
                              ? 'طلبك بانتظار موافقة الكابتن'
                              : 'Waiting for Driver Approval'),
                      textAlign: TextAlign.center,
                      style: AppTypography.largeTitle().copyWith(fontSize: 20),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isDeclined
                          ? (isAr
                              ? 'تم إلغاء أو رفض هذا الحجز، لذا تبقى بطاقة الصعود ورمز QR والتتبع المباشر مغلقة.'
                              : 'This booking request was declined or cancelled, so boarding QR/OTP and live tracking remain locked.')
                          : (isAr
                              ? 'يظهر رمز الصعود QR وكود OTP والتتبع المباشر تلقائياً فور موافقة الكابتن على طلبك.'
                              : 'Your boarding QR code, 4-digit OTP, and live trip tracking will unlock automatically once the driver approves your request.'),
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySecondary(),
                    ),
                    const SizedBox(height: AppDimens.space16),
                    _buildRow(
                      isAr ? 'المسار' : 'Route',
                      AppStrings.translateRoute(
                        '${ride.fromCity} ← ${ride.toCity}',
                        isArabic: isAr,
                      ),
                    ),
                    const Divider(height: 20, color: AppColors.slateBorder),
                    _buildRow(
                      isAr ? 'الإجمالي' : 'Total Price',
                      '$effectiveTotal ${isAr ? "ر.س" : "SAR"}',
                      isBold: true,
                    ),
                    const SizedBox(height: AppDimens.space20),
                    if (!isDeclined) ...[
                      MashwarButton(
                        key: const ValueKey('booking_gate_open_waiting_btn'),
                        text: isAr
                            ? 'متابعة حالة الطلب'
                            : 'View Approval Status',
                        onPressed: () {
                          Navigator.of(context).pushReplacement(
                            MashwarPageRoute(
                              builder: (_) => BookingWaitingScreen(
                                ride: ride,
                                seatsCount: seatsCount,
                                totalPrice: effectiveTotal,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton(
                          key: const ValueKey('booking_cancel_btn'),
                          onPressed: () => _openCancellationSheet(context),
                          child: Text(
                            isAr ? 'إلغاء الطلب' : 'Cancel Request',
                            style: AppTypography.button(color: AppColors.danger),
                          ),
                        ),
                      ),
                    ] else
                      MashwarButton(
                        key: const ValueKey('booking_gate_return_home_btn'),
                        text: isAr ? 'العودة للرحلات' : 'Back to Rides',
                        onPressed: () => Navigator.of(context)
                            .popUntil((route) => route.isFirst),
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
