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
  final Map<String, Map<String, DateTime>> _cachedLastReadAtByConversation = {};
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
    _cachedLastReadAtByConversation.clear();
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

  Map<String, DateTime> _extractLastReadAtMap(Map<String, dynamic>? rawDoc) {
    final result = <String, DateTime>{};
    if (rawDoc == null) return result;
    final raw = rawDoc['lastReadAt'];
    if (raw is Map) {
      raw.forEach((key, value) {
        final k = key.toString().trim();
        if (k.isEmpty) return;
        DateTime? parsed;
        if (value is Timestamp) {
          parsed = value.toDate().toUtc();
        } else if (value is DateTime) {
          parsed = value.toUtc();
        } else if (value is String && value.trim().isNotEmpty) {
          parsed = DateTime.tryParse(value.trim())?.toUtc();
        } else if (value is int) {
          parsed = DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
        }
        if (parsed != null) {
          result[k] = parsed;
        }
      });
    }
    return result;
  }

  List<ChatMessageModel> _applyReadReceipts(
    String conversationId,
    List<ChatMessageModel> messages, {
    Map<String, DateTime>? overrideLastReadAt,
  }) {
    final lastReadMap =
        overrideLastReadAt ?? _cachedLastReadAtByConversation[conversationId];
    if (lastReadMap == null || lastReadMap.isEmpty) {
      return List<ChatMessageModel>.unmodifiable(messages);
    }

    final resolved = messages.map((msg) {
      if (msg.isRead) return msg;
      DateTime? otherReadAt;
      for (final entry in lastReadMap.entries) {
        // Strictly check OTHER participants only — NEVER the message's own sender!
        if (entry.key.isNotEmpty && entry.key != msg.senderId) {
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

  List<ChatMessageModel> _mergeSessionMessages(
    String conversationId,
    List<ChatMessageModel> remoteMessages, {
    Map<String, DateTime>? overrideLastReadAt,
  }) {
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
    return _applyReadReceipts(
      conversationId,
      merged,
      overrideLastReadAt: overrideLastReadAt,
    );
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
      final initial = _applyReadReceipts(
        cleanId,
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
        return _applyReadReceipts(
          cleanId,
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
      final convRef =
          _firestore.collection(FirestoreCollections.conversations).doc(cleanId);
      final snapshot = await convRef
          .collection(FirestoreCollections.messages)
          .orderBy('timestamp', descending: false)
          .get()
          .timeout(const Duration(seconds: 6));

      try {
        final convSnap = await convRef.get().timeout(const Duration(seconds: 4));
        if (convSnap.exists) {
          final parsedReadAt = _extractLastReadAtMap(convSnap.data());
          if (parsedReadAt.isNotEmpty) {
            _cachedLastReadAtByConversation[cleanId] = parsedReadAt;
          }
        }
      } catch (_) {
        // Best-effort read receipt enrichment.
      }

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
      return _applyReadReceipts(
        cleanId,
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
    String? attachmentName,
    String? attachmentType,
    int? attachmentSizeBytes,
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
        attachmentName: attachmentName,
        attachmentType: attachmentType,
        attachmentSizeBytes: attachmentSizeBytes,
        recipientId: hasValidRecipientArg ? cleanRecipientArg : null,
        recipientName: recipientName,
        tripRoute: tripRoute,
        contextType: contextType,
        contextId: contextId,
      );
    }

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

    // New outgoing messages ALWAYS start unread (`isRead: false`).
    final localMessage = ChatMessageModel(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}_${++_liveMsgSeq}',
      conversationId: cleanId,
      senderId: effectiveSenderId,
      senderName: effectiveSenderName,
      text: cleanText,
      timestamp: DateTime.now(),
      isRead: false,
      attachmentUrl: cleanAttachmentUrl,
      attachmentName: cleanAttachmentName,
      attachmentType: cleanAttachmentType,
      attachmentSizeBytes: attachmentSizeBytes,
    );

    if (!_isFirestoreSessionActive) {
      final sessionList = _sessionSentByConversation.putIfAbsent(
        cleanId,
        () => <ChatMessageModel>[],
      );
      sessionList.add(localMessage);
      final controller = _liveStreamControllers[cleanId];
      if (controller != null && !controller.isClosed) {
        controller.add(_applyReadReceipts(cleanId, sessionList));
      }
      return localMessage;
    }

    final convRef =
        _firestore.collection(FirestoreCollections.conversations).doc(cleanId);
    final msgRef =
        convRef.collection(FirestoreCollections.messages).doc(localMessage.id);

    final truncatedPreview = IChatRepository.buildLastMessagePreview(
      text: cleanText,
      attachmentUrl: cleanAttachmentUrl,
      attachmentName: cleanAttachmentName,
      attachmentType: cleanAttachmentType,
      maxLength: 500,
    );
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
          final parsedReadAt = _extractLastReadAtMap(snap.data());
          if (parsedReadAt.isNotEmpty) {
            _cachedLastReadAtByConversation[cleanId] = parsedReadAt;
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
        if (localMessage.attachmentName != null)
          'attachmentName': localMessage.attachmentName,
        if (localMessage.attachmentType != null)
          'attachmentType': localMessage.attachmentType,
        if (localMessage.attachmentSizeBytes != null)
          'attachmentSizeBytes': localMessage.attachmentSizeBytes,
      };

      await msgRef.set(payload).timeout(const Duration(seconds: 8));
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
      controller.add(_applyReadReceipts(cleanId, sessionList));
    }

    if (resolvedRecipientId.isNotEmpty &&
        resolvedRecipientId != effectiveSenderId) {
      final preview = truncatedPreview.length > 180
          ? '${truncatedPreview.substring(0, 180)}...'
          : truncatedPreview;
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
      StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? convDocSub;

      List<ChatMessageModel> latestRemote = const <ChatMessageModel>[];
      bool hasReceivedRemote = false;

      void emitLatest() {
        if (subscriber.isClosed || !hasReceivedRemote) return;
        final merged = _mergeSessionMessages(cleanId, latestRemote);
        subscriber.add(merged);
      }

      void switchToSessionFallback() {
        if (sessionSub != null) return;
        sessionSub = _streamSessionMessages(cleanId).listen(
          subscriber.add,
          onError: subscriber.addError,
        );
      }

      try {
        final convRef = _firestore
            .collection(FirestoreCollections.conversations)
            .doc(cleanId);

        // Listen to parent conversation doc so `lastReadAt.{otherUid}` updates
        // flip older messages cleanly to `✓✓` in real time.
        convDocSub = convRef.snapshots().listen(
          (docSnap) {
            if (!docSnap.exists) return;
            _existingConversationIds.add(cleanId);
            final parsedReadAt = _extractLastReadAtMap(docSnap.data());
            if (parsedReadAt.isNotEmpty) {
              _cachedLastReadAtByConversation[cleanId] = parsedReadAt;
              emitLatest();
            }
          },
          onError: (_) {
            // Non-fatal: individual message `isRead` updates still flow below.
          },
        );

        firestoreSub = convRef
            .collection(FirestoreCollections.messages)
            .orderBy('timestamp', descending: false)
            .snapshots()
            .listen(
          (snapshot) {
            latestRemote = snapshot.docs
                .map(
                  (doc) => ChatMessageModel.fromJson(
                    normalizeFirestoreDocument(doc.data(), fallbackId: doc.id),
                  ),
                )
                .toList();
            hasReceivedRemote = true;
            emitLatest();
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
        await convDocSub?.cancel();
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
                if (summary.lastReadAt.isNotEmpty) {
                  _cachedLastReadAtByConversation[summary.id] =
                      summary.lastReadAt;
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

    final now = DateTime.now().toUtc();
    _cachedLastReadAtByConversation
        .putIfAbsent(cleanId, () => <String, DateTime>{})[cleanUid] = now;

    // Update any cached incoming messages locally (NEVER own outgoing messages).
    final cachedSession = _sessionSentByConversation[cleanId];
    if (cachedSession != null && cachedSession.isNotEmpty) {
      for (var i = 0; i < cachedSession.length; i++) {
        final msg = cachedSession[i];
        if (msg.senderId != cleanUid && !msg.isRead) {
          cachedSession[i] = msg.copyWith(isRead: true, readAt: now);
        }
      }
    }

    if (!_isFirestoreSessionActive) {
      if (!_isLiveBackendMode) {
        await _localFallback.markConversationRead(
          conversationId: cleanId,
          userId: cleanUid,
        );
      }
      return;
    }

    final convRef =
        _firestore.collection(FirestoreCollections.conversations).doc(cleanId);

    // 1) Update conversation unread count + `lastReadAt.{uid}`
    try {
      await convRef.update({
        'unreadCounts.$cleanUid': 0,
        'lastReadAt.$cleanUid': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 6));
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        // Fallback when deployed rules do not yet whitelist `lastReadAt`.
        try {
          await convRef.update({
            'unreadCounts.$cleanUid': 0,
            'updatedAt': FieldValue.serverTimestamp(),
          }).timeout(const Duration(seconds: 6));
        } catch (fallbackErr) {
          if (kDebugMode) {
            debugPrint(
              '[FirebaseChatRepository] markConversationRead fallback($cleanId) failed: $fallbackErr',
            );
          }
        }
      } else if (kDebugMode) {
        debugPrint(
          '[FirebaseChatRepository] markConversationRead($cleanId, $cleanUid) conv update failed: $e',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseChatRepository] markConversationRead($cleanId, $cleanUid) failed: $e',
        );
      }
    }

    // 2) Mark incoming messages (`senderId != cleanUid && isRead != true`) as read in Firestore.
    // Querying `isRead == false` avoids needing a composite index; filtering
    // `senderId != cleanUid` client-side guarantees we NEVER mark our own outgoing
    // messages as read when WE open the chat.
    try {
      final unreadSnapshot = await convRef
          .collection(FirestoreCollections.messages)
          .where('isRead', isEqualTo: false)
          .get()
          .timeout(const Duration(seconds: 6));

      final incomingUnreadDocs = unreadSnapshot.docs.where((doc) {
        final data = doc.data();
        final sender = (data['senderId'] ?? '').toString().trim();
        return sender.isNotEmpty && sender != cleanUid;
      }).toList();

      if (incomingUnreadDocs.isEmpty) return;

      const chunkSize = 400;
      for (var start = 0; start < incomingUnreadDocs.length; start += chunkSize) {
        final end = (start + chunkSize < incomingUnreadDocs.length)
            ? start + chunkSize
            : incomingUnreadDocs.length;
        final chunk = incomingUnreadDocs.sublist(start, end);

        try {
          final batch = _firestore.batch();
          for (final doc in chunk) {
            batch.update(doc.reference, {
              'isRead': true,
              'readAt': FieldValue.serverTimestamp(),
            });
          }
          await batch.commit().timeout(const Duration(seconds: 6));
        } on FirebaseException catch (e) {
          if (e.code != 'permission-denied') rethrow;
          // Fallback for rules that strictly allow only `['isRead']` on mark-read updates.
          final fallbackBatch = _firestore.batch();
          for (final doc in chunk) {
            fallbackBatch.update(doc.reference, {'isRead': true});
          }
          await fallbackBatch.commit().timeout(const Duration(seconds: 6));
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          '[FirebaseChatRepository] markConversationRead($cleanId, $cleanUid) message batch failed: $e',
        );
      }
    }
  }
}
