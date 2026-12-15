import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimens.dart';
import '../../core/constants/app_typography.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../core/widgets/mashwar_user_avatar.dart';
import '../../data/models/chat_message_model.dart';
import '../../state/auth_provider.dart';
import '../../state/chat_provider.dart';
import '../../state/settings_provider.dart';
import 'chat_screen.dart';

enum _InboxFilter { all, unread, rides, supply }

/// Real-time cross-account Messages / Conversations Inbox backed by [ChatProvider].
class MessagesInboxScreen extends StatefulWidget {
  const MessagesInboxScreen({
    super.key,
    this.embeddedInTab = false,
  });

  final bool embeddedInTab;

  @override
  State<MessagesInboxScreen> createState() => _MessagesInboxScreenState();
}

class _MessagesInboxScreenState extends State<MessagesInboxScreen> {
  // Unified Saudi Executive Design Tokens
  static const Color _lightCanvasBg = Color(0xFFF4F7FB);
  static const Color _darkCanvasBg = Color(0xFF0A1626);
  static const Color _royalNavy = Color(0xFF0A2240);
  static const Color _saudiGold = Color(0xFFF5A524);
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _darkSurface = Color(0xFF13263E);
  static const Color _lightBorder = Color(0xFFDCE4EE);
  static const Color _darkBorder = Color(0xFF213A58);
  static const Color _emerald = Color(0xFF0D9488);

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  _InboxFilter _selectedFilter = _InboxFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _formatTimestamp(DateTime ts, bool isAr) {
    final diff = DateTime.now().toUtc().difference(ts.toUtc());
    if (diff.inMinutes < 1) return isAr ? 'الآن' : 'Now';
    if (diff.inMinutes < 60) {
      return isAr ? 'منذ ${diff.inMinutes} د' : '${diff.inMinutes}m';
    }
    if (diff.inHours < 24) {
      return isAr ? 'منذ ${diff.inHours} س' : '${diff.inHours}h';
    }
    if (diff.inDays < 7) {
      return isAr ? 'منذ ${diff.inDays} ي' : '${diff.inDays}d';
    }
    final local = ts.toLocal();
    return '${local.month}/${local.day}';
  }

  String _contextBadgeLabel(String contextType, bool isAr) {
    switch (contextType.trim().toLowerCase()) {
      case 'board':
        return isAr ? 'رحلة' : 'Trip';
      case 'ride':
        return isAr ? 'رحلة' : 'Trip';
      case 'parcel':
        return isAr ? 'طرد' : 'Parcel';
      case 'worksite':
        return isAr ? 'توريد' : 'Supply';
      default:
        return isAr ? 'محادثة' : 'Chat';
    }
  }

  ({IconData icon, Color fg, Color bg}) _contextVisuals(
    String contextType,
    bool isDark,
  ) {
    switch (contextType.trim().toLowerCase()) {
      case 'ride':
      case 'board':
        return (
          icon: Icons.directions_car_filled_rounded,
          fg: isDark ? const Color(0xFF93C5FD) : _royalNavy,
          bg: isDark
              ? const Color(0xFF1D3B60)
              : const Color(0xFFEAF1F8),
        );
      case 'parcel':
        return (
          icon: Icons.inventory_2_rounded,
          fg: isDark ? _saudiGold : const Color(0xFFB26A00),
          bg: isDark
              ? _saudiGold.withValues(alpha: 0.16)
              : const Color(0xFFFEF3E2),
        );
      case 'worksite':
        return (
          icon: Icons.construction_rounded,
          fg: isDark ? const Color(0xFF5EEAD4) : _emerald,
          bg: isDark
              ? _emerald.withValues(alpha: 0.18)
              : const Color(0xFFE6F7F5),
        );
      default:
        return (
          icon: Icons.chat_bubble_rounded,
          fg: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
          bg: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFF1F5F9),
        );
    }
  }

  bool _matchesCategoryFilter(ConversationSummary conv) {
    final type = conv.contextType.trim().toLowerCase();
    switch (_selectedFilter) {
      case _InboxFilter.all:
        return true;
      case _InboxFilter.unread:
        return true;
      case _InboxFilter.rides:
        return type == 'ride' || type == 'parcel' || type == 'board';
      case _InboxFilter.supply:
        return type == 'worksite';
    }
  }

  Widget _buildLastMessagePreview(
    ConversationSummary conv,
    bool isUnread,
    bool isAr,
    bool isDark,
  ) {
    final primaryColor = isDark ? Colors.white : _royalNavy;
    final secondaryColor =
        isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

    final raw = conv.lastMessage.trim();
    if (raw.isEmpty) {
      return Text(
        isAr ? 'ابدأ المحادثة...' : 'Start conversation...',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.bodySecondary(
          color: secondaryColor,
        ).copyWith(fontSize: 13),
      );
    }

    final isPhotoPreview = raw.startsWith('📷');
    final isFilePreview = raw.startsWith('📎');
    final isAnsweredCall = raw.startsWith('📞');
    final isMissedCall = raw.startsWith('📵');
    final isLocationShare = raw.contains('maps.google') ||
        raw.contains('google.com/maps') ||
        raw.contains('مشاركة الموقع') ||
        raw.toLowerCase().contains('shared current meetup location');

    if (isPhotoPreview || isFilePreview) {
      final cleanedLabel = raw
          .replaceFirst(isPhotoPreview ? '📷' : '📎', '')
          .trim();
      final displayLabel = isPhotoPreview
          ? (cleanedLabel.isEmpty || cleanedLabel == 'صورة'
              ? (isAr ? 'صورة' : 'Photo')
              : cleanedLabel)
          : (cleanedLabel.isEmpty
              ? (isAr ? 'ملف مرفق' : 'Attachment')
              : cleanedLabel);

      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isPhotoPreview
                ? Icons.photo_outlined
                : Icons.attach_file_rounded,
            size: 15,
            color: isUnread ? _emerald : secondaryColor,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              displayLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySecondary(
                color: isUnread ? primaryColor : secondaryColor,
              ).copyWith(
                fontSize: 13,
                fontWeight: isUnread ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ],
      );
    }

    if (isAnsweredCall || isMissedCall) {
      final cleanedLabel =
          raw.replaceFirst(isAnsweredCall ? '📞' : '📵', '').trim();
      final displayLabel = cleanedLabel.isNotEmpty
          ? cleanedLabel
          : (isAnsweredCall
              ? (isAr ? 'مكالمة صوتية' : 'Voice Call')
              : (isAr ? 'مكالمة فائتة' : 'Missed Call'));
      final iconColor = isAnsweredCall ? _emerald : const Color(0xFFDC2626);

      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isAnsweredCall ? Icons.call_rounded : Icons.phone_missed_rounded,
            size: 14,
            color: iconColor,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              displayLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySecondary(
                color: isMissedCall
                    ? const Color(0xFFDC2626)
                    : (isUnread ? primaryColor : secondaryColor),
              ).copyWith(
                fontSize: 13,
                fontWeight: isUnread ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ],
      );
    }

    if (isLocationShare) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.location_on_rounded,
            size: 15,
            color: _emerald,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              isAr ? 'موقع نقطة الالتقاء' : 'Shared meetup location',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySecondary(
                color: isUnread ? primaryColor : secondaryColor,
              ).copyWith(
                fontSize: 13,
                fontWeight: isUnread ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ],
      );
    }

    return Text(
      raw,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.bodySecondary(
        color: isUnread ? primaryColor : secondaryColor,
      ).copyWith(
        fontSize: 13,
        fontWeight: isUnread ? FontWeight.w600 : FontWeight.w400,
      ),
    );
  }

  Widget _buildFilterChip({
    required Key chipKey,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required bool isDark,
    int? count,
  }) {
    final surfaceBg = isDark ? _darkSurface : _lightSurface;
    final borderColor = isDark ? _darkBorder : _lightBorder;
    final activeBg = isDark ? _saudiGold : _royalNavy;
    final activeFg = isDark ? _royalNavy : Colors.white;
    final inactiveFg = isDark ? const Color(0xFFE2E8F0) : _royalNavy;

    return MashwarPressable(
      key: chipKey,
      borderRadius: BorderRadius.circular(16),
      pressedScale: 0.96,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? activeBg : surfaceBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? activeBg : borderColor,
              width: 1.0,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: activeBg.withValues(alpha: 0.18),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppTypography.label(
                  color: selected ? activeFg : inactiveFg,
                ).copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (count != null && count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? (isDark
                            ? _royalNavy.withValues(alpha: 0.16)
                            : _saudiGold)
                        : (isDark
                            ? Colors.white.withValues(alpha: 0.1)
                            : const Color(0xFFF1F5F9)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: TextStyle(
                      color: selected
                          ? _royalNavy
                          : (isDark ? Colors.white70 : _royalNavy),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasBg = isDark ? _darkCanvasBg : _lightCanvasBg;
    final surfaceBg = isDark ? _darkSurface : _lightSurface;
    final borderColor = isDark ? _darkBorder : _lightBorder;
    final primaryText = isDark ? Colors.white : _royalNavy;
    final secondaryText =
        isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

    final isAr = context.watch<SettingsProvider?>()?.isArabic ?? true;
    final auth = context.watch<AuthProvider?>();
    final chat = context.watch<ChatProvider?>();
    final currentUid = auth?.user.id.trim() ?? '';
    final allConversations =
        chat?.conversations ?? const <ConversationSummary>[];
    final totalUnread = chat?.totalUnreadCount ?? 0;

    final ridesCount = allConversations.where((c) {
      final t = c.contextType.trim().toLowerCase();
      return t == 'ride' || t == 'parcel' || t == 'board';
    }).length;
    final supplyCount = allConversations
        .where((c) => c.contextType.trim().toLowerCase() == 'worksite')
        .length;

    final query = _searchQuery.trim().toLowerCase();
    final filteredConversations = allConversations.where((conv) {
      if (_selectedFilter == _InboxFilter.unread &&
          conv.unreadCountFor(currentUid) <= 0) {
        return false;
      }
      if (!_matchesCategoryFilter(conv)) {
        return false;
      }
      if (query.isEmpty) return true;
      final otherName = conv
          .otherParticipantName(
            currentUid,
            fallback: isAr ? 'عضو رفيقك' : 'RAFEEQAK Member',
          )
          .toLowerCase();
      final route = conv.tripRoute.toLowerCase();
      final preview = conv.lastMessage.toLowerCase();
      return otherName.contains(query) ||
          route.contains(query) ||
          preview.contains(query);
    }).toList(growable: false);

    return Scaffold(
      backgroundColor: canvasBg,
      appBar: AppBar(
        backgroundColor: surfaceBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 62,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: borderColor),
        ),
        automaticallyImplyLeading: !widget.embeddedInTab,
        leading: widget.embeddedInTab
            ? null
            : Padding(
                padding: const EdgeInsetsDirectional.only(start: 8),
                child: Center(
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      tooltip: isAr ? 'رجوع' : 'Back',
                      style: IconButton.styleFrom(
                        backgroundColor: canvasBg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: borderColor),
                        ),
                      ),
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: primaryText,
                        size: 18,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                isAr ? 'الرسائل' : 'Messages',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.title().copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: primaryText,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            if (totalUnread > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: _royalNavy,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _saudiGold.withValues(alpha: 0.65),
                    width: 1,
                  ),
                ),
                child: Text(
                  totalUnread > 99 ? '99+' : '$totalUnread',
                  style: const TextStyle(
                    color: _saudiGold,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: SizedBox(
              width: 44,
              height: 44,
              child: IconButton(
                key: const ValueKey('messages_inbox_refresh_btn'),
                tooltip: isAr ? 'تحديث' : 'Refresh',
                style: IconButton.styleFrom(
                  backgroundColor: canvasBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: borderColor),
                  ),
                ),
                icon: Icon(
                  Icons.refresh_rounded,
                  color: primaryText,
                  size: 20,
                ),
                onPressed: () => chat?.refresh(),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              child: (chat?.isLoading == true && allConversations.isEmpty)
                  ? const MashwarListSkeleton(
                      key: ValueKey('inbox_loading_skeleton'),
                      count: 5,
                      lines: 2,
                    )
                  : allConversations.isEmpty
                      ? KeyedSubtree(
                          key: const ValueKey('inbox_empty_state'),
                          child: _buildEmptyState(
                            context: context,
                            isAr: isAr,
                            isDark: isDark,
                            chat: chat,
                          ),
                        )
                      : Column(
                          key: const ValueKey('inbox_list_content'),
                          children: [
                            // Executive Search + Quick Filter Pills
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    constraints:
                                        const BoxConstraints(minHeight: 48),
                                    decoration: BoxDecoration(
                                      color: surfaceBg,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: borderColor),
                                      boxShadow: [
                                        BoxShadow(
                                          color: _royalNavy.withValues(
                                            alpha: isDark ? 0.16 : 0.04,
                                          ),
                                          blurRadius: 12,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: TextField(
                                      key: const ValueKey('inbox_search_input'),
                                      controller: _searchController,
                                      onChanged: (val) =>
                                          setState(() => _searchQuery = val),
                                      style: AppTypography.body().copyWith(
                                        fontSize: 14,
                                        color: primaryText,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: isAr
                                            ? 'ابحث في المحادثات...'
                                            : 'Search conversations...',
                                        hintStyle: AppTypography.bodySecondary(
                                          color: secondaryText,
                                        ).copyWith(fontSize: 13.5),
                                        prefixIcon: Icon(
                                          Icons.search_rounded,
                                          color: secondaryText,
                                          size: 20,
                                        ),
                                        suffixIcon: _searchQuery.isNotEmpty
                                            ? IconButton(
                                                tooltip:
                                                    isAr ? 'مسح' : 'Clear',
                                                icon: Icon(
                                                  Icons.close_rounded,
                                                  size: 18,
                                                  color: secondaryText,
                                                ),
                                                onPressed: () {
                                                  _searchController.clear();
                                                  setState(
                                                    () => _searchQuery = '',
                                                  );
                                                },
                                              )
                                            : null,
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 13,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    physics: const BouncingScrollPhysics(),
                                    child: Row(
                                      children: [
                                        _buildFilterChip(
                                          chipKey: const ValueKey(
                                            'inbox_filter_all',
                                          ),
                                          label: isAr ? 'الكل' : 'All',
                                          count: allConversations.length,
                                          selected: _selectedFilter ==
                                              _InboxFilter.all,
                                          isDark: isDark,
                                          onTap: () => setState(
                                            () => _selectedFilter =
                                                _InboxFilter.all,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        _buildFilterChip(
                                          chipKey: const ValueKey(
                                            'inbox_filter_unread',
                                          ),
                                          label:
                                              isAr ? 'غير مقروءة' : 'Unread',
                                          count: totalUnread,
                                          selected: _selectedFilter ==
                                              _InboxFilter.unread,
                                          isDark: isDark,
                                          onTap: () => setState(
                                            () => _selectedFilter =
                                                _InboxFilter.unread,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        _buildFilterChip(
                                          chipKey: const ValueKey(
                                            'inbox_filter_rides',
                                          ),
                                          label: isAr ? 'رحلات' : 'Trips',
                                          count: ridesCount,
                                          selected: _selectedFilter ==
                                              _InboxFilter.rides,
                                          isDark: isDark,
                                          onTap: () => setState(
                                            () => _selectedFilter =
                                                _InboxFilter.rides,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        _buildFilterChip(
                                          chipKey: const ValueKey(
                                            'inbox_filter_supply',
                                          ),
                                          label: isAr ? 'توريد' : 'Supply',
                                          count: supplyCount,
                                          selected: _selectedFilter ==
                                              _InboxFilter.supply,
                                          isDark: isDark,
                                          onTap: () => setState(
                                            () => _selectedFilter =
                                                _InboxFilter.supply,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Conversations List
                            Expanded(
                              child: filteredConversations.isEmpty
                                  ? _buildFilteredEmptyState(
                                      isAr: isAr,
                                      isDark: isDark,
                                      primaryText: primaryText,
                                      secondaryText: secondaryText,
                                      surfaceBg: surfaceBg,
                                      borderColor: borderColor,
                                    )
                                  : ListView.separated(
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        4,
                                        16,
                                        24,
                                      ),
                                      itemCount: filteredConversations.length,
                                      separatorBuilder: (_, __) =>
                                          const SizedBox(height: 10),
                                      itemBuilder: (context, index) {
                                        final conv =
                                            filteredConversations[index];
                                        return _buildConversationCard(
                                          context: context,
                                          conv: conv,
                                          index: index,
                                          currentUid: currentUid,
                                          isAr: isAr,
                                          isDark: isDark,
                                          chat: chat,
                                        );
                                      },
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

  Widget _buildConversationCard({
    required BuildContext context,
    required ConversationSummary conv,
    required int index,
    required String currentUid,
    required bool isAr,
    required bool isDark,
    required ChatProvider? chat,
  }) {
    final surfaceBg = isDark ? _darkSurface : _lightSurface;
    final borderColor = isDark ? _darkBorder : _lightBorder;
    final primaryText = isDark ? Colors.white : _royalNavy;
    final secondaryText =
        isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

    final otherId = conv.otherParticipantId(currentUid);
    final otherName = conv.otherParticipantName(
      currentUid,
      fallback: isAr ? 'عضو رفيقك' : 'RAFEEQAK Member',
    );
    final unread = conv.unreadCountFor(currentUid);
    final isUnread = unread > 0;
    final contextLabel = _contextBadgeLabel(conv.contextType, isAr);
    final ctxVisual = _contextVisuals(conv.contextType, isDark);

    return MashwarFadeSlideIn(
      duration: Duration(milliseconds: 220 + (index.clamp(0, 6) * 45)),
      offsetY: 8,
      child: MashwarPressable(
        key: ValueKey('inbox_thread_${conv.id}'),
        borderRadius: BorderRadius.circular(20),
        pressedScale: 0.985,
        onTap: () {
          chat?.markConversationRead(
            conversationId: conv.id,
            userId: currentUid,
          );
          Navigator.of(context).push(
            MashwarPageRoute(
              builder: (_) => ChatScreen(
                chatId: conv.id,
                recipientId: otherId,
                driverName: otherName,
                driverCar: contextLabel,
                tripRoute:
                    conv.tripRoute.isNotEmpty ? conv.tripRoute : contextLabel,
                contextType: conv.contextType,
                contextId: conv.contextId,
              ),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: surfaceBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isUnread
                  ? (isDark
                      ? _saudiGold.withValues(alpha: 0.55)
                      : _royalNavy.withValues(alpha: 0.28))
                  : borderColor,
              width: isUnread ? 1.2 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: _royalNavy.withValues(
                  alpha: isDark ? 0.22 : (isUnread ? 0.07 : 0.035),
                ),
                blurRadius: isUnread ? 14 : 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Peer Avatar + Online/Verified Indicator
              Stack(
                clipBehavior: Clip.none,
                children: [
                  MashwarUserAvatar(
                    avatarUrl: null,
                    fullName: otherName,
                    size: 50,
                    borderWidth: isUnread ? 2.0 : 1.2,
                    borderColor: isUnread ? _saudiGold : borderColor,
                    autoCommunityPortrait: true,
                  ),
                  PositionedDirectional(
                    bottom: 0,
                    end: 0,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: isUnread ? _saudiGold : _emerald,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: surfaceBg,
                          width: 2.2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Row 1: Peer Name + Timestamp
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            otherName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body(
                              color: primaryText,
                            ).copyWith(
                              fontWeight:
                                  isUnread ? FontWeight.w800 : FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _formatTimestamp(
                            conv.lastMessageTimestamp,
                            isAr,
                          ),
                          style: AppTypography.label(
                            color: isUnread
                                ? (isDark ? _saudiGold : _royalNavy)
                                : secondaryText,
                          ).copyWith(
                            fontSize: 11,
                            fontWeight:
                                isUnread ? FontWeight.w800 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),

                    // Row 2: Context Pill + Route
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: ctxVisual.bg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                ctxVisual.icon,
                                size: 11.5,
                                color: ctxVisual.fg,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                contextLabel,
                                style: TextStyle(
                                  color: ctxVisual.fg,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (conv.tripRoute.isNotEmpty) ...[
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              conv.tripRoute,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.label(
                                color: isDark
                                    ? const Color(0xFF5EEAD4)
                                    : _emerald,
                              ).copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Row 3: Smart Message Preview + Unread Pill
                    Row(
                      children: [
                        Expanded(
                          child: _buildLastMessagePreview(
                            conv,
                            isUnread,
                            isAr,
                            isDark,
                          ),
                        ),
                        if (isUnread) ...[
                          const SizedBox(width: 8),
                          Container(
                            constraints: const BoxConstraints(minWidth: 24),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isDark ? _saudiGold : _royalNavy,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: (isDark ? _saudiGold : _royalNavy)
                                      .withValues(alpha: 0.22),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              unread > 99 ? '99+' : '$unread',
                              style: TextStyle(
                                color: isDark ? _royalNavy : _saudiGold,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilteredEmptyState({
    required bool isAr,
    required bool isDark,
    required Color primaryText,
    required Color secondaryText,
    required Color surfaceBg,
    required Color borderColor,
  }) {
    final String msg;
    if (_searchQuery.trim().isNotEmpty) {
      msg = isAr
          ? 'لا توجد نتائج مطابقة للبحث'
          : 'No matching conversations';
    } else if (_selectedFilter == _InboxFilter.unread) {
      msg = isAr ? 'لا توجد رسائل غير مقروءة' : 'No unread conversations';
    } else if (_selectedFilter == _InboxFilter.rides) {
      msg = isAr ? 'لا توجد محادثات رحلات حالياً' : 'No trip conversations yet';
    } else {
      msg = isAr ? 'لا توجد محادثات توريد حالياً' : 'No supply conversations yet';
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
          decoration: BoxDecoration(
            color: surfaceBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: _emerald.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.filter_list_off_rounded,
                  size: 26,
                  color: _emerald,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                msg,
                textAlign: TextAlign.center,
                style: AppTypography.body(color: primaryText).copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                    _selectedFilter = _InboxFilter.all;
                  });
                },
                style: TextButton.styleFrom(
                  foregroundColor: isDark ? _saudiGold : _royalNavy,
                  minimumSize: const Size(44, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  isAr ? 'عرض جميع المحادثات' : 'Show all conversations',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required BuildContext context,
    required bool isAr,
    required bool isDark,
    required ChatProvider? chat,
  }) {
    final surfaceBg = isDark ? _darkSurface : _lightSurface;
    final borderColor = isDark ? _darkBorder : _lightBorder;
    final primaryText = isDark ? Colors.white : _royalNavy;
    final secondaryText =
        isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimens.space24),
        child: MashwarFadeSlideIn(
          offsetY: 10,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
            decoration: BoxDecoration(
              color: surfaceBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor),
              boxShadow: [
                BoxShadow(
                  color: _royalNavy.withValues(alpha: isDark ? 0.2 : 0.05),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        _royalNavy,
                        _royalNavy.withValues(alpha: 0.85),
                      ],
                    ),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _saudiGold.withValues(alpha: 0.65),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _royalNavy.withValues(alpha: 0.18),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.forum_rounded,
                    color: _saudiGold,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isAr ? 'لا توجد محادثات بعد' : 'No conversations yet',
                  textAlign: TextAlign.center,
                  style: AppTypography.title().copyWith(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isAr
                      ? 'ستظهر هنا رسائلك المباشرة ومكالماتك الصوتية مع السائقين ومزودي التوريد بشكل فوري.'
                      : 'Your direct chats and HD voice calls with travelers, requesters, and providers appear here in real time.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySecondary(
                    color: secondaryText,
                  ).copyWith(
                    fontSize: 13.5,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 46,
                  child: FilledButton.icon(
                    key: const ValueKey('inbox_empty_action_btn'),
                    onPressed: () {
                      chat?.refresh();
                      if (!widget.embeddedInTab && Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      }
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: _royalNavy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: Icon(
                      widget.embeddedInTab
                          ? Icons.refresh_rounded
                          : Icons.explore_rounded,
                      size: 18,
                      color: _saudiGold,
                    ),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        widget.embeddedInTab
                            ? (isAr ? 'تحديث المحادثات' : 'Refresh Inbox')
                            : (isAr ? 'استكشف الرحلات والطلبات' : 'Explore Trips & Orders'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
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
}
