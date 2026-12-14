import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_button.dart';

class ProhibitedItemsSheet extends StatelessWidget {
  const ProhibitedItemsSheet({super.key});

  static const Color _saudiCanvasLight = Color(0xFFF4F7FB);
  static const Color _saudiCanvasDark = Color(0xFF0A1626);
  static const Color _saudiSurfaceLight = Color(0xFFFFFFFF);
  static const Color _saudiSurfaceDark = Color(0xFF13263E);
  static const Color _saudiNavy = Color(0xFF0A2240);
  static const Color _saudiBorder = Color(0xFFDCE4EE);
  static const Color _saudiBorderDark = Color(0xFF213754);

  static const List<String> prohibitedItemsAr = [
    'المخدرات والمواد المخدرة',
    'الأسلحة والمتفجرات',
    'المواد القابلة للاشتعال',
    'الأدوية الخاضعة للرقابة',
    'النقد والمجوهرات',
    'الأغذية سريعة التلف',
    'الكائنات الحية',
    'أي شيء مخالف لقوانين المملكة العربية السعودية',
  ];

  static const List<String> prohibitedItemsEn = [
    'Narcotics & illegal substances',
    'Weapons & explosives',
    'Flammable liquids & materials',
    'Controlled medications',
    'Cash, gold & jewelry',
    'Perishable foods',
    'Live animals & pets',
    'Anything prohibited by Saudi law',
  ];

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _saudiCanvasDark : _saudiCanvasLight;
    final surfaceBg = isDark ? _saudiSurfaceDark : _saudiSurfaceLight;
    final borderColor = isDark ? _saudiBorderDark : _saudiBorder;
    final textColor = isDark ? Colors.white : _saudiNavy;
    final items = isAr ? prohibitedItemsAr : prohibitedItemsEn;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Material(
          color: surfaceBg,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(24),
          ),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimens.space24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MashwarSheetHeader(
                    title: isAr ? 'قائمة الممنوعات' : 'Prohibited Items List',
                    subtitle: isAr
                        ? 'لا نقبل نقل هذه المواد في الطرود بأي حال:'
                        : 'The following items are strictly prohibited from shipment:',
                    leadingIcon: Icons.gpp_bad_outlined,
                    onClose: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(height: AppDimens.space16),
                  Material(
                    color: canvasBg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: borderColor,
                        width: AppDimens.borderWidth,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color: borderColor,
                      ),
                      itemBuilder: (context, index) {
                        return ListTile(
                          dense: true,
                          leading: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: AppColors.danger.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.block_rounded,
                              color: AppColors.danger,
                              size: 18,
                            ),
                          ),
                          title: Text(
                            items[index],
                            style: AppTypography.body(color: textColor)
                                .copyWith(fontSize: 14),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppDimens.space24),
                  MashwarButton(
                    key: const ValueKey('prohibited_items_agree_btn'),
                    text: isAr ? 'فهمت وموافق' : 'I Understand & Agree',
                    onPressed: () => Navigator.of(context).maybePop(true),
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
