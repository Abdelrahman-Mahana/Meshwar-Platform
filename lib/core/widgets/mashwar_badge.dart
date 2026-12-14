import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_colors.dart';
import '../constants/app_dimens.dart';
import '../constants/app_typography.dart';
import '../theme/app_theme.dart';
import '../localization/app_strings.dart';
import '../../state/settings_provider.dart';

enum BadgeType {
  verified,    // موثق (KYC identity only)
  success,     // نشط / مكتمل (non-KYC positive status)
  active,      // نشط (non-KYC status)
  underReview, // قيد المراجعة
  pending,     // قيد الانتظار / المراجعة
  rejected,    // مرفوض
  newBadge,    // جديد
  suspended,   // موقوف
  confirmed,   // مؤكد
  ladiesOnly,  // سيدات فقط
}

class MashwarBadge extends StatelessWidget {
  const MashwarBadge({
    super.key,
    required this.type,
    this.customLabel,
  });

  final BadgeType type;
  final String? customLabel;

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider?>(context);
    final isAr = settings?.isArabic ?? true;

    late final Color textColor;
    late final Color bgColor;
    late final Color borderColor;
    late final String defaultLabelAr;
    late final String defaultLabelEn;

    switch (type) {
      case BadgeType.verified:
        textColor = context.mwTealInk;
        bgColor = context.statusFill(AppColors.teal);
        borderColor = context.statusBorder(AppColors.teal);
        defaultLabelAr = 'موثق';
        defaultLabelEn = 'Verified';
        break;
      case BadgeType.success:
      case BadgeType.active:
        textColor = context.mwTealInk;
        bgColor = context.statusFill(AppColors.teal);
        borderColor = context.statusBorder(AppColors.teal);
        defaultLabelAr = type == BadgeType.active ? 'نشط' : 'مكتمل';
        defaultLabelEn = type == BadgeType.active ? 'Active' : 'Completed';
        break;
      case BadgeType.underReview:
      case BadgeType.pending:
        textColor = context.mwGoldInk;
        bgColor = context.statusFill(AppColors.warning);
        borderColor = context.statusBorder(AppColors.warning);
        defaultLabelAr = 'قيد المراجعة';
        defaultLabelEn = 'Under Review';
        break;
      case BadgeType.rejected:
        textColor = context.mwDangerInk;
        bgColor = context.statusFill(AppColors.danger);
        borderColor = context.statusBorder(AppColors.danger);
        defaultLabelAr = 'مرفوض';
        defaultLabelEn = 'Rejected';
        break;
      case BadgeType.newBadge:
        textColor = context.mwInfoInk;
        bgColor = context.statusFill(AppColors.info);
        borderColor = context.statusBorder(AppColors.info);
        defaultLabelAr = 'جديد';
        defaultLabelEn = 'New';
        break;
      case BadgeType.suspended:
        textColor = context.mwTextSecondary;
        bgColor = context.mwCardAlt;
        borderColor = context.mwBorder;
        defaultLabelAr = 'موقوف';
        defaultLabelEn = 'Suspended';
        break;
      case BadgeType.confirmed:
        textColor = context.mwTealInk;
        bgColor = context.statusFill(AppColors.teal);
        borderColor = context.statusBorder(AppColors.teal);
        defaultLabelAr = 'مؤكد';
        defaultLabelEn = 'Confirmed';
        break;
      case BadgeType.ladiesOnly:
        textColor = context.mwPinkInk;
        bgColor = context.statusFill(AppColors.ladiesPink);
        borderColor = context.statusBorder(AppColors.ladiesPink);
        defaultLabelAr = 'سيدات فقط';
        defaultLabelEn = 'Ladies Only';
        break;
    }

    final rawLabel = customLabel ?? (isAr ? defaultLabelAr : defaultLabelEn);
    final displayLabel = AppStrings.translateStatus(rawLabel, isArabic: isAr);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppDimens.radiusBadge),
        border: Border.all(color: borderColor, width: AppDimens.borderWidth),
      ),
      child: Text(
        displayLabel,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.label(color: textColor).copyWith(
          fontWeight: FontWeight.w600,
          fontSize: 11.5,
          height: 1.2,
        ),
      ),
    );
  }
}
