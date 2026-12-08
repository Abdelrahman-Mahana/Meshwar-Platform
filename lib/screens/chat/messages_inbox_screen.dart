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
  static const Color _canvasBg = Color(0xFFF4F7F9);
  static const Color _cardBorder = Color(0xFFE6EDF2);
  static const Color _accentTeal = Color(0xFF0D9488);
  static const Color _tealTint = Color(0xFFEBF7F5);

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _unreadOnly = false;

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
        return isAr ? 'لوحة الطلبات' : 'Board';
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

  Widget _buildLastMessagePreview(
    ConversationSummary conv,
    bool isUnread,
    bool isAr,
  ) {
    final raw = conv.lastMessage.trim();
    if (raw.isEmpty) {
      return Text(
        isAr ? 'ابدأ المحادثة...' : 'Start conversation...',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.bodySecondary(
          color: AppColors.textSecondary,
        ).copyWith(fontSize: 13),
      );
    }

    final isPhotoPreview = raw.startsWith('📷');
    final isFilePreview = raw.startsWith('📎');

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
            size: 14,
            color: isUnread ? _accentTeal : AppColors.textSecondary,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              displayLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySecondary(
                color: isUnread ? AppColors.navy : AppColors.textSecondary,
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
        color: isUnread ? AppColors.navy : AppColors.textSecondary,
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
  }) {
    return InkWell(
      key: chipKey,
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? _accentTeal : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? _accentTeal : _cardBorder,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.label(
            color: selected ? Colors.white : AppColors.navy,
          ).copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider?>()?.isArabic ?? true;
    final auth = context.watch<AuthProvider?>();
    final chat = context.watch<ChatProvider?>();
    final currentUid = auth?.user.id.trim() ?? '';
    final allConversations =
        chat?.conversations ?? const <ConversationSummary>[];
    final totalUnread = chat?.totalUnreadCount ?? 0;

    final query = _searchQuery.trim().toLowerCase();
    final filteredConversations = allConversations.where((conv) {
      if (_unreadOnly && conv.unreadCountFor(currentUid) <= 0) {
        return false;
      }
      if (query.isEmpty) return true;
      final otherName = conv
          .otherParticipantName(
            currentUid,
            fallback: isAr ? 'عضو مشوار' : 'MASHWAR Member',
          )
          .toLowerCase();
      final route = conv.tripRoute.toLowerCase();
      final preview = conv.lastMessage.toLowerCase();
      return otherName.contains(query) ||
          route.contains(query) ||
          preview.contains(query);
    }).toList(growable: false);

    return Scaffold(
      backgroundColor: _canvasBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _cardBorder),
        ),
        automaticallyImplyLeading: !widget.embeddedInTab,
        leading: widget.embeddedInTab
            ? null
            : IconButton(
                tooltip: isAr ? 'رجوع' : 'Back',
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: AppColors.navy,
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                isAr ? 'المحادثات' : 'Messages',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.title().copyWith(
                  fontSize: 18.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
            ),
            if (totalUnread > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: _accentTeal,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  totalUnread > 99 ? '99+' : '$totalUnread',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            key: const ValueKey('messages_inbox_refresh_btn'),
            tooltip: isAr ? 'تحديث' : 'Refresh',
            icon: const Icon(Icons.refresh_rounded, color: AppColors.navy),
            onPressed: () => chat?.refresh(),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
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
                          child: _buildEmptyState(isAr),
                        )
                      : Column(
                          key: const ValueKey('inbox_list_content'),
                        children: [
                          // Crisp Search + Unread Filter Header
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                            child: Column(
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: _cardBorder),
                                  ),
                                  child: TextField(
                                    key: const ValueKey('inbox_search_input'),
                                    controller: _searchController,
                                    onChanged: (val) =>
                                        setState(() => _searchQuery = val),
                                    style: AppTypography.body().copyWith(
                                      fontSize: 13.5,
                                      color: AppColors.navy,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: isAr
                                          ? 'ابحث بالاسم أو المسار أو الرسالة...'
                                          : 'Search by name, route, or message...',
                                      hintStyle: AppTypography.bodySecondary()
                                          .copyWith(fontSize: 13),
                                      prefixIcon: const Icon(
                                        Icons.search_rounded,
                                        color: AppColors.textSecondary,
                                        size: 20,
                                      ),
                                      suffixIcon: _searchQuery.isNotEmpty
                                          ? IconButton(
                                              tooltip: isAr ? 'مسح' : 'Clear',
                                              icon: const Icon(
                                                Icons.close_rounded,
                                                size: 18,
                                                color: AppColors.textSecondary,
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
                                        horizontal: 12,
                                        vertical: 11,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _buildFilterChip(
                                      chipKey:
                                          const ValueKey('inbox_filter_all'),
                                      label: isAr
                                          ? 'الكل (${allConversations.length})'
                                          : 'All (${allConversations.length})',
                                      selected: !_unreadOnly,
                                      onTap: () =>
                                          setState(() => _unreadOnly = false),
                                    ),
                                    const SizedBox(width: 8),
                                    _buildFilterChip(
                                      chipKey:
                                          const ValueKey('inbox_filter_unread'),
                                      label: isAr
                                          ? 'غير مقروءة${totalUnread > 0 ? ' ($totalUnread)' : ''}'
                                          : 'Unread${totalUnread > 0 ? ' ($totalUnread)' : ''}',
                                      selected: _unreadOnly,
                                      onTap: () =>
                                          setState(() => _unreadOnly = true),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          // Conversations List
                          Expanded(
                            child: filteredConversations.isEmpty
                                ? Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(24),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.search_off_rounded,
                                            size: 36,
                                            color: AppColors.textSecondary,
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            _unreadOnly
                                                ? (isAr
                                                    ? 'لا توجد رسائل غير مقروءة'
                                                    : 'No unread conversations')
                                                : (isAr
                                                    ? 'لا توجد نتائج مطابقة للبحث'
                                                    : 'No matching conversations'),
                                            style: AppTypography.body(
                                              color: AppColors.navy,
                                            ).copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : ListView.separated(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      4,
                                      16,
                                      20,
                                    ),
                                    itemCount: filteredConversations.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(height: 8),
                                    itemBuilder: (context, index) {
                                      final conv = filteredConversations[index];
                                      final otherId =
                                          conv.otherParticipantId(currentUid);
                                      final otherName =
                                          conv.otherParticipantName(
                                        currentUid,
                                        fallback: isAr
                                            ? 'عضو مشوار'
                                            : 'MASHWAR Member',
                                      );
                                      final unread =
                                          conv.unreadCountFor(currentUid);
                                      final isUnread = unread > 0;
                                      final contextLabel = _contextBadgeLabel(
                                        conv.contextType,
                                        isAr,
                                      );

                                      return MashwarFadeSlideIn(
                                        offsetY: 5,
                                        child: MashwarHoverCard(
                                          key: ValueKey(
                                            'inbox_thread_${conv.id}',
                                          ),
                                          backgroundColor: Colors.white,
                                          borderColor: isUnread
                                              ? _accentTeal.withValues(
                                                  alpha: 0.42,
                                                )
                                              : _cardBorder,
                                          hoverBorderColor: _accentTeal,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 13,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          onTap: () {
                                            chat?.markConversationRead(
                                              conversationId: conv.id,
                                              userId: currentUid,
                                            );
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) => ChatScreen(
                                                  chatId: conv.id,
                                                  recipientId: otherId,
                                                  driverName: otherName,
                                                  driverCar: contextLabel,
                                                  tripRoute:
                                                      conv.tripRoute.isNotEmpty
                                                          ? conv.tripRoute
                                                          : contextLabel,
                                                  contextType: conv.contextType,
                                                  contextId: conv.contextId,
                                                ),
                                              ),
                                            );
                                          },
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              Stack(
                                                clipBehavior: Clip.none,
                                                children: [
                                                  MashwarUserAvatar(
                                                    avatarUrl: null,
                                                    fullName: otherName,
                                                    size: 48,
                                                    borderWidth:
                                                        isUnread ? 1.8 : 1.0,
                                                    borderColor: isUnread
                                                        ? _accentTeal
                                                        : _cardBorder,
                                                    autoCommunityPortrait: true,
                                                  ),
                                                  if (isUnread)
                                                    PositionedDirectional(
                                                      bottom: 0,
                                                      end: 0,
                                                      child: Container(
                                                        width: 12,
                                                        height: 12,
                                                        decoration:
                                                            BoxDecoration(
                                                          color: _accentTeal,
                                                          shape:
                                                              BoxShape.circle,
                                                          border: Border.all(
                                                            color: Colors.white,
                                                            width: 2,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            otherName,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: AppTypography
                                                                .body(
                                                              color: AppColors
                                                                  .navy,
                                                            ).copyWith(
                                                              fontWeight:
                                                                  isUnread
                                                                      ? FontWeight
                                                                          .w800
                                                                      : FontWeight
                                                                          .w700,
                                                              fontSize: 14.5,
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Text(
                                                          _formatTimestamp(
                                                            conv.lastMessageTimestamp,
                                                            isAr,
                                                          ),
                                                          style: AppTypography
                                                              .label(
                                                            color: isUnread
                                                                ? _accentTeal
                                                                : AppColors
                                                                    .textSecondary,
                                                          ).copyWith(
                                                            fontSize: 11,
                                                            fontWeight: isUnread
                                                                ? FontWeight
                                                                    .w700
                                                                : FontWeight
                                                                    .w500,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    if (conv.tripRoute
                                                        .isNotEmpty) ...[
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        '$contextLabel · ${conv.tripRoute}',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style:
                                                            AppTypography.label(
                                                          color: _accentTeal,
                                                        ).copyWith(
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ],
                                                    const SizedBox(height: 4),
                                                    Row(
                                                      children: [
                                                        Expanded(
                                                          child:
                                                              _buildLastMessagePreview(
                                                            conv,
                                                            isUnread,
                                                            isAr,
                                                          ),
                                                        ),
                                                        if (isUnread) ...[
                                                          const SizedBox(
                                                            width: 8,
                                                          ),
                                                          Container(
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                              horizontal: 8,
                                                              vertical: 2.5,
                                                            ),
                                                            decoration:
                                                                BoxDecoration(
                                                              color:
                                                                  _accentTeal,
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                12,
                                                              ),
                                                            ),
                                                            child: Text(
                                                              unread > 99
                                                                  ? '99+'
                                                                  : '$unread',
                                                              style:
                                                                  const TextStyle(
                                                                color: Colors
                                                                    .white,
                                                                fontSize: 10.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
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

  Widget _buildEmptyState(bool isAr) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimens.space24),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _cardBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: _tealTint,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: _accentTeal,
                  size: 28,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isAr ? 'لا توجد محادثات بعد' : 'No conversations yet',
                textAlign: TextAlign.center,
                style: AppTypography.title().copyWith(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isAr
                    ? 'ستظهر هنا رسائلك المباشرة مع السائقين وأصحاب الطلبات والمزودين بشكل فوري.'
                    : 'Your direct chats with travelers, requesters, and providers appear here in real time.',
                textAlign: TextAlign.center,
                style: AppTypography.bodySecondary().copyWith(
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
