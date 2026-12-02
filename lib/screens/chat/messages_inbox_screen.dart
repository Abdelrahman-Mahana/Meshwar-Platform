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
class MessagesInboxScreen extends StatelessWidget {
  const MessagesInboxScreen({
    super.key,
    this.embeddedInTab = false,
  });

  final bool embeddedInTab;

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

  @override
  Widget build(BuildContext context) {
    final isAr = context.watch<SettingsProvider?>()?.isArabic ?? true;
    final auth = context.watch<AuthProvider?>();
    final chat = context.watch<ChatProvider?>();
    final currentUid = auth?.user.id.trim() ?? '';
    final conversations = chat?.conversations ?? const <ConversationSummary>[];
    final totalUnread = chat?.totalUnreadCount ?? 0;

    return Scaffold(
      backgroundColor: AppColors.slateBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.slateBorder),
        ),
        automaticallyImplyLeading: !embeddedInTab,
        leading: embeddedInTab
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
                style: AppTypography.title().copyWith(fontSize: 18),
              ),
            ),
            if (totalUnread > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.tealSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.teal.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  '$totalUnread',
                  style: AppTypography.label(color: AppColors.teal)
                      .copyWith(fontWeight: FontWeight.w700),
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
            constraints: const BoxConstraints(maxWidth: 680),
            child: (chat?.isLoading == true && conversations.isEmpty)
                ? const Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.navy,
                    ),
                  )
                : conversations.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppDimens.space24),
                          child: Container(
                            padding: const EdgeInsets.all(AppDimens.space24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.slateBorder),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    color: AppColors.slateBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border:
                                        Border.all(color: AppColors.slateBorder),
                                  ),
                                  child: const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    color: AppColors.navy,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  isAr
                                      ? 'لا توجد محادثات بعد'
                                      : 'No conversations yet',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.title().copyWith(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isAr
                                      ? 'ستظهر هنا رسائلك المباشرة مع السائقين وأصحاب الطلبات والمزودين بشكل فوري.'
                                      : 'Your direct chats with travelers, requesters, and providers appear here in real time.',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.bodySecondary(),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(AppDimens.space16),
                        itemCount: conversations.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final conv = conversations[index];
                          final otherId = conv.otherParticipantId(currentUid);
                          final otherName = conv.otherParticipantName(
                            currentUid,
                            fallback: isAr ? 'عضو مشوار' : 'MASHWAR Member',
                          );
                          final unread = conv.unreadCountFor(currentUid);
                          final contextLabel =
                              _contextBadgeLabel(conv.contextType, isAr);

                          return MashwarFadeSlideIn(
                            offsetY: 6,
                            child: MashwarHoverCard(
                              key: ValueKey('inbox_thread_${conv.id}'),
                              backgroundColor: Colors.white,
                              borderColor: unread > 0
                                  ? AppColors.teal.withValues(alpha: 0.45)
                                  : AppColors.slateBorder,
                              hoverBorderColor: AppColors.navy,
                              padding: const EdgeInsets.all(AppDimens.space16),
                              borderRadius: BorderRadius.circular(14),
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
                                      tripRoute: conv.tripRoute.isNotEmpty
                                          ? conv.tripRoute
                                          : contextLabel,
                                      contextType: conv.contextType,
                                      contextId: conv.contextId,
                                    ),
                                  ),
                                );
                              },
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  MashwarUserAvatar(
                                    avatarUrl: null,
                                    fullName: otherName,
                                    size: 46,
                                    borderWidth: 1.2,
                                    borderColor: AppColors.slateBorder,
                                    autoCommunityPortrait: true,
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
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTypography.body(
                                                  color: AppColors.navy,
                                                ).copyWith(
                                                  fontWeight: unread > 0
                                                      ? FontWeight.w800
                                                      : FontWeight.w700,
                                                  fontSize: 14.5,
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
                                                color: unread > 0
                                                    ? AppColors.teal
                                                    : AppColors.textSecondary,
                                              ).copyWith(fontSize: 11),
                                            ),
                                          ],
                                        ),
                                        if (conv.tripRoute.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            '$contextLabel · ${conv.tripRoute}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.label(
                                              color: AppColors.teal,
                                            ).copyWith(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                conv.lastMessage.isNotEmpty
                                                    ? conv.lastMessage
                                                    : (isAr
                                                        ? 'ابدأ المحادثة...'
                                                        : 'Start conversation...'),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTypography
                                                    .bodySecondary(
                                                  color: unread > 0
                                                      ? AppColors.navy
                                                      : AppColors.textSecondary,
                                                ).copyWith(
                                                  fontSize: 13,
                                                  fontWeight: unread > 0
                                                      ? FontWeight.w600
                                                      : FontWeight.w400,
                                                ),
                                              ),
                                            ),
                                            if (unread > 0) ...[
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 7,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: AppColors.navy,
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: Text(
                                                  unread > 9 ? '9+' : '$unread',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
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
        ),
      ),
    );
  }
}
