import 'package:cloud_firestore/cloud_firestore.dart';

/// Lifecycle states of an in-app MASHWAR voice call.
enum VoiceCallStatus {
  ringing,
  connecting,
  connected,
  declined,
  ended,
  missed,
  busy;

  bool get isTerminal =>
      this == VoiceCallStatus.declined ||
      this == VoiceCallStatus.ended ||
      this == VoiceCallStatus.missed ||
      this == VoiceCallStatus.busy;

  bool get isActive =>
      this == VoiceCallStatus.ringing ||
      this == VoiceCallStatus.connecting ||
      this == VoiceCallStatus.connected;

  String get wireValue => name;

  static VoiceCallStatus fromWire(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'ringing':
        return VoiceCallStatus.ringing;
      case 'connecting':
        return VoiceCallStatus.connecting;
      case 'connected':
        return VoiceCallStatus.connected;
      case 'declined':
        return VoiceCallStatus.declined;
      case 'missed':
        return VoiceCallStatus.missed;
      case 'busy':
        return VoiceCallStatus.busy;
      case 'ended':
      default:
        return VoiceCallStatus.ended;
    }
  }
}

/// WebRTC Session Description Protocol payload stored in Firestore signaling.
class VoiceCallSdp {
  final String sdp;
  final String type;

  const VoiceCallSdp({
    required this.sdp,
    required this.type,
  });

  Map<String, dynamic> toMap() => {
        'sdp': sdp,
        'type': type,
      };

  static VoiceCallSdp? fromMap(dynamic raw) {
    if (raw is! Map) return null;
    final sdp = (raw['sdp'] ?? '').toString();
    final type = (raw['type'] ?? '').toString();
    if (sdp.isEmpty || type.isEmpty) return null;
    return VoiceCallSdp(sdp: sdp, type: type);
  }
}

/// WebRTC ICE candidate exchanged via Firestore subcollections.
class VoiceCallIceCandidate {
  final String id;
  final String candidate;
  final String? sdpMid;
  final int? sdpMLineIndex;

  const VoiceCallIceCandidate({
    required this.id,
    required this.candidate,
    this.sdpMid,
    this.sdpMLineIndex,
  });

  Map<String, dynamic> toMap() => {
        'candidate': candidate,
        if (sdpMid != null) 'sdpMid': sdpMid,
        if (sdpMLineIndex != null) 'sdpMLineIndex': sdpMLineIndex,
      };

  factory VoiceCallIceCandidate.fromMap(String id, Map<String, dynamic> map) {
    return VoiceCallIceCandidate(
      id: id,
      candidate: (map['candidate'] ?? '').toString(),
      sdpMid: map['sdpMid']?.toString(),
      sdpMLineIndex: (map['sdpMLineIndex'] is num)
          ? (map['sdpMLineIndex'] as num).toInt()
          : null,
    );
  }
}

/// Real-time in-app voice call session between two MASHWAR users.
class VoiceCallModel {
  final String id;
  final String callerId;
  final String callerName;
  final String callerPhone;
  final String calleeId;
  final String calleeName;
  final String calleePhone;
  final String contextType;
  final String contextId;
  final String tripRoute;
  final VoiceCallStatus status;
  final VoiceCallSdp? offer;
  final VoiceCallSdp? answer;
  final DateTime startedAt;
  final DateTime? answeredAt;
  final DateTime? endedAt;
  final String? endedBy;
  final int durationSeconds;

  const VoiceCallModel({
    required this.id,
    required this.callerId,
    required this.callerName,
    this.callerPhone = '',
    required this.calleeId,
    required this.calleeName,
    this.calleePhone = '',
    this.contextType = 'ride',
    this.contextId = '',
    this.tripRoute = '',
    required this.status,
    this.offer,
    this.answer,
    required this.startedAt,
    this.answeredAt,
    this.endedAt,
    this.endedBy,
    this.durationSeconds = 0,
  });

  VoiceCallModel copyWith({
    VoiceCallStatus? status,
    VoiceCallSdp? offer,
    VoiceCallSdp? answer,
    DateTime? answeredAt,
    DateTime? endedAt,
    String? endedBy,
    int? durationSeconds,
  }) {
    return VoiceCallModel(
      id: id,
      callerId: callerId,
      callerName: callerName,
      callerPhone: callerPhone,
      calleeId: calleeId,
      calleeName: calleeName,
      calleePhone: calleePhone,
      contextType: contextType,
      contextId: contextId,
      tripRoute: tripRoute,
      status: status ?? this.status,
      offer: offer ?? this.offer,
      answer: answer ?? this.answer,
      startedAt: startedAt,
      answeredAt: answeredAt ?? this.answeredAt,
      endedAt: endedAt ?? this.endedAt,
      endedBy: endedBy ?? this.endedBy,
      durationSeconds: durationSeconds ?? this.durationSeconds,
    );
  }

  Map<String, dynamic> toCreateMap() => {
        'id': id,
        'callerId': callerId,
        'callerName': callerName,
        'callerPhone': callerPhone,
        'calleeId': calleeId,
        'calleeName': calleeName,
        'calleePhone': calleePhone,
        'contextType': contextType,
        'contextId': contextId,
        'tripRoute': tripRoute,
        'status': status.wireValue,
        if (offer != null) 'offer': offer!.toMap(),
        'startedAt': startedAt.toIso8601String(),
        'createdAt': startedAt.toIso8601String(),
        'updatedAt': startedAt.toIso8601String(),
        'durationSeconds': durationSeconds,
      };

  static DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim());
    }
    return null;
  }

  factory VoiceCallModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    return VoiceCallModel(
      id: (map['id'] ?? docId ?? '').toString(),
      callerId: (map['callerId'] ?? '').toString(),
      callerName: (map['callerName'] ?? '').toString(),
      callerPhone: (map['callerPhone'] ?? '').toString(),
      calleeId: (map['calleeId'] ?? '').toString(),
      calleeName: (map['calleeName'] ?? '').toString(),
      calleePhone: (map['calleePhone'] ?? '').toString(),
      contextType: (map['contextType'] ?? 'ride').toString(),
      contextId: (map['contextId'] ?? '').toString(),
      tripRoute: (map['tripRoute'] ?? '').toString(),
      status: VoiceCallStatus.fromWire(map['status']?.toString()),
      offer: VoiceCallSdp.fromMap(map['offer']),
      answer: VoiceCallSdp.fromMap(map['answer']),
      startedAt: _parseDate(map['startedAt'] ?? map['createdAt']) ??
          DateTime.now(),
      answeredAt: _parseDate(map['answeredAt']),
      endedAt: _parseDate(map['endedAt']),
      endedBy: map['endedBy']?.toString(),
      durationSeconds: (map['durationSeconds'] is num)
          ? (map['durationSeconds'] as num).toInt()
          : 0,
    );
  }
}
