class ChatMessageModel {
  final String id;
  final String conversationId;
  final String senderId;
  final String senderName;
  final String text;
  final DateTime timestamp;
  final bool isRead;
  final DateTime? readAt;
  final String? attachmentUrl;
  final String? attachmentName;
  final String? attachmentType; // 'image' or 'file'
  final int? attachmentSizeBytes;

  const ChatMessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.timestamp,
    this.isRead = false,
    this.readAt,
    this.attachmentUrl,
    this.attachmentName,
    this.attachmentType,
    this.attachmentSizeBytes,
  });

  bool get hasAttachment =>
      attachmentUrl != null && attachmentUrl!.trim().isNotEmpty;

  bool get isImageAttachment {
    if (!hasAttachment) return false;
    final cleanType = attachmentType?.trim().toLowerCase();
    if (cleanType == 'image') return true;
    if (cleanType == 'file') return false;
    final url = attachmentUrl!.trim().toLowerCase();
    if (url.startsWith('data:image/')) return true;
    final target = (attachmentName ?? url).toLowerCase();
    return target.endsWith('.jpg') ||
        target.endsWith('.jpeg') ||
        target.endsWith('.png') ||
        target.endsWith('.webp') ||
        target.endsWith('.gif') ||
        target.endsWith('.heic') ||
        target.endsWith('.heif');
  }

  String get formattedAttachmentSize {
    final size = attachmentSizeBytes;
    if (size == null || size <= 0) return '';
    if (size < 1024) return '$size B';
    final kb = size / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(2)} MB';
  }

  ChatMessageModel copyWith({
    String? id,
    String? conversationId,
    String? senderId,
    String? senderName,
    String? text,
    DateTime? timestamp,
    bool? isRead,
    DateTime? readAt,
    String? attachmentUrl,
    String? attachmentName,
    String? attachmentType,
    int? attachmentSizeBytes,
  }) {
    return ChatMessageModel(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      text: text ?? this.text,
      timestamp: timestamp ?? this.timestamp,
      isRead: isRead ?? this.isRead,
      readAt: readAt ?? this.readAt,
      attachmentUrl: attachmentUrl ?? this.attachmentUrl,
      attachmentName: attachmentName ?? this.attachmentName,
      attachmentType: attachmentType ?? this.attachmentType,
      attachmentSizeBytes: attachmentSizeBytes ?? this.attachmentSizeBytes,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'conversationId': conversationId,
      'senderId': senderId,
      'senderName': senderName,
      'text': text,
      'timestamp': timestamp.toIso8601String(),
      'isRead': isRead,
      if (readAt != null) 'readAt': readAt!.toUtc().toIso8601String(),
      'attachmentUrl': attachmentUrl,
      if (attachmentName != null) 'attachmentName': attachmentName,
      if (attachmentType != null) 'attachmentType': attachmentType,
      if (attachmentSizeBytes != null)
        'attachmentSizeBytes': attachmentSizeBytes,
    };
  }

  static DateTime? _parseOptionalTimestamp(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw;
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim());
    }
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
    }
    return null;
  }

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    final rawAttachmentUrl = json['attachmentUrl']?.toString().trim();
    final rawAttachmentName = json['attachmentName']?.toString().trim();
    final rawAttachmentType = json['attachmentType']?.toString().trim();
    return ChatMessageModel(
      id: (json['id'] ?? '').toString(),
      conversationId: (json['conversationId'] ?? '').toString(),
      senderId: (json['senderId'] ?? '').toString(),
      senderName: (json['senderName'] ?? '').toString(),
      text: (json['text'] ?? '').toString(),
      timestamp: _parseOptionalTimestamp(json['timestamp']) ?? DateTime.now(),
      isRead: json['isRead'] as bool? ?? false,
      readAt: _parseOptionalTimestamp(json['readAt']),
      attachmentUrl:
          (rawAttachmentUrl != null && rawAttachmentUrl.isNotEmpty)
              ? rawAttachmentUrl
              : null,
      attachmentName:
          (rawAttachmentName != null && rawAttachmentName.isNotEmpty)
              ? rawAttachmentName
              : null,
      attachmentType:
          (rawAttachmentType != null && rawAttachmentType.isNotEmpty)
              ? rawAttachmentType
              : null,
      attachmentSizeBytes: (json['attachmentSizeBytes'] as num?)?.toInt(),
    );
  }
}

/// Summary document for a live conversation in `conversations/{conversationId}`.
class ConversationSummary {
  final String id;
  final List<String> participantIds;
  final Map<String, String> participantNames;
  final String lastMessage;
  final String lastSenderId;
  final DateTime lastMessageTimestamp;
  final int unreadCount;
  final Map<String, int> unreadCounts;
  final Map<String, DateTime> lastReadAt;
  final String contextType;
  final String contextId;
  final String tripRoute;

  const ConversationSummary({
    required this.id,
    required this.participantIds,
    this.participantNames = const {},
    this.lastMessage = '',
    this.lastSenderId = '',
    required this.lastMessageTimestamp,
    this.unreadCount = 0,
    this.unreadCounts = const {},
    this.lastReadAt = const {},
    this.contextType = 'direct',
    this.contextId = '',
    this.tripRoute = '',
  });

  String otherParticipantId(String currentUid) {
    final cleanMe = currentUid.trim();
    for (final pid in participantIds) {
      final clean = pid.trim();
      if (clean.isNotEmpty && clean != cleanMe) return clean;
    }
    return '';
  }

  String otherParticipantName(
    String currentUid, {
    String fallback = 'عضو مشوار',
  }) {
    final otherId = otherParticipantId(currentUid);
    if (otherId.isNotEmpty) {
      final name = participantNames[otherId]?.trim();
      if (name != null && name.isNotEmpty) return name;
    }
    for (final entry in participantNames.entries) {
      if (entry.key.trim() != currentUid.trim() &&
          entry.value.trim().isNotEmpty) {
        return entry.value.trim();
      }
    }
    return fallback;
  }

  int unreadCountFor(String currentUid) {
    final cleanMe = currentUid.trim();
    if (cleanMe.isNotEmpty && unreadCounts.containsKey(cleanMe)) {
      return unreadCounts[cleanMe] ?? 0;
    }
    return unreadCount;
  }

  /// Returns the UTC timestamp when the OTHER participant last read this thread,
  /// or `null` if unknown. Never returns [currentUid]'s own read timestamp.
  DateTime? otherParticipantLastReadAt(String currentUid) {
    final cleanMe = currentUid.trim();
    final otherId = otherParticipantId(cleanMe);
    if (otherId.isNotEmpty && lastReadAt.containsKey(otherId)) {
      return lastReadAt[otherId];
    }
    for (final entry in lastReadAt.entries) {
      if (entry.key.trim().isNotEmpty && entry.key.trim() != cleanMe) {
        return entry.value;
      }
    }
    return null;
  }

  ConversationSummary copyWith({
    String? id,
    List<String>? participantIds,
    Map<String, String>? participantNames,
    String? lastMessage,
    String? lastSenderId,
    DateTime? lastMessageTimestamp,
    int? unreadCount,
    Map<String, int>? unreadCounts,
    Map<String, DateTime>? lastReadAt,
    String? contextType,
    String? contextId,
    String? tripRoute,
  }) {
    return ConversationSummary(
      id: id ?? this.id,
      participantIds: participantIds ?? this.participantIds,
      participantNames: participantNames ?? this.participantNames,
      lastMessage: lastMessage ?? this.lastMessage,
      lastSenderId: lastSenderId ?? this.lastSenderId,
      lastMessageTimestamp: lastMessageTimestamp ?? this.lastMessageTimestamp,
      unreadCount: unreadCount ?? this.unreadCount,
      unreadCounts: unreadCounts ?? this.unreadCounts,
      lastReadAt: lastReadAt ?? this.lastReadAt,
      contextType: contextType ?? this.contextType,
      contextId: contextId ?? this.contextId,
      tripRoute: tripRoute ?? this.tripRoute,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'participantIds': participantIds,
      if (participantNames.isNotEmpty) 'participantNames': participantNames,
      'lastMessage': lastMessage,
      'lastSenderId': lastSenderId,
      'lastMessageTimestamp': lastMessageTimestamp.toUtc().toIso8601String(),
      if (unreadCounts.isNotEmpty) 'unreadCounts': unreadCounts,
      if (lastReadAt.isNotEmpty)
        'lastReadAt': lastReadAt.map(
          (k, v) => MapEntry(k, v.toUtc().toIso8601String()),
        ),
      'contextType': contextType,
      if (contextId.isNotEmpty) 'contextId': contextId,
      if (tripRoute.isNotEmpty) 'tripRoute': tripRoute,
    };
  }

  static DateTime _parseTimestamp(dynamic raw) {
    if (raw is DateTime) return raw.toUtc();
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim())?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
    }
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  static DateTime? _parseNullableTimestamp(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw.toUtc();
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim())?.toUtc();
    }
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
    }
    return null;
  }

  factory ConversationSummary.fromJson(
    Map<String, dynamic> json, {
    String? currentUserId,
  }) {
    final rawParticipants = json['participantIds'];
    final participants = rawParticipants is Iterable
        ? rawParticipants
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(growable: false)
        : const <String>[];

    final names = <String, String>{};
    final rawNames = json['participantNames'];
    if (rawNames is Map) {
      rawNames.forEach((key, value) {
        final k = key.toString().trim();
        final v = value?.toString().trim() ?? '';
        if (k.isNotEmpty && v.isNotEmpty) {
          names[k] = v;
        }
      });
    }

    final counts = <String, int>{};
    final rawCounts = json['unreadCounts'];
    if (rawCounts is Map) {
      rawCounts.forEach((key, value) {
        final k = key.toString().trim();
        final n = (value as num?)?.toInt() ?? 0;
        if (k.isNotEmpty) {
          counts[k] = n < 0 ? 0 : n;
        }
      });
    }

    final readAtMap = <String, DateTime>{};
    final rawLastReadAt = json['lastReadAt'];
    if (rawLastReadAt is Map) {
      rawLastReadAt.forEach((key, value) {
        final k = key.toString().trim();
        final parsed = _parseNullableTimestamp(value);
        if (k.isNotEmpty && parsed != null) {
          readAtMap[k] = parsed;
        }
      });
    }

    final cleanCurrentUid = currentUserId?.trim() ?? '';
    final resolvedUnread = cleanCurrentUid.isNotEmpty &&
            counts.containsKey(cleanCurrentUid)
        ? counts[cleanCurrentUid]!
        : ((json['unreadCount'] as num?)?.toInt() ?? 0).clamp(0, 9999);

    return ConversationSummary(
      id: (json['id'] ?? '').toString(),
      participantIds: participants,
      participantNames: Map<String, String>.unmodifiable(names),
      lastMessage: (json['lastMessage'] ?? '').toString(),
      lastSenderId: (json['lastSenderId'] ?? '').toString(),
      lastMessageTimestamp: _parseTimestamp(
        json['lastMessageTimestamp'] ?? json['updatedAt'] ?? json['createdAt'],
      ),
      unreadCount: resolvedUnread,
      unreadCounts: Map<String, int>.unmodifiable(counts),
      lastReadAt: Map<String, DateTime>.unmodifiable(readAtMap),
      contextType: (json['contextType'] ?? 'direct').toString().trim().isEmpty
          ? 'direct'
          : json['contextType'].toString().trim(),
      contextId: (json['contextId'] ?? '').toString().trim(),
      tripRoute: (json['tripRoute'] ?? '').toString().trim(),
    );
  }
}
