import '../../models/chat_message_model.dart';

abstract class IChatRepository {
  /// Deterministically derives a canonical, locale-independent conversation ID
  /// from two real user UIDs and an optional context (`direct`, `board`, `ride`,
  /// `parcel`, `worksite`).
  ///
  /// Lexicographically sorts `[uidA, uidB]` so both Account A and Account B
  /// ALWAYS compute the exact same Firestore document ID regardless of AR/EN
  /// locale or display names.
  static String canonicalConversationId({
    required String uidA,
    required String uidB,
    String contextType = 'direct',
    String contextId = '',
  }) {
    final cleanA = _sanitizeToken(uidA);
    final cleanB = _sanitizeToken(uidB);
    final pair = <String>[cleanA, cleanB]..sort();
    final cleanType = _sanitizeToken(contextType.toLowerCase());
    final resolvedType = cleanType.isEmpty ? 'direct' : cleanType;
    final cleanCtx = _sanitizeToken(contextId);

    final raw = cleanCtx.isNotEmpty
        ? 'dm_${resolvedType}_${cleanCtx}_${pair[0]}_${pair[1]}'
        : 'dm_${resolvedType}_${pair[0]}_${pair[1]}';
    return raw.length > 128 ? raw.substring(0, 128) : raw;
  }

  /// Builds a concise, human-readable preview string for `conversations/{cid}.lastMessage`.
  static String buildLastMessagePreview({
    required String text,
    String? attachmentUrl,
    String? attachmentName,
    String? attachmentType,
    int maxLength = 500,
  }) {
    final cleanText = text.trim();
    if (cleanText.isNotEmpty) {
      return cleanText.length > maxLength
          ? cleanText.substring(0, maxLength)
          : cleanText;
    }
    final hasAttachment =
        attachmentUrl != null && attachmentUrl.trim().isNotEmpty;
    if (!hasAttachment) return '';

    final normalizedType = attachmentType?.trim().toLowerCase() ?? '';
    final cleanUrl = attachmentUrl.trim().toLowerCase();
    final isImage = normalizedType == 'image' ||
        (normalizedType.isEmpty && cleanUrl.startsWith('data:image/'));
    if (isImage) {
      return '📷 صورة';
    }
    final cleanName = attachmentName?.trim() ?? '';
    final raw = cleanName.isNotEmpty ? '📎 $cleanName' : '📎 ملف مرفق';
    return raw.length > maxLength ? raw.substring(0, maxLength) : raw;
  }

  static String _sanitizeToken(String raw) {
    return raw
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  Future<List<ChatMessageModel>> getMessages(
    String conversationId, {
    String? peerName,
    String? routeContext,
  });

  Future<ChatMessageModel> sendMessage({
    required String conversationId,
    required String senderId,
    required String senderName,
    required String text,
    String? attachmentUrl,
    String? attachmentName,
    String? attachmentType,
    int? attachmentSizeBytes,
    String? recipientId,
    String? recipientName,
    String? tripRoute,
    String? contextType,
    String? contextId,
  });

  Stream<List<ChatMessageModel>> streamMessages(String conversationId);

  Stream<List<ConversationSummary>> streamMyConversations(String userId);

  Future<void> markConversationRead({
    required String conversationId,
    required String userId,
  });

  void clearSessionCache();
}
