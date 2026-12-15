import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/alert_banner.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_google_map_panel.dart';
import '../../core/widgets/mashwar_handover_qr_panel.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../core/widgets/mashwar_worksite_icons.dart';
import '../../data/models/parcel_model.dart';
import '../../data/services/google_maps_service.dart';
import '../../state/auth_provider.dart';
import '../../state/parcels_provider.dart';
import '../../state/rides_provider.dart';
import '../chat/chat_screen.dart';
import 'parcel_dispute_screen.dart';
import 'pickup_code_dialog.dart';

class ParcelTrackingScreen extends StatefulWidget {
  const ParcelTrackingScreen({super.key, required this.parcel});

  final ParcelModel parcel;

  @override
  State<ParcelTrackingScreen> createState() => _ParcelTrackingScreenState();
}

class _ParcelTrackingScreenState extends State<ParcelTrackingScreen> {
  static const Color _saudiCanvasLight = Color(0xFFF4F7FB);
  static const Color _saudiCanvasDark = Color(0xFF0A1626);
  static const Color _saudiSurfaceLight = Color(0xFFFFFFFF);
  static const Color _saudiSurfaceDark = Color(0xFF13263E);
  static const Color _saudiNavy = Color(0xFF0A2240);
  static const Color _saudiGold = Color(0xFFF5A524);
  static const Color _saudiBorder = Color(0xFFDCE4EE);
  static const Color _saudiBorderDark = Color(0xFF213754);

  final bool _isRejected = false;
  bool _isCancelledLocally = false;
  bool _isCarrierActionSubmitting = false;
  bool _isSharingTrackingLink = false;

  PreferredSizeWidget _buildExecutiveAppBar(
    BuildContext context, {
    String? title,
    List<Widget>? actions,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;
    final titleColor = isDark ? Colors.white : _saudiNavy;
    return AppBar(
      backgroundColor: surfaceBg,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(height: 1, color: borderColor),
      ),
      title: title == null
          ? null
          : FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                title,
                style: AppTypography.title(color: titleColor).copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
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
      actions: actions,
    );
  }

  String _buildGuestTrackingUrl(String token) {
    final cleanToken = token.trim();
    return kIsWeb
        ? '${Uri.base.origin}/track/?t=$cleanToken'
        : 'https://mashwar.sa/track/?t=$cleanToken';
  }

  Future<void> _shareRecipientTrackingLink(
    BuildContext context,
    ParcelModel liveParcel,
    bool isAr,
  ) async {
    if (_isSharingTrackingLink) return;
    setState(() => _isSharingTrackingLink = true);
    try {
      ParcelsProvider? parcelsProvider;
      try {
        parcelsProvider = Provider.of<ParcelsProvider?>(
          context,
          listen: false,
        );
      } catch (_) {
        parcelsProvider = null;
      }

      String token = '';
      if (parcelsProvider != null) {
        token = await parcelsProvider.ensureParcelTrackingToken(liveParcel.id);
      }
      if (token.trim().isEmpty) {
        final existing = liveParcel.trackingToken?.trim() ?? '';
        token = (existing.length >= 16 && existing.length <= 64)
            ? existing
            : ParcelModel.generateTrackingToken();
      }

      final shareUrl = _buildGuestTrackingUrl(token);
      try {
        await Clipboard.setData(ClipboardData(text: shareUrl))
            .timeout(const Duration(milliseconds: 500));
      } catch (_) {
        // Proceed to display the share sheet even if clipboard access is blocked.
      }
      if (!context.mounted) return;
      if (mounted) {
        setState(() => _isSharingTrackingLink = false);
      }

      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? _saudiSurfaceDark
            : _saudiSurfaceLight,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(24),
          ),
        ),
        builder: (sheetCtx) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.slateBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.teal.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.link_rounded,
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
                                  ? 'تم نسخ رابط التتبع للمستلم'
                                  : 'Recipient Tracking Link Copied',
                              style: AppTypography.title().copyWith(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isAr
                                  ? 'المستلم: ${liveParcel.receiverName}'
                                  : 'Recipient: ${liveParcel.receiverName}',
                              style: AppTypography.bodySmall(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.slateBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.slateBorder),
                    ),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: SelectableText(
                        shareUrl,
                        style: AppTypography.label(color: AppColors.navy)
                            .copyWith(
                          fontFamily: 'monospace',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.teal.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.teal.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.verified_user_outlined,
                          color: AppColors.teal,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isAr
                                ? 'المستلم يتابع حالة الطرد مباشرة من المتصفح بدون تحميل التطبيق، وبدون كشف رقمك أو رمز التسليم'
                                : 'The recipient follows live parcel progress in any browser without installing the app, and without exposing your phone number or delivery OTP.',
                            style: AppTypography.bodySmall(
                              color: AppColors.navy,
                            ).copyWith(height: 1.45),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: MashwarButton(
                          key: const ValueKey(
                            'copy_recipient_tracking_link_btn',
                          ),
                          text: isAr ? 'نسخ الرابط' : 'Copy Link',
                          icon: const Icon(
                            Icons.copy_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: shareUrl),
                            );
                            if (!sheetCtx.mounted) return;
                            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                              SnackBar(
                                content: Text(
                                  isAr
                                      ? 'تم نسخ رابط التتبع إلى الحافظة'
                                      : 'Tracking link copied to clipboard',
                                ),
                                backgroundColor: AppColors.teal,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MashwarButton(
                          text: isAr ? 'تم' : 'Done',
                          variant: MashwarButtonVariant.secondary,
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    } finally {
      if (mounted) {
        setState(() => _isSharingTrackingLink = false);
      }
    }
  }

  ({String origin, String destination}) _resolveParcelEndpoints(
    ParcelModel parcel,
  ) {
    final fromRaw = parcel.fromCity?.trim() ?? '';
    final toRaw = parcel.toCity?.trim() ?? '';
    if (fromRaw.isNotEmpty && toRaw.isNotEmpty) {
      return (origin: fromRaw, destination: toRaw);
    }
    final parts = parcel.route
        .split(RegExp(r'←|→|↔|-'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return (origin: parts.first, destination: parts.last);
    }
    return (
      origin: fromRaw.isNotEmpty ? fromRaw : 'الرياض',
      destination: toRaw.isNotEmpty ? toRaw : 'الدمام',
    );
  }

  List<String> _parseOtpDigits(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return const ['4', '8', '2', '1'];
    if (trimmed.contains(' ')) {
      return trimmed
          .split(RegExp(r'\s+'))
          .where((s) => s.isNotEmpty)
          .toList();
    }
    return trimmed.split('');
  }

  Future<void> _showCarrierOtpVerificationModal({
    required BuildContext context,
    required ParcelModel parcel,
    required bool isPickup,
    required bool isAr,
  }) async {
    final codeCtrl = TextEditingController();
    String? errorMsg;
    bool isSubmitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? _saudiSurfaceDark
          : _saudiSurfaceLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isPickup
                          ? (isAr
                              ? 'تأكيد استلام الطرد (كود الاستلام)'
                              : 'Verify Pickup OTP')
                          : (isAr
                              ? 'تأكيد التسليم للمستلم (كود التسليم)'
                              : 'Verify Delivery OTP'),
                      style: AppTypography.title().copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isPickup
                          ? (isAr
                              ? 'اطلب كود الاستلام المكون من 4 أرقام من المرسل وأدخله هنا لتوثيق استلامك للطرد.'
                              : 'Ask the sender for the 4-digit pickup OTP and enter it below to confirm handover.')
                          : (isAr
                              ? 'اطلب كود التسليم المكون من 4 أرقام من المستلم (${parcel.receiverName}) لتوثيق إتمام التسليم.'
                              : 'Ask the recipient (${parcel.receiverName}) for the 4-digit delivery OTP to complete delivery.'),
                      style: AppTypography.bodySecondary(),
                    ),
                    const SizedBox(height: 16),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextField(
                        key: ValueKey(
                          isPickup
                              ? 'carrier_pickup_otp_input'
                              : 'carrier_delivery_otp_input',
                        ),
                        controller: codeCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        textAlign: TextAlign.center,
                        style: AppTypography.largeTitle(color: AppColors.navy)
                            .copyWith(letterSpacing: 10, fontSize: 24),
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: '• • • •',
                          labelText: isAr
                              ? 'أدخل الكود المكون من 4 أرقام'
                              : 'Enter 4-digit OTP code',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onChanged: (_) {
                          if (errorMsg != null) {
                            setModalState(() => errorMsg = null);
                          }
                        },
                      ),
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.dangerBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          errorMsg!,
                          style: AppTypography.label(color: AppColors.danger)
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    MashwarButton(
                      key: ValueKey(
                        isPickup
                            ? 'carrier_confirm_pickup_otp_btn'
                            : 'carrier_confirm_delivery_otp_btn',
                      ),
                      text: isPickup
                          ? (isAr ? 'تأكيد استلام الطرد' : 'Confirm Pickup')
                          : (isAr ? 'تأكيد إتمام التسليم' : 'Confirm Delivery'),
                      isLoading: isSubmitting,
                      onPressed: () async {
                        final code = codeCtrl.text.replaceAll(' ', '').trim();
                        if (code.length != 4) {
                          setModalState(() {
                            errorMsg = isAr
                                ? 'يرجى إدخال 4 أرقام صحيحة.'
                                : 'Please enter a valid 4-digit code.';
                          });
                          return;
                        }
                        final parcelsProvider = Provider.of<ParcelsProvider?>(
                          context,
                          listen: false,
                        );
                        if (parcelsProvider == null) return;
                        setModalState(() {
                          isSubmitting = true;
                          errorMsg = null;
                        });
                        final ok = isPickup
                            ? await parcelsProvider.verifyPickupOtp(
                                parcel.id,
                                code,
                              )
                            : await parcelsProvider.verifyDeliveryOtp(
                                parcel.id,
                                code,
                              );
                        if (!sheetCtx.mounted) return;
                        if (ok) {
                          Navigator.of(sheetCtx).pop();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isPickup
                                      ? (isAr
                                          ? 'تم التحقق من كود الاستلام بنجاح!'
                                          : 'Pickup OTP verified successfully!')
                                      : (isAr
                                          ? 'تم التحقق من كود التسليم وإتمام الشحنة!'
                                          : 'Delivery OTP verified — parcel completed!'),
                                ),
                                backgroundColor: AppColors.emerald,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        } else {
                          setModalState(() {
                            isSubmitting = false;
                            errorMsg = parcelsProvider.lastError ??
                                (isAr
                                    ? 'الكود غير صحيح. تأكد من الأرقام الأربعة وأعد المحاولة.'
                                    : 'Invalid OTP code. Please verify the 4 digits and try again.');
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        codeCtrl.dispose();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final parcelsProvider = context.watch<ParcelsProvider?>();
    final authProvider = context.watch<AuthProvider?>();

    ParcelModel liveParcel = widget.parcel;
    if (parcelsProvider != null) {
      var found = false;
      for (final p in parcelsProvider.parcels) {
        if (p.id == widget.parcel.id) {
          liveParcel = p;
          found = true;
          break;
        }
      }
      if (!found) {
        for (final p in parcelsProvider.openParcels) {
          if (p.id == widget.parcel.id) {
            liveParcel = p;
            break;
          }
        }
      }
    }

    final currentStatus = liveParcel.status;
    final isCancelled = _isCancelledLocally || liveParcel.isCancelled;
    final isRejected = _isRejected || liveParcel.declinedByCarrier;
    final isDisputed = liveParcel.isDisputed ||
        (parcelsProvider?.isParcelDisputed(liveParcel.id) ?? false);
    final ridesProvider = context.watch<RidesProvider?>();
    final linkedRide =
        (liveParcel.rideId != null && liveParcel.rideId!.trim().isNotEmpty)
            ? ridesProvider?.rideById(liveParcel.rideId!)
            : null;
    final isLinkedRideClosed = linkedRide != null &&
        (linkedRide.status != 'active' || linkedRide.isExpiredAt());
    final isExpired = !isDisputed &&
        !isRejected &&
        !isCancelled &&
        currentStatus == ParcelStatusStep.requested &&
        (liveParcel.isExpiredAt() || isLinkedRideClosed);
    final currentUid = authProvider?.user.id.trim();
    final isExplicitCarrier = currentUid != null &&
        currentUid.isNotEmpty &&
        liveParcel.driverId != null &&
        liveParcel.driverId!.trim().isNotEmpty &&
        currentUid == liveParcel.driverId!.trim();
    final isOpenCarrierViewer = currentUid != null &&
        currentUid.isNotEmpty &&
        !isExplicitCarrier &&
        liveParcel.senderId != null &&
        liveParcel.senderId!.trim().isNotEmpty &&
        currentUid != liveParcel.senderId!.trim() &&
        (liveParcel.driverId == null || liveParcel.driverId!.trim().isEmpty) &&
        !isDisputed &&
        currentStatus == ParcelStatusStep.requested;
    final isCarrier = isExplicitCarrier || isOpenCarrierViewer;

    if (isRejected) {
      return _buildRejectedView(
        isAr,
        isCarrier: isCarrier,
        declineReason: liveParcel.declineReason,
      );
    }
    if (isCancelled) {
      return _buildCancelledView(isAr, isCarrier: isCarrier);
    }
    if (isExpired) {
      return _buildExpiredView(isAr, isCarrier: isCarrier);
    }

    final hasTraveler = liveParcel.hasAssignedTraveler;
    final pickupDigits = _parseOtpDigits(liveParcel.pickupOtp);
    final deliveryDigits = liveParcel.deliveryOtp != null &&
            liveParcel.deliveryOtp!.trim().isNotEmpty
        ? _parseOtpDigits(liveParcel.deliveryOtp!)
        : null;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final iconColor = isDark ? Colors.white : _saudiNavy;

    return Scaffold(
      backgroundColor: canvasBg,
      appBar: _buildExecutiveAppBar(
        context,
        title: isAr ? 'تتبع الطرد وكود الأمان' : 'Parcel Tracking & OTP',
        actions: [
          if (!isCarrier && !isCancelled && !isExpired && !isRejected)
            IconButton(
              icon: Icon(Icons.share_outlined, color: iconColor),
              tooltip: isAr
                  ? 'مشاركة رابط التتبع مع المستلم'
                  : 'Share Tracking Link',
              onPressed: () => _shareRecipientTrackingLink(
                context,
                liveParcel,
                isAr,
              ),
            ),
          IconButton(
            icon: Icon(Icons.help_outline_rounded, color: iconColor),
            tooltip: isAr ? 'المساعدة والنزاعات' : 'Help & Disputes',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      ParcelDisputeScreen(reportId: liveParcel.id),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.space16,
                vertical: 12,
              ),
              child: MashwarFadeSlideIn(
                duration: const Duration(milliseconds: 260),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Hero Parcel & Traveler Card
                    MashwarSectionCard(
                      borderRadius: 20,
                      borderColor: _saudiBorder,
                      child: Row(
                        children: [
                          if (hasTraveler)
                            MashwarUserAvatar(
                              avatarUrl: null,
                              fullName: isCarrier &&
                                      (liveParcel.senderName
                                              ?.trim()
                                              .isNotEmpty ??
                                          false)
                                  ? liveParcel.senderName!.trim()
                                  : liveParcel.driverName,
                              size: 48,
                              borderWidth: 1.5,
                              borderColor: AppColors.slateBorder,
                              autoCommunityPortrait: true,
                              showVerifiedBadge: false,
                            )
                          else
                            const MashwarServicePillarIcon(
                              pillar: MashwarServicePillar.routeParcels,
                              size: 44,
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.trRoute(liveParcel.route),
                                  style: AppTypography.title().copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isCarrier
                                      ? '${isAr ? "المرسل:" : "Sender:"} ${(liveParcel.senderName?.trim().isNotEmpty ?? false) ? liveParcel.senderName!.trim() : (isAr ? "مرسل رفيقك" : "RAFEEQAK Sender")}'
                                      : (hasTraveler
                                          ? '${isAr ? "المسافر الناقل:" : "Traveler:"} ${liveParcel.driverName}'
                                          : (isAr
                                              ? 'طلب مفتوح على المسار · بانتظار مسافر متجه'
                                              : 'Open Route Request · Matching Traveler')),
                                  style: AppTypography.bodySmall(
                                    color: AppColors.textSecondary,
                                  ).copyWith(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${liveParcel.sizeLabel(isAr)} · ${liveParcel.weightKg} ${isAr ? "كجم" : "kg"} · ${liveParcel.fee} ${isAr ? "ر.س" : "SAR"}',
                                  style: AppTypography.label(
                                    color: AppColors.navy,
                                  ).copyWith(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (hasTraveler)
                            IconButton(
                              tooltip: isCarrier
                                  ? (isAr ? 'محادثة المرسل' : 'Chat Sender')
                                  : (isAr ? 'محادثة المسافر' : 'Chat Traveler'),
                              icon: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppColors.navy,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  color: Colors.white,
                                  size: 17,
                                ),
                              ),
                              onPressed: () {
                                final peerId = isCarrier
                                    ? liveParcel.senderId
                                    : liveParcel.driverId;
                                final peerName = isCarrier &&
                                        (liveParcel.senderName
                                                ?.trim()
                                                .isNotEmpty ??
                                            false)
                                    ? liveParcel.senderName!.trim()
                                    : liveParcel.driverName;
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ChatScreen(
                                      driverName: peerName,
                                      driverCar: isAr
                                          ? 'شحن طرد #${liveParcel.id}'
                                          : 'Route Parcel #${liveParcel.id}',
                                      driverPhone: isCarrier
                                          ? liveParcel.senderPhone
                                          : null,
                                      tripRoute:
                                          context.trRoute(liveParcel.route),
                                      recipientId: peerId,
                                      contextType: 'parcel',
                                      contextId: liveParcel.id,
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    if (isDisputed) ...[
                      AlertBanner(
                        message: isAr
                            ? 'تم تسجيل بلاغ / نزاع على هذه الشحنة وجاري مراجعته من فريق الدعم.'
                            : 'A dispute has been logged on this shipment and is under support review.',
                        type: AlertBannerType.warning,
                      ),
                      const SizedBox(height: 12),
                    ] else ...[
                      _buildStatusBanner(
                        isAr,
                        status: currentStatus,
                        hasTraveler: hasTraveler,
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Live Corridor Map & In-App Full-Screen Google Maps Route Tracking
                    Builder(
                      builder: (context) {
                        final endpoints = _resolveParcelEndpoints(liveParcel);
                        return MashwarGoogleMapPanel(
                          origin: endpoints.origin,
                          destination: endpoints.destination,
                          keyPrefix: 'parcel',
                          mapHeight: 260.0,
                          vehicleMode: MashwarMapVehicleMode.parcel,
                          showTraffic: true,
                          openButtonLabelAr: 'تكبير خريطة المسار داخل التطبيق',
                          openButtonLabelEn: 'Full-Screen Route Map',
                        );
                      },
                    ),
                    const SizedBox(height: 14),

                    // Role-Aware Dual-OTP Section:
                    // Strictly locked behind accepted+ status; Carrier NEVER sees plain-text OTP digits.
                    if (!isDisputed && isCarrier) ...[
                      _buildCarrierControlsCard(
                        context,
                        liveParcel: liveParcel,
                        status: currentStatus,
                        parcelsProvider: parcelsProvider,
                        authProvider: authProvider,
                        isAr: isAr,
                      ),
                      const SizedBox(height: 14),
                    ] else if (!isDisputed &&
                        currentStatus == ParcelStatusStep.requested) ...[
                      MashwarSectionCard(
                        key: const ValueKey('parcel_waiting_approval_card'),
                        borderRadius: 16,
                        borderColor: AppColors.gold.withValues(alpha: 0.45),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.goldSurface,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.hourglass_top_rounded,
                                color: AppColors.goldDark,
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
                                        ? 'بانتظار موافقة المسافر'
                                        : 'Waiting for Carrier Approval',
                                    style: AppTypography.title().copyWith(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isAr
                                        ? 'تُفتح أكواد الاستلام والتسليم (OTP) ورموز QR وأزرار التسليم تلقائياً فور موافقة المسافر على طلبك.'
                                        : 'Pickup & Delivery OTPs, QR codes, and handover controls unlock automatically once the carrier accepts your request.',
                                    style: AppTypography.bodySmall(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ] else if (!isDisputed &&
                        currentStatus.index >=
                            ParcelStatusStep.accepted.index &&
                        (currentStatus == ParcelStatusStep.accepted ||
                            deliveryDigits != null)) ...[
                      MashwarSectionCard(
                        borderRadius: 16,
                        borderColor: AppColors.teal.withValues(alpha: 0.35),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.verified_user_outlined,
                                  color: AppColors.teal,
                                  size: 19,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    isAr
                                        ? 'أكواد الأمان للاستلام والتسليم (OTP)'
                                        : 'Handover & Delivery OTP Codes',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.title().copyWith(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (currentStatus == ParcelStatusStep.accepted)
                                  TextButton(
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => PickupCodeDialog(
                                            parcel: liveParcel,
                                          ),
                                        ),
                                      );
                                    },
                                    child: Text(
                                      isAr ? 'تكبير الكود' : 'Expand',
                                      style: AppTypography.label(
                                        color: AppColors.navy,
                                      ).copyWith(fontWeight: FontWeight.w700),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildOtpRow(
                              label: isAr
                                  ? 'كود استلام الطرد (يُسلّم للمسافر عند الاستلام)'
                                  : 'Pickup OTP (Share with traveler at pickup)',
                              digits: pickupDigits,
                              accentColor: AppColors.navy,
                              qrPayload:
                                  'MASHWAR|PARCEL_PICKUP|${liveParcel.id}|${pickupDigits.join()}',
                              qrKey: const ValueKey('parcel_pickup_qr_code'),
                            ),
                            if (deliveryDigits != null) ...[
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 12),
                                child: Divider(
                                  height: 1,
                                  color: AppColors.slateBorder,
                                ),
                              ),
                              _buildOtpRow(
                                label: isAr
                                    ? 'كود التسليم النهائي للمستلم (${liveParcel.receiverName})'
                                    : 'Recipient Delivery OTP (${liveParcel.receiverName})',
                                digits: deliveryDigits,
                                accentColor: AppColors.teal,
                                qrPayload:
                                    'MASHWAR|PARCEL_DELIVERY|${liveParcel.id}|${deliveryDigits.join()}',
                                qrKey:
                                    const ValueKey('parcel_delivery_qr_code'),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  key: const ValueKey('parcel_scan_qr_btn'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.navy,
                                    backgroundColor: Colors.white,
                                    side: const BorderSide(
                                      color: AppColors.slateBorder,
                                      width: 1.0,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () async {
                                    final expectedCode =
                                        (deliveryDigits ?? pickupDigits).join();
                                    final scanned =
                                        await showMashwarQrScanSheet(
                                      context,
                                      isAr: isAr,
                                      referenceId: liveParcel.id,
                                      expectedLength: expectedCode.length,
                                      demoScannedCode: expectedCode,
                                    );
                                    if (scanned != null && mounted) {
                                      final matched =
                                          scanned.trim() == expectedCode;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            matched
                                                ? (isAr
                                                    ? 'تمت مطابقة رمز QR بنجاح ($scanned)!'
                                                    : 'QR code matched successfully ($scanned)!')
                                                : (isAr
                                                    ? 'الرمز الممسوح غير مطابق للكود الفعّال'
                                                    : 'Scanned code does not match active OTP'),
                                          ),
                                          backgroundColor: matched
                                              ? AppColors.teal
                                              : AppColors.danger,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.qr_code_scanner_rounded,
                                    size: 16,
                                    color: AppColors.teal,
                                  ),
                                  label: Text(
                                    isAr ? 'مسح QR للتحقق' : 'Scan QR',
                                    style: AppTypography.label(
                                      color: AppColors.navy,
                                    ).copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  key: const ValueKey(
                                      'parcel_handover_contingency_btn'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.navy,
                                    backgroundColor: Colors.white,
                                    side: const BorderSide(
                                      color: AppColors.slateBorder,
                                      width: 1.0,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () =>
                                      showMashwarHandoverContingencySheet(
                                    context,
                                    isAr: isAr,
                                    referenceId: liveParcel.id,
                                    handoverCode:
                                        (deliveryDigits ?? pickupDigits).join(),
                                    onEmergencyFallbackLogged: (record) {
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            isAr
                                                ? 'تم توثيق تسليم الطوارئ (${record.fallbackRef}) باسم ${record.backupContactName}'
                                                : 'Emergency handover logged (${record.fallbackRef}) for ${record.backupContactName}',
                                          ),
                                          backgroundColor: AppColors.teal,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    },
                                  ),
                                  icon: const Icon(
                                    Icons.battery_alert_rounded,
                                    size: 15,
                                    color: AppColors.navy,
                                  ),
                                  label: Text(
                                    isAr
                                        ? 'البطارية فصلت أو الكاميرا معطّلة؟ حلول بديلة'
                                        : 'Dead battery / broken camera? Fallbacks',
                                    style: AppTypography.label(
                                      color: AppColors.navy,
                                    ).copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // 5-Step Progress Timeline
                    MashwarSectionCard(
                      borderRadius: 20,
                      borderColor: _saudiBorder,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr ? 'مراحل تتبع الشحنة' : 'Shipment Progress',
                            style: AppTypography.title().copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildTimelineStep(
                            isAr ? 'تم إرسال الطلب' : 'Request Created',
                            isDone: currentStatus.index >=
                                ParcelStatusStep.requested.index,
                            isLast: false,
                          ),
                          _buildTimelineStep(
                            isAr ? 'موافقة المسافر على المسار' : 'Traveler Matched',
                            isDone: currentStatus.index >=
                                ParcelStatusStep.accepted.index,
                            isLast: false,
                          ),
                          _buildTimelineStep(
                            isAr
                                ? 'تسليم الطرد للمسافر بكود الاستلام'
                                : 'Handed Over via Pickup OTP',
                            isDone: currentStatus.index >=
                                ParcelStatusStep.handedOver.index,
                            isLast: false,
                          ),
                          _buildTimelineStep(
                            isAr ? 'في الطريق للوجهة' : 'In Transit Along Route',
                            isDone: currentStatus.index >=
                                ParcelStatusStep.inTransit.index,
                            isLast: false,
                          ),
                          _buildTimelineStep(
                            isAr
                                ? 'تم التسليم للمستلم بنجاح'
                                : 'Delivered to Recipient',
                            isDone: currentStatus.index >=
                                ParcelStatusStep.delivered.index,
                            isLast: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Live Recipient Share Card (Preserved for tests)
                    _buildRecipientLiveShareCard(
                      context,
                      liveParcel,
                      isAr,
                      showSenderShareLinkButton:
                          !isCarrier && !isCancelled && !isExpired && !isRejected,
                    ),
                    const SizedBox(height: 20),

                    _buildActionButton(
                      context,
                      liveParcel,
                      currentStatus,
                      isAr,
                      hasTraveler: hasTraveler,
                      isCarrier: isCarrier,
                      isDisputed: isDisputed,
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCarrierControlsCard(
    BuildContext context, {
    required ParcelModel liveParcel,
    required ParcelStatusStep status,
    required ParcelsProvider? parcelsProvider,
    required AuthProvider? authProvider,
    required bool isAr,
  }) {
    if (status == ParcelStatusStep.delivered) {
      return MashwarSectionCard(
        key: const ValueKey('parcel_carrier_controls_card'),
        borderRadius: 16,
        borderColor: AppColors.emerald.withValues(alpha: 0.4),
        child: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: AppColors.emerald,
              size: 24,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isAr
                    ? 'تم التحقق من كود التسليم وإكمال توصيل هذا الطرد بنجاح.'
                    : 'Delivery OTP verified and parcel delivery completed.',
                style: AppTypography.body(color: AppColors.navy)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    }

    return MashwarSectionCard(
      key: const ValueKey('parcel_carrier_controls_card'),
      borderRadius: 16,
      borderColor: AppColors.teal.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_shipping_outlined,
                color: AppColors.teal,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr
                      ? 'إجراءات المسافر الناقل (توثيق OTP)'
                      : 'Carrier Actions & OTP Verification',
                  style: AppTypography.title().copyWith(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (status == ParcelStatusStep.accepted) ...[
            Text(
              isAr
                  ? 'عند مقابلة المرسل واستلام الطرد، اطلب منه كود الاستلام المكون من 4 أرقام لتوثيق الاستلام.'
                  : 'When collecting the parcel from the sender, ask them for their 4-digit Pickup OTP to verify handover.',
              style: AppTypography.bodySmall(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            MashwarButton(
              key: const ValueKey('carrier_verify_pickup_otp_btn'),
              text: isAr
                  ? 'تأكيد استلام الطرد (كود الاستلام)'
                  : 'Verify Pickup OTP',
              icon: const Icon(
                Icons.pin_outlined,
                color: Colors.white,
                size: 18,
              ),
              onPressed: () => _showCarrierOtpVerificationModal(
                context: context,
                parcel: liveParcel,
                isPickup: true,
                isAr: isAr,
              ),
            ),
          ] else if (status == ParcelStatusStep.handedOver) ...[
            Text(
              isAr
                  ? 'تم توثيق استلام الطرد. اضغط أدناه عند بدء التحرك نحو الوجهة لإبلاغ المرسل والمستلم.'
                  : 'Pickup verified. Tap below once you begin traveling toward the destination.',
              style: AppTypography.bodySmall(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            MashwarButton(
              key: const ValueKey('carrier_start_transit_btn'),
              text: isAr ? 'بدء التحرك بالطرد' : 'Start Transit',
              icon: const Icon(
                Icons.directions_car_rounded,
                color: Colors.white,
                size: 18,
              ),
              onPressed: () {
                parcelsProvider?.updateParcelStatus(
                  liveParcel.id,
                  ParcelStatusStep.inTransit,
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isAr
                          ? 'تم تحديث حالة الطرد: في الطريق للوجهة'
                          : 'Parcel status updated: In Transit',
                    ),
                    backgroundColor: AppColors.teal,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            ),
          ] else if (status == ParcelStatusStep.inTransit) ...[
            Text(
              isAr
                  ? 'عند الوصول وتسليم الطرد للمستلم (${liveParcel.receiverName})، اطلب منه كود التسليم المكون من 4 أرقام.'
                  : 'Upon arriving and handing the parcel to ${liveParcel.receiverName}, ask for their 4-digit Delivery OTP.',
              style: AppTypography.bodySmall(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            MashwarButton(
              key: const ValueKey('carrier_verify_delivery_otp_btn'),
              text: isAr
                  ? 'تأكيد التسليم للمستلم (كود التسليم)'
                  : 'Verify Delivery OTP',
              icon: const Icon(
                Icons.verified_user_rounded,
                color: Colors.white,
                size: 18,
              ),
              onPressed: () => _showCarrierOtpVerificationModal(
                context: context,
                parcel: liveParcel,
                isPickup: false,
                isAr: isAr,
              ),
            ),
          ] else ...[
            Text(
              isAr
                  ? 'طلب شحن جديد بانتظار قرارك. اقبل الطلب لفتح إجراءات الاستلام والتسليم بكود OTP، أو ارفضه لإشعار المرسل.'
                  : 'New parcel request awaiting your decision. Accept to unlock OTP handover controls, or decline to notify the sender.',
              style: AppTypography.bodySmall(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('carrier_decline_parcel_btn'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.danger),
                      minimumSize: const Size(0, AppDimens.secondaryButtonHeight),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          AppDimens.radiusButton,
                        ),
                      ),
                    ),
                    onPressed: _isCarrierActionSubmitting
                        ? null
                        : () async {
                            final messenger =
                                ScaffoldMessenger.maybeOf(context);
                            setState(() => _isCarrierActionSubmitting = true);
                            final ok =
                                await parcelsProvider?.declineParcelRequest(
                                      parcelId: liveParcel.id,
                                    ) ??
                                    false;
                            if (!mounted) return;
                            setState(() => _isCarrierActionSubmitting = false);
                            if (ok) {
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
                              if (Navigator.of(this.context).canPop()) {
                                Navigator.of(this.context).pop();
                              }
                            } else {
                              messenger?.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    parcelsProvider?.lastError ??
                                        (isAr
                                            ? 'تعذّر رفض الطلب'
                                            : 'Failed to decline parcel request'),
                                  ),
                                  backgroundColor: AppColors.danger,
                                ),
                              );
                            }
                          },
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: Text(
                      isAr ? 'رفض الطلب' : 'Decline Request',
                      style: AppTypography.button(color: AppColors.danger)
                          .copyWith(fontSize: 13.5),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MashwarButton(
                    key: const ValueKey('carrier_accept_parcel_btn'),
                    text: isAr ? 'قبول الطلب' : 'Accept Request',
                    isLoading: _isCarrierActionSubmitting,
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.maybeOf(context);
                      setState(() => _isCarrierActionSubmitting = true);
                      final ok = await parcelsProvider?.acceptParcelRequest(
                            liveParcel.id,
                            driverName: authProvider?.user.fullName,
                            driverId: authProvider?.user.id,
                          ) ??
                          false;
                      if (!mounted) return;
                      setState(() => _isCarrierActionSubmitting = false);
                      messenger?.showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? (isAr
                                    ? 'تم قبول طلب الطرد! يمكنك الآن توثيق الاستلام بكود OTP'
                                    : 'Parcel request accepted! You can now verify Pickup OTP.')
                                : (parcelsProvider?.lastError ??
                                    (isAr
                                        ? 'تعذّر قبول الطلب'
                                        : 'Failed to accept parcel request')),
                          ),
                          backgroundColor:
                              ok ? AppColors.teal : AppColors.danger,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOtpRow({
    required String label,
    required List<String> digits,
    required Color accentColor,
    required String qrPayload,
    required Key qrKey,
  }) {
    final fullCode = digits.join();
    final isAr = context.isArabic;
    return Column(
      children: [
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTypography.label(color: AppColors.textSecondary)
              .copyWith(fontSize: 11.5),
        ),
        const SizedBox(height: 10),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              MashwarQrMatrixWidget(
                key: qrKey,
                data: qrPayload,
                size: 74,
                moduleColor: accentColor,
              ),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  ...digits.map((digit) {
                    return Container(
                      width: 44,
                      height: 48,
                      decoration: BoxDecoration(
                        color: accentColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _saudiGold.withValues(alpha: 0.65),
                          width: 1.3,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        digit,
                        style: AppTypography.title(
                          color: accentColor == AppColors.navy ||
                                  accentColor == _saudiNavy
                              ? _saudiGold
                              : Colors.white,
                        ).copyWith(fontSize: 19, fontWeight: FontWeight.w800),
                      ),
                    );
                  }),
                  IconButton(
                    tooltip: isAr ? 'نسخ الكود' : 'Copy OTP',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: fullCode));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isAr
                                ? 'تم نسخ الكود: $fullCode'
                                : 'OTP copied: $fullCode',
                          ),
                          backgroundColor: AppColors.teal,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    icon: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.slateBorder),
                      ),
                      child: Icon(
                        Icons.copy_rounded,
                        size: 17,
                        color: accentColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBanner(
    bool isAr, {
    required ParcelStatusStep status,
    required bool hasTraveler,
  }) {
    switch (status) {
      case ParcelStatusStep.requested:
        return AlertBanner(
          message: hasTraveler
              ? (isAr
                  ? 'بانتظار تأكيد المسافر لطلب شحن الطرد'
                  : 'Waiting for traveler confirmation')
              : (isAr
                  ? 'طلب الطرد معروض الآن للمسافرين المتجهين على نفس المسار'
                  : 'Parcel request is live for travelers on this route'),
          type: AlertBannerType.info,
        );
      case ParcelStatusStep.accepted:
        return AlertBanner(
          message: isAr
              ? 'وافق المسافر على توصيل طردك في طريقه'
              : 'Traveler accepted your parcel along their route',
          type: AlertBannerType.success,
        );
      case ParcelStatusStep.handedOver:
        return AlertBanner(
          message: isAr
              ? 'تم استلام الطرد وتوثيق كود الاستلام'
              : 'Parcel handed over with OTP verification',
          type: AlertBannerType.success,
        );
      case ParcelStatusStep.inTransit:
        return AlertBanner(
          message: isAr
              ? 'الطرد في الطريق مع المسافر نحو الوجهة'
              : 'Parcel is in transit to destination',
          type: AlertBannerType.info,
        );
      case ParcelStatusStep.delivered:
        return AlertBanner(
          message: isAr
              ? 'تم تسليم الطرد للمستلم بنجاح'
              : 'Parcel delivered to recipient successfully',
          type: AlertBannerType.success,
        );
    }
  }

  Widget _buildActionButton(
    BuildContext context,
    ParcelModel liveParcel,
    ParcelStatusStep status,
    bool isAr, {
    required bool hasTraveler,
    required bool isCarrier,
    required bool isDisputed,
  }) {
    if (isDisputed) {
      return MashwarButton(
        text: isAr ? 'رجوع' : 'Back',
        variant: MashwarButtonVariant.secondary,
        onPressed: () => Navigator.of(context).pop(),
      );
    }
    if (status == ParcelStatusStep.requested && !isCarrier) {
      return MashwarButton(
        text: isAr ? 'إلغاء طلب الشحن' : 'Cancel Parcel Request',
        variant: MashwarButtonVariant.secondary,
        onPressed: () async {
          final parcelsProvider =
              Provider.of<ParcelsProvider?>(context, listen: false);
          final messenger = ScaffoldMessenger.maybeOf(context);
          final ok =
              await parcelsProvider?.cancelParcel(liveParcel.id) ?? true;
          if (!mounted) return;
          if (ok) {
            setState(() => _isCancelledLocally = true);
          } else {
            messenger?.showSnackBar(
              SnackBar(
                content: Text(
                  parcelsProvider?.lastError ??
                      (isAr
                          ? 'تعذّر إلغاء طلب الشحن'
                          : 'Failed to cancel parcel request'),
                ),
                backgroundColor: AppColors.danger,
              ),
            );
          }
        },
      );
    }

    if (status == ParcelStatusStep.accepted ||
        status == ParcelStatusStep.handedOver) {
      return MashwarButton(
        text: isCarrier
            ? (isAr ? 'تواصل مع المرسل' : 'Contact Sender')
            : (hasTraveler
                ? (isAr ? 'تواصل مع المسافر' : 'Contact Traveler')
                : (isAr ? 'مشاركة تفاصيل الطرد' : 'Share Parcel Details')),
        icon: const Icon(Icons.chat_bubble_outline_rounded,
            color: Colors.white, size: 19),
        onPressed: () {
          if (!hasTraveler && !isCarrier) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  isAr
                      ? 'تم نسخ تفاصيل الشحنة للمشاركة'
                      : 'Parcel details ready to share',
                ),
              ),
            );
            return;
          }
          final peerId = isCarrier ? liveParcel.senderId : liveParcel.driverId;
          final peerName = isCarrier &&
                  (liveParcel.senderName?.trim().isNotEmpty ?? false)
              ? liveParcel.senderName!.trim()
              : liveParcel.driverName;
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ChatScreen(
                driverName: peerName,
                driverCar: isAr
                    ? 'شحن طرد #${liveParcel.id}'
                    : 'Route Parcel #${liveParcel.id}',
                driverPhone: isCarrier ? liveParcel.senderPhone : null,
                tripRoute: context.trRoute(liveParcel.route),
                recipientId: peerId,
                contextType: 'parcel',
                contextId: liveParcel.id,
              ),
            ),
          );
        },
      );
    }

    if (status == ParcelStatusStep.inTransit) {
      return Column(
        children: [
          if (!isCarrier) ...[
            MashwarButton(
              text: isAr ? 'مشاركة رابط التتبع' : 'Share Tracking Link',
              variant: MashwarButtonVariant.secondary,
              icon: const Icon(
                Icons.share_outlined,
                color: AppColors.navy,
                size: 19,
              ),
              onPressed: () => _shareRecipientTrackingLink(
                context,
                liveParcel,
                isAr,
              ),
            ),
            const SizedBox(height: 10),
          ],
          TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      ParcelDisputeScreen(reportId: liveParcel.id),
                ),
              );
            },
            child: Text(
              isAr ? 'الإبلاغ عن مشكلة في الشحنة' : 'Report shipping issue',
              style: AppTypography.bodySecondary(color: AppColors.danger),
            ),
          ),
        ],
      );
    }

    return MashwarButton(
      text: isAr ? 'العودة للرئيسية' : 'Back to Home',
      onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
    );
  }

  Widget _buildTimelineStep(
    String label, {
    required bool isDone,
    required bool isLast,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: isDone ? AppColors.emerald : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDone ? AppColors.emerald : AppColors.slateBorder,
                  width: 2,
                ),
              ),
              child: isDone
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 14,
                    )
                  : null,
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 32,
                color: isDone ? AppColors.emerald : AppColors.slateBorder,
              ),
          ],
        ),
        const SizedBox(width: AppDimens.space16),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              label,
              style: AppTypography.body().copyWith(
                fontWeight: isDone ? FontWeight.w700 : FontWeight.w500,
                color: isDone ? AppColors.navy : AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRejectedView(
    bool isAr, {
    required bool isCarrier,
    String? declineReason,
  }) {
    final cleanReason = declineReason?.trim() ?? '';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;
    final titleColor = isDark ? Colors.white : _saudiNavy;
    return Scaffold(
      backgroundColor: canvasBg,
      appBar: _buildExecutiveAppBar(context),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimens.space24),
          child: Column(
            children: [
              const Spacer(flex: 3),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: surfaceBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.cancel_outlined,
                      size: 64,
                      color: AppColors.danger,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isCarrier
                          ? (isAr
                              ? 'تم رفض طلب نقل الطرد'
                              : 'Parcel Request Declined')
                          : (isAr
                              ? 'تعذّر قبول الطرد من هذا المسافر'
                              : 'Traveler could not take parcel'),
                      style: AppTypography.largeTitle(color: titleColor),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      cleanReason.isNotEmpty
                          ? cleanReason
                          : (isCarrier
                              ? (isAr
                                  ? 'تم إشعار المرسل بعدم إمكانية نقل هذا الطرد.'
                                  : 'The sender was notified that you declined this parcel request.')
                              : (isAr
                                  ? 'يمكنك اختيار مسافر آخر على نفس المسار بضغطة واحدة.'
                                  : 'You can pick another traveler heading along the same route.')),
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySecondary(),
                    ),
                  ],
                ),
              ),
              const Spacer(flex: 4),
              MashwarButton(
                text: isCarrier
                    ? (isAr ? 'رجوع' : 'Back')
                    : (isAr ? 'ابحث عن مسافر آخر' : 'Find Another Traveler'),
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExpiredView(bool isAr, {required bool isCarrier}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;
    final titleColor = isDark ? Colors.white : _saudiNavy;
    return Scaffold(
      key: const ValueKey('parcel_expired_view'),
      backgroundColor: canvasBg,
      appBar: _buildExecutiveAppBar(context),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimens.space24),
          child: Column(
            children: [
              const Spacer(flex: 3),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: surfaceBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 64,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isAr ? 'انتهى موعد طلب الطرد' : 'Parcel Request Expired',
                      style: AppTypography.largeTitle(color: titleColor),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isCarrier
                          ? (isAr
                              ? 'انتهت صلاحية هذا الطلب أو أُغلقت الرحلة المرتبطة به ولم يعد متاحاً للقبول.'
                              : 'This parcel request expired or its linked trip closed and can no longer be accepted.')
                          : (isAr
                              ? 'انتهى موعد هذا الطلب دون تأكيد ناقل. يمكنك إرسال طلب جديد على مسار نشط.'
                              : 'This request expired before carrier confirmation. You can create a new parcel request.'),
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySecondary(),
                    ),
                  ],
                ),
              ),
              const Spacer(flex: 4),
              MashwarButton(
                text: isAr ? 'رجوع' : 'Back',
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCancelledView(bool isAr, {bool isCarrier = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;
    final titleColor = isDark ? Colors.white : _saudiNavy;
    return Scaffold(
      backgroundColor: canvasBg,
      appBar: _buildExecutiveAppBar(context),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimens.space24),
          child: Column(
            children: [
              const Spacer(flex: 3),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: surfaceBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.remove_circle_outline_rounded,
                      size: 64,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isAr ? 'تم إلغاء طلب الشحن' : 'Shipping Request Cancelled',
                      style: AppTypography.largeTitle(color: titleColor),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isCarrier
                          ? (isAr
                              ? 'قام المرسل بإلغاء طلب الشحن هذا.'
                              : 'The sender cancelled this parcel request.')
                          : (isAr
                              ? 'ألغيت طلب الشحن بنجاح ولم يتم احتساب أي رسوم.'
                              : 'You cancelled the parcel request with zero charges.'),
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySecondary(),
                    ),
                  ],
                ),
              ),
              const Spacer(flex: 4),
              MashwarButton(
                text: isCarrier
                    ? (isAr ? 'رجوع' : 'Back')
                    : (isAr ? 'الرجوع للرئيسية' : 'Back to Home'),
                onPressed: () {
                  if (isCarrier) {
                    Navigator.of(context).pop();
                  } else {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  }
                },
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecipientLiveShareCard(
    BuildContext context,
    ParcelModel liveParcel,
    bool isAr, {
    bool showSenderShareLinkButton = true,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? _saudiSurfaceDark : _saudiSurfaceLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? _saudiBorderDark : _saudiBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.share_location_rounded,
                size: 18,
                color: AppColors.navy,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr
                      ? 'مشاركة التتبع المباشر مع المستلم'
                      : 'Live Tracking for Recipient',
                  style: AppTypography.title().copyWith(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.cobaltSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  isAr ? 'رابط مباشر' : 'Web Link',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isAr
                ? 'شارك رابط التتبع مع المستلم لمتابعة حالة الطرد وموعد الوصول لحظياً.'
                : 'Share a live tracking link with the recipient to follow real-time ETA.',
            style: AppTypography.bodySmall(color: AppColors.textSecondary)
                .copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              height: 1.4,
            ),
          ),
          if (showSenderShareLinkButton) ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              key: const ValueKey('share_recipient_tracking_link'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.teal,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _isSharingTrackingLink
                  ? null
                  : () => _shareRecipientTrackingLink(
                        context,
                        liveParcel,
                        isAr,
                      ),
              icon: _isSharingTrackingLink
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.public_rounded, size: 18),
              label: Text(
                isAr
                    ? 'مشاركة رابط التتبع للمستلم'
                    : 'Share Recipient Tracking Link',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.navy,
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.slateBorder, width: 1.0),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(
                Icons.share_outlined,
                size: 16,
                color: AppColors.navy,
              ),
              label: Text(
                isAr
                    ? 'إرسال رابط التتبع عبر واتساب'
                    : 'Send Tracking Link via WhatsApp',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                  fontFamily: 'Cairo',
                ),
              ),
              onPressed: () => _shareRecipientTrackingLink(
                context,
                liveParcel,
                isAr,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
