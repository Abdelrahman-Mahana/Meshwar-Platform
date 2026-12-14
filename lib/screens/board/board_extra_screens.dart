import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_environment.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/localization/app_strings.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_badge.dart';
import '../../core/widgets/mashwar_button.dart';
import '../../core/widgets/mashwar_google_map_panel.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../data/models/board_ad_model.dart';
import '../../data/models/ride_model.dart';
import '../../state/auth_provider.dart';
import '../../state/board_provider.dart';
import '../../state/rides_provider.dart';
import '../../state/settings_provider.dart';
import '../chat/chat_screen.dart';
import '../escrow/service_escrow_screen.dart';
import '../safety/safety_screens.dart';
import 'make_offer_sheet.dart';
import 'post_ad_screen.dart';

Future<void> _openBoardRouteInGoogleMaps(
  BuildContext context, {
  required String fromCity,
  required String toCity,
  String? stopoverCity,
  required bool isAr,
}) async {
  final cleanFrom = fromCity.trim().isNotEmpty ? fromCity.trim() : 'الرياض';
  final cleanTo = toCity.trim().isNotEmpty ? toCity.trim() : 'الدمام';
  final override = EmergencySosSheet.debugUrlLauncher;
  if (override != null) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final origin = '$cleanFrom, Saudi Arabia';
    final dest = '$cleanTo, Saudi Arabia';
    final buffer = StringBuffer(
      'https://www.google.com/maps/dir/?api=1'
      '&origin=${Uri.encodeComponent(origin)}'
      '&destination=${Uri.encodeComponent(dest)}',
    );
    if (stopoverCity != null && stopoverCity.trim().isNotEmpty) {
      buffer.write(
        '&waypoints=${Uri.encodeComponent('${stopoverCity.trim()}, Saudi Arabia')}',
      );
    }
    buffer.write('&travelmode=driving');
    final url = buffer.toString();

    final launched = await override(Uri.parse(url));
    if (!launched) {
      await Clipboard.setData(ClipboardData(text: url));
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم نسخ رابط المسار في Google Maps'
                : 'Google Maps route link copied',
          ),
          backgroundColor: AppColors.navy,
        ),
      );
    }
    return;
  }

  await openMashwarInAppMap(
    context,
    origin: cleanFrom,
    destination: cleanTo,
    stopover: stopoverCity,
    titleAr: 'مسار الإعلان · $cleanFrom ← $cleanTo',
    titleEn: 'Listing Route · $cleanFrom → $cleanTo',
  );
}

Future<void> _dialBoardContactPhone(
  BuildContext context,
  String rawPhone,
  bool isAr,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final compact = rawPhone.replaceAll(' ', '').trim();
  final dialPath = compact.startsWith('+') ? compact : '+966$compact';
  final uri = Uri(scheme: 'tel', path: dialPath);
  final launched = await launchMashwarExternalUri(uri);

  if (!launched) {
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تعذّر فتح تطبيق الهاتف. اتصل على $dialPath'
              : 'Dialer unavailable. Call $dialPath',
        ),
        backgroundColor: AppColors.navy,
      ),
    );
  }
}

// Unified Explore Hub Executive Design Tokens
const Color _kExtraCanvasLight = Color(0xFFF4F7FB);
const Color _kExtraCanvasDark = Color(0xFF0A1626);
const Color _kExtraNavy = Color(0xFF0A2240);
const Color _kExtraGold = Color(0xFFF5A524);
const Color _kExtraSurfaceLight = Color(0xFFFFFFFF);
const Color _kExtraSurfaceDark = Color(0xFF13263E);
const Color _kExtraBorderLight = Color(0xFFDCE4EE);

Widget _buildHarmonizedBackBtn(
  BuildContext context, {
  required String tooltip,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return Center(
    child: Tooltip(
      message: tooltip,
      child: Material(
        color: isDark ? _kExtraCanvasDark : _kExtraCanvasLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: _kExtraBorderLight),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.of(context).pop(),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: isDark ? Colors.white : _kExtraNavy,
              size: 18,
            ),
          ),
        ),
      ),
    ),
  );
}

// Page 63: إعلاناتي وعروضي في اللوحة (My Board Ads & Offers Screen)
class MyBoardAdsScreen extends StatefulWidget {
  const MyBoardAdsScreen({super.key, this.initialTab = 0});

  final int initialTab; // 0: نشطة, 1: عروضي المقدمة, 2: منتهية

  @override
  State<MyBoardAdsScreen> createState() => _MyBoardAdsScreenState();
}

class _MyBoardAdsScreenState extends State<MyBoardAdsScreen> {
  late int _selectedTab;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider?>(context);
    final isAr = settings?.isArabic ?? context.isArabic;
    final boardProvider = context.watch<BoardProvider>();
    final now = DateTime.now();
    bool isMyAdDone(BoardAdModel a) =>
        a.isExpiredAt(now) ||
        a.status == BoardAdStatus.completed ||
        a.status == BoardAdStatus.expired ||
        a.status == BoardAdStatus.cancelled ||
        (boardProvider.isLinkedCatalogClosed(a) &&
            a.status != BoardAdStatus.matched);
    final activeAds =
        boardProvider.myAds.where((a) => !isMyAdDone(a)).toList();
    final sentOffers = boardProvider.mySentOffers;
    final completedAds = boardProvider.myAds.where(isMyAdDone).toList();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? _kExtraCanvasDark : _kExtraCanvasLight,
      appBar: AppBar(
        backgroundColor: isDark ? _kExtraSurfaceDark : _kExtraSurfaceLight,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leadingWidth: 56,
        leading: _buildHarmonizedBackBtn(
          context,
          tooltip: isAr ? 'رجوع' : 'Back',
        ),
        title: Text(
          isAr ? 'إعلاناتي وعروضي' : 'My Ads & Offers',
          style: AppTypography.title(color: isDark ? Colors.white : _kExtraNavy)
              .copyWith(fontSize: 17.5, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            key: const ValueKey('my_board_ads_new_btn'),
            icon: const Icon(
              Icons.add_circle_outline_rounded,
              color: AppColors.navy,
            ),
            tooltip: isAr ? 'نشر إعلان جديد' : 'Post New Ad',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PostAdScreen()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.space16),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: _kExtraSurfaceLight,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _kExtraBorderLight),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _buildTabButton(
                            index: 0,
                            label: isAr
                                ? 'نشطة (${activeAds.length})'
                                : 'Active (${activeAds.length})',
                          ),
                        ),
                        Expanded(
                          child: _buildTabButton(
                            index: 1,
                            label: isAr
                                ? 'عروضي (${sentOffers.length})'
                                : 'My Offers (${sentOffers.length})',
                          ),
                        ),
                        Expanded(
                          child: _buildTabButton(
                            index: 2,
                            label: isAr
                                ? 'منتهية (${completedAds.length})'
                                : 'Done (${completedAds.length})',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: _selectedTab == 0
                        ? _buildActiveAdsList(
                            context,
                            activeAds,
                            boardProvider,
                            isAr,
                          )
                        : _selectedTab == 1
                            ? _buildSentOffersList(
                                context,
                                sentOffers,
                                boardProvider,
                                isAr,
                              )
                            : _buildCompletedAdsList(
                                context,
                                completedAds,
                                boardProvider,
                                isAr,
                              ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabButton({required int index, required String label}) {
    final isSelected = _selectedTab == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: isSelected ? _kExtraNavy : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isSelected) ...[
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsetsDirectional.only(end: 5),
                  decoration: const BoxDecoration(
                    color: _kExtraGold,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
              Text(
                label,
                maxLines: 1,
                style: AppTypography.label(
                  color: isSelected ? Colors.white : _kExtraNavy,
                ).copyWith(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveAdsList(
    BuildContext context,
    List<BoardAdModel> activeAds,
    BoardProvider boardProvider,
    bool isAr,
  ) {
    if (activeAds.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.campaign_outlined,
              size: 48,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              isAr ? 'لا توجد إعلانات نشطة حالياً' : 'No active ads right now',
              style: AppTypography.bodySecondary(),
            ),
            const SizedBox(height: 16),
            MashwarButton(
              width: 200,
              text: isAr ? 'انشر إعلان جديد' : 'Post New Ad',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PostAdScreen()),
                );
              },
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: activeAds.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final ad = activeAds[index];
        return StreamBuilder<List<BoardOfferModel>>(
          stream: boardProvider.streamOffersForAd(ad.id),
          initialData: boardProvider.offersForAd(ad.id),
          builder: (context, snapshot) {
            final liveOffersCount = snapshot.data?.length ?? 0;
            return _buildAdCard(
              context: context,
              ad: ad,
              typeLabel: ad.typeTitle(isAr),
              route: context.trRoute('${ad.fromCity} ← ${ad.toCity}'),
              details: '${ad.timeText} · ${ad.description}',
              priceText: '${ad.priceOrBudget} ${isAr ? "ر.س" : "SAR"}',
              offersCount: liveOffersCount,
              isAr: isAr,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BoardAdOffersScreen(ad: ad),
                  ),
                );
              },
              onComplete: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BoardAdOffersScreen(ad: ad),
                  ),
                );
              },
              onDelete: ad.status == BoardAdStatus.completed
                  ? null
                  : () => _confirmCancelOrDeleteAd(
                        context: context,
                        boardProvider: boardProvider,
                        ad: ad,
                        isAr: isAr,
                        cancelInsteadOfDelete: true,
                      ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmCancelOrDeleteAd({
    required BuildContext context,
    required BoardProvider boardProvider,
    required BoardAdModel ad,
    required bool isAr,
    required bool cancelInsteadOfDelete,
  }) async {
    if (ad.status == BoardAdStatus.completed) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: Text(
          cancelInsteadOfDelete
              ? (isAr ? 'إلغاء الإعلان؟' : 'Cancel Ad?')
              : (isAr ? 'حذف الإعلان؟' : 'Delete Ad?'),
        ),
        content: Text(
          cancelInsteadOfDelete
              ? (isAr
                  ? 'سيتم إغلاق هذا الإعلان وإلغاء أي عروض معلقة عليه.'
                  : 'This ad will be cancelled and any pending offers will be closed.')
              : (isAr
                  ? 'سيتم إزالة هذا الإعلان المنتهي من قائمتك نهائياً.'
                  : 'This closed ad will be permanently removed from your list.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text(isAr ? 'تراجع' : 'Keep'),
          ),
          TextButton(
            key: ValueKey('confirm_my_ad_delete_${ad.id}'),
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: Text(
              cancelInsteadOfDelete
                  ? (isAr ? 'تأكيد الإلغاء' : 'Cancel Ad')
                  : (isAr ? 'حذف' : 'Delete'),
              style: const TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    if (cancelInsteadOfDelete) {
      await boardProvider.cancelMyAd(ad.id);
    } else {
      boardProvider.deleteMyAd(ad.id);
    }
  }

  Widget _buildSentOffersList(
    BuildContext context,
    List<BoardAdModel> sentOffers,
    BoardProvider boardProvider,
    bool isAr,
  ) {
    if (sentOffers.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.local_offer_outlined,
              size: 48,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              isAr
                  ? 'لم تقدّم أي عروض بعد على إعلانات اللوحة'
                  : 'You have not sent any offers yet',
              style: AppTypography.bodySecondary(),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final now = DateTime.now();
    return ListView.separated(
      itemCount: sentOffers.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final ad = sentOffers[index];
        final offerStatus = (ad.myOfferStatus ?? 'pending').trim().toLowerCase();
        final isAccepted = offerStatus == 'accepted';
        final isCancelledAd = ad.status == BoardAdStatus.cancelled;
        final isCompletedDeal =
            !isCancelledAd && isAccepted && ad.status == BoardAdStatus.completed;
        final isMatchedDeal =
            !isCancelledAd && isAccepted && ad.status == BoardAdStatus.matched;
        final isOtherWinner = !isCancelledAd &&
            !isAccepted &&
            ((ad.acceptedOffererId != null &&
                    ad.acceptedOffererId!.trim().isNotEmpty) ||
                ad.status == BoardAdStatus.matched ||
                ad.status == BoardAdStatus.completed);
        final isRejected = !isCancelledAd &&
            (offerStatus == 'rejected' ||
                offerStatus == 'declined' ||
                isOtherWinner);
        final isWithdrawn = !isCancelledAd && offerStatus == 'withdrawn';
        final isExpiredPending = !isCancelledAd &&
            !isAccepted &&
            !isRejected &&
            !isWithdrawn &&
            (ad.isExpiredAt(now) ||
                ad.status == BoardAdStatus.expired ||
                boardProvider.isLinkedCatalogClosed(ad));
        final isPending = !isCancelledAd &&
            !isAccepted &&
            !isRejected &&
            !isWithdrawn &&
            !isExpiredPending;

        final Color badgeColor = (isCompletedDeal || isMatchedDeal)
            ? AppColors.emerald
            : (isCancelledAd || isRejected || isExpiredPending)
                ? AppColors.danger
                : isWithdrawn
                    ? AppColors.textSecondary
                    : AppColors.warning;
        final Color badgeBg = (isCompletedDeal || isMatchedDeal)
            ? AppColors.emeraldSurface
            : (isCancelledAd || isRejected || isExpiredPending)
                ? AppColors.dangerBg
                : isWithdrawn
                    ? AppColors.slateBg
                    : AppColors.warningBg;
        final String badgeLabel = isCancelledAd
            ? (isAr ? 'ملغي' : 'Cancelled')
            : isCompletedDeal
                ? (isAr ? 'مكتمل' : 'Completed')
                : isMatchedDeal
                    ? (isAr ? 'متطابق' : 'Matched')
                    : isRejected
                        ? (isAr ? 'مرفوض' : 'Declined')
                        : isWithdrawn
                            ? (isAr ? 'مسحوب' : 'Withdrawn')
                            : isExpiredPending
                                ? (isAr ? 'منتهي الصلاحية' : 'Expired')
                                : (isAr ? 'بانتظار الرد' : 'Pending');

        return MashwarFadeSlideIn(
          offsetY: 10,
          child: Container(
            padding: const EdgeInsets.all(AppDimens.space16),
            decoration: BoxDecoration(
              color: _kExtraSurfaceLight,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: (isCompletedDeal || isMatchedDeal)
                    ? AppColors.emerald.withValues(alpha: 0.45)
                    : _kExtraBorderLight,
              ),
              boxShadow: [
                BoxShadow(
                  color: _kExtraNavy.withValues(alpha: 0.035),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    MashwarUserAvatar(
                      avatarUrl: null,
                      fullName: ad.authorName,
                      size: 36,
                      borderWidth: 1.2,
                      borderColor: AppColors.slateBorder,
                      autoCommunityPortrait: true,
                      showVerifiedBadge: ad.isVerified,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        ad.authorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.body(color: AppColors.navy)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Container(
                      key: ValueKey('sent_offer_status_${ad.id}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius:
                            BorderRadius.circular(AppDimens.radiusBadge),
                        border: Border.all(
                          color: badgeColor.withValues(alpha: 0.25),
                          width: AppDimens.borderWidth,
                        ),
                      ),
                      child: Text(
                        badgeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(color: badgeColor).copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                MashwarRouteTimeline(
                  from: context.trCity(ad.fromCity),
                  to: context.trCity(ad.toCity),
                  compact: true,
                ),
                const SizedBox(height: 8),
                Text(
                  '${ad.timeText} · ${ad.description}',
                  style: AppTypography.bodySecondary(),
                ),
                const Divider(height: 20, color: AppColors.slateBorder),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Text(
                      isAr
                          ? 'عرضك المقدم: ${ad.myOfferPrice ?? ad.priceOrBudget} ر.س'
                          : 'Your Offer: ${ad.myOfferPrice ?? ad.priceOrBudget} SAR',
                      style: AppTypography.body(color: AppColors.teal)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isPending || isMatchedDeal || isCompletedDeal) ...[
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: isAr ? 'الخريطة' : 'Google Maps',
                            icon: const Icon(
                              Icons.map_outlined,
                              size: 18,
                              color: AppColors.navy,
                            ),
                            onPressed: () => _openBoardRouteInGoogleMaps(
                              context,
                              fromCity: ad.fromCity,
                              toCity: ad.toCity,
                              stopoverCity: ad.stopoverCity,
                              isAr: isAr,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: isAr ? 'محادثة' : 'Chat',
                            icon: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 18,
                              color: AppColors.navy,
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ChatScreen(
                                    driverName: ad.authorName,
                                    driverCar: ad.timeText,
                                    tripRoute: context.trRoute(ad.route),
                                    recipientId: ad.authorId,
                                    contextType: 'board',
                                    contextId: ad.id,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                        if (isMatchedDeal) ...[
                          const SizedBox(width: 4),
                          OutlinedButton(
                            key: ValueKey('sent_offer_unlock_otp_${ad.id}'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.teal,
                              side: BorderSide(
                                color: AppColors.teal.withValues(alpha: 0.4),
                              ),
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ServiceEscrowScreen(ad: ad),
                                ),
                              );
                            },
                            child: const Text(
                              'OTP',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          ElevatedButton.icon(
                            key: ValueKey('sent_offer_complete_${ad.id}'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.navy,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () async {
                              await boardProvider.completeMatchedAd(
                                ad.id,
                                peerUserId: ad.authorId,
                                adTitle: ad.route,
                              );
                            },
                            icon: const Icon(
                              Icons.check_circle_outline_rounded,
                              size: 15,
                            ),
                            label: Text(
                              isAr ? 'تم التنفيذ' : 'Mark Completed',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ] else if (isCancelledAd) ...[
                          Text(
                            isAr ? 'تم إلغاء الإعلان' : 'Ad cancelled',
                            style: AppTypography.label(color: AppColors.danger)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ] else if (isCompletedDeal) ...[
                          Text(
                            isAr ? 'تم التنفيذ' : 'Completed',
                            style: AppTypography.label(color: AppColors.teal)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ] else if (isRejected) ...[
                          Text(
                            isAr ? 'تم رفض عرضك' : 'Offer declined',
                            style: AppTypography.label(color: AppColors.danger)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ] else if (isPending) ...[
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.navy,
                              side: const BorderSide(
                                color: AppColors.slateBorder,
                              ),
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () {
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) => MakeOfferSheet(ad: ad),
                              );
                            },
                            child: Text(isAr ? 'تعديل' : 'Edit'),
                          ),
                          const SizedBox(width: 6),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.danger,
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () => boardProvider.withdrawOffer(ad.id),
                            icon: const Icon(Icons.undo_rounded, size: 16),
                            label: Text(isAr ? 'سحب العرض' : 'Withdraw'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompletedAdsList(
    BuildContext context,
    List<BoardAdModel> completedAds,
    BoardProvider boardProvider,
    bool isAr,
  ) {
    if (completedAds.isEmpty) {
      return Center(
        child: Text(
          isAr ? 'لا توجد إعلانات منتهية' : 'No completed ads',
          style: AppTypography.bodySecondary(),
        ),
      );
    }

    return ListView.separated(
      itemCount: completedAds.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final ad = completedAds[index];
        return _buildAdCard(
          context: context,
          ad: ad,
          typeLabel: ad.typeTitle(isAr),
          route: context.trRoute('${ad.fromCity} ← ${ad.toCity}'),
          details: '${ad.timeText} · ${ad.description}',
          priceText: '${ad.myOfferPrice ?? ad.priceOrBudget} ${isAr ? "ر.س" : "SAR"}',
          offersCount: 0,
          isAr: isAr,
          isLinkedClosed: boardProvider.isLinkedCatalogClosed(ad),
          onDelete: ad.status == BoardAdStatus.completed
              ? null
              : () => _confirmCancelOrDeleteAd(
                    context: context,
                    boardProvider: boardProvider,
                    ad: ad,
                    isAr: isAr,
                    cancelInsteadOfDelete: false,
                  ),
        );
      },
    );
  }

  Widget _buildAdCard({
    required BuildContext context,
    required BoardAdModel ad,
    required String typeLabel,
    required String route,
    required String details,
    required String priceText,
    required int offersCount,
    required bool isAr,
    bool isLinkedClosed = false,
    VoidCallback? onTap,
    VoidCallback? onComplete,
    VoidCallback? onDelete,
  }) {
    final routeParts = route.split(RegExp(r'\s*[←→]\s*'));
    final fromLabel = routeParts.isNotEmpty ? routeParts.first : route;
    final toLabel = routeParts.length > 1 ? routeParts.last : route;
    return MashwarFadeSlideIn(
      offsetY: 10,
      child: Material(
        color: _kExtraSurfaceLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: _kExtraBorderLight),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppDimens.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        typeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MashwarBadge(
                          type: ad.status == BoardAdStatus.matched
                              ? BadgeType.confirmed
                              : (ad.status == BoardAdStatus.completed ||
                                      (isLinkedClosed &&
                                          ad.status != BoardAdStatus.cancelled &&
                                          ad.status != BoardAdStatus.expired &&
                                          !ad.isExpiredAt())
                                  ? BadgeType.verified
                                  : (ad.status == BoardAdStatus.expired ||
                                          ad.status == BoardAdStatus.cancelled ||
                                          ad.isExpiredAt()
                                      ? BadgeType.rejected
                                      : BadgeType.verified)),
                          customLabel: ad.status == BoardAdStatus.matched
                              ? (isAr ? 'متطابق' : 'Matched')
                              : (ad.status == BoardAdStatus.completed
                                  ? (isAr ? 'مكتمل' : 'Completed')
                                  : (ad.status == BoardAdStatus.cancelled
                                      ? (isAr ? 'ملغي' : 'Cancelled')
                                      : (ad.status == BoardAdStatus.expired ||
                                              ad.isExpiredAt()
                                          ? (isAr ? 'منتهي الصلاحية' : 'Expired')
                                          : (isLinkedClosed
                                              ? (isAr ? 'مكتمل' : 'Completed')
                                              : (isAr ? 'نشط' : 'Active'))))),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          key: ValueKey('my_ad_gmaps_${ad.id}'),
                          onTap: () => _openBoardRouteInGoogleMaps(
                            context,
                            fromCity: ad.fromCity,
                            toCity: ad.toCity,
                            stopoverCity: ad.stopoverCity,
                            isAr: isAr,
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.map_outlined,
                              size: 18,
                              color: AppColors.navy,
                            ),
                          ),
                        ),
                        if (onComplete != null) ...[
                          const SizedBox(width: 4),
                          InkWell(
                            key: ValueKey('my_ad_complete_${ad.id}'),
                            onTap: onComplete,
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.check_circle_outline_rounded,
                                size: 18,
                                color: AppColors.teal,
                              ),
                            ),
                          ),
                        ],
                        if (onDelete != null) ...[
                          const SizedBox(width: 4),
                          InkWell(
                            key: ValueKey('my_ad_delete_${ad.id}'),
                            onTap: onDelete,
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: AppColors.danger,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                MashwarRouteTimeline(
                  from: fromLabel,
                  to: toLabel,
                  trailingTop: priceText,
                  compact: true,
                ),
                const SizedBox(height: 8),
                Text(details, style: AppTypography.bodySecondary()),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        offersCount > 0
                            ? (isAr
                                ? '$offersCount عروض واردة (اضغط للمراجعة والاختيار)'
                                : '$offersCount incoming offer(s) (Tap to review)')
                            : (ad.status == BoardAdStatus.matched
                                ? (isAr
                                    ? 'تم التطابق والاتفاق · اضغط لإتمام التنفيذ'
                                    : 'Matched & agreed · Tap to mark completed')
                                : (ad.status == BoardAdStatus.cancelled
                                    ? (isAr
                                        ? 'تم إلغاء الإعلان'
                                        : 'Ad cancelled')
                                    : (ad.status == BoardAdStatus.completed ||
                                            ad.status == BoardAdStatus.expired ||
                                            ad.isExpiredAt() ||
                                            isLinkedClosed
                                        ? (isAr
                                            ? 'تم إغلاق الإعلان'
                                            : 'Listing closed')
                                        : (isAr
                                            ? 'لا توجد عروض واردة بعد · اضغط للعرض'
                                            : 'No offers yet · Tap to inspect')))),
                        style: AppTypography.label(
                          color: offersCount > 0
                              ? AppColors.teal
                              : AppColors.textSecondary,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (offersCount > 0)
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.teal,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Page 64: العروض على طلبك (Offers on your Ad)
class BoardAdOffersScreen extends StatefulWidget {
  const BoardAdOffersScreen({super.key, this.ad});

  final BoardAdModel? ad;

  @override
  State<BoardAdOffersScreen> createState() => _BoardAdOffersScreenState();
}

class _BoardAdOffersScreenState extends State<BoardAdOffersScreen> {
  bool _accepted = false;
  String _selectedDriverName = 'جاسم الكواري';
  String _selectedDriverPhone = '5523 4567';
  String? _selectedDriverId;
  bool _isResponding = false;

  Future<void> _rejectOffer(
    BuildContext context,
    BoardOfferModel offer,
    String routeText,
    bool isAr,
  ) async {
    if (_isResponding || widget.ad == null) return;
    final boardProvider = Provider.of<BoardProvider?>(context, listen: false);
    final authProvider = Provider.of<AuthProvider?>(context, listen: false);
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _isResponding = true);
    final ok = await boardProvider?.respondToOffer(
          adId: widget.ad!.id,
          offerId: offer.id,
          status: 'rejected',
          offererId: offer.driverId,
          adTitle: routeText,
          responderName: authProvider?.user.fullName,
        ) ??
        false;
    if (!mounted) return;
    setState(() => _isResponding = false);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (isAr
                  ? 'تم رفض عرض ${offer.driverName}'
                  : 'Declined offer from ${offer.driverName}')
              : (boardProvider?.lastError ??
                  (isAr ? 'تعذّر تحديث حالة العرض' : 'Failed to update offer')),
        ),
        backgroundColor: ok ? AppColors.navy : AppColors.danger,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _confirmSelection(
    BuildContext context,
    String driverName,
    String driverPhone,
    int price,
    String time, {
    String? offerId,
    String? offererId,
    String? routeText,
  }) {
    final settings = Provider.of<SettingsProvider?>(context, listen: false);
    final isAr = settings?.isArabic ?? context.isArabic;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimens.radiusBottomSheet),
        ),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(AppDimens.space24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isAr ? 'اعتماد عرض $driverName؟' : 'Accept offer from $driverName?',
              style: AppTypography.title(),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isAr ? 'السعر المتفق عليه' : 'Agreed Price',
                  style: AppTypography.bodySecondary(),
                ),
                Text(
                  '$price ${isAr ? "ر.س" : "SAR"}',
                  style: AppTypography.title(color: AppColors.navy),
                ),
              ],
            ),
            const Divider(height: 16, color: AppColors.slateBorder),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isAr ? 'الموعد' : 'Schedule',
                  style: AppTypography.bodySecondary(),
                ),
                Text(
                  time,
                  style: AppTypography.body(color: AppColors.navy)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.slateBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.slateBorder),
              ),
              child: Text(
                driverPhone.trim().isNotEmpty
                    ? (isAr
                        ? 'سيتم إغلاق باقي العروض ومشاركة رقم $driverName للتواصل المباشر.'
                        : 'Other offers will close and $driverName\'s phone will be shared.')
                    : (isAr
                        ? 'سيتم إغلاق باقي العروض وفتح المحادثة المباشرة مع $driverName.'
                        : 'Other offers will close and direct chat with $driverName will remain active.'),
                style: AppTypography.bodySmall(),
              ),
            ),
            const SizedBox(height: 16),
            MashwarButton(
              key: const ValueKey('board_offers_confirm_accept_btn'),
              text: isAr ? 'تأكيد الاختيار' : 'Confirm Selection',
              onPressed: () async {
                final boardProvider =
                    Provider.of<BoardProvider?>(context, listen: false);
                final authProvider =
                    Provider.of<AuthProvider?>(context, listen: false);
                final messenger = ScaffoldMessenger.maybeOf(context);
                bool ok = true;
                if (widget.ad != null && boardProvider != null) {
                  if (offerId != null && offerId.trim().isNotEmpty) {
                    ok = await boardProvider.respondToOffer(
                      adId: widget.ad!.id,
                      offerId: offerId.trim(),
                      status: 'accepted',
                      offererId: offererId,
                      adTitle: routeText ?? widget.ad!.route,
                      responderName: authProvider?.user.fullName,
                      acceptedPrice: price,
                    );
                  } else {
                    ok = await boardProvider.acceptOfferOnMyAd(
                      widget.ad!.id,
                      acceptedPrice: price,
                      providerName: driverName,
                      offererId: offererId,
                      responderName: authProvider?.user.fullName,
                    );
                  }
                }
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                }
                if (!mounted) return;
                if (!ok) {
                  messenger?.showSnackBar(
                    SnackBar(
                      content: Text(
                        boardProvider?.lastError ??
                            (isAr
                                ? 'تعذّر اعتماد العرض. حاول مرة أخرى.'
                                : 'Failed to accept offer. Please retry.'),
                      ),
                      backgroundColor: AppColors.danger,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                  return;
                }
                setState(() {
                  _selectedDriverName = driverName;
                  _selectedDriverPhone = driverPhone;
                  _selectedDriverId = offererId;
                  _accepted = true;
                });
              },
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                isAr ? 'رجوع' : 'Back',
                style: AppTypography.label(color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider?>(context);
    final isAr = settings?.isArabic ?? context.isArabic;
    final boardProvider = Provider.of<BoardProvider?>(context);
    final authProvider = Provider.of<AuthProvider?>(context);
    final currentUid = authProvider?.user.id.trim() ?? '';

    BoardAdModel? liveAd = widget.ad;
    if (widget.ad != null && boardProvider != null) {
      final targetId = widget.ad!.id;
      for (final candidate in [
        ...boardProvider.myAds,
        ...boardProvider.allAds,
        ...boardProvider.mySentOffers,
      ]) {
        if (candidate.id == targetId) {
          liveAd = candidate;
          break;
        }
      }
    }

    final fromCity = liveAd?.fromCity ?? 'الرياض';
    final toCity = liveAd?.toCity ?? 'الدمام';
    final routeText = context.trRoute('$fromCity ← $toCity');
    final budgetPrice = liveAd?.priceOrBudget ?? 80;
    final isMatched = liveAd != null && liveAd.status == BoardAdStatus.matched;
    final isCompleted =
        liveAd != null && liveAd.status == BoardAdStatus.completed;
    final isCancelled =
        liveAd != null && liveAd.status == BoardAdStatus.cancelled;
    final isExpired = liveAd != null &&
        !isCancelled &&
        (liveAd.status == BoardAdStatus.expired ||
            liveAd.isExpiredAt() ||
            (boardProvider != null &&
                boardProvider.isLinkedCatalogClosed(liveAd) &&
                !isMatched &&
                !isCompleted));
    final isAuthor = liveAd != null &&
        ((liveAd.authorId != null && liveAd.authorId!.trim().isNotEmpty)
            ? liveAd.isOwnedBy(currentUid)
            : (boardProvider?.myAds.any((m) => m.id == liveAd!.id) ?? true));
    final canCompleteMatched = isMatched &&
        (isAuthor ||
            (currentUid.isNotEmpty &&
                liveAd.acceptedOffererId?.trim() == currentUid));

    if (_accepted) {
      return Scaffold(
        backgroundColor: AppColors.slateBg,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.space24),
              child: Container(
                padding: const EdgeInsets.all(AppDimens.space24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppDimens.radiusCard),
                  border: Border.all(color: AppColors.slateBorder),
                ),
                child: MashwarFadeSlideIn(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.tealSurface,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.teal.withValues(alpha: 0.35),
                          ),
                        ),
                        child: const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.teal,
                          size: 50,
                        ),
                      ),
                      const SizedBox(height: 12),
                      MashwarBadge(
                        type: isCompleted
                            ? BadgeType.verified
                            : BadgeType.confirmed,
                        customLabel: isCompleted
                            ? (isAr ? 'مكتمل' : 'Completed')
                            : (isAr ? 'متطابق' : 'Matched'),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isAr
                            ? 'اتفقت مع $_selectedDriverName'
                            : 'Agreed with $_selectedDriverName',
                        style: AppTypography.largeTitle(),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _selectedDriverPhone.trim().isNotEmpty
                            ? (isAr
                                ? 'رقمه: $_selectedDriverPhone · المسار: $routeText'
                                : 'Phone: $_selectedDriverPhone · Route: $routeText')
                            : (isAr
                                ? 'المسار: $routeText'
                                : 'Route: $routeText'),
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySecondary(),
                      ),
                      const SizedBox(height: 24),
                      if (!isCompleted &&
                          liveAd != null &&
                          boardProvider != null) ...[
                        MashwarButton(
                          key: const ValueKey('board_complete_matched_btn'),
                          text: isAr ? 'تم التنفيذ' : 'Mark Completed',
                          isLoading: _isResponding,
                          icon: const Icon(
                            Icons.task_alt_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          onPressed: () async {
                            final adRef = liveAd!;
                            final messenger =
                                ScaffoldMessenger.maybeOf(context);
                            setState(() => _isResponding = true);
                            final ok = await boardProvider.completeMatchedAd(
                              adRef.id,
                              peerUserId:
                                  _selectedDriverId ?? adRef.acceptedOffererId,
                              adTitle: routeText,
                            );
                            if (!mounted) return;
                            setState(() => _isResponding = false);
                            messenger?.showSnackBar(
                              SnackBar(
                                content: Text(
                                  ok
                                      ? (isAr
                                          ? 'تم تأكيد تنفيذ الاتفاق ونقله للسجل للطرفين'
                                          : 'Deal marked completed for both parties')
                                      : (boardProvider.lastError ??
                                          (isAr
                                              ? 'تعذّر إتمام الاتفاق'
                                              : 'Failed to complete deal')),
                                ),
                                backgroundColor:
                                    ok ? AppColors.teal : AppColors.danger,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (_selectedDriverPhone.trim().isNotEmpty) ...[
                        MashwarButton(
                          key: const ValueKey('board_accepted_call_btn'),
                          text: isAr
                              ? 'اتصل بـ $_selectedDriverName'
                              : 'Call $_selectedDriverName',
                          icon: const Icon(
                            Icons.phone_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          onPressed: () => _dialBoardContactPhone(
                            context,
                            _selectedDriverPhone,
                            isAr,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      MashwarButton(
                        text: isAr ? 'محادثة مباشرة' : 'Open Chat',
                        variant: _selectedDriverPhone.trim().isNotEmpty
                            ? MashwarButtonVariant.secondary
                            : MashwarButtonVariant.primary,
                        icon: Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: _selectedDriverPhone.trim().isNotEmpty
                              ? AppColors.navy
                              : Colors.white,
                          size: 18,
                        ),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ChatScreen(
                                driverName: _selectedDriverName,
                                driverCar: isAr
                                    ? 'اتفاق عبر اللوحة'
                                    : 'Board Agreement',
                                driverPhone:
                                    _selectedDriverPhone.trim().isNotEmpty
                                        ? _selectedDriverPhone.trim()
                                        : null,
                                tripRoute: routeText,
                                recipientId: _selectedDriverId,
                                contextType: 'board',
                                contextId: widget.ad?.id,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      MashwarButton(
                        text: isAr
                            ? 'عرض المسار على الخريطة داخل التطبيق'
                            : 'View Route Map In-App',
                        variant: MashwarButtonVariant.secondary,
                        icon: const Icon(
                          Icons.map_outlined,
                          color: AppColors.teal,
                          size: 18,
                        ),
                        onPressed: () => _openBoardRouteInGoogleMaps(
                          context,
                          fromCity: fromCity,
                          toCity: toCity,
                          stopoverCity: widget.ad?.stopoverCity,
                          isAr: isAr,
                        ),
                      ),
                      if (widget.ad != null) ...[
                        const SizedBox(height: 10),
                        TextButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    ServiceEscrowScreen(ad: widget.ad),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.verified_user_outlined,
                            size: 16,
                            color: AppColors.teal,
                          ),
                          label: Text(
                            isAr
                                ? 'التسوية المباشرة وكود التسليم OTP'
                                : 'Direct Settlement & Handover OTP',
                            style: AppTypography.label(color: AppColors.teal)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(
                          isAr ? 'العودة للإعلانات' : 'Back to Ads',
                          style: AppTypography.label(color: AppColors.navy)
                              .copyWith(fontWeight: FontWeight.w700),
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

    final headerParts = routeText.split(RegExp(r'\s*[←→]\s*'));
    final headerFrom = headerParts.isNotEmpty ? headerParts.first : routeText;
    final headerTo = headerParts.length > 1 ? headerParts.last : routeText;

    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? _kExtraCanvasDark
          : _kExtraCanvasLight,
      appBar: AppBar(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? _kExtraSurfaceDark
            : _kExtraSurfaceLight,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leadingWidth: 56,
        leading: _buildHarmonizedBackBtn(
          context,
          tooltip: isAr ? 'رجوع' : 'Back',
        ),
        title: Text(
          isAr ? 'العروض على طلبك' : 'Offers on your Request',
          style: AppTypography.title(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white
                : _kExtraNavy,
          ).copyWith(fontSize: 17.5, fontWeight: FontWeight.w800),
        ),
        actions: [
          if (liveAd != null && isAuthor && !isCompleted && !isCancelled)
            IconButton(
              key: const ValueKey('board_offers_cancel_ad_btn'),
              tooltip: isAr ? 'إلغاء الإعلان' : 'Cancel Ad',
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.danger,
              ),
              onPressed: () async {
                final bp = Provider.of<BoardProvider?>(context, listen: false);
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (dlgCtx) => AlertDialog(
                    title: Text(isAr ? 'إلغاء الإعلان؟' : 'Cancel Ad?'),
                    content: Text(
                      isAr
                          ? 'سيتم إلغاء هذا الإعلان وإغلاق أي عروض معلقة عليه.'
                          : 'This ad will be cancelled and any pending offers will be closed.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dlgCtx).pop(false),
                        child: Text(isAr ? 'تراجع' : 'Keep'),
                      ),
                      TextButton(
                        key: const ValueKey('confirm_board_offers_cancel_btn'),
                        onPressed: () => Navigator.of(dlgCtx).pop(true),
                        child: Text(
                          isAr ? 'تأكيد الإلغاء' : 'Cancel Ad',
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
                if (confirmed != true || !context.mounted) return;
                await bp?.cancelMyAd(liveAd!.id);
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              },
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MashwarFadeSlideIn(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(
                          AppDimens.radiusCard,
                        ),
                        border: Border.all(color: AppColors.slateBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: MashwarRouteTimeline(
                                  from: headerFrom,
                                  to: headerTo,
                                  compact: true,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.tealSurface,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  isAr
                                      ? 'ميزانيتك $budgetPrice ر.س'
                                      : 'Budget $budgetPrice SAR',
                                  style: AppTypography.label(
                                    color: AppColors.teal,
                                  ).copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (widget.ad != null)
                                Expanded(
                                  child: Text(
                                    widget.ad!.timeText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.label(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              OutlinedButton.icon(
                                key: const ValueKey(
                                  'board_offers_open_gmaps_btn',
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.navy,
                                  side: const BorderSide(
                                    color: AppColors.slateBorder,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: () => _openBoardRouteInGoogleMaps(
                                  context,
                                  fromCity: fromCity,
                                  toCity: toCity,
                                  stopoverCity: widget.ad?.stopoverCity,
                                  isAr: isAr,
                                ),
                                icon: const Icon(
                                  Icons.map_outlined,
                                  size: 15,
                                  color: AppColors.teal,
                                ),
                                label: Text(
                                  isAr
                                      ? 'عرض المسار داخل التطبيق'
                                      : 'View Map In-App',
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
                  ),
                  const SizedBox(height: 12),
                  if (isMatched || isCompleted || isCancelled || isExpired) ...[
                    Container(
                      key: const ValueKey('board_offers_status_banner'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: (isCancelled || isExpired)
                            ? AppColors.dangerBg
                            : AppColors.tealSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: (isCancelled || isExpired)
                              ? AppColors.danger.withValues(alpha: 0.35)
                              : AppColors.teal.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              MashwarBadge(
                                type: (isCancelled || isExpired)
                                    ? BadgeType.rejected
                                    : (isCompleted
                                        ? BadgeType.verified
                                        : BadgeType.confirmed),
                                customLabel: isCancelled
                                    ? (isAr ? 'ملغي' : 'Cancelled')
                                    : (isExpired
                                        ? (isAr ? 'منتهي الصلاحية' : 'Expired')
                                        : (isCompleted
                                            ? (isAr ? 'مكتمل' : 'Completed')
                                            : (isAr ? 'متطابق' : 'Matched'))),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isCancelled
                                      ? (isAr
                                          ? 'تم إلغاء هذا الإعلان وإيقاف استقبال العروض'
                                          : 'This ad was cancelled and no longer accepts offers')
                                      : isExpired
                                          ? (isAr
                                              ? 'انتهت صلاحية هذا الإعلان وتم إيقاف استقبال العروض'
                                              : 'This ad has expired and no longer accepts offers')
                                          : isCompleted
                                              ? (isAr
                                                  ? 'تم إتمام هذا الاتفاق بنجاح للطرفين'
                                                  : 'This agreement has been completed for both parties')
                                              : (isAr
                                                  ? 'تم التطابق${liveAd.acceptedOffererName != null && liveAd.acceptedOffererName!.trim().isNotEmpty ? " مع ${liveAd.acceptedOffererName}" : ""} — أتم التنفيذ بعد التسليم'
                                                  : 'Matched${liveAd.acceptedOffererName != null && liveAd.acceptedOffererName!.trim().isNotEmpty ? " with ${liveAd.acceptedOffererName}" : ""} — mark completed after handover'),
                                  style: AppTypography.bodySmall(
                                    color: AppColors.navy,
                                  ).copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          if (canCompleteMatched && boardProvider != null) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              alignment: WrapAlignment.end,
                              children: [
                                OutlinedButton.icon(
                                  key: const ValueKey(
                                    'board_offers_matched_chat_btn',
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.navy,
                                    backgroundColor: Colors.white,
                                    side: const BorderSide(
                                      color: AppColors.slateBorder,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () {
                                    final adRef = liveAd!;
                                    final peerName = isAuthor
                                        ? (adRef.acceptedOffererName ??
                                            (isAr ? 'المنفذ' : 'Provider'))
                                        : adRef.authorName;
                                    final peerId = isAuthor
                                        ? adRef.acceptedOffererId
                                        : adRef.authorId;
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => ChatScreen(
                                          driverName: peerName,
                                          driverCar: adRef.displaySubTag(isAr),
                                          tripRoute: routeText,
                                          recipientId: peerId,
                                          contextType: 'board',
                                          contextId: adRef.id,
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 15,
                                  ),
                                  label: Text(isAr ? 'محادثة' : 'Chat'),
                                ),
                                ElevatedButton.icon(
                                  key: const ValueKey(
                                    'board_offers_mark_completed_btn',
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.navy,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    visualDensity: VisualDensity.compact,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: _isResponding
                                      ? null
                                      : () async {
                                          final adRef = liveAd!;
                                          final messenger =
                                              ScaffoldMessenger.maybeOf(
                                                context,
                                              );
                                          setState(() => _isResponding = true);
                                          final ok = await boardProvider
                                              .completeMatchedAd(
                                            adRef.id,
                                            peerUserId: isAuthor
                                                ? adRef.acceptedOffererId
                                                : adRef.authorId,
                                            adTitle: routeText,
                                          );
                                          if (!mounted) return;
                                          setState(() => _isResponding = false);
                                          messenger?.showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                ok
                                                    ? (isAr
                                                        ? 'تم تأكيد التنفيذ ونقل الإعلان للسجل للطرفين'
                                                        : 'Marked completed and moved to Past for both parties')
                                                    : (boardProvider.lastError ??
                                                        (isAr
                                                            ? 'تعذّر إتمام الاتفاق'
                                                            : 'Failed to complete deal')),
                                              ),
                                              backgroundColor: ok
                                                  ? AppColors.teal
                                                  : AppColors.danger,
                                              behavior:
                                                  SnackBarBehavior.floating,
                                            ),
                                          );
                                        },
                                  icon: const Icon(
                                    Icons.task_alt_rounded,
                                    size: 15,
                                  ),
                                  label: Text(
                                    isAr ? 'تم التنفيذ' : 'Mark Completed',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ] else
                    const SizedBox(height: 4),
                  Expanded(
                    child: (widget.ad != null &&
                            Provider.of<BoardProvider?>(context) != null &&
                            (AppEnvironment.isFirebaseRuntimeActive ||
                                !AppEnvironment.useDevMocks ||
                                Provider.of<BoardProvider?>(context)!
                                    .offersForAd(widget.ad!.id)
                                    .isNotEmpty))
                        ? Builder(
                            builder: (context) {
                              final boardProvider =
                                  Provider.of<BoardProvider>(context);
                              return StreamBuilder<List<BoardOfferModel>>(
                                stream: boardProvider
                                    .streamOffersForAd(widget.ad!.id),
                                initialData:
                                    boardProvider.offersForAd(widget.ad!.id),
                                builder: (context, snapshot) {
                                  if (snapshot.connectionState ==
                                          ConnectionState.waiting &&
                                      (snapshot.data == null ||
                                          snapshot.data!.isEmpty)) {
                                    return const MashwarListSkeleton(
                                      key: ValueKey(
                                        'board_offers_loading_skeleton',
                                      ),
                                      count: 3,
                                      lines: 2,
                                    );
                                  }
                                  final liveOffers =
                                      snapshot.data ?? const <BoardOfferModel>[];
                                  if (liveOffers.isEmpty) {
                                    return Center(
                                      child: Container(
                                        padding: const EdgeInsets.all(24),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            AppDimens.radiusCard,
                                          ),
                                          border: Border.all(
                                            color: AppColors.slateBorder,
                                          ),
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.local_offer_outlined,
                                              size: 40,
                                              color: AppColors.teal,
                                            ),
                                            const SizedBox(height: 12),
                                            Text(
                                              isAr
                                                  ? 'لا توجد عروض واردة بعد'
                                                  : 'No offers received yet',
                                              textAlign: TextAlign.center,
                                              style: AppTypography.title()
                                                  .copyWith(fontSize: 16),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              isAr
                                                  ? 'ستظهر هنا عروض المسافرين والمنفّذين الموثّقين على هذا المسار فور وصولها.'
                                                  : 'Offers from verified travelers and providers on this corridor will appear here automatically.',
                                              textAlign: TextAlign.center,
                                              style:
                                                  AppTypography.bodySecondary(),
                                            ),
                                            const SizedBox(height: 16),
                                            MashwarButton(
                                              text: isAr
                                                  ? 'تحديث العروض'
                                                  : 'Refresh Offers',
                                              variant: MashwarButtonVariant
                                                  .secondary,
                                              onPressed: () {
                                                boardProvider.loadOffersForAd(
                                                  widget.ad!.id,
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }
                                  return ListView.separated(
                                    itemCount: liveOffers.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(height: 10),
                                    itemBuilder: (ctx, idx) {
                                      final offer = liveOffers[idx];
                                      final statusLabel = offer.isAccepted
                                          ? (isAr ? 'مقبول' : 'Accepted')
                                          : offer.isRejected
                                              ? (isAr ? 'مرفوض' : 'Declined')
                                              : offer.isWithdrawn
                                                  ? (isAr
                                                      ? 'مسحوب'
                                                      : 'Withdrawn')
                                                  : (isAr
                                                      ? 'قيد المراجعة'
                                                      : 'Pending');
                                      final offerPhone =
                                          offer.driverPhone?.trim() ?? '';
                                      return _buildOfferCard(
                                        context: context,
                                        driverName: offer.driverName,
                                        driverId: offer.driverId,
                                        driverPhone: offerPhone,
                                        stats:
                                            '★ ${offer.driverRating.toStringAsFixed(1)} · $statusLabel',
                                        note: offer.note,
                                        status: offer.status,
                                        price: offer.price,
                                        time: offer.timeText,
                                        routeText: routeText,
                                        onSelect: (offer.isPending &&
                                                !isMatched &&
                                                !isCompleted &&
                                                !isExpired)
                                            ? () => _confirmSelection(
                                                  context,
                                                  offer.driverName,
                                                  offerPhone,
                                                  offer.price,
                                                  offer.timeText,
                                                  offerId: offer.id,
                                                  offererId: offer.driverId,
                                                  routeText: routeText,
                                                )
                                            : null,
                                        onReject: (offer.isPending &&
                                                !isMatched &&
                                                !isCompleted &&
                                                !isExpired)
                                            ? () => _rejectOffer(
                                                  context,
                                                  offer,
                                                  routeText,
                                                  isAr,
                                                )
                                            : null,
                                        isAr: isAr,
                                      );
                                    },
                                  );
                                },
                              );
                            },
                          )
                        : ListView(
                            children: [
                              _buildOfferCard(
                                context: context,
                                driverName: 'جاسم الكواري',
                                driverPhone: '5523 4567',
                                stats: isAr
                                    ? '14 رحلة · ★ 4.9'
                                    : '14 rides · ★ 4.9',
                                price: (budgetPrice - 5).clamp(20, 9999),
                                time: isAr ? 'الجمعة 1:15 م' : 'Fri 1:15 PM',
                                routeText: routeText,
                                onSelect: () => _confirmSelection(
                                  context,
                                  'جاسم الكواري',
                                  '5523 4567',
                                  (budgetPrice - 5).clamp(20, 9999),
                                  isAr ? 'الجمعة 1:15 م' : 'Fri 1:15 PM',
                                ),
                                isAr: isAr,
                              ),
                              const SizedBox(height: 10),
                              _buildOfferCard(
                                context: context,
                                driverName: 'علي الهاجري',
                                driverPhone: '6612 3456',
                                stats: isAr
                                    ? '6 رحلات · ★ 4.8'
                                    : '6 rides · ★ 4.8',
                                price: budgetPrice,
                                time: isAr ? 'الجمعة 2:00 م' : 'Fri 2:00 PM',
                                routeText: routeText,
                                onSelect: () => _confirmSelection(
                                  context,
                                  'علي الهاجري',
                                  '6612 3456',
                                  budgetPrice,
                                  isAr ? 'الجمعة 2:00 م' : 'Fri 2:00 PM',
                                ),
                                isAr: isAr,
                              ),
                              const SizedBox(height: 10),
                              _buildOfferCard(
                                context: context,
                                driverName: 'آمنة السويدي',
                                driverPhone: '7710 2345',
                                stats: isAr
                                    ? '9 رحلات · ★ 4.9'
                                    : '9 rides · ★ 4.9',
                                price: budgetPrice + 5,
                                time: isAr ? 'الجمعة 12:30 م' : 'Fri 12:30 PM',
                                routeText: routeText,
                                onSelect: () => _confirmSelection(
                                  context,
                                  'آمنة السويدي',
                                  '7710 2345',
                                  budgetPrice + 5,
                                  isAr ? 'الجمعة 12:30 م' : 'Fri 12:30 PM',
                                ),
                                isAr: isAr,
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOfferCard({
    required BuildContext context,
    required String driverName,
    String? driverId,
    required String driverPhone,
    required String stats,
    String? note,
    String status = 'pending',
    required int price,
    required String time,
    required String routeText,
    required VoidCallback? onSelect,
    VoidCallback? onReject,
    required bool isAr,
    bool isVerified = false,
  }) {
    return MashwarFadeSlideIn(
      offsetY: 10,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppDimens.radiusCard),
          border: Border.all(
            color: status == 'accepted'
                ? AppColors.teal
                : AppColors.slateBorder,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                MashwarUserAvatar(
                  avatarUrl: null,
                  fullName: driverName,
                  size: 46,
                  borderWidth: 1.5,
                  borderColor: AppColors.slateBorder,
                  autoCommunityPortrait: true,
                  showVerifiedBadge: isVerified,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        driverName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.body(color: AppColors.navy)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(stats, style: AppTypography.bodySecondary()),
                      Text(
                        time,
                        style: AppTypography.bodySmall(color: AppColors.navy),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$price ${isAr ? "ر.س" : "SAR"}',
                  style: AppTypography.title(color: AppColors.navy),
                ),
              ],
            ),
            if (note != null && note.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.slateBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.slateBorder),
                ),
                child: Text(
                  note.trim(),
                  style: AppTypography.bodySmall(color: AppColors.navy),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (driverPhone.trim().isNotEmpty)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.phone_in_talk_rounded,
                      size: 18,
                      color: AppColors.teal,
                    ),
                    tooltip: isAr ? 'اتصال' : 'Call',
                    onPressed: () =>
                        _dialBoardContactPhone(context, driverPhone, isAr),
                  ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 18,
                    color: AppColors.navy,
                  ),
                  tooltip: isAr ? 'محادثة' : 'Chat',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(
                          driverName: driverName,
                          driverCar: stats,
                          driverPhone: driverPhone.trim().isNotEmpty
                              ? driverPhone.trim()
                              : null,
                          tripRoute: routeText,
                          recipientId: driverId,
                          contextType: 'board',
                          contextId: widget.ad?.id,
                        ),
                      ),
                    );
                  },
                ),
                if (onReject != null) ...[
                  const SizedBox(width: 4),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: BorderSide(
                        color: AppColors.danger.withValues(alpha: 0.45),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: onReject,
                    child: Text(isAr ? 'رفض' : 'Decline'),
                  ),
                ],
                if (onSelect != null) ...[
                  const SizedBox(width: 6),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: onSelect,
                    child: Text(isAr ? 'قبول' : 'Accept'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Page 66: تغيير موعد الرحلة (Reschedule Ride by Driver)
class RescheduleRideScreen extends StatefulWidget {
  const RescheduleRideScreen({super.key, this.ride});

  final RideModel? ride;

  @override
  State<RescheduleRideScreen> createState() => _RescheduleRideScreenState();
}

class _RescheduleRideScreenState extends State<RescheduleRideScreen> {
  int _state = 0; // 0: بانتظار قرارك / اختيار الموعد, 1: تمت الموافقة/التحديث, 2: اتلغى حجزك
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  String? _savedScheduleLabel;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.ride?.departureAt?.toLocal() ??
        DateTime.now().add(const Duration(hours: 2));
    _selectedDate = DateTime(initial.year, initial.month, initial.day);
    _selectedTime = TimeOfDay(hour: initial.hour, minute: initial.minute);
  }

  String _formatDateIso(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatDateDisplay(DateTime date, bool isAr) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    if (date == today) return isAr ? 'اليوم (${_formatDateIso(date)})' : 'Today (${_formatDateIso(date)})';
    if (date == tomorrow) return isAr ? 'غداً (${_formatDateIso(date)})' : 'Tomorrow (${_formatDateIso(date)})';
    return _formatDateIso(date);
  }

  String _formatTimeLabel(TimeOfDay t, bool isAr) {
    final hour12 = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final min = t.minute.toString().padLeft(2, '0');
    final isPm = t.period == DayPeriod.pm;
    if (isAr) {
      return '$hour12:$min ${isPm ? "م" : "ص"}';
    }
    return '$hour12:$min ${isPm ? "PM" : "AM"}';
  }

  DateTime _combinedDepartureAt() {
    return DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );
  }

  Future<void> _pickDate(bool isAr) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = _selectedDate.isBefore(today) ? today : _selectedDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: today.add(const Duration(days: 90)),
      helpText: isAr ? 'اختر تاريخ الانطلاق الجديد' : 'Select New Departure Date',
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _pickTime(bool isAr) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      helpText: isAr ? 'اختر وقت الانطلاق الجديد' : 'Select New Departure Time',
    );
    if (picked != null && mounted) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _submitDriverReschedule(
    BuildContext context,
    RidesProvider? ridesProvider,
    RideModel targetRide,
    bool isAr,
  ) async {
    if (_isSaving) return;
    final combined = _combinedDepartureAt();
    final now = DateTime.now();
    if (combined.isBefore(now.subtract(const Duration(minutes: 1)))) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'يرجى اختيار تاريخ ووقت مستقبلي للرحلة'
                : 'Please choose a future departure date and time',
          ),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final newDate = _formatDateIso(_selectedDate);
    final newTime = _formatTimeLabel(_selectedTime, isAr);

    setState(() => _isSaving = true);
    ridesProvider?.rescheduleRide(
      rideId: targetRide.id,
      newDate: newDate,
      newTime: newTime,
      departureAt: combined,
    );
    if (!mounted) return;
    setState(() {
      _isSaving = false;
      _savedScheduleLabel = '$newDate · $newTime';
      _state = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider?>(context);
    final isAr = settings?.isArabic ?? context.isArabic;
    final ridesProvider = Provider.of<RidesProvider?>(context);
    final authProvider = Provider.of<AuthProvider?>(context);
    final currentUid = authProvider?.user.id.trim();
    final targetRide = widget.ride ?? ridesProvider?.activeBooking;
    final isDriverOwner = targetRide != null &&
        currentUid != null &&
        currentUid.isNotEmpty &&
        targetRide.driverId?.trim() == currentUid;
    final routeLabel = targetRide != null
        ? context.trRoute('${targetRide.fromCity} ← ${targetRide.toCity}')
        : (isAr ? 'الرياض ← الدمام' : 'Riyadh → Dammam');

    if (_state == 1) {
      final scheduleText = _savedScheduleLabel ??
          (targetRide != null
              ? '${targetRide.departureDate} · ${targetRide.departureTime}'
              : (isAr ? 'الجمعة 9:00 ص' : 'Fri 9:00 AM'));
      return Scaffold(
        backgroundColor: AppColors.slateBg,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.space24),
              child: Container(
                padding: const EdgeInsets.all(AppDimens.space24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppDimens.radiusCard),
                  border: Border.all(color: AppColors.slateBorder),
                ),
                child: MashwarFadeSlideIn(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.teal,
                        size: 58,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        isAr ? 'تم تحديث موعد الرحلة' : 'Schedule Updated',
                        style: AppTypography.largeTitle(),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isDriverOwner
                            ? (isAr
                                ? 'تم حفظ الموعد الجديد ($scheduleText) وإرسال إشعار لجميع الركاب المؤكدين.'
                                : 'New departure saved ($scheduleText) and all booked passengers have been notified.')
                            : (isAr
                                ? 'تم تأكيد استمرار حجزك على الموعد الجديد ($scheduleText).'
                                : 'Your booking is confirmed for the updated schedule ($scheduleText).'),
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySecondary(),
                      ),
                      const SizedBox(height: 24),
                      MashwarButton(
                        text: isDriverOwner
                            ? (isAr ? 'العودة لرحلاتي' : 'Back to My Rides')
                            : (isAr ? 'عرض الحجز' : 'View Booking'),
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

    if (_state == 2) {
      return Scaffold(
        backgroundColor: AppColors.slateBg,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.space24),
              child: Container(
                padding: const EdgeInsets.all(AppDimens.space24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppDimens.radiusCard),
                  border: Border.all(color: AppColors.slateBorder),
                ),
                child: MashwarFadeSlideIn(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.teal,
                        size: 58,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        isAr ? 'تم إلغاء حجزك' : 'Booking Cancelled',
                        style: AppTypography.largeTitle(),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isAr
                            ? 'لا يوجد أي أثر على معدل إلغائك لأن السائق هو من عدّل الموعد.'
                            : 'Zero impact on cancellation rate because driver rescheduled.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySecondary(),
                      ),
                      const SizedBox(height: 24),
                      MashwarButton(
                        text: isAr ? 'ابحث عن رحلة أخرى' : 'Search Other Rides',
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

    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? _kExtraCanvasDark
          : _kExtraCanvasLight,
      appBar: AppBar(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? _kExtraSurfaceDark
            : _kExtraSurfaceLight,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leadingWidth: 56,
        leading: _buildHarmonizedBackBtn(
          context,
          tooltip: isAr ? 'رجوع' : 'Back',
        ),
        title: Text(
          isDriverOwner
              ? (isAr ? 'تعديل موعد الرحلة' : 'Reschedule Ride')
              : (isAr ? 'تغيير موعد الرحلة' : 'Ride Rescheduled'),
          style: AppTypography.title(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white
                : _kExtraNavy,
          ).copyWith(fontSize: 17.5, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(AppDimens.space24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 48).clamp(0.0, 2000.0),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: MashwarFadeSlideIn(
                    child: isDriverOwner
                        ? _buildDriverRescheduleBody(
                            context,
                            ridesProvider,
                            targetRide,
                            routeLabel,
                            isAr,
                          )
                        : _buildPassengerRescheduleBody(
                            context,
                            targetRide,
                            routeLabel,
                            isAr,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDriverRescheduleBody(
    BuildContext context,
    RidesProvider? ridesProvider,
    RideModel targetRide,
    String routeLabel,
    bool isAr,
  ) {
    final dateDisplay = _formatDateDisplay(_selectedDate, isAr);
    final timeDisplay = _formatTimeLabel(_selectedTime, isAr);

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.infoBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.info.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.notifications_active_outlined,
                    color: AppColors.info,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isAr
                          ? 'سيتم إشعار جميع الركاب المحجوزين فوراً بالموعد الجديد مع إمكانية الإلغاء المجاني.'
                          : 'All booked passengers will be notified immediately and may confirm or cancel penalty-free.',
                      style: AppTypography.body(color: AppColors.navy)
                          .copyWith(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppDimens.radiusCard),
                border: Border.all(color: AppColors.slateBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildRow(isAr ? 'الرحلة' : 'Route', routeLabel),
                  const Divider(height: 20, color: AppColors.slateBorder),
                  _buildRow(
                    isAr ? 'الموعد الحالي' : 'Current Schedule',
                    '${context.trDate(targetRide.departureDate)} · ${targetRide.departureTime}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              key: const ValueKey('driver_reschedule_picker_card'),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppDimens.radiusCard),
                border: Border.all(color: AppColors.teal.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isAr ? 'اختر الموعد الجديد للانطلاق' : 'Pick New Departure Schedule',
                    style: AppTypography.title().copyWith(fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    key: const ValueKey('driver_reschedule_date_btn'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _pickDate(isAr),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.slateBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.slateBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 18,
                            color: AppColors.navy,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAr ? 'التاريخ الجديد' : 'New Date',
                                  style: AppTypography.label(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                Text(
                                  dateDisplay,
                                  style: AppTypography.body(color: AppColors.navy)
                                      .copyWith(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.edit_calendar_rounded,
                            size: 18,
                            color: AppColors.teal,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    key: const ValueKey('driver_reschedule_time_btn'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _pickTime(isAr),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.slateBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.slateBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            size: 18,
                            color: AppColors.navy,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAr ? 'الوقت الجديد' : 'New Time',
                                  style: AppTypography.label(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                Text(
                                  timeDisplay,
                                  style: AppTypography.body(color: AppColors.navy)
                                      .copyWith(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.schedule_rounded,
                            size: 18,
                            color: AppColors.teal,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: MashwarButton(
            key: const ValueKey('driver_reschedule_save_btn'),
            text: isAr
                ? 'حفظ الموعد الجديد وإشعار الركاب'
                : 'Save New Time & Notify Passengers',
            isLoading: _isSaving,
            onPressed: () => _submitDriverReschedule(
              context,
              ridesProvider,
              targetRide,
              isAr,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPassengerRescheduleBody(
    BuildContext context,
    RideModel? targetRide,
    String routeLabel,
    bool isAr,
  ) {
    final updatedTimeLabel = targetRide != null
        ? '${context.trDate(targetRide.departureDate)} · ${targetRide.departureTime}'
        : (isAr ? 'الجمعة 9:00 ص' : 'Fri 9:00 AM');
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.warningBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                isAr
                    ? 'قام السائق بتحديث موعد الانطلاق. يرجى التأكيد أو الإلغاء مجاناً.'
                    : 'Driver updated departure time. Confirm or cancel free of charge.',
                style: AppTypography.body(color: AppColors.navy)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppDimens.radiusCard),
                border: Border.all(color: AppColors.slateBorder),
              ),
              child: Column(
                children: [
                  _buildRow(isAr ? 'الرحلة' : 'Route', routeLabel),
                  const Divider(height: 20, color: AppColors.slateBorder),
                  _buildRow(
                    isAr ? 'الموعد المحدّث' : 'Updated Time',
                    updatedTimeLabel,
                    isHighlighted: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isAr
                  ? 'إذا كان الموعد الجديد لا يناسبك يمكنك إلغاء حجزك دون أي أثر على حسابك.'
                  : 'If the new time does not suit you, cancel penalty-free.',
              style: AppTypography.label(color: AppColors.textSecondary),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MashwarButton(
                text: isAr ? 'وافق على الموعد الجديد' : 'Accept New Time',
                onPressed: () {
                  setState(() {
                    _savedScheduleLabel = updatedTimeLabel;
                    _state = 1;
                  });
                },
              ),
              const SizedBox(height: 10),
              MashwarButton(
                text: isAr ? 'ألغي حجزي' : 'Cancel My Booking',
                variant: MashwarButtonVariant.danger,
                onPressed: () {
                  Provider.of<RidesProvider?>(
                    context,
                    listen: false,
                  )?.cancelBooking();
                  setState(() => _state = 2);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRow(String label, String value, {bool isHighlighted = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTypography.bodySecondary()),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppTypography.body(
              color: isHighlighted ? AppColors.teal : AppColors.navy,
            ).copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
