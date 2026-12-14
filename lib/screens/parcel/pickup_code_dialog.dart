import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_handover_qr_panel.dart';
import '../../core/localization/app_strings.dart';
import '../../data/models/parcel_model.dart';
import '../../state/auth_provider.dart';
import '../../state/parcels_provider.dart';
import 'parcel_tracking_screen.dart';
import '../../../core/theme/app_theme.dart';

class PickupCodeDialog extends StatefulWidget {
  const PickupCodeDialog({super.key, required this.parcel});

  final ParcelModel parcel;

  @override
  State<PickupCodeDialog> createState() => _PickupCodeDialogState();
}

class _PickupCodeDialogState extends State<PickupCodeDialog> {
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

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final parcelsProvider = context.watch<ParcelsProvider?>();
    final authProvider = context.watch<AuthProvider?>();

    ParcelModel liveParcel = widget.parcel;
    if (parcelsProvider != null) {
      for (final p in parcelsProvider.parcels) {
        if (p.id == widget.parcel.id) {
          liveParcel = p;
          break;
        }
      }
    }

    final currentUid = authProvider?.user.id.trim();
    final isCarrier = currentUid != null &&
        currentUid.isNotEmpty &&
        liveParcel.driverId != null &&
        liveParcel.driverId!.trim().isNotEmpty &&
        currentUid == liveParcel.driverId!.trim();

    if (liveParcel.status == ParcelStatusStep.requested ||
        liveParcel.isCancelled) {
      return Scaffold(
        backgroundColor: context.mwCard,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            isAr ? 'كود الاستلام مقفل' : 'Pickup OTP Locked',
            style: AppTypography.title(color: context.mwText),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: AppColors.navy),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppDimens.space24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  key: const ValueKey('pickup_code_locked_view'),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      liveParcel.isCancelled
                          ? Icons.cancel_outlined
                          : Icons.hourglass_top_rounded,
                      size: 56,
                      color: liveParcel.isCancelled
                          ? AppColors.danger
                          : AppColors.goldDark,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      liveParcel.isCancelled
                          ? (isAr
                              ? 'تم إلغاء أو رفض طلب الطرد'
                              : 'Parcel Request Closed')
                          : (isAr
                              ? 'بانتظار موافقة المسافر'
                              : 'Waiting for Carrier Approval'),
                      textAlign: TextAlign.center,
                      style: AppTypography.title(color: context.mwText),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      liveParcel.isCancelled
                          ? (isAr
                              ? 'أكواد الاستلام والتسليم غير متاحة للطلبات الملغاة أو المرفوضة.'
                              : 'Pickup and delivery OTPs are unavailable for cancelled or declined requests.')
                          : (isAr
                              ? 'سيُفتح كود الاستلام ورمز QR تلقائياً بمجرد قبول المسافر لطلب الشحن.'
                              : 'Pickup OTP and QR handover controls unlock automatically once the carrier accepts this parcel request.'),
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySecondary(color: context.mwText),
                    ),
                    const SizedBox(height: 24),
                    MashwarButton(
                      text: isAr ? 'العودة لتتبع الطرد' : 'Back to Tracking',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (liveParcel.status.index >= ParcelStatusStep.handedOver.index) {
      return _buildHandoverConfirmedView(context, liveParcel, isAr);
    }

    if (isCarrier) {
      return Scaffold(
        backgroundColor: context.mwCard,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            isAr ? 'التحقق من كود الاستلام' : 'Pickup Verification',
            style: AppTypography.title(color: context.mwText),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: AppColors.navy),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppDimens.space24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 56,
                      color: AppColors.navy,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isAr
                          ? 'كود الاستلام يظهر للمرسل فقط'
                          : 'Pickup OTP Is Visible to Sender Only',
                      textAlign: TextAlign.center,
                      style: AppTypography.title(color: context.mwText),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isAr
                          ? 'اطلب الكود المكون من 4 أرقام من المرسل عند استلام الطرد وأدخله في شاشة تتبع الطرد لتأكيد الاستلام.'
                          : 'Ask the sender for their 4-digit Pickup OTP at handover and enter it on the Parcel Tracking screen to verify.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySecondary(color: context.mwText),
                    ),
                    const SizedBox(height: 24),
                    MashwarButton(
                      text: isAr ? 'العودة لتتبع الطرد' : 'Back to Tracking',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final digits = _parseOtpDigits(liveParcel.pickupOtp);
    final compactOtp = digits.join();

    return Scaffold(
      backgroundColor: context.mwCard,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          isAr ? 'كود الاستلام' : 'Pickup OTP Code',
          style: AppTypography.title(color: context.mwText),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: AppColors.navy),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.space24,
            vertical: 16,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MashwarFadeSlideIn(
                    duration: const Duration(milliseconds: 260),
                    child: Column(
                      children: [
                        MashwarAssetArt(
                          assetPath: 'assets/images/service_parcel.jpg',
                          width: 68,
                          height: 68,
                          fit: BoxFit.contain,
                          borderRadius: BorderRadius.circular(16),
                          fallbackIcon: Icons.inventory_2_rounded,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          isAr
                              ? 'اعرض رمز QR أو أعطِ الكود للمسافر عند تسليمه الطرد ليدخله في تطبيقه'
                              : 'Show this QR code or share the 4-digit OTP with the carrier at pickup so they can verify handover',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySecondary(color: context.mwText),
                        ),
                        const SizedBox(height: 16),

                        // Scannable QR Code alongside the 4-Digit OTP
                        MashwarQrMatrixWidget(
                          key: const ValueKey('pickup_dialog_qr_code'),
                          data:
                              'MASHWAR|PARCEL_PICKUP|${liveParcel.id}|$compactOtp',
                          size: 152,
                          moduleColor: AppColors.navy,
                        ),
                        const SizedBox(height: 16),

                        // 4-Digit Boxes with Gold accent border
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 10,
                            runSpacing: 8,
                            children: digits.map((digit) {
                              return Container(
                                width: 56,
                                height: 62,
                                decoration: BoxDecoration(
                                  color: AppColors.navy,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color:
                                        AppColors.gold.withValues(alpha: 0.65),
                                    width: 1.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.navy
                                          .withValues(alpha: 0.14),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Text(
                                    digit,
                                    style: AppTypography.largeTitle(
                                      color: AppColors.gold,
                                    ).copyWith(fontSize: 26),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F3F4),
                      borderRadius: BorderRadius.circular(AppDimens.radiusCard),
                      border: Border.all(
                          color: const Color(0xFFE5E5EA), width: 0.8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.security_rounded,
                            color: AppColors.teal, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isAr
                                ? 'بمجرد أن يُدخل المسافر هذا الكود في تطبيقه، ستتحدث حالة الشحنة تلقائياً إلى "تم تسليم الطرد للمسافر".'
                                : 'Once the carrier enters this code in their app, shipment status automatically updates to Handed Over.',
                            style: AppTypography.label(color: AppColors.navy),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const ValueKey('pickup_dialog_contingency_btn'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.navy,
                      side: BorderSide(
                        color: AppColors.warning.withValues(alpha: 0.6),
                      ),
                      backgroundColor: AppColors.goldSurface,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => showMashwarHandoverContingencySheet(
                      context,
                      isAr: isAr,
                      referenceId: liveParcel.id,
                      handoverCode: compactOtp,
                    ),
                    icon: const Icon(
                      Icons.battery_alert_rounded,
                      color: AppColors.warning,
                      size: 18,
                    ),
                    label: Text(
                      isAr
                          ? 'مشكلة في الكاميرا أو بطارية الموبايل؟ الحلول البديلة'
                          : 'Camera broken or dead battery? Fallback options',
                      style: AppTypography.label(color: AppColors.navy)
                          .copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 22),
                  MashwarButton(
                    key: const ValueKey('pickup_dialog_copy_btn'),
                    text: isAr ? 'نسخ كود الاستلام' : 'Copy Pickup Code',
                    icon: const Icon(
                      Icons.copy_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: compactOtp));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isAr
                                ? 'تم نسخ كود الاستلام: $compactOtp'
                                : 'Pickup OTP copied: $compactOtp',
                          ),
                          backgroundColor: AppColors.teal,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  MashwarButton(
                    text: isAr ? 'العودة لتتبع الطرد' : 'Back to Tracking',
                    variant: MashwarButtonVariant.secondary,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Handover Confirmed (Page 34)
  Widget _buildHandoverConfirmedView(
    BuildContext context,
    ParcelModel liveParcel,
    bool isAr,
  ) {
    return Scaffold(
      backgroundColor: context.mwCard,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimens.space24),
          child: Column(
            children: [
              const Spacer(flex: 3),
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppColors.teal,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_rounded,
                    color: Colors.white, size: 40),
              ),
              const SizedBox(height: 16),
              Text(
                isAr ? 'تم استلام الطرد' : 'Parcel Received',
                style: AppTypography.largeTitle(color: context.mwText),
              ),
              const SizedBox(height: 8),
              Text(
                isAr
                    ? 'الكابتن استلم الطرد وبدأ رحلته للوجهة المحددة.'
                    : 'Captain received the package and began traveling to the destination.',
                textAlign: TextAlign.center,
                style: AppTypography.bodySecondary(color: context.mwText),
              ),
              const Spacer(flex: 4),
              MashwarButton(
                text: isAr ? 'متابعة مسار الطرد' : 'Track Parcel Route',
                onPressed: () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (_) => ParcelTrackingScreen(parcel: liveParcel),
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
