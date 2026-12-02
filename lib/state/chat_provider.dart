import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/models/chat_message_model.dart';
import '../data/repositories/app_repositories.dart';
import '../data/repositories/contracts/i_chat_repository.dart';

/// Live cross-account Chat Inbox & unread counter provider.
///
/// Subscribes to `conversations` where `participantIds` contains the signed-in
/// UID, cancels streams and flushes repository caches on account switch or sign-out.
class ChatProvider extends ChangeNotifier {
  final IChatRepository? _injectedChatRepo;

  String? _boundUserId;
  List<ConversationSummary> _conversations = const [];
  StreamSubscription<List<ConversationSummary>>? _conversationsSub;
  bool _isLoading = false;
  String? _lastError;
  bool _disposed = false;

  ChatProvider({
    IChatRepository? chatRepository,
    String? initialUserId,
  }) : _injectedChatRepo = chatRepository {
    if (initialUserId != null && initialUserId.trim().isNotEmpty) {
      syncAuthSession(uid: initialUserId);
    }
  }

  IChatRepository get _repo => _injectedChatRepo ?? AppRepositories.instance.chat;

  String? get boundUserId => _boundUserId;
  List<ConversationSummary> get conversations =>
      List<ConversationSummary>.unmodifiable(_conversations);
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;

  ConversationSummary? conversationById(String conversationId) {
    final cleanId = conversationId.trim();
    if (cleanId.isEmpty) return null;
    for (final c in _conversations) {
      if (c.id == cleanId) return c;
    }
    return null;
  }

  int get totalUnreadCount {
    final uid = _boundUserId;
    var sum = 0;
    for (final c in _conversations) {
      sum += uid != null && uid.isNotEmpty ? c.unreadCountFor(uid) : c.unreadCount;
    }
    return sum;
  }

  /// Syncs active auth UID, clearing stale conversations & repository session
  /// caches on sign-out or account switch, and subscribing to live conversations.
  void syncAuthSession({required String? uid}) {
    final clean = uid?.trim();
    final normalizedNext =
        (clean != null && clean.isNotEmpty) ? clean : null;
    final previousUid = _boundUserId;

    if (previousUid == normalizedNext &&
        (normalizedNext == null || _conversationsSub != null)) {
      return;
    }

    _boundUserId = normalizedNext;
    unawaited(_conversationsSub?.cancel());
    _conversationsSub = null;
    _repo.clearSessionCache();
    _conversations = const [];
    _lastError = null;

    if (normalizedNext == null) {
      _isLoading = false;
      _safeNotify();
      return;
    }

    _subscribe(normalizedNext);
  }

  void _subscribe(String uid) {
    _isLoading = true;
    _lastError = null;
    _safeNotify();

    try {
      _conversationsSub = _repo.streamMyConversations(uid).listen(
        (items) {
          if (_disposed || _boundUserId != uid) return;
          _conversations = items;
          _isLoading = false;
          _lastError = null;
          _safeNotify();
        },
        onError: (Object err, StackTrace st) {
          if (_disposed) return;
          _isLoading = false;
          _lastError = err.toString();
          if (kDebugMode) {
            debugPrint('[ChatProvider] streamMyConversations($uid) failed: $err');
          }
          _safeNotify();
        },
      );
    } catch (e) {
      _isLoading = false;
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint('[ChatProvider] Failed to start inbox stream for $uid: $e');
      }
      _safeNotify();
    }
  }

  /// Sends a text and/or attachment message via the configured repository.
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
    return _repo.sendMessage(
      conversationId: conversationId,
      senderId: senderId,
      senderName: senderName,
      text: text,
      attachmentUrl: attachmentUrl,
      attachmentName: attachmentName,
      attachmentType: attachmentType,
      attachmentSizeBytes: attachmentSizeBytes,
      recipientId: recipientId,
      recipientName: recipientName,
      tripRoute: tripRoute,
      contextType: contextType,
      contextId: contextId,
    );
  }

  /// Marks a conversation as read locally and in Firestore (updating incoming
  /// messages from the other user and recording `lastReadAt.{uid}`).
  Future<void> markConversationRead({
    required String conversationId,
    String? userId,
  }) async {
    final cleanId = conversationId.trim();
    final effectiveUid = (userId != null && userId.trim().isNotEmpty)
        ? userId.trim()
        : (_boundUserId ?? '');
    if (cleanId.isEmpty || effectiveUid.isEmpty) return;

    final now = DateTime.now().toUtc();
    _conversations = _conversations.map((c) {
      if (c.id != cleanId) return c;
      final nextCounts = Map<String, int>.from(c.unreadCounts)
        ..[effectiveUid] = 0;
      final nextLastReadAt = Map<String, DateTime>.from(c.lastReadAt)
        ..[effectiveUid] = now;
      return c.copyWith(
        unreadCount: 0,
        unreadCounts: nextCounts,
        lastReadAt: nextLastReadAt,
      );
    }).toList();
    _safeNotify();

    try {
      await _repo.markConversationRead(
        conversationId: cleanId,
        userId: effectiveUid,
      );
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) {
        debugPrint(
          '[ChatProvider] markConversationRead($cleanId) failed: $e',
        );
      }
      _safeNotify();
    }
  }

  void refresh() {
    final uid = _boundUserId;
    if (uid == null || uid.isEmpty) return;
    unawaited(_conversationsSub?.cancel());
    _conversationsSub = null;
    _subscribe(uid);
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_conversationsSub?.cancel());
    _conversationsSub = null;
    super.dispose();
  }
}
