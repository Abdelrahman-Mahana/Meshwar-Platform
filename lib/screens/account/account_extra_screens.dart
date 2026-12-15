import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/services/web_os_notification_service.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../data/models/board_ad_model.dart';
import '../../data/models/booking_model.dart';
import '../../data/models/parcel_model.dart';
import '../../data/models/ride_model.dart';
import '../../data/models/user_model.dart';
import '../../data/models/worksite_models.dart';
import '../../data/repositories/app_repositories.dart';
import '../../state/auth_provider.dart';
import '../../state/board_provider.dart';
import '../../state/parcels_provider.dart';
import '../../state/rides_provider.dart';
import '../../state/settings_provider.dart';
import '../../state/worksite_provider.dart';
import '../auth/id_verification_screen.dart';
import '../auth/welcome_screen.dart';
import '../board/board_extra_screens.dart';
import '../booking/booking_result_screen.dart';
import '../booking/booking_waiting_screen.dart';
import '../chat/chat_screen.dart';
import '../driver/driver_onboarding_screens.dart';
import '../driver/driver_rides_management_screens.dart';
import '../parcel/parcel_dispute_screen.dart';
import '../parcel/parcel_tracking_screen.dart';
import '../settings/settings_screen.dart';
import '../trip/active_trip_screen.dart';
import '../trips/trips_and_parcels_hub_screen.dart';
import '../wallet/wallet_screen.dart';
import '../worksite/provider_profile_screen.dart';
import '../worksite/work_request_details_screen.dart';

const Color _kSaudiCanvasLight = Color(0xFFF4F7FB);
const Color _kSaudiCanvasDark = Color(0xFF0A1626);
const Color _kSaudiSurfaceLight = Color(0xFFFFFFFF);
const Color _kSaudiSurfaceDark = Color(0xFF13263E);
const Color _kSaudiNavy = Color(0xFF0A2240);
const Color _kSaudiGold = Color(0xFFF5A524);
const Color _kSaudiBorder = Color(0xFFDCE4EE);
const Color _kSaudiBorderDark = Color(0xFF233B59);

Widget _buildSaudiBackButton(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return Padding(
    padding: const EdgeInsetsDirectional.only(start: 10),
    child: IconButton(
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      icon: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: isDark ? _kSaudiCanvasDark : _kSaudiCanvasLight,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? _kSaudiBorderDark : _kSaudiBorder,
          ),
        ),
        child: Icon(
          Icons.arrow_back_ios_new_rounded,
          color: isDark ? Colors.white : _kSaudiNavy,
          size: 17,
        ),
      ),
      onPressed: () => Navigator.of(context).pop(),
    ),
  );
}

// الملف الشخصي للمستخدم (Unified International 3-Service User Profile Screen)
class UserProfileScreen extends StatelessWidget {
  const UserProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final user = context.watch<AuthProvider>().user;
    final worksite = context.watch<WorksiteProvider?>();
    final rides = context.watch<RidesProvider?>();
    final parcels = context.watch<ParcelsProvider?>();
    final board = context.watch<BoardProvider?>();
    final isIdVerified = user.isVerified &&
        user.idVerificationStatus == IdVerificationStatus.verified;
    final isIdUnderReview =
        user.idVerificationStatus == IdVerificationStatus.underReview;
    final isIdRejected =
        user.idVerificationStatus == IdVerificationStatus.rejected;
    final prov = worksite?.providerProfile;
    final uid = worksite?.currentUserId ?? user.id;

    final myRequestsCount = uid.isEmpty || worksite == null
        ? 0
        : worksite.allLoadedRequests
            .where((r) => r.requesterId == uid)
            .length;
    final completedOwnedCount = uid.isEmpty || worksite == null
        ? 0
        : worksite.allLoadedRequests
            .where((r) =>
                (r.requesterId == uid || r.assignedProviderId == uid) &&
                r.status == WorkRequestStatus.completed)
            .length;
    final completedSuppliesCount =
        prov?.completedJobsCount ?? completedOwnedCount;
    final publishedTripsCount = rides?.myPublishedRides.length ?? 0;
    final activeParcelsCount = parcels?.parcels.length ?? 0;
    final routeAdsCount = board?.myAds.length ?? 0;
    final realRating =
        (prov != null && prov.rating > 0) ? prov.rating : user.rating;
    final savedSites = worksite?.savedWorksites ?? const <SavedWorksite>[];

    final metaParts = <String>[
      if (user.phone.trim().isNotEmpty) user.phone.trim(),
      if (user.city != null && user.city!.trim().isNotEmpty)
        user.city!.trim()
      else if (user.governorate != null && user.governorate!.trim().isNotEmpty)
        user.governorate!.trim(),
      if (user.occupation != null && user.occupation!.trim().isNotEmpty)
        user.occupation!.trim(),
    ];
    final metaLine = metaParts.join(' · ');

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _kSaudiCanvasDark : _kSaudiCanvasLight;
    final surfaceBg = isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight;

    return Scaffold(
      backgroundColor: canvasBg,
      appBar: AppBar(
        backgroundColor: surfaceBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _kSaudiBorder),
        ),
        leading: _buildSaudiBackButton(context),
        title: Text(
          isAr ? 'الملف الشخصي' : 'My Profile',
          style: AppTypography.title(
            color: isDark ? Colors.white : _kSaudiNavy,
          ).copyWith(fontSize: 18.5, fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.navy,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                );
              },
              icon: const Icon(Icons.edit_outlined,
                  size: 17, color: AppColors.navy),
              label: Text(
                isAr ? 'تعديل' : 'Edit',
                style: AppTypography.label(color: AppColors.navy)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 840;

            final heroCard = MashwarFadeSlideIn(
              child: MashwarSectionCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.space20,
                  vertical: 22,
                ),
                borderRadius: 20,
                borderColor: _kSaudiBorder,
                child: Column(
                  children: [
                    MashwarUserAvatar(
                      key: const ValueKey('user_profile_avatar_btn'),
                      avatarUrl: user.avatarUrl,
                      fullName: user.fullName.isNotEmpty
                          ? user.fullName
                          : (isAr ? 'عضو رفيقك' : 'RAFEEQAK Member'),
                      size: 80,
                      borderWidth: 1.8,
                      borderColor: AppColors.slateBorder,
                      showCameraBadge: true,
                      onTap: () => pickAndSaveCurrentUserAvatar(context),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      key: const ValueKey('user_profile_change_photo_btn'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.navy,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => pickAndSaveCurrentUserAvatar(context),
                      icon: const Icon(
                        Icons.camera_alt_outlined,
                        size: 14,
                        color: AppColors.textSecondary,
                      ),
                      label: Text(
                        (user.avatarUrl != null &&
                                user.avatarUrl!.trim().isNotEmpty)
                            ? (isAr ? 'تغيير الصورة الشخصية' : 'Change Photo')
                            : (isAr
                                ? 'إضافة صورة شخصية'
                                : 'Add Profile Photo'),
                        style: AppTypography.label(color: AppColors.navy)
                            .copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            user.fullName.isNotEmpty
                                ? user.fullName
                                : (isAr ? 'عضو رفيقك' : 'RAFEEQAK Member'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.title().copyWith(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (isIdVerified ||
                            (prov?.canAcceptWorksiteJobs ?? false)) ...[
                          const SizedBox(width: 6),
                          const Icon(Icons.verified_rounded,
                              color: AppColors.teal, size: 19),
                        ],
                      ],
                    ),
                    if (metaLine.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        metaLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySecondary()
                            .copyWith(fontSize: 12.5),
                      ),
                    ],
                    if (user.email != null && user.email!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        user.email!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(
                          color: AppColors.textSecondary,
                        ).copyWith(fontSize: 11.5, fontWeight: FontWeight.w500),
                      ),
                    ],
                    const SizedBox(height: 10),
                    MashwarBadge(
                      type: isIdVerified
                          ? BadgeType.verified
                          : isIdUnderReview
                              ? BadgeType.underReview
                              : isIdRejected
                                  ? BadgeType.rejected
                                  : BadgeType.pending,
                      customLabel: isIdVerified
                          ? (isAr ? 'هوية موثّقة' : 'Identity Verified')
                          : isIdUnderReview
                              ? (isAr ? 'قيد المراجعة' : 'Under Review')
                              : isIdRejected
                                  ? (isAr ? 'مرفوض' : 'Rejected')
                                  : (isAr ? 'غير موثق' : 'Unverified'),
                    ),
                    if (isIdRejected) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.dangerBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.danger.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (user.idRejectionReason?.trim().isNotEmpty ??
                                      false)
                                  ? (isAr
                                      ? 'سبب الرفض: ${user.idRejectionReason!.trim()}'
                                      : 'Rejection reason: ${user.idRejectionReason!.trim()}')
                                  : (isAr
                                      ? 'تم رفض مستندات الهوية. يرجى إعادة التقديم بصور واضحة.'
                                      : 'Identity documents were rejected. Please resubmit clear photos.'),
                              style: AppTypography.bodySmall(
                                color: AppColors.danger,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 36,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.danger,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                icon: const Icon(Icons.refresh_rounded, size: 16),
                                label: Text(
                                  isAr ? 'إعادة التقديم' : 'Resubmit',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const IdVerificationScreen(
                                        isOnboarding: false,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    const Divider(height: 1, color: AppColors.slateBorder),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatItem(
                            '$publishedTripsCount',
                            isAr ? 'رحلات' : 'Trips',
                          ),
                        ),
                        _buildStatDivider(),
                        Expanded(
                          child: _buildStatItem(
                            '$activeParcelsCount',
                            isAr ? 'طرود' : 'Packages',
                          ),
                        ),
                        _buildStatDivider(),
                        Expanded(
                          child: _buildStatItem(
                            '$completedSuppliesCount',
                            isAr ? 'مهام مكتملة' : 'Completed Jobs',
                          ),
                        ),
                        _buildStatDivider(),
                        Expanded(
                          child: _buildStatItem(
                            realRating > 0
                                ? '${realRating.toStringAsFixed(1)} ★'
                                : '—',
                            isAr ? 'التقييم' : 'Rating',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );

            final preferencesAndAccount = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                      start: 4, end: 4, bottom: 8),
                  child: Text(
                    isAr
                        ? 'حالة التوثيق والمواقع المحفوظة'
                        : 'National ID Verification & Worksites',
                    style: AppTypography.label(color: const Color(0xFF64748B))
                        .copyWith(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
                MashwarSectionCard(
                  padding: const EdgeInsets.all(AppDimens.space16),
                  borderRadius: 20,
                  borderColor: _kSaudiBorder,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const ProviderProfileScreen(),
                            ),
                          );
                        },
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.tealSurface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color:
                                      AppColors.teal.withValues(alpha: 0.25),
                                ),
                              ),
                              child: const Icon(
                                Icons.verified_user_outlined,
                                size: 18,
                                color: AppColors.teal,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isAr
                                        ? 'توثيق الهوية الوطنية / الإقامة والمزود'
                                        : 'National ID & Provider Verification',
                                    style: AppTypography.body(
                                      color: AppColors.navy,
                                    ).copyWith(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Text(
                                    prov != null
                                        ? prov.approvalStatus
                                            .label(isArabic: isAr)
                                        : (isIdVerified
                                            ? (isAr
                                                ? 'هوية موثّقة ومعتمدة'
                                                : 'Verified Identity')
                                            : (isAr
                                                ? 'عضو نشط · اضغط لإكمال التوثيق'
                                                : 'Active Member · Tap to verify National ID')),
                                    style: AppTypography.label(
                                      color: AppColors.textSecondary,
                                    ).copyWith(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: Color(0xFF94A3B8),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 22, color: AppColors.slateBorder),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              isAr ? 'المواقع المحفوظة' : 'Saved Worksites',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body(color: AppColors.navy)
                                  .copyWith(
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.navy,
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const ProviderProfileScreen(
                                    focusSavedWorksites: true,
                                  ),
                                ),
                              );
                            },
                            child: Text(
                              isAr ? 'إدارة' : 'Manage',
                              style: AppTypography.label(color: AppColors.navy)
                                  .copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (savedSites.isEmpty)
                        Text(
                          isAr
                              ? 'لا توجد مواقع محفوظة بعد.'
                              : 'No saved worksites added yet.',
                          style: AppTypography.bodySmall(),
                        )
                      else
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: savedSites.take(4).map((site) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4.5),
                              decoration: BoxDecoration(
                                color: AppColors.slateBg,
                                borderRadius: BorderRadius.circular(8),
                                border:
                                    Border.all(color: AppColors.slateBorder),
                              ),
                              child: Text(
                                '${site.label} · ${AppStrings.translateCity(site.municipality, isArabic: isAr)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.label(color: AppColors.navy)
                                    .copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11.5,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimens.space20),
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                      start: 4, end: 4, bottom: 8),
                  child: Text(
                    isAr ? 'إدارة الحساب والخدمات' : 'Account & Services',
                    style: AppTypography.label(color: const Color(0xFF64748B))
                        .copyWith(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
                Material(
                  color: surfaceBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: const BorderSide(color: _kSaudiBorder, width: 1.0),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      _buildActionTile(
                        icon: Icons.verified_user_outlined,
                        title: isAr
                            ? 'توثيق الهوية والمستندات'
                            : 'Identity & KYC Verification',
                        trailingText: isIdVerified
                            ? (isAr ? 'موثّق' : 'Verified')
                            : isIdUnderReview
                                ? (isAr ? 'قيد المراجعة' : 'Under Review')
                                : isIdRejected
                                    ? (isAr ? 'إعادة التقديم' : 'Resubmit')
                                    : (isAr ? 'غير موثق' : 'Unverified'),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const IdVerificationScreen(
                                isOnboarding: false,
                              ),
                            ),
                          );
                        },
                      ),
                      _buildIndentedDivider(),
                      _buildActionTile(
                        icon: Icons.assignment_outlined,
                        title: isAr ? 'طلباتي للتوريد والمهام' : 'My Requests',
                        trailingText:
                            myRequestsCount > 0 ? '$myRequestsCount' : null,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const ProviderProfileScreen()),
                          );
                        },
                      ),
                      _buildIndentedDivider(),
                      _buildActionTile(
                        icon: Icons.directions_car_outlined,
                        title: isAr
                            ? 'رحلاتي المنشورة'
                            : 'My Published Trips',
                        trailingText: publishedTripsCount > 0
                            ? '$publishedTripsCount'
                            : null,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const DriverRidesScreen()),
                          );
                        },
                      ),
                      _buildIndentedDivider(),
                      _buildActionTile(
                        icon: Icons.route_outlined,
                        title: isAr
                            ? 'طلبات المسار والتوصيل'
                            : 'Route & Delivery Requests',
                        trailingText:
                            routeAdsCount > 0 ? '$routeAdsCount' : null,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const MyBoardAdsScreen()),
                          );
                        },
                      ),
                      _buildIndentedDivider(),
                      _buildActionTile(
                        icon: Icons.tune_rounded,
                        title: isAr ? 'الإعدادات' : 'Settings',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const SettingsScreen()),
                          );
                        },
                      ),
                      _buildIndentedDivider(),
                      _buildActionTile(
                        icon: Icons.support_agent_rounded,
                        title: isAr ? 'المساعدة والدعم' : 'Help & Support',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const HelpSupportScreen()),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            );

            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isWide ? 1160 : 680),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimens.space20,
                    vertical: AppDimens.space16,
                  ),
                  child: isWide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 5, child: heroCard),
                            const SizedBox(width: AppDimens.space24),
                            Expanded(flex: 6, child: preferencesAndAccount),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            heroCard,
                            const SizedBox(height: AppDimens.space20),
                            preferencesAndAccount,
                            const SizedBox(height: AppDimens.space24),
                          ],
                        ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildStatDivider() {
    return Container(width: 1, height: 26, color: AppColors.slateBorder);
  }

  Widget _buildIndentedDivider() {
    return const Divider(
      height: 1,
      thickness: 1,
      indent: 64,
      endIndent: 16,
      color: AppColors.slateBorder,
    );
  }

  Widget _buildStatItem(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.title(color: AppColors.navy).copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.label(color: AppColors.textSecondary).copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    String? trailingText,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.slateBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: AppColors.slateBorder.withValues(alpha: 0.75),
          ),
        ),
        child: Icon(icon, size: 18, color: AppColors.navy),
      ),
      title: Text(
        title,
        style: AppTypography.body(color: AppColors.navy)
            .copyWith(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingText != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.slateBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.slateBorder),
              ),
              child: Text(
                trailingText,
                style: AppTypography.label(color: AppColors.navy).copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          const Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: Color(0xFF94A3B8),
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}

// Page 58: تعديل الملف الشخصي (Edit Profile)
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _govController;
  late TextEditingController _cityController;
  late TextEditingController _occupationController;
  String? _avatarUrl;
  bool _avatarChanged = false;
  late bool _isPhoneEditable;
  String? _nameError;
  String? _phoneError;
  bool _isSaving = false;

  static String _normalizeSaudiDigits(String raw) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const easternDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var result = raw.trim();
    for (int i = 0; i < 10; i++) {
      result = result.replaceAll(arabicDigits[i], '$i');
      result = result.replaceAll(easternDigits[i], '$i');
    }
    result = result.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (result.startsWith('+966')) {
      result = result.substring(4);
    } else if (result.startsWith('00966')) {
      result = result.substring(5);
    } else if (result.length == 12 && result.startsWith('966')) {
      result = result.substring(3);
    } else if (result.length == 10 && result.startsWith('05')) {
      result = result.substring(1);
    }
    return result.replaceAll(RegExp(r'[^0-9]'), '');
  }

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _nameController = TextEditingController(text: user.fullName);
    _phoneController = TextEditingController(text: user.phone);
    _isPhoneEditable = user.phone.trim().isEmpty;
    _govController = TextEditingController(text: user.governorate ?? '');
    _cityController = TextEditingController(text: user.city ?? '');
    _occupationController = TextEditingController(text: user.occupation ?? '');
    _avatarUrl = user.avatarUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _govController.dispose();
    _cityController.dispose();
    _occupationController.dispose();
    super.dispose();
  }

  void _handleSave(bool isAr) async {
    final name = _nameController.text.trim();
    if (!name.contains(' ') || name.split(' ').length < 2) {
      setState(() {
        _nameError = isAr
            ? 'اكتب اسمك بالكامل (اسمين على الأقل)'
            : 'Please enter your full name (at least 2 words)';
      });
      return;
    }

    final rawPhone = _phoneController.text.trim();
    final normalizedPhone =
        rawPhone.isNotEmpty ? _normalizeSaudiDigits(rawPhone) : '';
    if (_isPhoneEditable &&
        rawPhone.isNotEmpty &&
        AuthProvider.validateQatarPhone(normalizedPhone) != null) {
      setState(() {
        _phoneError = isAr
            ? 'الرقم يجب أن يتكون من 9 أرقام ويبدأ بـ 5 (+966)'
            : 'Mobile number must be 9 digits starting with 5 (+966)';
      });
      return;
    }

    setState(() {
      _nameError = null;
      _phoneError = null;
      _isSaving = true;
    });

    await Future.delayed(const Duration(milliseconds: 400));

    if (mounted) {
      final auth = context.read<AuthProvider>();
      final govText = _govController.text.trim();
      final cityText = _cityController.text.trim();
      final occText = _occupationController.text.trim();

      if (_isPhoneEditable && normalizedPhone.isNotEmpty) {
        auth.setPhoneNumber(normalizedPhone);
        auth.saveProfile(
          fullName: name,
          gender: auth.user.gender,
          governorate: govText.isNotEmpty ? govText : auth.user.governorate,
          city: cityText.isNotEmpty ? cityText : auth.user.city,
          birthDate: auth.user.birthDate,
          email: auth.user.email,
          emergencyContactName: auth.user.emergencyContactName,
          emergencyContactPhone: auth.user.emergencyContactPhone,
          occupation: occText.isNotEmpty ? occText : auth.user.occupation,
          smokingPreference: auth.user.smokingPreference,
          tripVibe: auth.user.tripVibe,
          ladiesOnlyPreference: auth.user.ladiesOnlyPreference,
          avatarUrl: _avatarChanged ? _avatarUrl : auth.user.avatarUrl,
        );
        if (_avatarChanged &&
            (_avatarUrl == null || _avatarUrl!.trim().isEmpty)) {
          await auth.updateAvatar(null);
        }
      } else {
        auth.updateProfile(
          fullName: name,
          governorate: govText.isNotEmpty ? govText : null,
          city: cityText.isNotEmpty ? cityText : null,
          occupation: occText.isNotEmpty ? occText : null,
          avatarUrl: _avatarChanged ? _avatarUrl : null,
          clearAvatar: _avatarChanged &&
              (_avatarUrl == null || _avatarUrl!.trim().isEmpty),
        );
      }

      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'تم حفظ التعديلات بنجاح' : 'Profile updated successfully',
          ),
          backgroundColor: AppColors.emerald,
        ),
      );
      Navigator.of(context).pop();
    }
  }

  InputDecoration _fieldDecoration({
    String? errorText,
    String? hintText,
    bool readOnly = false,
  }) {
    return InputDecoration(
      filled: true,
      fillColor: readOnly ? _kSaudiCanvasLight : Colors.white,
      hintText: hintText,
      errorText: errorText,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _kSaudiBorder, width: 1.0),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _kSaudiBorder, width: 1.0),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _kSaudiNavy, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final user = context.watch<AuthProvider>().user;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? _kSaudiCanvasDark : _kSaudiCanvasLight,
      appBar: AppBar(
        backgroundColor: isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _kSaudiBorder),
        ),
        leading: _buildSaudiBackButton(context),
        title: Text(
          isAr ? 'تعديل الملف الشخصي' : 'Edit Profile',
          style: AppTypography.title(
            color: isDark ? Colors.white : _kSaudiNavy,
          ).copyWith(fontSize: 18.5, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimens.space20),
              child: MashwarSectionCard(
                padding: const EdgeInsets.all(AppDimens.space20),
                backgroundColor:
                    isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight,
                borderRadius: 20,
                borderColor: isDark ? _kSaudiBorderDark : _kSaudiBorder,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Column(
                        children: [
                          MashwarUserAvatar(
                            key: const ValueKey('edit_profile_avatar_btn'),
                            avatarUrl:
                                _avatarChanged ? _avatarUrl : user.avatarUrl,
                            fullName: _nameController.text.trim().isNotEmpty
                                ? _nameController.text.trim()
                                : user.fullName,
                            size: 82,
                            borderWidth: 1.8,
                            borderColor: AppColors.slateBorder,
                            showCameraBadge: true,
                            onTap: () {
                              showMashwarAvatarPickerSheet(
                                context,
                                currentAvatarUrl: _avatarChanged
                                    ? _avatarUrl
                                    : user.avatarUrl,
                                fullName: _nameController.text.trim().isNotEmpty
                                    ? _nameController.text.trim()
                                    : user.fullName,
                                onAvatarSelected: (picked) {
                                  setState(() {
                                    _avatarUrl = picked;
                                    _avatarChanged = true;
                                  });
                                  context
                                      .read<AuthProvider>()
                                      .updateAvatar(picked);
                                },
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            key: const ValueKey(
                                'edit_profile_change_photo_btn'),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.navy,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () {
                              showMashwarAvatarPickerSheet(
                                context,
                                currentAvatarUrl: _avatarChanged
                                    ? _avatarUrl
                                    : user.avatarUrl,
                                fullName: _nameController.text.trim().isNotEmpty
                                    ? _nameController.text.trim()
                                    : user.fullName,
                                onAvatarSelected: (picked) {
                                  setState(() {
                                    _avatarUrl = picked;
                                    _avatarChanged = true;
                                  });
                                  context
                                      .read<AuthProvider>()
                                      .updateAvatar(picked);
                                },
                              );
                            },
                            icon: const Icon(
                              Icons.photo_camera_outlined,
                              size: 15,
                              color: AppColors.textSecondary,
                            ),
                            label: Text(
                              isAr
                                  ? 'رفع أو تغيير الصورة الشخصية'
                                  : 'Upload or Change Profile Photo',
                              style: AppTypography.label(color: AppColors.navy)
                                  .copyWith(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppDimens.space20),
                    Text(
                      isAr ? 'الاسم الكامل' : 'Full Name',
                      style: AppTypography.label(color: AppColors.navy)
                          .copyWith(fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _nameController,
                      decoration: _fieldDecoration(errorText: _nameError),
                    ),
                    const SizedBox(height: AppDimens.space16),
                    Text(
                      isAr ? 'رقم الجوال (+966)' : 'Mobile Number (+966)',
                      style: AppTypography.label(color: AppColors.navy)
                          .copyWith(fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                    const SizedBox(height: 6),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextField(
                        key: const ValueKey('edit_profile_phone_input'),
                        controller: _phoneController,
                        readOnly: !_isPhoneEditable,
                        keyboardType: TextInputType.phone,
                        onChanged: (_) {
                          if (_phoneError != null) {
                            setState(() => _phoneError = null);
                          }
                        },
                        decoration: _fieldDecoration(
                          readOnly: !_isPhoneEditable,
                          hintText: '551234567',
                          errorText: _phoneError,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isPhoneEditable
                          ? (isAr
                              ? 'أدخل رقم جوالك السعودي (9 أرقام تبدأ بـ 5) لتنسيق الرحلات والطرود وأكواد OTP.'
                              : 'Add your 9-digit Saudi mobile number (5XXXXXXXX) for trip coordination & OTP handovers.')
                          : (isAr
                              ? 'يتطلب تغيير رقم الجوال رمز تأكيد جديد.'
                              : 'Changing mobile number requires SMS OTP verification.'),
                      style: AppTypography.label(color: AppColors.textSecondary)
                          .copyWith(fontSize: 11.5, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: AppDimens.space16),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr
                                    ? 'المنطقة / البلدية'
                                    : 'Region / Municipality',
                                style:
                                    AppTypography.label(color: AppColors.navy)
                                        .copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _govController,
                                decoration: _fieldDecoration(
                                  hintText: isAr
                                      ? 'مثال: منطقة الرياض'
                                      : 'e.g. Riyadh Region',
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr ? 'المدينة' : 'City',
                                style:
                                    AppTypography.label(color: AppColors.navy)
                                        .copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _cityController,
                                decoration: _fieldDecoration(
                                  hintText: isAr ? 'مثال: الرياض' : 'e.g. Riyadh',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppDimens.space16),
                    Text(
                      isAr ? 'المهنة / التخصص' : 'Occupation',
                      style: AppTypography.label(color: AppColors.navy)
                          .copyWith(fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _occupationController,
                      decoration: _fieldDecoration(
                        hintText: isAr
                            ? 'اختياري (مثال: مهندس، موظف، طالب)'
                            : 'Optional (e.g. Engineer, Consultant)',
                      ),
                    ),
                    const SizedBox(height: AppDimens.space24),
                    MashwarButton(
                      text: _isSaving
                          ? (isAr ? 'جاري الحفظ...' : 'Saving...')
                          : (isAr ? 'حفظ' : 'Save Changes'),
                      isLoading: _isSaving,
                      onPressed: () => _handleSave(isAr),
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
}

// Page 60: المساعدة والدعم (Unified International 3-Service Help & Support)
class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;

    final faqs = isAr
        ? [
            {
              'q': 'كيف أشارك مقاعد رحلتي أو أنشر طلب سفر على الطريق؟',
              'a': 'يمكنك نشر رحلتك وتحديد المقاعد الشاغرة وإمكانية قبول الطرود في 3 خطوات سريعة، أو نشر طلب سفر ليصلك عرض مباشر من مسافر في نفس المسار.',
            },
            {
              'q': 'كيف أرسل طرداً أو غرضاً مع مسافر موثّق؟',
              'a': 'اختر «إرسال طرد»، حدد نقطة الانطلاق والوصول وحجم الغرض، واختر مسافراً متجهاً لنفس الوجهة أو انشر طلب طرد مفتوح، مع تأمين الاستلام والتسليم بكود OTP من 4 أرقام.',
            },
            {
              'q': 'كيف أنشئ طلب شراء وتوريد للمواقع أو المهام الخاصة؟',
              'a': 'اضغط «إنشاء طلب توريد»، حدد الفئة والمواد والكمية والموقع، ثم عيّن سقف المشتريات وأجرة التوصيل لاستقبال عروض المزودين المعتمدين.',
            },
            {
              'q': 'كيف أضمن مطابقة المشتريات والتسليم بأمان؟',
              'a': 'يرفق المزود صورة الفاتورة الفعلية ضمن السقف المعتمد، ولا يُغلق طلب التوريد إلا بإدخال رمز التسليم السري المكون من 6 خانات عند الاستلام.',
            },
            {
              'q': 'كيف يتم اعتماد المزودين وطرق التسوية؟',
              'a': 'يخضع المزودون لمراجعة الوثائق الرسمية قبل تقديم العروض، وتتم التسوية بشفافية نقداً عند التسليم أو بتحويل بنكي موثّق بإيصال.',
            },
          ]
        : [
            {
              'q': 'How do I share empty seats or request a trip along a route?',
              'a': 'Publish your upcoming trip with empty seats and optional parcel space in 3 quick steps, or post a passenger route request so verified travelers heading your way can connect.',
            },
            {
              'q': 'How do I send a parcel or item with a traveler on the way?',
              'a': 'Open Send Parcel, choose origin, destination, and package size, then match with a parcel-friendly traveler or post an open route parcel request protected by 4-digit pickup & delivery OTPs.',
            },
            {
              'q': 'How do I create a smart supply or worksite request?',
              'a': 'Tap "Create a Request", select the supply category and items, pick a saved location or enter delivery details, and set your item cap and delivery fee.',
            },
            {
              'q': 'How are store purchases, invoices, and handovers verified?',
              'a': 'Approved providers attach actual store receipt photos within your maximum item cap, and completion is gated by your private 6-character handover code.',
            },
            {
              'q': 'Which settlement methods are supported?',
              'a': 'Direct settlement via Cash on Delivery (COD) or Manual Bank Transfer with receipt proof tracking is supported transparently.',
            },
          ];

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? _kSaudiCanvasDark : _kSaudiCanvasLight,
      appBar: AppBar(
        backgroundColor: isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _kSaudiBorder),
        ),
        leading: _buildSaudiBackButton(context),
        title: Text(
          isAr ? 'المساعدة والدعم' : 'Help & Support',
          style: AppTypography.title(
            color: isDark ? Colors.white : _kSaudiNavy,
          ).copyWith(fontSize: 18.5, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.space16),
              child: MashwarFadeSlideIn(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MashwarSectionCard(
                      backgroundColor:
                          isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight,
                      borderColor: isDark ? _kSaudiBorderDark : _kSaudiBorder,
                      padding: const EdgeInsets.all(18),
                      borderRadius: 20,
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.tealSurface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.teal.withValues(alpha: 0.25),
                              ),
                            ),
                            child: const Icon(
                              Icons.support_agent_rounded,
                              color: AppColors.teal,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAr
                                      ? 'مكتب عمليات ودعم رفيقك (الرحلات · الطرود · التوريد)'
                                      : 'Saudi Arabia Worksite Operations Desk',
                                  style: AppTypography.body(
                                          color: AppColors.navy)
                                      .copyWith(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'ops@mashwar.sa · 9200 04400',
                                  style: AppTypography.bodySmall(
                                          color: AppColors.textSecondary)
                                      .copyWith(fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                          start: 4, bottom: 8),
                      child: Text(
                        isAr ? 'أسئلة شائعة' : 'Frequently Asked Questions',
                        style:
                            AppTypography.label(color: const Color(0xFF64748B))
                                .copyWith(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        children: faqs.map((f) {
                          return MashwarSectionCard(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: EdgeInsets.zero,
                            backgroundColor: isDark
                                ? _kSaudiSurfaceDark
                                : _kSaudiSurfaceLight,
                            borderRadius: 20,
                            borderColor:
                                isDark ? _kSaudiBorderDark : _kSaudiBorder,
                            child: Theme(
                              data: Theme.of(context)
                                  .copyWith(dividerColor: Colors.transparent),
                              child: ExpansionTile(
                                iconColor: isDark ? _kSaudiGold : _kSaudiNavy,
                                collapsedIconColor: const Color(0xFF94A3B8),
                                title: Text(
                                  f['q']!,
                                  style: AppTypography.body(
                                    color:
                                        isDark ? Colors.white : _kSaudiNavy,
                                  ).copyWith(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 0, 16, 14),
                                    child: Text(
                                      f['a']!,
                                      style: AppTypography.bodySecondary(
                                        color: isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.78)
                                            : AppColors.textSecondary,
                                      ).copyWith(fontSize: 12.5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 50,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _kSaudiNavy,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const Icon(Icons.chat_bubble_outline_rounded,
                            color: _kSaudiGold, size: 18),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.maybeOf(context);
                          final uri = Uri.parse('https://wa.me/966920009911');
                          bool launched = false;
                          try {
                            launched = await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          } catch (_) {
                            launched = false;
                          }
                          if (!launched) {
                            messenger?.showSnackBar(
                              SnackBar(
                                content: Text(
                                  isAr
                                      ? 'تعذّر فتح واتساب تلقائياً. تواصل معنا على +966 9200 09911'
                                      : 'Unable to launch WhatsApp automatically. Contact +966 9200 09911.',
                                ),
                                backgroundColor: _kSaudiNavy,
                              ),
                            );
                          }
                        },
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isAr
                                ? 'محادثة مباشرة عبر واتساب'
                                : 'Chat via WhatsApp Support',
                            style: AppTypography.button(color: Colors.white)
                                .copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark ? Colors.white : _kSaudiNavy,
                        backgroundColor:
                            isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight,
                        side: BorderSide(
                            color: isDark ? _kSaudiBorderDark : _kSaudiBorder,
                            width: 1.0),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 13),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      icon: Icon(
                        Icons.phone_in_talk_rounded,
                        size: 17,
                        color: isDark ? _kSaudiGold : _kSaudiNavy,
                      ),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.maybeOf(context);
                        final uri = Uri(scheme: 'tel', path: '+966920009911');
                        bool launched = false;
                        try {
                          launched = await launchUrl(uri);
                        } catch (_) {
                          launched = false;
                        }
                        if (!launched) {
                          messenger?.showSnackBar(
                            SnackBar(
                              content: Text(
                                isAr
                                    ? 'لا يدعم هذا الجهاز الاتصال المباشر. تواصل مع الدعم على +966 9200 09911.'
                                    : 'This device lacks a phone handler. Contact Support at +966 9200 09911.',
                              ),
                              backgroundColor: _kSaudiNavy,
                            ),
                          );
                        }
                      },
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          isAr
                              ? 'الاتصال بالدعم المباشر (+966 9200 09911)'
                              : 'Call Saudi Arabia Support (+966 9200 09911)',
                          style: AppTypography.label(
                            color: isDark ? Colors.white : _kSaudiNavy,
                          ).copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark ? Colors.white : _kSaudiNavy,
                        backgroundColor:
                            isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight,
                        side: BorderSide(
                            color: isDark ? _kSaudiBorderDark : _kSaudiBorder,
                            width: 1.0),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 13),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      icon: Icon(
                        Icons.mail_outline_rounded,
                        size: 17,
                        color: isDark ? _kSaudiGold : _kSaudiNavy,
                      ),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.maybeOf(context);
                        final uri = Uri(
                          scheme: 'mailto',
                          path: 'ops@mashwar.sa',
                          query: 'subject=RAFEEQAK%20Support',
                        );
                        bool launched = false;
                        try {
                          launched = await launchUrl(uri);
                        } catch (_) {
                          launched = false;
                        }
                        if (!launched) {
                          messenger?.showSnackBar(
                            SnackBar(
                              content: Text(
                                isAr
                                    ? 'راسل فريق العمليات مباشرة على ops@mashwar.sa'
                                    : 'Email our operations desk directly at ops@mashwar.sa',
                              ),
                              backgroundColor: _kSaudiNavy,
                            ),
                          );
                        }
                      },
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          isAr
                              ? 'مراسلة العمليات (ops@mashwar.sa)'
                              : 'Email Operations (ops@mashwar.sa)',
                          style: AppTypography.label(
                            color: isDark ? Colors.white : _kSaudiNavy,
                          ).copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppDimens.space12),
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

// Page 61: حذف الحساب ومانع الحذف الفعلي (Delete Account Screen)
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  static const Set<WorkRequestStatus> _activeBlockingStatuses = {
    WorkRequestStatus.accepted,
    WorkRequestStatus.inProgress,
    WorkRequestStatus.pickedUp,
    WorkRequestStatus.inTransit,
    WorkRequestStatus.deliveredPendingConfirmation,
    WorkRequestStatus.disputed,
  };

  final TextEditingController _confirmController = TextEditingController();
  bool _serverRejectedActiveRequests = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ws = context.read<WorksiteProvider?>();
      if (ws != null && ws.allLoadedRequests.isEmpty && !ws.isLoading) {
        ws.loadRequests();
      }
    });
  }

  @override
  void dispose() {
    _confirmController.dispose();
    super.dispose();
  }

  List<WorkRequest> _findActiveBlockingRequests(
    WorksiteProvider? worksite,
    String uid,
  ) {
    if (worksite == null || uid.trim().isEmpty) return const [];
    return worksite.allLoadedRequests.where((req) {
      final isParticipant =
          req.requesterId == uid || req.assignedProviderId == uid;
      return isParticipant && _activeBlockingStatuses.contains(req.status);
    }).toList();
  }

  Future<void> _handleConfirmDelete(
    BuildContext context,
    AuthProvider auth,
    List<WorkRequest> activeRequests,
    bool isAr,
  ) async {
    final text = _confirmController.text.trim();
    if (text != 'حذف' && text.toLowerCase() != 'delete') {
      setState(() {
        _errorMessage = isAr
            ? 'يرجى كتابة كلمة «حذف» أو "delete" للتأكيد أولاً.'
            : 'Please type "delete" to confirm account deletion first.';
      });
      return;
    }

    setState(() => _errorMessage = null);

    final ok = await auth.deleteAccount(
      reason: 'Self-service account deletion from DeleteAccountScreen',
      activeBlockingRequestIds: activeRequests.map((r) => r.id),
    );
    if (!context.mounted) return;

    if (ok) {
      context.read<WorksiteProvider?>()?.syncAuthSession(uid: null);
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (_) => false,
      );
      return;
    }

    final ex = auth.lastAuthException;
    setState(() {
      if (ex?.code == 'failed-precondition') {
        _serverRejectedActiveRequests = true;
      }
      _errorMessage = auth.localizedError(isArabic: isAr) ??
          (isAr
              ? 'تعذّر حذف الحساب حالياً. يرجى المحاولة لاحقاً.'
              : 'Unable to delete account right now. Please try again.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final auth = context.watch<AuthProvider>();
    final worksite = context.watch<WorksiteProvider?>();
    final uid = auth.user.id.trim().isNotEmpty
        ? auth.user.id.trim()
        : (worksite?.currentUserId ?? '');
    final activeBlockingRequests = _findActiveBlockingRequests(worksite, uid);
    final isBlocked =
        activeBlockingRequests.isNotEmpty || _serverRejectedActiveRequests;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? _kSaudiCanvasDark : _kSaudiCanvasLight,
      appBar: AppBar(
        backgroundColor: isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _kSaudiBorder),
        ),
        leading: _buildSaudiBackButton(context),
        title: Text(
          isAr ? 'حذف الحساب' : 'Delete Account',
          style: AppTypography.title(
            color: isDark ? Colors.white : _kSaudiNavy,
          ).copyWith(fontSize: 18.5, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimens.space24),
              child: isBlocked
                  ? _buildActiveRequestsBlockerView(
                      context,
                      activeBlockingRequests,
                      isAr,
                    )
                  : _buildConfirmationView(
                      context,
                      auth,
                      activeBlockingRequests,
                      isAr,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveRequestsBlockerView(
    BuildContext context,
    List<WorkRequest> activeRequests,
    bool isAr,
  ) {
    return Column(
      key: const ValueKey('delete_account_blocker_card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFDE68A), width: 0.8),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: Color(0xFFB45309), size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _errorMessage ??
                      (isAr
                          ? 'لا يمكن حذف الحساب حالياً لوجود طلبات نشطة مرتبطة بحسابك. يرجى إتمامها أو تسويتها أولاً.'
                          : 'Cannot delete account right now: You have active requests that must be completed or resolved first.'),
                  style: const TextStyle(
                    color: Color(0xFF92400E),
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...activeRequests.map(
          (req) => Container(
            key: ValueKey('delete_blocker_req_${req.id}'),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? _kSaudiSurfaceDark
                  : _kSaudiSurfaceLight,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Theme.of(context).brightness == Brightness.dark
                    ? _kSaudiBorderDark
                    : _kSaudiBorder,
                width: 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      req.title,
                      style: AppTypography.body(color: AppColors.navy)
                          .copyWith(fontWeight: FontWeight.w800),
                    ),
                    MashwarBadge(
                      type: req.status == WorkRequestStatus.disputed
                          ? BadgeType.rejected
                          : BadgeType.confirmed,
                      customLabel: req.status.label(isArabic: isAr),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${req.pickupLocation} → ${req.dropoffWorksite}',
                  style: AppTypography.bodySmall(),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              WorkRequestDetailsScreen(requestId: req.id),
                        ),
                      );
                    },
                    icon: const Icon(Icons.open_in_new_rounded,
                        size: 15, color: AppColors.cobalt),
                    label: Text(
                      isAr ? 'فتح تفاصيل الطلب' : 'Open Request Details',
                      style: AppTypography.label(color: AppColors.cobalt)
                          .copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_serverRejectedActiveRequests && activeRequests.isEmpty) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const ValueKey('delete_account_retry_btn'),
            onPressed: () {
              setState(() {
                _serverRejectedActiveRequests = false;
                _errorMessage = null;
              });
            },
            icon: const Icon(Icons.refresh_rounded, size: 17),
            label: Text(
              isAr ? 'إعادة التحقق والمحاولة' : 'Re-check & Retry Deletion',
            ),
          ),
        ],
        const SizedBox(height: 16),
        MashwarButton(
          key: const ValueKey('delete_account_back_btn'),
          text: isAr ? 'الرجوع لإدارة الطلبات' : 'Back to Manage Requests',
          variant: MashwarButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _buildConfirmationView(
    BuildContext context,
    AuthProvider auth,
    List<WorkRequest> activeRequests,
    bool isAr,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.dangerBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: AppColors.danger.withValues(alpha: 0.3), width: 0.8),
          ),
          child: Row(
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: AppColors.danger, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isAr
                      ? 'الحذف نهائي ولا يمكن استرجاع الحساب'
                      : 'Account deletion is permanent and irreversible',
                  style: AppTypography.bodySecondary(color: AppColors.danger)
                      .copyWith(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          isAr
              ? 'سيتم حذف ملفك الشخصي وملف المزود وبيانات التوثيق وحساب المصادقة نهائياً عبر الخادم، مع الاحتفاظ بسجلات التدقيق القانونية وفقاً لقوانين حماية خصوصية البيانات.'
              : 'Your user profile, provider/business records, verification record, and authentication account will be permanently deleted on the server. Mandatory audit records are retained per applicable data privacy laws.',
          style: AppTypography.bodySecondary().copyWith(fontSize: 13),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 14),
          Container(
            key: const ValueKey('delete_account_error_banner'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.dangerBg,
              borderRadius: BorderRadius.circular(10),
              border:
                  Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
            ),
            child: Text(
              _errorMessage!,
              style: AppTypography.label(color: AppColors.danger)
                  .copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
        const SizedBox(height: 24),
        Text(
          isAr ? 'اكتب كلمة «حذف» للتأكيد:' : 'Type "delete" to confirm:',
          style: AppTypography.label().copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey('delete_account_confirm_input'),
          controller: _confirmController,
          onChanged: (_) {
            if (_errorMessage != null) {
              setState(() => _errorMessage = null);
            }
          },
          decoration: InputDecoration(
            hintText: isAr ? 'حذف' : 'delete',
            filled: true,
            fillColor: AppColors.slateBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppDimens.radiusField),
              borderSide:
                  const BorderSide(color: AppColors.slateBorder, width: 0.9),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppDimens.radiusField),
              borderSide:
                  const BorderSide(color: AppColors.slateBorder, width: 0.9),
            ),
          ),
        ),
        const SizedBox(height: AppDimens.space32),
        MashwarButton(
          key: const ValueKey('delete_account_submit_btn'),
          text: isAr ? 'حذف الحساب نهائياً' : 'Delete My Account Permanently',
          variant: MashwarButtonVariant.danger,
          isLoading: auth.isLoading,
          onPressed: () => _handleConfirmDelete(
            context,
            auth,
            activeRequests,
            isAr,
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            isAr ? 'إلغاء والرجوع' : 'Cancel',
            style: AppTypography.body().copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

enum _NotifCategoryFilter {
  all,
  unread,
  rides,
  parcels,
  supply,
  calls,
}

// Page 62: مركز الإشعارات (Notifications Center)
class NotificationsCenterScreen extends StatefulWidget {
  const NotificationsCenterScreen({super.key});

  @override
  State<NotificationsCenterScreen> createState() =>
      _NotificationsCenterScreenState();
}

class _NotificationsCenterScreenState extends State<NotificationsCenterScreen> {
  _NotifCategoryFilter _activeFilter = _NotifCategoryFilter.all;
  bool _didLoadInitial = false;
  bool _isRequestingOsNotif = false;

  bool _matchesFilter(WorksiteNotificationItem n, _NotifCategoryFilter filter) {
    final cat = n.category.trim().toLowerCase();
    final typeLower = n.type.trim().toLowerCase();
    final routeLower = (n.targetRoute ?? '').trim().toLowerCase();
    switch (filter) {
      case _NotifCategoryFilter.all:
        return true;
      case _NotifCategoryFilter.unread:
        return !n.isRead;
      case _NotifCategoryFilter.rides:
        return cat == 'rides' ||
            typeLower.startsWith('ride_') ||
            typeLower.contains('booking') ||
            routeLower.startsWith('/rides');
      case _NotifCategoryFilter.parcels:
        return cat == 'parcels' ||
            typeLower.startsWith('parcel_') ||
            typeLower.contains('parcel') ||
            routeLower.startsWith('/parcels');
      case _NotifCategoryFilter.supply:
        return cat == 'worksite' ||
            cat == 'supply' ||
            cat == 'board' ||
            typeLower.startsWith('worksite_') ||
            typeLower.startsWith('board_') ||
            typeLower.contains('supply') ||
            typeLower.contains('offer') ||
            typeLower == 'handover_pending' ||
            typeLower == 'request_completed' ||
            routeLower.startsWith('/work-requests') ||
            routeLower.startsWith('/board');
      case _NotifCategoryFilter.calls:
        return cat == 'call' ||
            cat == 'calls' ||
            cat == 'chat' ||
            typeLower.contains('call') ||
            typeLower.contains('voice') ||
            typeLower.contains('chat') ||
            typeLower.contains('message') ||
            routeLower.startsWith('/chat') ||
            routeLower.startsWith('/call');
    }
  }

  String _filterLabel(_NotifCategoryFilter filter, bool isAr) {
    switch (filter) {
      case _NotifCategoryFilter.all:
        return isAr ? 'الكل' : 'All';
      case _NotifCategoryFilter.unread:
        return isAr ? 'غير مقروءة' : 'Unread';
      case _NotifCategoryFilter.rides:
        return isAr ? 'رحلات' : 'Trips';
      case _NotifCategoryFilter.parcels:
        return isAr ? 'طرود' : 'Parcels';
      case _NotifCategoryFilter.supply:
        return isAr ? 'توريد' : 'Supply';
      case _NotifCategoryFilter.calls:
        return isAr ? 'مكالمات' : 'Calls';
    }
  }

  IconData _filterIcon(_NotifCategoryFilter filter) {
    switch (filter) {
      case _NotifCategoryFilter.all:
        return Icons.notifications_none_rounded;
      case _NotifCategoryFilter.unread:
        return Icons.mark_email_unread_outlined;
      case _NotifCategoryFilter.rides:
        return Icons.directions_car_outlined;
      case _NotifCategoryFilter.parcels:
        return Icons.inventory_2_outlined;
      case _NotifCategoryFilter.supply:
        return Icons.local_shipping_outlined;
      case _NotifCategoryFilter.calls:
        return Icons.phone_in_talk_outlined;
    }
  }

  @override
  void initState() {
    super.initState();
    WebOsNotificationService.instance.refreshPermission();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _didLoadInitial) return;
      _didLoadInitial = true;
      final ws = context.read<WorksiteProvider?>();
      ws?.loadNotifications();
    });
  }

  (IconData, Color, Color) _iconForType(String type) {
    final normalized = type.trim().toLowerCase();
    if (normalized.contains('call') || normalized.contains('voice')) {
      return (
        Icons.phone_in_talk_rounded,
        _kSaudiGold,
        AppColors.goldSurface,
      );
    }
    if (normalized == 'chat_message' ||
        normalized.contains('chat') ||
        normalized.contains('message')) {
      return (
        Icons.chat_bubble_outline_rounded,
        _kSaudiNavy,
        AppColors.cobaltSurface,
      );
    }
    if (normalized.contains('dispute') ||
        normalized.contains('admin_dispute')) {
      return (
        Icons.report_problem_outlined,
        AppColors.danger,
        AppColors.dangerBg,
      );
    }
    if (normalized.contains('payout') ||
        normalized.contains('wallet') ||
        normalized.contains('settlement')) {
      return (
        Icons.account_balance_wallet_outlined,
        AppColors.emerald,
        AppColors.emeraldSurface,
      );
    }
    if (normalized.contains('verification') ||
        normalized.contains('kyc') ||
        normalized.contains('verified')) {
      final rejected = normalized.contains('reject');
      return (
        Icons.verified_user_outlined,
        rejected ? AppColors.danger : AppColors.teal,
        rejected ? AppColors.dangerBg : AppColors.tealSurface,
      );
    }
    if (normalized == 'ride_reminder' || normalized.contains('reminder')) {
      return (
        Icons.alarm_rounded,
        AppColors.warning,
        AppColors.warningBg,
      );
    }
    if (normalized == 'ride_started') {
      return (
        Icons.play_circle_outline_rounded,
        AppColors.teal,
        AppColors.tealSurface,
      );
    }
    if (normalized == 'ride_completed') {
      return (
        Icons.task_alt_rounded,
        AppColors.emerald,
        AppColors.emeraldSurface,
      );
    }
    if (normalized.contains('booking') || normalized.contains('ride')) {
      final cancelled = normalized.contains('cancel') ||
          normalized.contains('declin') ||
          normalized.contains('reject');
      return (
        cancelled ? Icons.cancel_outlined : Icons.directions_car_outlined,
        cancelled ? AppColors.danger : AppColors.navy,
        cancelled ? AppColors.dangerBg : AppColors.slateBg,
      );
    }
    if (normalized.startsWith('parcel_') || normalized.contains('parcel')) {
      final declined = normalized.contains('declin') ||
          normalized.contains('cancel') ||
          normalized.contains('reject');
      return (
        declined ? Icons.cancel_outlined : Icons.inventory_2_outlined,
        declined ? AppColors.danger : AppColors.teal,
        declined ? AppColors.dangerBg : AppColors.tealSurface,
      );
    }
    if (normalized.startsWith('worksite_offer_') ||
        normalized.startsWith('board_offer_') ||
        normalized.contains('offer')) {
      final rejected =
          normalized.contains('reject') || normalized.contains('declin');
      return (
        Icons.local_offer_outlined,
        rejected ? AppColors.danger : AppColors.teal,
        rejected ? AppColors.dangerBg : AppColors.tealSurface,
      );
    }
    switch (normalized) {
      case 'handover_pending':
        return (
          Icons.qr_code_2_rounded,
          AppColors.teal,
          AppColors.tealSurface,
        );
      case 'request_completed':
        return (
          Icons.task_alt_rounded,
          AppColors.emerald,
          AppColors.emeraldSurface,
        );
      case 'status_update':
      default:
        return (
          Icons.local_shipping_outlined,
          AppColors.navy,
          AppColors.slateBg,
        );
    }
  }

  /// Extracts an entity ID from `targetRoute` such as `/rides/<id>`,
  /// `/parcels/<id>`, `/work-requests/<id>`, `/chat/<id>`, or `/board/<id>`.
  String? _extractRouteEntityId(String? targetRoute, String prefix) {
    final raw = targetRoute?.trim();
    if (raw == null || raw.isEmpty) return null;
    final cleanPath = raw.split('?').first.split('#').first;
    final normalizedPrefix = prefix.endsWith('/') ? prefix : '$prefix/';
    final idx = cleanPath.indexOf(normalizedPrefix);
    if (idx == -1) return null;
    final remainder = cleanPath.substring(idx + normalizedPrefix.length);
    final segments = remainder
        .split('/')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (segments.isEmpty) return null;
    final candidate = segments.first;
    if (candidate == 'active' || candidate == 'list' || candidate == 'new') {
      return null;
    }
    return candidate;
  }

  String _formatTimestamp(DateTime createdAt, bool isAr) {
    final diff = DateTime.now().toUtc().difference(createdAt.toUtc());
    if (diff.inMinutes < 1) {
      return isAr ? 'الآن' : 'Just now';
    }
    if (diff.inMinutes < 60) {
      return isAr ? 'منذ ${diff.inMinutes} د' : '${diff.inMinutes}m ago';
    }
    if (diff.inHours < 24) {
      return isAr ? 'منذ ${diff.inHours} س' : '${diff.inHours}h ago';
    }
    if (diff.inDays < 7) {
      return isAr ? 'منذ ${diff.inDays} ي' : '${diff.inDays}d ago';
    }
    final local = createdAt.toLocal();
    return '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider>().isArabic;
    final worksite = context.watch<WorksiteProvider?>();
    final allItems =
        worksite?.notifications ?? const <WorksiteNotificationItem>[];
    final unreadCount = worksite?.unreadNotificationsCount ?? 0;
    final displayed =
        allItems.where((n) => _matchesFilter(n, _activeFilter)).toList();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _kSaudiCanvasDark : _kSaudiCanvasLight;
    final surfaceBg = isDark ? _kSaudiSurfaceDark : _kSaudiSurfaceLight;
    final borderColor = isDark ? _kSaudiBorderDark : _kSaudiBorder;
    final primaryText = isDark ? Colors.white : _kSaudiNavy;
    final secondaryText =
        isDark ? Colors.white.withValues(alpha: 0.72) : AppColors.textSecondary;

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
        leading: _buildSaudiBackButton(context),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  isAr ? 'الإشعارات' : 'Notifications',
                  maxLines: 1,
                  style: AppTypography.title(color: primaryText).copyWith(
                    fontSize: 18.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            if (unreadCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: _kSaudiGold.withValues(alpha: isDark ? 0.22 : 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _kSaudiGold.withValues(alpha: 0.5),
                  ),
                ),
                child: Text(
                  '$unreadCount',
                  style: AppTypography.label(
                    color: isDark ? _kSaudiGold : _kSaudiNavy,
                  ).copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (unreadCount > 0)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 10),
              child: TextButton(
                key: const ValueKey('notifications_mark_all_read_btn'),
                style: TextButton.styleFrom(
                  foregroundColor: isDark ? _kSaudiGold : _kSaudiNavy,
                  backgroundColor: isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : _kSaudiCanvasLight,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: borderColor),
                  ),
                ),
                onPressed: worksite == null
                    ? null
                    : () => worksite.markAllNotificationsRead(),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.done_all_rounded,
                        size: 14,
                        color: isDark ? _kSaudiGold : _kSaudiNavy,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isAr ? 'تحديد الكل كمقروء' : 'Mark All Read',
                        style: AppTypography.label(
                          color: isDark ? _kSaudiGold : _kSaudiNavy,
                        ).copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Sleek 1-row category filter pills
                Container(
                  color: surfaceBg,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimens.space16,
                    ),
                    child: Row(
                      children: _NotifCategoryFilter.values.map((filter) {
                        final isSelected = _activeFilter == filter;
                        final count = filter == _NotifCategoryFilter.all
                            ? allItems.length
                            : filter == _NotifCategoryFilter.unread
                                ? unreadCount
                                : allItems
                                    .where((n) => _matchesFilter(n, filter))
                                    .length;
                        final label = _filterLabel(filter, isAr);
                        final showCount = filter == _NotifCategoryFilter.all ||
                            filter == _NotifCategoryFilter.unread ||
                            count > 0;
                        return Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: Material(
                            color: isSelected
                                ? (isDark ? _kSaudiGold : _kSaudiNavy)
                                : (isDark
                                    ? _kSaudiCanvasDark
                                    : _kSaudiCanvasLight),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: isSelected
                                    ? (isDark ? _kSaudiGold : _kSaudiNavy)
                                    : borderColor,
                                width: 1.0,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              key: ValueKey('notif_filter_${filter.name}'),
                              onTap: () =>
                                  setState(() => _activeFilter = filter),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _filterIcon(filter),
                                      size: 14,
                                      color: isSelected
                                          ? (isDark
                                              ? _kSaudiNavy
                                              : _kSaudiGold)
                                          : (isDark
                                              ? Colors.white70
                                              : _kSaudiNavy),
                                    ),
                                    const SizedBox(width: 5),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        showCount ? '$label ($count)' : label,
                                        style: AppTypography.label(
                                          color: isSelected
                                              ? (isDark
                                                  ? _kSaudiNavy
                                                  : Colors.white)
                                              : primaryText,
                                        ).copyWith(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                Divider(height: 1, color: borderColor),
                if (WebOsNotificationService.instance.isSupported)
                  ValueListenableBuilder<String>(
                    valueListenable:
                        WebOsNotificationService.instance.permissionNotifier,
                    builder: (context, permission, _) {
                      if (permission == 'granted') {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppDimens.space16,
                            12,
                            AppDimens.space16,
                            0,
                          ),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Container(
                              key: const ValueKey(
                                'os_notifications_enabled_badge',
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.emerald.withValues(alpha: 0.16)
                                    : AppColors.emeraldSurface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: AppColors.emerald.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.notifications_active_rounded,
                                    size: 14,
                                    color: AppColors.emerald,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        isAr
                                            ? 'إشعارات الموبايل مفعّلة'
                                            : 'Mobile Notifications Enabled',
                                        style: AppTypography.label(
                                          color: AppColors.emerald,
                                        ).copyWith(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }
                      if (permission == 'default') {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppDimens.space16,
                            12,
                            AppDimens.space16,
                            0,
                          ),
                          child: Material(
                            color: surfaceBg,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(
                                color: _kSaudiGold.withValues(alpha: 0.55),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              key: const ValueKey(
                                'os_notifications_enable_banner',
                              ),
                              onTap: _isRequestingOsNotif
                                  ? null
                                  : () async {
                                      setState(
                                        () => _isRequestingOsNotif = true,
                                      );
                                      try {
                                        await WebOsNotificationService.instance
                                            .requestPermission();
                                      } finally {
                                        if (mounted) {
                                          setState(
                                            () => _isRequestingOsNotif = false,
                                          );
                                        }
                                      }
                                    },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: _kSaudiGold.withValues(
                                          alpha: isDark ? 0.18 : 0.14,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: _kSaudiGold.withValues(
                                            alpha: 0.4,
                                          ),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.notifications_active_outlined,
                                        color: _kSaudiGold,
                                        size: 19,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            isAr
                                                ? 'تفعيل إشعارات الموبايل'
                                                : 'Enable Mobile Notifications',
                                            style: AppTypography.label(
                                              color: primaryText,
                                            ).copyWith(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            isAr
                                                ? 'استقبل تنبيهات الرحلات والرسائل والمكالمات من أعلى الشاشة'
                                                : 'Receive instant trip, message, and call alerts at the top of your screen',
                                            style: AppTypography.label(
                                              color: secondaryText,
                                            ).copyWith(fontSize: 11.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? _kSaudiGold
                                            : _kSaudiNavy,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: _isRequestingOsNotif
                                          ? SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: isDark
                                                    ? _kSaudiNavy
                                                    : Colors.white,
                                              ),
                                            )
                                          : FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                isAr ? 'تفعيل' : 'Enable',
                                                style: AppTypography.label(
                                                  color: isDark
                                                      ? _kSaudiNavy
                                                      : Colors.white,
                                                ).copyWith(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                Expanded(
                  child: RefreshIndicator(
                    color: _kSaudiNavy,
                    onRefresh: () async {
                      await worksite?.loadNotifications();
                    },
                    child: displayed.isEmpty
                        ? LayoutBuilder(
                            builder: (context, constraints) {
                              return SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding:
                                    const EdgeInsets.all(AppDimens.space24),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: (constraints.maxHeight - 48)
                                        .clamp(0.0, double.infinity),
                                  ),
                                  child: Center(
                                    child: allItems.isEmpty
                                        ? MashwarSectionCard(
                                            key: const ValueKey(
                                              'notifications_empty_welcome_card',
                                            ),
                                            backgroundColor: surfaceBg,
                                            padding: const EdgeInsets.all(
                                              AppDimens.space24,
                                            ),
                                            borderRadius: 20,
                                            borderColor: borderColor,
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Container(
                                                  width: 60,
                                                  height: 60,
                                                  decoration: BoxDecoration(
                                                    color: _kSaudiGold
                                                        .withValues(
                                                      alpha: isDark ? 0.18 : 0.14,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      18,
                                                    ),
                                                    border: Border.all(
                                                      color: _kSaudiGold
                                                          .withValues(
                                                        alpha: 0.4,
                                                      ),
                                                    ),
                                                  ),
                                                  child: const Icon(
                                                    Icons
                                                        .notifications_none_rounded,
                                                    color: _kSaudiGold,
                                                    size: 30,
                                                  ),
                                                ),
                                                const SizedBox(height: 16),
                                                Text(
                                                  isAr
                                                      ? 'أهلاً بك في رفيقك — لا توجد إشعارات بعد'
                                                      : "Welcome to RAFEEQAK — You're All Caught Up",
                                                  textAlign: TextAlign.center,
                                                  style: AppTypography.title(
                                                    color: primaryText,
                                                  ).copyWith(
                                                    fontSize: 16.5,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  isAr
                                                      ? 'صندوق إشعاراتك نظيف تماماً. ستصلك التنبيهات الحقيقية فقط بمجرد حجز أو نشر رحلة، إرسال طرد على الطريق، أو إنشاء طلب توريد — بدون أي رسائل مزعجة أو إشعارات وهمية.'
                                                      : 'Your inbox is completely clean. Real notifications only appear once you book or publish a trip, send a parcel, or submit a supply request — zero spam and zero fake items.',
                                                  textAlign: TextAlign.center,
                                                  style: AppTypography
                                                      .bodySecondary(
                                                    color: secondaryText,
                                                  ).copyWith(
                                                    fontSize: 13,
                                                    height: 1.5,
                                                  ),
                                                ),
                                                const SizedBox(height: 18),
                                                Wrap(
                                                  spacing: 8,
                                                  runSpacing: 8,
                                                  alignment:
                                                      WrapAlignment.center,
                                                  children: [
                                                    _buildCleanInboxPill(
                                                      context: context,
                                                      icon: Icons
                                                          .verified_user_outlined,
                                                      label: isAr
                                                          ? 'تحديثات حقيقية فقط'
                                                          : 'Real Alerts Only',
                                                    ),
                                                    _buildCleanInboxPill(
                                                      context: context,
                                                      icon: Icons
                                                          .qr_code_2_rounded,
                                                      label: isAr
                                                          ? 'أكواد QR و OTP فورية'
                                                          : 'Instant QR & OTP',
                                                    ),
                                                    _buildCleanInboxPill(
                                                      context: context,
                                                      icon: Icons
                                                          .notifications_off_outlined,
                                                      label: isAr
                                                          ? 'بدون رسائل ترويجية'
                                                          : 'Zero Spam',
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          )
                                        : MashwarSectionCard(
                                            backgroundColor: surfaceBg,
                                            padding: const EdgeInsets.all(
                                              AppDimens.space24,
                                            ),
                                            borderRadius: 20,
                                            borderColor: borderColor,
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Container(
                                                  width: 56,
                                                  height: 56,
                                                  decoration: BoxDecoration(
                                                    color: isDark
                                                        ? _kSaudiCanvasDark
                                                        : _kSaudiCanvasLight,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      16,
                                                    ),
                                                    border: Border.all(
                                                      color: borderColor,
                                                    ),
                                                  ),
                                                  child: Icon(
                                                    _filterIcon(_activeFilter),
                                                    size: 26,
                                                    color: isDark
                                                        ? _kSaudiGold
                                                        : _kSaudiNavy,
                                                  ),
                                                ),
                                                const SizedBox(height: 14),
                                                Text(
                                                  _activeFilter ==
                                                          _NotifCategoryFilter
                                                              .unread
                                                      ? (isAr
                                                          ? 'لا توجد تنبيهات غير مقروءة'
                                                          : 'No Unread Alerts')
                                                      : (isAr
                                                          ? 'لا توجد إشعارات في «${_filterLabel(_activeFilter, true)}»'
                                                          : 'No ${_filterLabel(_activeFilter, false)} Alerts'),
                                                  textAlign: TextAlign.center,
                                                  style: AppTypography.title(
                                                    color: primaryText,
                                                  ).copyWith(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  _activeFilter ==
                                                          _NotifCategoryFilter
                                                              .unread
                                                      ? (isAr
                                                          ? 'تمت قراءة جميع الإشعارات الحالية.'
                                                          : 'You have read all current notifications.')
                                                      : (isAr
                                                          ? 'ستظهر تنبيهات هذا التصنيف هنا فور وصولها.'
                                                          : 'Alerts for this category will appear here as they arrive.'),
                                                  textAlign: TextAlign.center,
                                                  style: AppTypography
                                                      .bodySecondary(
                                                    color: secondaryText,
                                                  ),
                                                ),
                                                const SizedBox(height: 16),
                                                ElevatedButton(
                                                  style:
                                                      ElevatedButton.styleFrom(
                                                    backgroundColor: isDark
                                                        ? _kSaudiGold
                                                        : _kSaudiNavy,
                                                    foregroundColor: isDark
                                                        ? _kSaudiNavy
                                                        : Colors.white,
                                                    elevation: 0,
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 20,
                                                      vertical: 11,
                                                    ),
                                                    shape:
                                                        RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        16,
                                                      ),
                                                    ),
                                                  ),
                                                  onPressed: () => setState(
                                                    () => _activeFilter =
                                                        _NotifCategoryFilter.all,
                                                  ),
                                                  child: FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: Text(
                                                      isAr
                                                          ? 'عرض كل الإشعارات'
                                                          : 'Show All Notifications',
                                                      style:
                                                          AppTypography.label(
                                                        color: isDark
                                                            ? _kSaudiNavy
                                                            : Colors.white,
                                                      ).copyWith(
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
                              );
                            },
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(AppDimens.space16),
                            itemCount: displayed.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final n = displayed[index];
                              final visual = _iconForType(n.type);
                              final isUnread = !n.isRead;
                              final reqId = (n.requestId?.trim().isNotEmpty == true)
                                  ? n.requestId!.trim()
                                  : _extractRouteEntityId(
                                      n.targetRoute,
                                      '/work-requests',
                                    );
                              final adId = (n.adId?.trim().isNotEmpty == true)
                                  ? n.adId!.trim()
                                  : _extractRouteEntityId(
                                      n.targetRoute,
                                      '/board',
                                    );
                              final convId =
                                  (n.conversationId?.trim().isNotEmpty == true)
                                      ? n.conversationId!.trim()
                                      : _extractRouteEntityId(
                                          n.targetRoute,
                                          '/chat',
                                        );
                              final rideId = (n.rideId?.trim().isNotEmpty == true)
                                  ? n.rideId!.trim()
                                  : _extractRouteEntityId(
                                      n.targetRoute,
                                      '/rides',
                                    );
                              final bookingId =
                                  (n.bookingId?.trim().isNotEmpty == true)
                                      ? n.bookingId!.trim()
                                      : null;
                              final parcelId =
                                  (n.parcelId?.trim().isNotEmpty == true)
                                      ? n.parcelId!.trim()
                                      : _extractRouteEntityId(
                                          n.targetRoute,
                                          '/parcels',
                                        );
                              final cat = n.category.trim().toLowerCase();
                              final typeLower = n.type.trim().toLowerCase();
                              final routeLower =
                                  (n.targetRoute ?? '').trim().toLowerCase();
                              final hasRequestTarget = reqId != null ||
                                  adId != null ||
                                  convId != null ||
                                  rideId != null ||
                                  bookingId != null ||
                                  parcelId != null ||
                                  cat == 'chat' ||
                                  cat == 'board' ||
                                  cat == 'rides' ||
                                  cat == 'parcels' ||
                                  cat == 'wallet' ||
                                  cat == 'payout' ||
                                  cat == 'provider_kyc' ||
                                  cat == 'admin_verification' ||
                                  cat == 'verification' ||
                                  cat == 'admin_dispute' ||
                                  cat == 'dispute' ||
                                  typeLower == 'admin_driver_approved' ||
                                  typeLower == 'admin_driver_rejected' ||
                                  typeLower == 'provider_kyc' ||
                                  typeLower == 'provider_review' ||
                                  routeLower == '/account' ||
                                  typeLower.contains('wallet') ||
                                  typeLower.contains('payout') ||
                                  typeLower.contains('kyc') ||
                                  typeLower.contains('verification') ||
                                  typeLower.contains('dispute');

                              void markSingleReadOnly() {
                                if (!isUnread) return;
                                worksite?.markNotificationRead(n.id);
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        isAr
                                            ? 'تم تعيين الإشعار كمقروء بدون فتحه'
                                            : 'Notification marked as read',
                                      ),
                                      backgroundColor: AppColors.teal,
                                      behavior: SnackBarBehavior.floating,
                                      duration:
                                          const Duration(milliseconds: 1800),
                                    ),
                                  );
                              }

                              Future<void> openNotificationTarget() async {
                                worksite?.markNotificationRead(n.id);
                                final nav = Navigator.of(context);
                                final currentUid = Provider.of<AuthProvider?>(
                                  context,
                                  listen: false,
                                )?.user.id.trim();

                                // 1. Wallet & Payouts notifications
                                if (cat == 'wallet' ||
                                    cat == 'payout' ||
                                    typeLower.contains('wallet') ||
                                    typeLower.contains('payout') ||
                                    routeLower.startsWith('/wallet')) {
                                  nav.push(
                                    MaterialPageRoute(
                                      builder: (_) => const WalletScreen(),
                                    ),
                                  );
                                  return;
                                }

                                // 2. Provider KYC / Driver Verification notifications
                                if (cat == 'provider_kyc' ||
                                    cat == 'admin_verification' ||
                                    cat == 'verification' ||
                                    typeLower == 'admin_driver_approved' ||
                                    typeLower == 'admin_driver_rejected' ||
                                    typeLower == 'provider_kyc' ||
                                    typeLower == 'provider_review' ||
                                    typeLower.contains('kyc') ||
                                    typeLower.contains('verification')) {
                                  final isDriverDoc =
                                      typeLower == 'admin_driver_approved' ||
                                          typeLower == 'admin_driver_rejected' ||
                                          typeLower.contains('driver') ||
                                          routeLower.contains('driver');
                                  Widget targetScreen;
                                  if (isDriverDoc) {
                                    if (typeLower == 'admin_driver_approved' ||
                                        typeLower.contains('approv') ||
                                        typeLower.contains('verified')) {
                                      targetScreen = const DriverStatusScreen(
                                        statusType: DriverStatusType.approved,
                                      );
                                    } else if (typeLower ==
                                            'admin_driver_rejected' ||
                                        typeLower.contains('reject') ||
                                        typeLower.contains('declin')) {
                                      targetScreen = const DriverStatusScreen(
                                        statusType: DriverStatusType.rejected,
                                      );
                                    } else {
                                      targetScreen =
                                          const DriverVerificationStepsScreen();
                                    }
                                  } else {
                                    targetScreen = const ProviderProfileScreen();
                                  }
                                  nav.push(
                                    MaterialPageRoute(
                                      builder: (_) => targetScreen,
                                    ),
                                  );
                                  return;
                                }

                                // 3. Admin / User Dispute notifications
                                if (cat == 'admin_dispute' ||
                                    cat == 'dispute' ||
                                    typeLower.contains('dispute')) {
                                  if (reqId != null) {
                                    nav.push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            WorkRequestDetailsScreen(
                                          requestId: reqId,
                                        ),
                                      ),
                                    );
                                  } else if (parcelId != null) {
                                    nav.push(
                                      MaterialPageRoute(
                                        builder: (_) => ParcelDisputeScreen(
                                          reportId: parcelId,
                                          parcelId: parcelId,
                                        ),
                                      ),
                                    );
                                  } else {
                                    nav.push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const HelpSupportScreen(),
                                      ),
                                    );
                                  }
                                  return;
                                }

                                // 4. Chat / Messages notifications
                                if (convId != null ||
                                    cat == 'chat' ||
                                    typeLower == 'chat_message' ||
                                    typeLower.contains('chat') ||
                                    typeLower.contains('message')) {
                                  nav.push(
                                    MaterialPageRoute(
                                      builder: (_) => ChatScreen(
                                        chatId: convId,
                                        recipientId: n.senderId,
                                        driverName:
                                            (n.senderName?.trim().isNotEmpty ==
                                                    true)
                                                ? n.senderName!.trim()
                                                : (isAr
                                                    ? 'عضو رفيقك'
                                                    : 'RAFEEQAK Member'),
                                        driverCar:
                                            isAr ? 'رسالة جديدة' : 'New Message',
                                        tripRoute: n.localizedTitle(
                                          isArabic: isAr,
                                        ),
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                // 5. Board Ads & Offers notifications
                                if (adId != null ||
                                    cat == 'board' ||
                                    typeLower.startsWith('board_')) {
                                  final board = Provider.of<BoardProvider?>(
                                    context,
                                    listen: false,
                                  );
                                  BoardAdModel? matchedAd;
                                  if (board != null && adId != null) {
                                    for (final candidate in [
                                      ...board.myAds,
                                      ...board.allAds,
                                      ...board.mySentOffers,
                                    ]) {
                                      if (candidate.id == adId) {
                                        matchedAd = candidate;
                                        break;
                                      }
                                    }
                                  }
                                  if (matchedAd != null &&
                                      matchedAd.isOwnedBy(currentUid)) {
                                    nav.push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            BoardAdOffersScreen(ad: matchedAd),
                                      ),
                                    );
                                  } else {
                                    nav.push(
                                      MaterialPageRoute(
                                        builder: (_) => const MyBoardAdsScreen(
                                          initialTab: 1,
                                        ),
                                      ),
                                    );
                                  }
                                  return;
                                }

                                // 6. Rides / Bookings / Ride Reminder notifications
                                if (rideId != null ||
                                    bookingId != null ||
                                    cat == 'rides' ||
                                    typeLower.startsWith('ride_') ||
                                    typeLower.contains('booking')) {
                                  final rides = Provider.of<RidesProvider?>(
                                    context,
                                    listen: false,
                                  );
                                  RideModel? matchedRide;
                                  if (rides != null && rideId != null) {
                                    for (final r in [
                                      ...rides.myPublishedRides,
                                      ...rides.bookedRides,
                                      ...rides.allRides,
                                    ]) {
                                      if (r.id == rideId) {
                                        matchedRide = r;
                                        break;
                                      }
                                    }
                                  }
                                  if (matchedRide == null && rideId != null) {
                                    try {
                                      matchedRide = await AppRepositories
                                          .instance.rides
                                          .getRideDetails(rideId);
                                    } catch (_) {
                                      matchedRide = null;
                                    }
                                  }
                                  if (!mounted) return;
                                  final isDriverOwner = matchedRide != null &&
                                      currentUid != null &&
                                      currentUid.isNotEmpty &&
                                      matchedRide.driverId?.trim() ==
                                          currentUid;
                                  if (isDriverOwner) {
                                    final targetRide = matchedRide;
                                    final isPreTrip =
                                        typeLower == 'ride_reminder' ||
                                            typeLower == 'ride_started';
                                    nav.push(
                                      MaterialPageRoute(
                                        builder: (_) => isPreTrip
                                            ? DriverPreTripScreen(
                                                ride: targetRide,
                                              )
                                            : DriverRequestsScreen(
                                                ride: targetRide,
                                              ),
                                      ),
                                    );
                                  } else if (matchedRide != null) {
                                    final targetRide = matchedRide;
                                    final booking =
                                        rides?.bookingForRide(targetRide.id);
                                    final isCancelledBooking = typeLower ==
                                            'ride_booking_cancelled' ||
                                        typeLower.contains('declin') ||
                                        typeLower.contains('reject') ||
                                        booking?.status ==
                                            BookingStatus.cancelled;
                                    if (isCancelledBooking) {
                                      nav.push(
                                        MaterialPageRoute(
                                          builder: (_) => BookingResultScreen(
                                            ride: targetRide,
                                            isConfirmed: false,
                                            totalPrice: booking?.totalPrice ??
                                                targetRide.pricePerSeat,
                                          ),
                                        ),
                                      );
                                    } else if (booking?.status ==
                                        BookingStatus.pending) {
                                      nav.push(
                                        MaterialPageRoute(
                                          builder: (_) => BookingWaitingScreen(
                                            ride: targetRide,
                                            seatsCount: booking!.seats,
                                            totalPrice: booking.totalPrice,
                                          ),
                                        ),
                                      );
                                    } else {
                                      nav.push(
                                        MaterialPageRoute(
                                          builder: (_) => ActiveTripScreen(
                                            ride: targetRide,
                                          ),
                                        ),
                                      );
                                    }
                                  } else {
                                    nav.push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const TripsAndParcelsHubScreen(),
                                      ),
                                    );
                                  }
                                  return;
                                }

                                // 7. Parcels notifications
                                if (parcelId != null ||
                                    cat == 'parcels' ||
                                    typeLower.startsWith('parcel_')) {
                                  final parcels = Provider.of<ParcelsProvider?>(
                                    context,
                                    listen: false,
                                  );
                                  ParcelModel? matchedParcel;
                                  if (parcels != null && parcelId != null) {
                                    for (final p in [
                                      ...parcels.parcels,
                                      ...parcels.openParcels,
                                    ]) {
                                      if (p.id == parcelId) {
                                        matchedParcel = p;
                                        break;
                                      }
                                    }
                                  }
                                  if (matchedParcel == null &&
                                      parcelId != null) {
                                    try {
                                      matchedParcel = await AppRepositories
                                          .instance.parcels
                                          .getParcelDetails(parcelId);
                                    } catch (_) {
                                      matchedParcel = null;
                                    }
                                  }
                                  if (!mounted) return;
                                  matchedParcel ??= (parcelId == null
                                      ? parcels?.currentTrackingParcel
                                      : null);
                                  if (matchedParcel != null) {
                                    final targetParcel = matchedParcel;
                                    nav.push(
                                      MaterialPageRoute(
                                        builder: (_) => ParcelTrackingScreen(
                                          parcel: targetParcel,
                                        ),
                                      ),
                                    );
                                  } else {
                                    nav.push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const TripsAndParcelsHubScreen(
                                          initialTabIndex: 1,
                                          initialRequestFilter: 2,
                                        ),
                                      ),
                                    );
                                  }
                                  return;
                                }

                                // 8. Worksite Supply requests & Account fallback notifications
                                if (reqId != null) {
                                  nav.push(
                                    MaterialPageRoute(
                                      builder: (_) => WorkRequestDetailsScreen(
                                        requestId: reqId,
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                if (routeLower == '/account') {
                                  nav.push(
                                    MaterialPageRoute(
                                      builder: (_) => const UserProfileScreen(),
                                    ),
                                  );
                                }
                              }

                              return MashwarFadeSlideIn(
                                offsetY: 8,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(20),
                                  child: Stack(
                                    children: [
                                      MashwarHoverCard(
                                        backgroundColor: surfaceBg,
                                        borderColor: isUnread
                                            ? _kSaudiGold.withValues(
                                                alpha: isDark ? 0.48 : 0.55,
                                              )
                                            : borderColor,
                                        hoverBorderColor: isDark
                                            ? _kSaudiGold.withValues(alpha: 0.7)
                                            : _kSaudiNavy.withValues(
                                                alpha: 0.35,
                                              ),
                                        padding: const EdgeInsetsDirectional.fromSTEB(
                                          18,
                                          16,
                                          14,
                                          16,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                        onTap: openNotificationTarget,
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              width: 42,
                                              height: 42,
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? visual.$2.withValues(
                                                        alpha: 0.16,
                                                      )
                                                    : visual.$3,
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                border: Border.all(
                                                  color: visual.$2.withValues(
                                                    alpha: 0.22,
                                                  ),
                                                ),
                                              ),
                                              child: Icon(
                                                visual.$1,
                                                color: isDark &&
                                                        visual.$2 == _kSaudiNavy
                                                    ? Colors.white
                                                    : visual.$2,
                                                size: 20,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          n.localizedTitle(
                                                            isArabic: isAr,
                                                          ),
                                                          style: AppTypography
                                                              .body(
                                                            color: primaryText,
                                                          ).copyWith(
                                                            fontWeight: isUnread
                                                                ? FontWeight.w800
                                                                : FontWeight.w600,
                                                            fontSize: 13.8,
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 7,
                                                          vertical: 2,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: isDark
                                                              ? _kSaudiCanvasDark
                                                              : _kSaudiCanvasLight,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(8),
                                                        ),
                                                        child: Text(
                                                          _formatTimestamp(
                                                            n.createdAt,
                                                            isAr,
                                                          ),
                                                          style: AppTypography
                                                              .label(
                                                            color: secondaryText,
                                                          ).copyWith(
                                                            fontSize: 10.5,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                        ),
                                                      ),
                                                      if (isUnread) ...[
                                                        const SizedBox(width: 6),
                                                        Container(
                                                          width: 8,
                                                          height: 8,
                                                          margin:
                                                              const EdgeInsets
                                                                  .only(
                                                            top: 5,
                                                          ),
                                                          decoration:
                                                              const BoxDecoration(
                                                            color: _kSaudiGold,
                                                            shape:
                                                                BoxShape.circle,
                                                          ),
                                                        ),
                                                      ],
                                                      if (isUnread ||
                                                          hasRequestTarget) ...[
                                                        const SizedBox(width: 2),
                                                        PopupMenuButton<String>(
                                                          key: ValueKey(
                                                            'notif_menu_${n.id}',
                                                          ),
                                                          padding:
                                                              EdgeInsets.zero,
                                                          constraints:
                                                              const BoxConstraints(
                                                            minWidth: 28,
                                                            minHeight: 28,
                                                          ),
                                                          icon: Icon(
                                                            Icons
                                                                .more_vert_rounded,
                                                            size: 18,
                                                            color:
                                                                secondaryText,
                                                          ),
                                                          tooltip: isAr
                                                              ? 'خيارات الإشعار'
                                                              : 'Notification options',
                                                          onSelected: (action) {
                                                            if (action ==
                                                                'mark_read') {
                                                              markSingleReadOnly();
                                                            } else if (action ==
                                                                'open') {
                                                              openNotificationTarget();
                                                            }
                                                          },
                                                          itemBuilder: (_) => [
                                                            if (isUnread)
                                                              PopupMenuItem<
                                                                  String>(
                                                                value:
                                                                    'mark_read',
                                                                child: Row(
                                                                  children: [
                                                                    const Icon(
                                                                      Icons
                                                                          .done_all_rounded,
                                                                      size: 17,
                                                                      color:
                                                                          AppColors
                                                                              .teal,
                                                                    ),
                                                                    const SizedBox(
                                                                      width: 8,
                                                                    ),
                                                                    Text(
                                                                      isAr
                                                                          ? 'تعيين كمقروء بدون فتح'
                                                                          : 'Mark as read (no open)',
                                                                      style: AppTypography
                                                                          .label(
                                                                        color:
                                                                            _kSaudiNavy,
                                                                      ).copyWith(
                                                                        fontWeight:
                                                                            FontWeight.w700,
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              ),
                                                            if (hasRequestTarget)
                                                              PopupMenuItem<
                                                                  String>(
                                                                value: 'open',
                                                                child: Row(
                                                                  children: [
                                                                    const Icon(
                                                                      Icons
                                                                          .open_in_new_rounded,
                                                                      size: 17,
                                                                      color:
                                                                          _kSaudiNavy,
                                                                    ),
                                                                    const SizedBox(
                                                                      width: 8,
                                                                    ),
                                                                    Text(
                                                                      isAr
                                                                          ? 'فتح التفاصيل'
                                                                          : 'Open details',
                                                                      style: AppTypography
                                                                          .label(
                                                                        color:
                                                                            _kSaudiNavy,
                                                                      ).copyWith(
                                                                        fontWeight:
                                                                            FontWeight.w700,
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              ),
                                                          ],
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                  const SizedBox(height: 5),
                                                  Text(
                                                    n.localizedBody(
                                                      isArabic: isAr,
                                                    ),
                                                    style: AppTypography
                                                        .bodySecondary(
                                                      color: secondaryText,
                                                    ).copyWith(
                                                      fontSize: 12.5,
                                                      height: 1.45,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 10),
                                                  Wrap(
                                                    spacing: 8,
                                                    runSpacing: 6,
                                                    crossAxisAlignment:
                                                        WrapCrossAlignment
                                                            .center,
                                                    children: [
                                                      if (isUnread)
                                                        OutlinedButton.icon(
                                                          key: ValueKey(
                                                            'notif_mark_read_${n.id}',
                                                          ),
                                                          style: OutlinedButton
                                                              .styleFrom(
                                                            foregroundColor:
                                                                primaryText,
                                                            backgroundColor: isDark
                                                                ? _kSaudiCanvasDark
                                                                : _kSaudiCanvasLight,
                                                            side: BorderSide(
                                                              color:
                                                                  borderColor,
                                                            ),
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                              horizontal: 11,
                                                              vertical: 6,
                                                            ),
                                                            minimumSize:
                                                                Size.zero,
                                                            tapTargetSize:
                                                                MaterialTapTargetSize
                                                                    .shrinkWrap,
                                                            shape:
                                                                RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                12,
                                                              ),
                                                            ),
                                                          ),
                                                          onPressed:
                                                              markSingleReadOnly,
                                                          icon: const Icon(
                                                            Icons
                                                                .done_all_rounded,
                                                            size: 14,
                                                            color: _kSaudiGold,
                                                          ),
                                                          label: FittedBox(
                                                            fit:
                                                                BoxFit.scaleDown,
                                                            child: Text(
                                                              isAr
                                                                  ? 'تعيين كمقروء'
                                                                  : 'Mark as read',
                                                              style:
                                                                  AppTypography
                                                                      .label(
                                                                color:
                                                                    primaryText,
                                                              ).copyWith(
                                                                fontSize: 11.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                              ),
                                                            ),
                                                          ),
                                                        )
                                                      else
                                                        Container(
                                                          key: ValueKey(
                                                            'notif_read_badge_${n.id}',
                                                          ),
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                            horizontal: 9,
                                                            vertical: 3.5,
                                                          ),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: isDark
                                                                ? _kSaudiCanvasDark
                                                                : _kSaudiCanvasLight,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                              10,
                                                            ),
                                                            border: Border.all(
                                                              color:
                                                                  borderColor,
                                                            ),
                                                          ),
                                                          child: Row(
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .min,
                                                            children: [
                                                              Icon(
                                                                Icons
                                                                    .check_circle_outline_rounded,
                                                                size: 13,
                                                                color:
                                                                    secondaryText,
                                                              ),
                                                              const SizedBox(
                                                                width: 4,
                                                              ),
                                                              Text(
                                                                isAr
                                                                    ? 'مقروء'
                                                                    : 'Read',
                                                                style:
                                                                    AppTypography
                                                                        .label(
                                                                  color:
                                                                      secondaryText,
                                                                ).copyWith(
                                                                  fontSize: 11,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isUnread)
                                        PositionedDirectional(
                                          top: 12,
                                          bottom: 12,
                                          start: 0,
                                          child: Container(
                                            width: 4,
                                            decoration: const BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: [
                                                  _kSaudiGold,
                                                  _kSaudiNavy,
                                                ],
                                              ),
                                              borderRadius: BorderRadius.all(
                                                Radius.circular(4),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCleanInboxPill({
    required BuildContext context,
    required IconData icon,
    required String label,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? _kSaudiCanvasDark : _kSaudiCanvasLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? _kSaudiBorderDark : _kSaudiBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: _kSaudiGold),
          const SizedBox(width: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: AppTypography.label(
                color: isDark ? Colors.white : _kSaudiNavy,
              ).copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
