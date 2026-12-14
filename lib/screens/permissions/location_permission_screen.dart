import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_onboarding_shell.dart';
import '../../core/widgets/qatar_live_map_canvas.dart';
import 'notification_permission_screen.dart';

const Color _kSaudiCanvasLight = Color(0xFFF4F7FB);
const Color _kSaudiCanvasDark = Color(0xFF0A1626);
const Color _kSaudiSurfaceLight = Color(0xFFFFFFFF);
const Color _kSaudiSurfaceDark = Color(0xFF13263E);
const Color _kSaudiNavy = Color(0xFF0A2240);
const Color _kSaudiGold = Color(0xFFF5A524);
const Color _kSaudiBorder = Color(0xFFDCE4EE);
const Color _kSaudiBorderDark = Color(0xFF233B59);

class LocationPermissionScreen extends StatelessWidget {
  const LocationPermissionScreen({super.key});

  void _proceedNext(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MashwarPageRoute(builder: (_) => const NotificationPermissionScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _kSaudiCanvasDark : _kSaudiCanvasLight;
    final surfaceBg = isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight;
    final borderColor = isDark ? _kSaudiBorderDark : _kSaudiBorder;
    final primaryText = isDark ? Colors.white : _kSaudiNavy;
    final secondaryText =
        isDark ? Colors.white.withValues(alpha: 0.72) : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: canvasBg,
      body: SafeArea(
        child: MashwarOnboardingShell(
          isAr: isAr,
          showcaseBadge: isAr ? 'التقاط وتوصيل دقيق' : 'Precision Matching',
          showcaseTitle: isAr
              ? 'نقاط التقاء ومواقع عمل دقيقة على مسارك'
              : 'Exact pickup spots & worksites along your route',
          showcaseSubtitle: isAr
              ? 'من جدة والدمام والخبر إلى المنطقة الصناعية — نصل طالب الخدمة بأقرب منفّذ أو مسافر بدقة.'
              : 'From Jeddah, Dammam & Khobar to Industrial Area — accurate peer-to-peer matching.',
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.space24,
                vertical: AppDimens.space16,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - AppDimens.space32)
                      .clamp(0.0, double.infinity),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MashwarOnboardingStepBar(
                          currentStep: 3,
                          totalSteps: 4,
                          isAr: isAr,
                          stepTitle:
                              isAr ? 'تحديد الموقع الذكي' : 'Smart Location',
                        ),
                        const SizedBox(height: AppDimens.space16),
                        MashwarFadeSlideIn(
                          duration: const Duration(milliseconds: 280),
                          child: Column(
                            children: [
                              // Crisp Live Map Preview Card (20px Saudi Executive card)
                              Container(
                                height: 172,
                                decoration: BoxDecoration(
                                  color: surfaceBg,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: borderColor,
                                    width: AppDimens.borderWidth,
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Stack(
                                  children: [
                                    Positioned.fill(
                                      child: QatarLiveMapCanvas(
                                        style: isDark
                                            ? QatarMapStyle.darkExecutive
                                            : QatarMapStyle.light,
                                        activeFromCity: 'الرياض',
                                        activeToCity: 'جدة',
                                        borderRadius: 19,
                                      ),
                                    ),
                                    PositionedDirectional(
                                      top: 10,
                                      start: 10,
                                      end: 10,
                                      child: Align(
                                        alignment:
                                            AlignmentDirectional.centerStart,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: surfaceBg.withValues(
                                              alpha: 0.96,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            border: Border.all(
                                              color: borderColor,
                                              width: AppDimens.borderWidth,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const MashwarLivePulseDot(
                                                color: _kSaudiGold,
                                                size: 8,
                                              ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  child: Text(
                                                    isAr
                                                        ? 'معاينة توضيحية · نقطة الالتقاء المقترحة'
                                                        : 'Example Preview · Calibrated pickup spot',
                                                    style: AppTypography.label(
                                                      color: primaryText,
                                                    ).copyWith(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppDimens.space20),
                              Text(
                                isAr
                                    ? 'اكتشف خدمات ومشاوير قريبة منك'
                                    : 'Find Nearby Services & Rides',
                                textAlign: TextAlign.center,
                                style: AppTypography.largeTitle(
                                  color: primaryText,
                                ).copyWith(
                                  fontSize: 22.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                isAr
                                    ? 'لمطابقة الرحلات المشتركة والطرود وطلبات التوريد القريبة منك بدقة وسلاسة.'
                                    : 'To match nearby shared trips, route parcels & supply errands accurately.',
                                textAlign: TextAlign.center,
                                style: AppTypography.bodySecondary(
                                  color: secondaryText,
                                ),
                              ),
                              const SizedBox(height: AppDimens.space16),
                              _buildBenefitCard(
                                context: context,
                                icon: Icons.my_location_rounded,
                                title: isAr
                                    ? 'اقتراح أقرب نقطة التقاء أو بوابة موقع تلقائياً'
                                    : 'Auto-suggest nearest pickup gate or landmark',
                                subtitle: isAr
                                    ? 'يوفر وقت التنسيق الهاتفي مع المسافر أو المنفّذ'
                                    : 'Saves back-and-forth coordination calls',
                              ),
                              const SizedBox(height: 10),
                              _buildBenefitCard(
                                context: context,
                                icon: Icons.verified_user_outlined,
                                isGoldAccent: true,
                                title: isAr
                                    ? 'مشاركة المسار المباشر لطمأنة العائلة وفريق العمل'
                                    : 'Share live trip & delivery link with family or team',
                                subtitle: isAr
                                    ? 'يُستخدم الموقع أثناء النشاط فقط ويمكن اختيار المدن يدوياً دائماً'
                                    : 'Used only while active — manual city selection is always available',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: AppDimens.space24),
                        SizedBox(
                          height: 50,
                          child: ElevatedButton(
                            key: const ValueKey(
                              'location_permission_enable_btn',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  isDark ? _kSaudiGold : _kSaudiNavy,
                              foregroundColor:
                                  isDark ? _kSaudiNavy : Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () => _proceedNext(context),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                isAr ? 'تفعيل الموقع' : 'Enable Location',
                                style: AppTypography.button(
                                  color: isDark ? _kSaudiNavy : Colors.white,
                                ).copyWith(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            key:
                                const ValueKey('location_permission_skip_btn'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: primaryText,
                              backgroundColor: surfaceBg,
                              side: BorderSide(color: borderColor, width: 1.0),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () => _proceedNext(context),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                isAr ? 'تخطي الآن' : 'Not now',
                                style: AppTypography.button(color: primaryText)
                                    .copyWith(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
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

  Widget _buildBenefitCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    bool isGoldAccent = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg = isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight;
    final borderColor = isDark ? _kSaudiBorderDark : _kSaudiBorder;
    final primaryText = isDark ? Colors.white : _kSaudiNavy;
    final secondaryText =
        isDark ? Colors.white.withValues(alpha: 0.72) : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: borderColor,
          width: AppDimens.borderWidth,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isGoldAccent
                  ? _kSaudiGold.withValues(alpha: isDark ? 0.18 : 0.14)
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : _kSaudiCanvasLight),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isGoldAccent
                    ? _kSaudiGold.withValues(alpha: 0.35)
                    : borderColor,
              ),
            ),
            child: Icon(
              icon,
              size: 19,
              color: isGoldAccent
                  ? _kSaudiGold
                  : (isDark ? Colors.white : _kSaudiNavy),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.body(color: primaryText).copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: AppTypography.bodySmall(color: secondaryText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
