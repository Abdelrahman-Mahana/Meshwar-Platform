import 'dart:async';

import '../../models/chat_message_model.dart';
import '../contracts/i_chat_repository.dart';

class ChatRepositoryImpl implements IChatRepository {
  final Map<String, List<ChatMessageModel>> _conversations = {};
  final Map<String, ConversationSummary> _summaries = {};
  final Map<String, StreamController<List<ChatMessageModel>>> _streamControllers =
      {};
  final StreamController<void> _inboxChangeController =
      StreamController<void>.broadcast();
  int _messageSeq = 0;

  List<ChatMessageModel> _ensureConversationSeeded(
    String conversationId, {
    String? peerName,
    String? routeContext,
  }) {
    final cleanId =
        conversationId.trim().isEmpty ? 'chat_default' : conversationId.trim();
    if (_conversations.containsKey(cleanId)) {
      return _conversations[cleanId]!;
    }

    final resolvedPeer = (peerName != null && peerName.trim().isNotEmpty)
        ? peerName.trim()
        : 'الكابتن';
    final resolvedRoute =
        (routeContext != null && routeContext.trim().isNotEmpty)
            ? routeContext.trim()
            : 'المسار المتفق عليه';
    final now = DateTime.now();

    final seeded = <ChatMessageModel>[
      ChatMessageModel(
        id: 'seed_1_$cleanId',
        conversationId: cleanId,
        senderId: 'peer_seed',
        senderName: resolvedPeer,
        text:
            'السلام عليكم، أنا جاهز للتنسيق بخصوص ($resolvedRoute) والالتزام بالموعد المحدد.',
        timestamp: now.subtract(const Duration(minutes: 12)),
        isRead: true,
      ),
      ChatMessageModel(
        id: 'seed_2_$cleanId',
        conversationId: cleanId,
        senderId: 'peer_seed',
        senderName: resolvedPeer,
        text:
            'يرجى مشاركة موقعك عند الوصول لنقطة الالتقاء لتسهيل الوصول المباشر.',
        timestamp: now.subtract(const Duration(minutes: 9)),
        isRead: true,
      ),
    ];

    _conversations[cleanId] = seeded;
    return seeded;
  }

  List<ChatMessageModel> _applyLastReadReceipts(
    String cleanId,
    List<ChatMessageModel> messages,
  ) {
    final lastReadMap = _summaries[cleanId]?.lastReadAt;
    if (lastReadMap == null || lastReadMap.isEmpty) {
      return List<ChatMessageModel>.unmodifiable(messages);
    }
    final resolved = messages.map((msg) {
      if (msg.isRead) return msg;
      DateTime? otherReadAt;
      for (final entry in lastReadMap.entries) {
        if (entry.key != msg.senderId) {
          if (otherReadAt == null || entry.value.isAfter(otherReadAt)) {
            otherReadAt = entry.value;
          }
        }
      }
      if (otherReadAt != null && !otherReadAt.isBefore(msg.timestamp.toUtc())) {
        return msg.copyWith(isRead: true, readAt: msg.readAt ?? otherReadAt);
      }
      return msg;
    }).toList(growable: false);
    return List<ChatMessageModel>.unmodifiable(resolved);
  }

  @override
  Future<List<ChatMessageModel>> getMessages(
    String conversationId, {
    String? peerName,
    String? routeContext,
  }) async {
    final cleanId =
        conversationId.trim().isEmpty ? 'chat_default' : conversationId.trim();
    final list = _ensureConversationSeeded(
      cleanId,
      peerName: peerName,
      routeContext: routeContext,
    );
    return _applyLastReadReceipts(cleanId, list);
  }

  @override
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
  }) async {
    final cleanId =
        conversationId.trim().isEmpty ? 'chat_default' : conversationId.trim();
    _ensureConversationSeeded(cleanId);

    final cleanText = text.trim();
    final cleanAttachmentUrl =
        (attachmentUrl != null && attachmentUrl.trim().isNotEmpty)
            ? attachmentUrl.trim()
            : null;
    if (cleanText.isEmpty && cleanAttachmentUrl == null) {
      throw ArgumentError('Message text or attachment cannot both be empty');
    }

    final cleanAttachmentName =
        (attachmentName != null && attachmentName.trim().isNotEmpty)
            ? attachmentName.trim()
            : null;
    final cleanAttachmentType =
        (attachmentType != null && attachmentType.trim().isNotEmpty)
            ? attachmentType.trim().toLowerCase()
            : null;

    final effectiveSenderId =
        senderId.trim().isEmpty ? 'usr_me_local' : senderId.trim();
    final effectiveSenderName =
        senderName.trim().length >= 2 ? senderName.trim() : 'مستخدم مشوار';
    final now = DateTime.now().toUtc();

    // New outgoing messages ALWAYS start unread until the OTHER participant reads them.
    final message = ChatMessageModel(
      id: 'msg_${now.millisecondsSinceEpoch}_${++_messageSeq}',
      conversationId: cleanId,
      senderId: effectiveSenderId,
      senderName: effectiveSenderName,
      text: cleanText,
      timestamp: now,
      isRead: false,
      attachmentUrl: cleanAttachmentUrl,
      attachmentName: cleanAttachmentName,
      attachmentType: cleanAttachmentType,
      attachmentSizeBytes: attachmentSizeBytes,
    );

    _conversations
        .putIfAbsent(cleanId, () => <ChatMessageModel>[])
        .add(message);

    final cleanRecipient = recipientId?.trim() ?? '';
    final existing = _summaries[cleanId];
    final participants = <String>{
      ...?existing?.participantIds,
      effectiveSenderId,
      if (cleanRecipient.isNotEmpty) cleanRecipient,
    }.toList()
      ..sort();
    final names = <String, String>{
      ...?existing?.participantNames,
      effectiveSenderId: effectiveSenderName,
      if (cleanRecipient.isNotEmpty &&
          recipientName != null &&
          recipientName.trim().isNotEmpty)
        cleanRecipient: recipientName.trim(),
    };
    final counts = <String, int>{
      ...?existing?.unreadCounts,
      effectiveSenderId: 0,
      if (cleanRecipient.isNotEmpty && cleanRecipient != effectiveSenderId)
        cleanRecipient: (existing?.unreadCounts[cleanRecipient] ?? 0) + 1,
    };

    final lastPreview = IChatRepository.buildLastMessagePreview(
      text: cleanText,
      attachmentUrl: cleanAttachmentUrl,
      attachmentName: cleanAttachmentName,
      attachmentType: cleanAttachmentType,
    );

    _summaries[cleanId] = ConversationSummary(
      id: cleanId,
      participantIds: participants,
      participantNames: names,
      lastMessage: lastPreview,
      lastSenderId: effectiveSenderId,
      lastMessageTimestamp: now,
      unreadCount: 0,
      unreadCounts: counts,
      lastReadAt: existing?.lastReadAt ?? const {},
      contextType: (contextType != null && contextType.trim().isNotEmpty)
          ? contextType.trim()
          : (existing?.contextType ?? 'direct'),
      contextId: (contextId != null && contextId.trim().isNotEmpty)
          ? contextId.trim()
          : (existing?.contextId ?? ''),
      tripRoute: (tripRoute != null && tripRoute.trim().isNotEmpty)
          ? tripRoute.trim()
          : (existing?.tripRoute ?? ''),
    );

    final controller = _streamControllers[cleanId];
    if (controller != null && !controller.isClosed) {
      controller.add(_applyLastReadReceipts(cleanId, _conversations[cleanId]!));
    }
    if (!_inboxChangeController.isClosed) {
      _inboxChangeController.add(null);
    }

    return message;
  }

  /// Synchronizes external messages (e.g. fetched from Firestore) into the local cache.
  void mergeRemoteMessages(
    String conversationId,
    List<ChatMessageModel> remoteMessages,
  ) {
    final cleanId =
        conversationId.trim().isEmpty ? 'chat_default' : conversationId.trim();
    if (remoteMessages.isEmpty) return;

    final existing = _conversations[cleanId] ?? <ChatMessageModel>[];
    final byId = <String, ChatMessageModel>{
      for (final m in existing)
        if (!m.id.startsWith('seed_')) m.id: m,
    };
    for (final rm in remoteMessages) {
      if (rm.id.isNotEmpty) {
        byId[rm.id] = rm;
      }
    }
    final merged = byId.values.toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    _conversations[cleanId] = merged;

    final controller = _streamControllers[cleanId];
    if (controller != null && !controller.isClosed) {
      controller.add(_applyLastReadReceipts(cleanId, merged));
    }
  }

  @override
  Stream<List<ChatMessageModel>> streamMessages(String conversationId) {
    final cleanId =
        conversationId.trim().isEmpty ? 'chat_default' : conversationId.trim();
    _streamControllers.putIfAbsent(
      cleanId,
      () => StreamController<List<ChatMessageModel>>.broadcast(),
    );

    return Stream<List<ChatMessageModel>>.multi((subscriber) {
      final initial = _applyLastReadReceipts(
        cleanId,
        _ensureConversationSeeded(cleanId),
      );
      subscriber.add(initial);
      final sub = _streamControllers[cleanId]!.stream.listen(
        subscriber.add,
        onError: subscriber.addError,
        onDone: subscriber.close,
      );
      subscriber.onCancel = sub.cancel;
    });
  }

  List<ConversationSummary> _summariesFor(String userId) {
    final cleanUid = userId.trim();
    if (cleanUid.isEmpty) return const [];
    final list = _summaries.values
        .where((c) => c.participantIds.contains(cleanUid))
        .map((c) => c.copyWith(unreadCount: c.unreadCountFor(cleanUid)))
        .toList()
      ..sort((a, b) => b.lastMessageTimestamp.compareTo(a.lastMessageTimestamp));
    return List<ConversationSummary>.unmodifiable(list);
  }

  @override
  Stream<List<ConversationSummary>> streamMyConversations(String userId) {
    final cleanUid = userId.trim();
    if (cleanUid.isEmpty) {
      return Stream<List<ConversationSummary>>.value(const []);
    }
    return Stream<List<ConversationSummary>>.multi((subscriber) {
      subscriber.add(_summariesFor(cleanUid));
      final sub = _inboxChangeController.stream.listen((_) {
        if (!subscriber.isClosed) {
          subscriber.add(_summariesFor(cleanUid));
        }
      });
      subscriber.onCancel = sub.cancel;
    });
  }

  @override
  Future<void> markConversationRead({
    required String conversationId,
    required String userId,
  }) async {
    final cleanId = conversationId.trim();
    final cleanUid = userId.trim();
    if (cleanId.isEmpty || cleanUid.isEmpty) return;

    final now = DateTime.now().toUtc();

    // Mark ONLY incoming messages from the OTHER user as read.
    // NEVER mark `userId`'s own outgoing messages as read.
    final list = _conversations[cleanId];
    bool messagesUpdated = false;
    if (list != null && list.isNotEmpty) {
      for (var i = 0; i < list.length; i++) {
        final msg = list[i];
        if (msg.senderId != cleanUid && !msg.isRead) {
          list[i] = msg.copyWith(isRead: true, readAt: now);
          messagesUpdated = true;
        }
      }
    }

    final existing = _summaries[cleanId];
    if (existing != null) {
      final nextCounts = Map<String, int>.from(existing.unreadCounts)
        ..[cleanUid] = 0;
      final nextLastReadAt = Map<String, DateTime>.from(existing.lastReadAt)
        ..[cleanUid] = now;
      _summaries[cleanId] = existing.copyWith(
        unreadCount: 0,
        unreadCounts: nextCounts,
        lastReadAt: nextLastReadAt,
      );
      if (!_inboxChangeController.isClosed) {
        _inboxChangeController.add(null);
      }
    }

    if (messagesUpdated || existing != null) {
      final controller = _streamControllers[cleanId];
      if (controller != null && !controller.isClosed && list != null) {
        controller.add(_applyLastReadReceipts(cleanId, list));
      }
    }
  }

  @override
  void clearSessionCache() {
    _conversations.clear();
    _summaries.clear();
    _messageSeq = 0;
    if (!_inboxChangeController.isClosed) {
      _inboxChangeController.add(null);
    }
  }
}
