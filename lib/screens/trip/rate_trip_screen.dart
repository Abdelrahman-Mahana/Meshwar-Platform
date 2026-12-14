import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../state/rides_provider.dart';
import '../../state/settings_provider.dart';

class RateTripScreen extends StatefulWidget {
  final String? rideId;
  final String driverName;
  final String route;
  final bool isParcel;
  final bool isVerified;

  const RateTripScreen({
    super.key,
    this.rideId,
    this.driverName = 'جاسم الكواري',
    this.route = 'الرياض ← الدمام',
    this.isParcel = false,
    this.isVerified = false,
  });

  @override
  State<RateTripScreen> createState() => _RateTripScreenState();
}

class _RateTripScreenState extends State<RateTripScreen> {
  static const Color _saudiCanvasLight = Color(0xFFF4F7FB);
  static const Color _saudiCanvasDark = Color(0xFF0A1626);
  static const Color _saudiSurfaceLight = Color(0xFFFFFFFF);
  static const Color _saudiSurfaceDark = Color(0xFF13263E);
  static const Color _saudiNavy = Color(0xFF0A2240);
  static const Color _saudiGold = Color(0xFFF5A524);
  static const Color _saudiBorderLight = Color(0xFFDCE4EE);
  static const Color _saudiBorderDark = Color(0xFF213A58);

  int _rating = 5;
  int _selectedTip = 0;
  final Set<String> _selectedCompliments = {};
  final TextEditingController _commentController = TextEditingController();
  bool _isSubmitting = false;

  static const List<String> _complimentsRideAr = [
    'ملتزم بالموعد دقيقاً',
    'قيادة هادئة ومريحة',
    'سيارة نظيفة ومكيفة',
    'تعامل راقي ومحترم',
    'وصلنا في أسرع وقت',
  ];

  static const List<String> _complimentsRideEn = [
    'Punctual & On Time',
    'Smooth & Safe Driving',
    'Clean & AC Vehicle',
    'Respectful & Polite',
    'Fast & Efficient Route',
  ];

  static const List<String> _complimentsParcelAr = [
    'طرد سليم وبحالة ممتازة',
    'تسليم سريع وفي الموعد',
    'حرص شديد على الشحنة',
    'تعامل أمين ومحترم',
  ];

  static const List<String> _complimentsParcelEn = [
    'Parcel Safe & Intact',
    'Fast & Prompt Delivery',
    'High Care with Package',
    'Trustworthy & Reliable',
  ];

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitReview() async {
    if (_isSubmitting) return;
    final settings = Provider.of<SettingsProvider?>(context, listen: false);
    final isAr = settings?.isArabic ?? context.isArabic;
    final ridesProvider = Provider.of<RidesProvider?>(context, listen: false);

    setState(() => _isSubmitting = true);
    await ridesProvider?.submitRideRating(
      rideId: widget.rideId,
      driverName: widget.driverName,
      rating: _rating,
      tags: _selectedCompliments.toList(),
      tipAmount: _selectedTip,
      comment: _commentController.text.trim(),
      isParcel: widget.isParcel,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'شكراً لتقييمك! تقييمك ($_rating/5) تم حفظه بنجاح.'
              : 'Thank you! Your review ($_rating/5) has been saved.',
        ),
        backgroundColor: AppColors.teal,
      ),
    );
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(_rating);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider?>(context);
    final isAr = settings?.isArabic ?? context.isArabic;
    final ridesProvider = Provider.of<RidesProvider?>(context, listen: false);
    final matchedRide = widget.rideId != null
        ? ridesProvider?.allRides
            .where((r) => r.id == widget.rideId)
            .firstOrNull
        : null;
    final bool isDriverVerified =
        widget.isVerified || (matchedRide?.isVerified ?? false);
    final compliments = widget.isParcel
        ? (isAr ? _complimentsParcelAr : _complimentsParcelEn)
        : (isAr ? _complimentsRideAr : _complimentsRideEn);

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
          isAr ? 'تقييم المشوار' : 'Rate Trip',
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
                Icons.close_rounded,
                color: titleColor,
                size: 18,
              ),
            ),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimens.space16),
              child: MashwarFadeSlideIn(
                duration: const Duration(milliseconds: 260),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Driver Hero Card
                    Container(
                      padding: const EdgeInsets.all(AppDimens.space20),
                      decoration: BoxDecoration(
                        color: surfaceBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: borderColor),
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
                          MashwarUserAvatar(
                            key: const ValueKey('rate_trip_driver_avatar'),
                            avatarUrl: null,
                            fullName: widget.driverName,
                            size: 74,
                            borderWidth: 2,
                            borderColor: _saudiGold.withValues(alpha: 0.6),
                            autoCommunityPortrait: true,
                            showVerifiedBadge: isDriverVerified,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  widget.driverName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.title(color: titleColor)
                                      .copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                              if (isDriverVerified) ...[
                                const SizedBox(width: 6),
                                MashwarBadge(
                                  type: BadgeType.verified,
                                  customLabel: isAr ? 'موثق' : 'Verified',
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppStrings.translateRoute(
                              widget.route,
                              isArabic: isAr,
                            ),
                            style: AppTypography.bodySecondary(),
                          ),
                          const SizedBox(height: 16),

                          // Interactive Star Rating Row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(5, (index) {
                              final starIndex = index + 1;
                              final isActive = starIndex <= _rating;
                              return AnimatedScale(
                                scale: isActive ? 1.06 : 0.94,
                                duration: const Duration(milliseconds: 140),
                                child: IconButton(
                                  key: ValueKey('rate_trip_star_$starIndex'),
                                  iconSize: 40,
                                  icon: Icon(
                                    isActive
                                        ? Icons.star_rounded
                                        : Icons.star_outline_rounded,
                                    color: isActive
                                        ? _saudiGold
                                        : const Color(0xFFCBD5E1),
                                  ),
                                  onPressed: () =>
                                      setState(() => _rating = starIndex),
                                ),
                              );
                            }),
                          ),
                          Text(
                            _rating == 5
                                ? (isAr
                                    ? 'تجربة ممتازة 5/5'
                                    : 'Excellent Experience 5/5')
                                : _rating >= 4
                                    ? (isAr ? 'تجربة جيدة جداً' : 'Very Good')
                                    : _rating >= 3
                                        ? (isAr ? 'تجربة مقبولة' : 'Acceptable')
                                        : (isAr
                                            ? 'تحتاج إلى تحسين'
                                            : 'Needs Improvement'),
                            style: AppTypography.body(color: titleColor)
                                .copyWith(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppDimens.space20),

                    // Compliments Chips
                    Text(
                      isAr
                          ? 'ما الذي نال إعجابك؟'
                          : 'What did you like the most?',
                      style: AppTypography.body(color: titleColor)
                          .copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: compliments.map((item) {
                        final isSelected = _selectedCompliments.contains(item);
                        return FilterChip(
                          label: Text(item),
                          selected: isSelected,
                          selectedColor: AppColors.tealSurface,
                          checkmarkColor: AppColors.teal,
                          backgroundColor: surfaceBg,
                          side: BorderSide(
                            color: isSelected ? AppColors.teal : borderColor,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          labelStyle: AppTypography.label(
                            color: isSelected ? AppColors.teal : titleColor,
                          ).copyWith(
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                          onSelected: (selected) {
                            setState(() {
                              if (selected) {
                                _selectedCompliments.add(item);
                              } else {
                                _selectedCompliments.remove(item);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: AppDimens.space20),

                    // Driver Tip
                    Text(
                      isAr
                          ? 'إكرامية السائق (اختياري)'
                          : 'Driver Tip (Optional)',
                      style: AppTypography.body(color: titleColor)
                          .copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [0, 10, 20, 50].asMap().entries.map((entry) {
                        final idx = entry.key;
                        final tip = entry.value;
                        final isSel = _selectedTip == tip;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsetsDirectional.only(
                              end: idx < 3 ? 8 : 0,
                            ),
                            child: Material(
                              color: isSel ? _saudiNavy : surfaceBg,
                              borderRadius: BorderRadius.circular(16),
                              child: InkWell(
                                key: ValueKey('rate_trip_tip_$tip'),
                                onTap: () => setState(() => _selectedTip = tip),
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  constraints: const BoxConstraints(
                                    minHeight: AppDimens.minTouchTarget,
                                  ),
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isSel ? _saudiNavy : borderColor,
                                    ),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      tip == 0
                                          ? (isAr ? 'بدون' : 'None')
                                          : '$tip ${isAr ? "ر.س" : "SAR"}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.label(
                                        color:
                                            isSel ? Colors.white : titleColor,
                                      ).copyWith(fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: AppDimens.space20),

                    // Comment text area
                    TextField(
                      key: const ValueKey('rate_trip_comment_input'),
                      controller: _commentController,
                      maxLines: 3,
                      style: AppTypography.body(color: titleColor),
                      decoration: InputDecoration(
                        hintText: isAr
                            ? 'أضف ملاحظات أو تعليق للكابتن...'
                            : 'Add notes or comments for driver...',
                        hintStyle: AppTypography.bodySecondary(),
                        filled: true,
                        fillColor: surfaceBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: borderColor,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: borderColor,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: _saudiNavy,
                            width: AppDimens.borderWidthFocused,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: AppDimens.space24),

                    MashwarButton(
                      key: const ValueKey('rate_trip_submit_btn'),
                      text: _isSubmitting
                          ? (isAr ? 'جاري الإرسال...' : 'Submitting...')
                          : (isAr ? 'إرسال التقييم' : 'Submit Review'),
                      isLoading: _isSubmitting,
                      onPressed: _submitReview,
                    ),

                    const SizedBox(height: AppDimens.space20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
