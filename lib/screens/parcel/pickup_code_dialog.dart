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

class PickupCodeDialog extends StatefulWidget {
  const PickupCodeDialog({super.key, required this.parcel});

  final ParcelModel parcel;

  @override
  State<PickupCodeDialog> createState() => _PickupCodeDialogState();
}

class _PickupCodeDialogState extends State<PickupCodeDialog> {
  static const Color _saudiCanvasLight = Color(0xFFF4F7FB);
  static const Color _saudiCanvasDark = Color(0xFF0A1626);
  static const Color _saudiSurfaceLight = Color(0xFFFFFFFF);
  static const Color _saudiSurfaceDark = Color(0xFF13263E);
  static const Color _saudiNavy = Color(0xFF0A2240);
  static const Color _saudiGold = Color(0xFFF5A524);
  static const Color _saudiBorder = Color(0xFFDCE4EE);
  static const Color _saudiBorderDark = Color(0xFF213754);

  PreferredSizeWidget _buildExecutiveAppBar(
    BuildContext context, {
    required String title,
    required bool isDark,
  }) {
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;
    return AppBar(
      backgroundColor: surfaceBg,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(height: 1, color: borderColor),
      ),
      title: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          title,
          style: AppTypography.title(
            color: isDark ? Colors.white : _saudiNavy,
          ).copyWith(fontSize: 18.5, fontWeight: FontWeight.w800),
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
              color: isDark ? Colors.white : _saudiNavy,
              size: 17,
            ),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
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

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;
    final titleColor = isDark ? Colors.white : _saudiNavy;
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
        backgroundColor: canvasBg,
        appBar: _buildExecutiveAppBar(
          context,
          title: isAr ? 'كود الاستلام مقفل' : 'Pickup OTP Locked',
          isDark: isDark,
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppDimens.space24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: surfaceBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderColor),
                    boxShadow: isDark
                        ? const []
                        : [
                            BoxShadow(
                              color: _saudiNavy.withValues(alpha: 0.04),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                  ),
                  child: Column(
                    key: const ValueKey('pickup_code_locked_view'),
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: liveParcel.isCancelled
                                ? AppColors.dangerBg
                                : _saudiGold.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Icon(
                            liveParcel.isCancelled
                                ? Icons.cancel_outlined
                                : Icons.hourglass_top_rounded,
                            size: 36,
                            color: liveParcel.isCancelled
                                ? AppColors.danger
                                : AppColors.goldDark,
                          ),
                        ),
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
                        style: AppTypography.title(color: titleColor),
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
                        style: AppTypography.bodySecondary(),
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
        ),
      );
    }

    if (liveParcel.status.index >= ParcelStatusStep.handedOver.index) {
      return _buildHandoverConfirmedView(context, liveParcel, isAr);
    }

    if (isCarrier) {
      return Scaffold(
        backgroundColor: canvasBg,
        appBar: _buildExecutiveAppBar(
          context,
          title: isAr ? 'التحقق من كود الاستلام' : 'Pickup Verification',
          isDark: isDark,
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppDimens.space24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: surfaceBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderColor),
                    boxShadow: isDark
                        ? const []
                        : [
                            BoxShadow(
                              color: _saudiNavy.withValues(alpha: 0.04),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: _saudiNavy.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Icon(
                            Icons.lock_outline_rounded,
                            size: 34,
                            color: isDark ? Colors.white : _saudiNavy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        isAr
                            ? 'كود الاستلام يظهر للمرسل فقط'
                            : 'Pickup OTP Is Visible to Sender Only',
                        textAlign: TextAlign.center,
                        style: AppTypography.title(color: titleColor),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isAr
                            ? 'اطلب الكود المكون من 4 أرقام من المرسل عند استلام الطرد وأدخله في شاشة تتبع الطرد لتأكيد الاستلام.'
                            : 'Ask the sender for their 4-digit Pickup OTP at handover and enter it on the Parcel Tracking screen to verify.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySecondary(),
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
        ),
      );
    }

    final digits = _parseOtpDigits(liveParcel.pickupOtp);
    final compactOtp = digits.join();

    return Scaffold(
      backgroundColor: canvasBg,
      appBar: _buildExecutiveAppBar(
        context,
        title: isAr ? 'كود الاستلام' : 'Pickup OTP Code',
        isDark: isDark,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.space20,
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
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: surfaceBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: borderColor),
                        boxShadow: isDark
                            ? const []
                            : [
                                BoxShadow(
                                  color: _saudiNavy.withValues(alpha: 0.04),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                      ),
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
                            style: AppTypography.bodySecondary(),
                          ),
                          const SizedBox(height: 16),

                          // Scannable QR Code alongside the 4-Digit OTP
                          MashwarQrMatrixWidget(
                            key: const ValueKey('pickup_dialog_qr_code'),
                            data:
                                'MASHWAR|PARCEL_PICKUP|${liveParcel.id}|$compactOtp',
                            size: 152,
                            moduleColor: _saudiNavy,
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
                                    color: _saudiNavy,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: _saudiGold.withValues(alpha: 0.72),
                                      width: 1.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color:
                                            _saudiNavy.withValues(alpha: 0.16),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Center(
                                    child: Text(
                                      digit,
                                      style: AppTypography.largeTitle(
                                        color: _saudiGold,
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
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surfaceBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.security_rounded,
                            color: AppColors.teal, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            isAr
                                ? 'بمجرد أن يُدخل المسافر هذا الكود في تطبيقه، ستتحدث حالة الشحنة تلقائياً إلى "تم تسليم الطرد للمسافر".'
                                : 'Once the carrier enters this code in their app, shipment status automatically updates to Handed Over.',
                            style: AppTypography.label(color: titleColor),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const ValueKey('pickup_dialog_contingency_btn'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _saudiNavy,
                      side: BorderSide(
                        color: _saudiGold.withValues(alpha: 0.65),
                      ),
                      backgroundColor: AppColors.goldSurface,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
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
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isAr
                            ? 'مشكلة في الكاميرا أو بطارية الموبايل؟ الحلول البديلة'
                            : 'Camera broken or dead battery? Fallback options',
                        style: AppTypography.label(color: _saudiNavy)
                            .copyWith(fontWeight: FontWeight.w800),
                      ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;
    final titleColor = isDark ? Colors.white : _saudiNavy;
    return Scaffold(
      backgroundColor: canvasBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimens.space24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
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
                      boxShadow: isDark
                          ? const []
                          : [
                              BoxShadow(
                                color: _saudiNavy.withValues(alpha: 0.04),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                    ),
                    child: Column(
                      children: [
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
                          style: AppTypography.largeTitle(color: titleColor),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isAr
                              ? 'الكابتن استلم الطرد وبدأ رحلته للوجهة المحددة.'
                              : 'Captain received the package and began traveling to the destination.',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySecondary(),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(flex: 4),
                  MashwarButton(
                    text: isAr ? 'متابعة مسار الطرد' : 'Track Parcel Route',
                    onPressed: () {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (_) =>
                              ParcelTrackingScreen(parcel: liveParcel),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
