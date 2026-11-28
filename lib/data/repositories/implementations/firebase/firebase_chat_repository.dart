import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/config/app_environment.dart';
import '../../../models/chat_message_model.dart';
import '../../../services/firebase_firestore_service.dart';
import '../../contracts/i_chat_repository.dart';
import '../../firebase_notification_writer.dart';
import '../chat_repository_impl.dart';

class FirebaseChatRepository implements IChatRepository {
  final FirebaseFirestore? _injectedFirestore;
  final fb_auth.FirebaseAuth? _injectedAuth;
  final ChatRepositoryImpl _localFallback = ChatRepositoryImpl();
  final Map<String, List<ChatMessageModel>> _sessionSentByConversation = {};
  final Map<String, StreamController<List<ChatMessageModel>>>
      _liveStreamControllers = {};
  final Set<String> _existingConversationIds = {};
  final Map<String, List<String>> _cachedParticipantsByConversation = {};
  int _liveMsgSeq = 0;

  FirebaseChatRepository({
    FirebaseFirestore? firestore,
    fb_auth.FirebaseAuth? auth,
  })  : _injectedFirestore = firestore,
        _injectedAuth = auth;

  /// Clears all per-session message & conversation caches to prevent
  /// cross-account leakage on sign-out or account switch.
  @override
  void clearSessionCache() {
    _sessionSentByConversation.clear();
    _existingConversationIds.clear();
    _cachedParticipantsByConversation.clear();
    _liveMsgSeq = 0;
    _localFallback.clearSessionCache();
  }

  /// Closes and evicts all active broadcast controllers to prevent memory leaks.
  Future<void> dispose() async {
    final controllers = List<StreamController<List<ChatMessageModel>>>.from(
      _liveStreamControllers.values,
    );
    _liveStreamControllers.clear();
    clearSessionCache();
    for (final controller in controllers) {
      if (!controller.isClosed) {
        await controller.close();
      }
    }
  }

  bool get _isLiveBackendMode =>
      AppEnvironment.isFirebaseRuntimeActive ||
      AppEnvironment.flavor != AppFlavor.development;

  bool get _canUseFirestore {
    if (_injectedFirestore != null) return true;
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  String? get _currentAuthUid {
    try {
      final auth = _injectedAuth;
      if (auth != null) {
        final uid = auth.currentUser?.uid.trim();
        return (uid != null && uid.isNotEmpty) ? uid : null;
      }
      if (Firebase.apps.isEmpty) return null;
      final uid = fb_auth.FirebaseAuth.instance.currentUser?.uid;
      return (uid != null && uid.trim().isNotEmpty) ? uid.trim() : null;
    } catch (_) {
      return null;
    }
  }

  bool get _isFirestoreSessionActive =>
      _canUseFirestore &&
      (_injectedFirestore != null || _currentAuthUid != null);

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  List<ChatMessageModel> _mergeSessionMessages(
    String conversationId,
    List<ChatMessageModel> remoteMessages,
  ) {
    final sessionSent =
        _sessionSentByConversation[conversationId] ?? const <ChatMessageModel>[];
    if (remoteMessages.isEmpty && sessionSent.isEmpty) {
      return const <ChatMessageModel>[];
    }
    final byId = <String, ChatMessageModel>{};
    for (final m in sessionSent) {
      if (m.id.isNotEmpty) {
        byId[m.id] = m;
      }
    }
    for (final m in remoteMessages) {
      if (m.id.isNotEmpty) {
        byId[m.id] = m;
      }
    }
    final merged = byId.values.toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return List<ChatMessageModel>.unmodifiable(merged);
  }

  StreamController<List<ChatMessageModel>> _ensureLiveController(
    String cleanId,
  ) {
    final existing = _liveStreamControllers[cleanId];
    if (existing != null && !existing.isClosed) {
      return existing;
    }
    late final StreamController<List<ChatMessageModel>> controller;
    controller = StreamController<List<ChatMessageModel>>.broadcast(
      onCancel: () {
        if (!controller.hasListener) {
          _liveStreamControllers.remove(cleanId);
          unawaited(controller.close());
        }
      },
    );
    _liveStreamControllers[cleanId] = controller;
    return controller;
  }

  Stream<List<ChatMessageModel>> _streamSessionMessages(String cleanId) {
    final controller = _ensureLiveController(cleanId);
    return Stream<List<ChatMessageModel>>.multi((subscriber) {
      final initial = List<ChatMessageModel>.unmodifiable(
        _sessionSentByConversation[cleanId] ?? const <ChatMessageModel>[],
      );
      subscriber.add(initial);
      final sub = controller.stream.listen(
        subscriber.add,
        onError: subscriber.addError,
        onDone: subscriber.close,
      );
      subscriber.onCancel = sub.cancel;
    });
  }

  @override
  Future<List<ChatMessageModel>> getMessages(
    String conversationId, {
    String? peerName,
    String? routeContext,
  }) async {
    final cleanId =
        conversationId.trim().isEmpty ? 'chat_default' : conversationId.trim();

    if (!_isFirestoreSessionActive) {
      if (_isLiveBackendMode) {
        return List<ChatMessageModel>.unmodifiable(
          _sessionSentByConversation[cleanId] ?? const <ChatMessageModel>[],
        );
      }
      return _localFallback.getMessages(
        cleanId,
        peerName: peerName,
        routeContext: routeContext,
      );
    }

    try {
      final snapshot = await _firestore
          .collection(FirestoreCollections.conversations)
          .doc(cleanId)
          .collection(FirestoreCollections.messages)
          .orderBy('timestamp', descending: false)
          .get()
          .timeout(const Duration(seconds: 6));

      final remoteMessages = snapshot.docs
          .map(
            (doc) => ChatMessageModel.fromJson(
              normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
            ),
          )
          .toList();

      return _mergeSessionMessages(cleanId, remoteMessages);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FirebaseChatRepository] getMessages($cleanId) failed: $e');
      }
      return List<ChatMessageModel>.unmodifiable(
        _sessionSentByConversation[cleanId] ?? const <ChatMessageModel>[],
      );
    }
  }

  @override
  Future<ChatMessageModel> sendMessage({
    required String conversationId,
    required String senderId,
    required String senderName,
    required String text,
    String? attachmentUrl,
    String? recipientId,
    String? recipientName,
    String? tripRoute,
    String? contextType,
    String? contextId,
  }) async {
    final authUid = _currentAuthUid;
    final effectiveSenderId = (authUid != null && authUid.isNotEmpty)
        ? authUid
        : (senderId.trim().isEmpty ? 'usr_me_local' : senderId.trim());
    final effectiveSenderName =
        senderName.trim().length >= 2 ? senderName.trim() : 'مستخدم مشوار';
    final cleanRecipientArg = recipientId?.trim() ?? '';
    final hasValidRecipientArg = cleanRecipientArg.isNotEmpty &&
        cleanRecipientArg != effectiveSenderId &&
        !cleanRecipientArg.startsWith('peer_');

    final cleanId = conversationId.trim().isNotEmpty
        ? conversationId.trim()
        : (hasValidRecipientArg
            ? IChatRepository.canonicalConversationId(
                uidA: effectiveSenderId,
                uidB: cleanRecipientArg,
                contextType: contextType ?? 'direct',
                contextId: contextId ?? '',
              )
            : 'chat_default');

    if (!_isFirestoreSessionActive && !_isLiveBackendMode) {
      return _localFallback.sendMessage(
        conversationId: cleanId,
        senderId: effectiveSenderId,
        senderName: effectiveSenderName,
        text: text,
        attachmentUrl: attachmentUrl,
        recipientId: hasValidRecipientArg ? cleanRecipientArg : null,
        recipientName: recipientName,
        tripRoute: tripRoute,
        contextType: contextType,
        contextId: contextId,
      );
    }

    final cleanText = text.trim();
    if (cleanText.isEmpty) {
      throw ArgumentError('Message text cannot be empty');
    }

    final localMessage = ChatMessageModel(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}_${++_liveMsgSeq}',
      conversationId: cleanId,
      senderId: effectiveSenderId,
      senderName: effectiveSenderName,
      text: cleanText,
      timestamp: DateTime.now(),
      isRead: true,
      attachmentUrl:
          (attachmentUrl != null && attachmentUrl.trim().isNotEmpty)
              ? attachmentUrl.trim()
              : null,
    );

    if (!_isFirestoreSessionActive) {
      final sessionList = _sessionSentByConversation.putIfAbsent(
        cleanId,
        () => <ChatMessageModel>[],
      );
      sessionList.add(localMessage);
      final controller = _liveStreamControllers[cleanId];
      if (controller != null && !controller.isClosed) {
        controller.add(List<ChatMessageModel>.unmodifiable(sessionList));
      }
      return localMessage;
    }

    final convRef =
        _firestore.collection(FirestoreCollections.conversations).doc(cleanId);
    final msgRef =
        convRef.collection(FirestoreCollections.messages).doc(localMessage.id);

    final truncatedPreview =
        cleanText.length > 500 ? cleanText.substring(0, 500) : cleanText;
    final cleanRecipientName =
        (recipientName != null && recipientName.trim().length >= 2)
            ? recipientName.trim()
            : null;
    final cleanRoute =
        (tripRoute != null && tripRoute.trim().isNotEmpty)
            ? tripRoute.trim()
            : null;
    final cleanContextType =
        (contextType != null && contextType.trim().isNotEmpty)
            ? contextType.trim()
            : null;
    final cleanContextId =
        (contextId != null && contextId.trim().isNotEmpty)
            ? contextId.trim()
            : null;

    bool conversationExists = _existingConversationIds.contains(cleanId);
    String resolvedRecipientId = hasValidRecipientArg ? cleanRecipientArg : '';

    if (!conversationExists || resolvedRecipientId.isEmpty) {
      try {
        final snap = await convRef.get().timeout(const Duration(seconds: 6));
        conversationExists = snap.exists;
        if (conversationExists) {
          _existingConversationIds.add(cleanId);
          final rawParticipants = snap.data()?['participantIds'];
          if (rawParticipants is Iterable) {
            final ids = rawParticipants
                .map((e) => e.toString().trim())
                .where((e) => e.isNotEmpty)
                .toList();
            _cachedParticipantsByConversation[cleanId] = ids;
            if (resolvedRecipientId.isEmpty) {
              for (final pid in ids) {
                if (pid != effectiveSenderId && !pid.startsWith('peer_')) {
                  resolvedRecipientId = pid;
                  break;
                }
              }
            }
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            '[FirebaseChatRepository] Conversation lookup for $cleanId: $e',
          );
        }
      }
    } else if (resolvedRecipientId.isEmpty) {
      final cached = _cachedParticipantsByConversation[cleanId] ?? const [];
      for (final pid in cached) {
        if (pid != effectiveSenderId && !pid.startsWith('peer_')) {
          resolvedRecipientId = pid;
          break;
        }
      }
    }

    if (!conversationExists &&
        (resolvedRecipientId.isEmpty ||
            resolvedRecipientId == effectiveSenderId ||
            resolvedRecipientId.startsWith('peer_'))) {
      throw StateError(
        'Cannot create conversation $cleanId without a valid recipientId.',
      );
    }

    try {
      if (conversationExists) {
        // Strictly omit immutable `contextType` and `contextId` on updates so
        // `firestore.rules` permits updating `unreadCounts` & `participantNames`.
        final updatePatch = <String, dynamic>{
          'lastMessage': truncatedPreview,
          'lastMessageTimestamp': FieldValue.serverTimestamp(),
          'lastSenderId': effectiveSenderId,
          'updatedAt': FieldValue.serverTimestamp(),
          'participantNames.$effectiveSenderId': effectiveSenderName,
          if (resolvedRecipientId.isNotEmpty && cleanRecipientName != null)
            'participantNames.$resolvedRecipientId': cleanRecipientName,
          if (resolvedRecipientId.isNotEmpty)
            'unreadCounts.$resolvedRecipientId': FieldValue.increment(1),
          if (cleanRoute != null) 'tripRoute': cleanRoute,
        };
        try {
          await convRef.update(updatePatch).timeout(const Duration(seconds: 6));
        } on FirebaseException catch (e) {
          if (e.code != 'permission-denied') rethrow;
          // Fallback to core fields while preserving unreadCounts if optional metadata was rejected.
          try {
            await convRef
                .update({
                  'lastMessage': truncatedPreview,
                  'lastMessageTimestamp': FieldValue.serverTimestamp(),
                  'lastSenderId': effectiveSenderId,
                  if (resolvedRecipientId.isNotEmpty)
                    'unreadCounts.$resolvedRecipientId': FieldValue.increment(1),
                  'updatedAt': FieldValue.serverTimestamp(),
                })
                .timeout(const Duration(seconds: 6));
          } on FirebaseException catch (innerErr) {
            if (innerErr.code != 'permission-denied') rethrow;
            await convRef
                .update({
                  'lastMessage': truncatedPreview,
                  'lastMessageTimestamp': FieldValue.serverTimestamp(),
                  'lastSenderId': effectiveSenderId,
                  'updatedAt': FieldValue.serverTimestamp(),
                })
                .timeout(const Duration(seconds: 6));
          }
        }
      } else {
        final sortedParticipants = <String>[
          effectiveSenderId,
          resolvedRecipientId,
        ]..sort();
        final participantNamesMap = <String, String>{
          effectiveSenderId: effectiveSenderName,
          if (cleanRecipientName != null)
            resolvedRecipientId: cleanRecipientName,
        };
        final unreadCountsMap = <String, int>{
          effectiveSenderId: 0,
          resolvedRecipientId: 1,
        };
        final createPayload = <String, dynamic>{
          'id': cleanId,
          'participantIds': sortedParticipants,
          'participantNames': participantNamesMap,
          'unreadCounts': unreadCountsMap,
          'lastMessage': truncatedPreview,
          'lastMessageTimestamp': FieldValue.serverTimestamp(),
          'lastSenderId': effectiveSenderId,
          if (cleanRoute != null) 'tripRoute': cleanRoute,
          if (cleanContextType != null) 'contextType': cleanContextType,
          if (cleanContextId != null) 'contextId': cleanContextId,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        };
        await convRef.set(createPayload).timeout(const Duration(seconds: 6));
        _existingConversationIds.add(cleanId);
        _cachedParticipantsByConversation[cleanId] = sortedParticipants;
      }

      final payload = <String, dynamic>{
        'id': localMessage.id,
        'conversationId': cleanId,
        'senderId': effectiveSenderId,
        'senderName': effectiveSenderName,
        'text': localMessage.text,
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
        if (localMessage.attachmentUrl != null)
          'attachmentUrl': localMessage.attachmentUrl,
      };

      await msgRef.set(payload).timeout(const Duration(seconds: 6));
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseChatRepository] sendMessage($cleanId) failed: $e\n$st',
        );
      }
      rethrow;
    }

    final sessionList = _sessionSentByConversation.putIfAbsent(
      cleanId,
      () => <ChatMessageModel>[],
    );
    sessionList.add(localMessage);
    final controller = _liveStreamControllers[cleanId];
    if (controller != null && !controller.isClosed) {
      controller.add(List<ChatMessageModel>.unmodifiable(sessionList));
    }

    if (resolvedRecipientId.isNotEmpty &&
        resolvedRecipientId != effectiveSenderId) {
      final preview = cleanText.length > 180
          ? '${cleanText.substring(0, 180)}...'
          : cleanText;
      unawaited(
        FirebaseNotificationWriter.send(
          firestore: _firestore,
          auth: _injectedAuth,
          recipientId: resolvedRecipientId,
          senderId: effectiveSenderId,
          senderName: effectiveSenderName,
          type: 'chat_message',
          category: 'chat',
          title: 'رسالة جديدة من $effectiveSenderName',
          titleAr: 'رسالة جديدة من $effectiveSenderName',
          titleEn: 'New message from $effectiveSenderName',
          body: preview,
          bodyAr: preview,
          bodyEn: preview,
          conversationId: cleanId,
          targetRoute: '/chat/$cleanId',
        ),
      );
    }

    return localMessage;
  }

  @override
  Stream<List<ChatMessageModel>> streamMessages(String conversationId) {
    final cleanId =
        conversationId.trim().isEmpty ? 'chat_default' : conversationId.trim();

    if (!_isFirestoreSessionActive) {
      if (_isLiveBackendMode) {
        return _streamSessionMessages(cleanId);
      }
      return _localFallback.streamMessages(cleanId);
    }

    return Stream<List<ChatMessageModel>>.multi((subscriber) {
      StreamSubscription<List<ChatMessageModel>>? sessionSub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? firestoreSub;

      void switchToSessionFallback() {
        if (sessionSub != null) return;
        sessionSub = _streamSessionMessages(cleanId).listen(
          subscriber.add,
          onError: subscriber.addError,
        );
      }

      try {
        firestoreSub = _firestore
            .collection(FirestoreCollections.conversations)
            .doc(cleanId)
            .collection(FirestoreCollections.messages)
            .orderBy('timestamp', descending: false)
            .snapshots()
            .listen(
          (snapshot) {
            final remote = snapshot.docs
                .map(
                  (doc) => ChatMessageModel.fromJson(
                    normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
                  ),
                )
                .toList();
            final merged = _mergeSessionMessages(cleanId, remote);
            if (!subscriber.isClosed) {
              subscriber.add(merged);
            }
          },
          onError: (Object err) {
            if (kDebugMode) {
              debugPrint(
                '[FirebaseChatRepository] streamMessages($cleanId) error: $err',
              );
            }
            switchToSessionFallback();
          },
        );
      } catch (err) {
        if (kDebugMode) {
          debugPrint(
            '[FirebaseChatRepository] streamMessages($cleanId) init error: $err',
          );
        }
        switchToSessionFallback();
      }

      subscriber.onCancel = () async {
        await firestoreSub?.cancel();
        await sessionSub?.cancel();
      };
    });
  }

  @override
  Stream<List<ConversationSummary>> streamMyConversations(String userId) {
    final cleanUid = userId.trim();
    if (cleanUid.isEmpty) {
      return Stream<List<ConversationSummary>>.value(const []);
    }

    if (!_isFirestoreSessionActive) {
      if (_isLiveBackendMode) {
        return Stream<List<ConversationSummary>>.value(const []);
      }
      return _localFallback.streamMyConversations(cleanUid);
    }

    return Stream<List<ConversationSummary>>.multi((subscriber) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? primarySub;
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? fallbackSub;

      void emit(QuerySnapshot<Map<String, dynamic>> snapshot) {
        final list = snapshot.docs
            .map((doc) {
              final normalized =
                  normalizeFirestoreDocument(doc.data(), fallbackId: doc.id);
              final summary = ConversationSummary.fromJson(
                normalized,
                currentUserId: cleanUid,
              );
              if (summary.id.isNotEmpty) {
                _existingConversationIds.add(summary.id);
                if (summary.participantIds.isNotEmpty) {
                  _cachedParticipantsByConversation[summary.id] =
                      summary.participantIds;
                }
              }
              return summary;
            })
            .where((c) => c.id.isNotEmpty)
            .toList()
          ..sort(
            (a, b) => b.lastMessageTimestamp.compareTo(a.lastMessageTimestamp),
          );
        if (!subscriber.isClosed) {
          subscriber.add(List<ConversationSummary>.unmodifiable(list));
        }
      }

      void startUnorderedFallback() {
        if (fallbackSub != null) return;
        fallbackSub = _firestore
            .collection(FirestoreCollections.conversations)
            .where('participantIds', arrayContains: cleanUid)
            .limit(50)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                if (kDebugMode) {
                  debugPrint(
                    '[FirebaseChatRepository] Fallback conversations stream error: $err',
                  );
                }
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      }

      try {
        primarySub = _firestore
            .collection(FirestoreCollections.conversations)
            .where('participantIds', arrayContains: cleanUid)
            .orderBy('lastMessageTimestamp', descending: true)
            .limit(50)
            .snapshots()
            .listen(
              emit,
              onError: (Object err, StackTrace st) {
                if (err is FirebaseException &&
                    err.code == 'failed-precondition') {
                  if (kDebugMode) {
                    debugPrint(
                      '[FirebaseChatRepository] conversations index still building, using unordered fallback.',
                    );
                  }
                  unawaited(primarySub?.cancel());
                  startUnorderedFallback();
                  return;
                }
                if (kDebugMode) {
                  debugPrint(
                    '[FirebaseChatRepository] streamMyConversations($cleanUid) error: $err',
                  );
                }
                if (!subscriber.isClosed) subscriber.addError(err, st);
              },
            );
      } catch (err, st) {
        if (err is FirebaseException && err.code == 'failed-precondition') {
          startUnorderedFallback();
        } else if (!subscriber.isClosed) {
          subscriber.addError(err, st);
        }
      }

      subscriber.onCancel = () async {
        await primarySub?.cancel();
        await fallbackSub?.cancel();
      };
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

    if (!_isFirestoreSessionActive) {
      if (!_isLiveBackendMode) {
        await _localFallback.markConversationRead(
          conversationId: cleanId,
          userId: cleanUid,
        );
      }
      return;
    }

    try {
      await _firestore
          .collection(FirestoreCollections.conversations)
          .doc(cleanId)
          .update({
        'unreadCounts.$cleanUid': 0,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseChatRepository] markConversationRead($cleanId, $cleanUid) failed: $e',
        );
      }
    }
  }
}
