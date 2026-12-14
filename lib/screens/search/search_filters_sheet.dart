import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_chip.dart';
import '../../state/rides_provider.dart';

class SearchFiltersSheet extends StatelessWidget {
  const SearchFiltersSheet({super.key});

  static const Color _saudiCanvasLight = Color(0xFFF4F7FB);
  static const Color _saudiCanvasDark = Color(0xFF0A1626);
  static const Color _saudiSurfaceLight = Color(0xFFFFFFFF);
  static const Color _saudiSurfaceDark = Color(0xFF13263E);
  static const Color _saudiNavy = Color(0xFF0A2240);
  static const Color _saudiBorderLight = Color(0xFFDCE4EE);
  static const Color _saudiBorderDark = Color(0xFF213A58);

  @override
  Widget build(BuildContext context) {
    final rides = context.watch<RidesProvider>();
    final count = rides.filteredRides.length;
    final isAr = context.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorderLight;
    final titleColor = isDark ? Colors.white : _saudiNavy;

    return Material(
      color: surfaceBg,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimens.space24,
            AppDimens.space12,
            AppDimens.space24,
            AppDimens.space24,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: borderColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                MashwarSheetHeader(
                  title: isAr ? 'الفلاتر والترتيب' : 'Filters & Sort',
                  leadingIcon: Icons.tune_rounded,
                  onClose: () => Navigator.of(context).pop(),
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: rides.resetFilters,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isAr ? 'مسح الكل' : 'Reset All',
                        style: AppTypography.label(color: titleColor).copyWith(
                          decoration: TextDecoration.underline,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppDimens.space4),

                // Sort
                Text(
                  isAr ? 'الترتيب' : 'Sort By',
                  style: AppTypography.label(color: titleColor)
                      .copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppDimens.space8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    MashwarChip(
                      label: isAr ? 'الأقرب وقتاً' : 'Earliest',
                      isSelected: rides.sortBy == SortOption.closestTime,
                      onTap: () => rides.setSortOption(SortOption.closestTime),
                    ),
                    MashwarChip(
                      label: isAr ? 'الأرخص' : 'Cheapest',
                      isSelected: rides.sortBy == SortOption.cheapest,
                      onTap: () => rides.setSortOption(SortOption.cheapest),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimens.space20),

                // Time Slots
                Text(
                  isAr ? 'وقت الانطلاق' : 'Departure Time',
                  style: AppTypography.label(color: titleColor)
                      .copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppDimens.space8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: const [
                    ('أي وقت', 'Any time'),
                    ('صباحاً', 'Morning'),
                    ('ظهراً', 'Afternoon'),
                    ('مساءً', 'Evening'),
                  ].map((slot) {
                    return MashwarChip(
                      label: isAr ? slot.$1 : slot.$2,
                      isSelected: rides.timeSlot == slot.$1,
                      onTap: () => rides.setTimeSlot(slot.$1),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppDimens.space20),

                // Seats Stepper
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: canvasBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: borderColor,
                      width: AppDimens.borderWidth,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          isAr ? 'المقاعد المطلوبة' : 'Seats Needed',
                          style: AppTypography.body(color: titleColor).copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: rides.seatsCount > 1
                                ? () =>
                                    rides.setSeatsCount(rides.seatsCount - 1)
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                            color: titleColor,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              '${rides.seatsCount}',
                              style: AppTypography.title(color: titleColor)
                                  .copyWith(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: rides.seatsCount < 6
                                ? () =>
                                    rides.setSeatsCount(rides.seatsCount + 1)
                                : null,
                            icon: const Icon(Icons.add_circle_outline),
                            color: titleColor,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimens.space16),

                // Toggle Switches Card
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: surfaceBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: borderColor,
                      width: AppDimens.borderWidth,
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildSwitchTile(
                        title: isAr ? 'تقبل طرود' : 'Accepts Parcels',
                        value: rides.filterAcceptsParcels,
                        onChanged: (_) => rides.toggleFilterAcceptsParcels(),
                        titleColor: titleColor,
                      ),
                      Divider(height: 1, color: borderColor),
                      _buildSwitchTile(
                        title: isAr ? 'للسيدات فقط' : 'Ladies Only',
                        subtitle: isAr
                            ? 'متاحة للراكبات السيدات فقط'
                            : 'Available for female passengers only',
                        value: rides.filterLadiesOnly,
                        onChanged: (_) => rides.toggleFilterLadiesOnly(),
                        titleColor: titleColor,
                      ),
                      Divider(height: 1, color: borderColor),
                      _buildSwitchTile(
                        title: isAr ? 'حجز تلقائي' : 'Instant Booking',
                        subtitle: isAr
                            ? 'تأكيد مباشر بدون انتظار موافقة السائق'
                            : 'Without waiting for driver approval',
                        value: rides.filterInstantBooking,
                        onChanged: (_) => rides.toggleFilterInstantBooking(),
                        titleColor: titleColor,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimens.space24),

                // Primary CTA Button
                MashwarButton(
                  text: isAr
                      ? 'عرض $count ${count == 1 ? "رحلة" : "رحلات"}'
                      : 'Show $count ${count == 1 ? "Ride" : "Rides"}',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required Color titleColor,
  }) {
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      activeTrackColor: _saudiNavy,
      value: value,
      onChanged: onChanged,
      title: Text(
        title,
        style: AppTypography.body(color: titleColor).copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: AppTypography.bodySmall(),
            )
          : null,
    );
  }
}
