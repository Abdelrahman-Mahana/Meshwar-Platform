import 'dart:async';
import 'package:flutter/material.dart';
import '../data/repositories/app_repositories.dart';
import '../data/repositories/contracts/i_call_repository.dart';
import '../data/repositories/contracts/i_chat_repository.dart';
import '../data/repositories/firebase_notification_writer.dart';
import '../models/voice_call_model.dart';
import '../services/webrtc_voice_engine.dart';

/// Global real-time in-app WebRTC voice call controller for MASHWAR.
///
/// Manages:
/// - Listening for incoming calls (`voice_calls` where `calleeId == currentUserId`)
/// - Placing outgoing calls with WebRTC SDP offer + ICE signaling
/// - Accepting / declining incoming calls with WebRTC SDP answer + ICE signaling
/// - Ringback & incoming ringtone audio via [MashwarVoiceEngine]
/// - Mute, speaker, live call timer, minimize-to-pill, and clean teardown
class CallProvider extends ChangeNotifier {
  CallProvider({
    ICallRepository? repository,
    IChatRepository? chatRepository,
    MashwarVoiceEngine? voiceEngine,
    this.ringTimeout = const Duration(seconds: 45),
    Future<void> Function({
      required String recipientId,
      required String senderId,
      required String senderName,
      required String title,
      required String body,
      required String conversationId,
    })? sendMissedCallNotification,
  })  : _customRepo = repository,
        _customChatRepo = chatRepository,
        _engine = voiceEngine ?? createPlatformVoiceEngine(),
        _sendMissedCallNotification = sendMissedCallNotification;

  final ICallRepository? _customRepo;
  final IChatRepository? _customChatRepo;
  final MashwarVoiceEngine _engine;
  final Duration ringTimeout;
  final Future<void> Function({
    required String recipientId,
    required String senderId,
    required String senderName,
    required String title,
    required String body,
    required String conversationId,
  })? _sendMissedCallNotification;

  ICallRepository get _repo => _customRepo ?? AppRepositories.instance.call;
  IChatRepository get _chatRepo =>
      _customChatRepo ?? AppRepositories.instance.chat;

  String _currentUserId = '';
  String _currentUserName = '';
  String _currentUserPhone = '';

  VoiceCallModel? _activeCall;
  VoiceCallModel? _incomingCall;
  bool _isOutgoing = false;
  bool _isMuted = false;
  bool _isSpeakerOn = true;
  bool _isMinimized = false;
  bool _micGranted = true;
  String _micWarning = '';
  String _webrtcState = 'idle';
  double _audioLevel = 0.0;
  int _elapsedSeconds = 0;
  String? _errorMessage;
  bool _remoteAnswerApplied = false;
  bool _connectedChimePlayed = false;
  bool _disposed = false;

  final Set<String> _appliedRemoteCandidateIds = <String>{};
  final Set<String> _dismissedIncomingIds = <String>{};
  final Set<String> _loggedCallIds = <String>{};
  final Set<String> _notifiedCallIds = <String>{};

  StreamSubscription<List<VoiceCallModel>>? _incomingSub;
  StreamSubscription<VoiceCallModel?>? _activeCallSub;
  StreamSubscription<List<VoiceCallIceCandidate>>? _remoteIceSub;
  Timer? _durationTimer;
  Timer? _ringTimeoutTimer;
  Timer? _autoDismissTimer;

  // --- Public getters ---
  String get currentUserId => _currentUserId;
  VoiceCallModel? get activeCall => _activeCall;
  VoiceCallModel? get incomingCall => _incomingCall;
  bool get hasActiveCall => _activeCall != null;
  bool get hasIncomingCall => _incomingCall != null;
  bool get isOutgoing => _isOutgoing;
  bool get isMuted => _isMuted;
  bool get isSpeakerOn => _isSpeakerOn;
  bool get isMinimized => _isMinimized;
  bool get micGranted => _micGranted;
  String get micWarning => _micWarning;
  String get webrtcState => _webrtcState;
  double get audioLevel => _audioLevel;
  int get elapsedSeconds => _elapsedSeconds;
  String? get errorMessage => _errorMessage;

  String get formattedDuration {
    final mins = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  /// Syncs the authenticated user session and starts listening for incoming calls.
  void syncAuthSession({
    required String uid,
    required String fullName,
    String phone = '',
  }) {
    final trimmedUid = uid.trim();
    final changed = trimmedUid != _currentUserId;
    _currentUserId = trimmedUid;
    _currentUserName = fullName.trim();
    _currentUserPhone = phone.trim();

    if (!changed) return;

    _incomingSub?.cancel();
    _incomingSub = null;
    _incomingCall = null;

    if (_currentUserId.isEmpty) {
      _safeNotify();
      return;
    }

    _incomingSub = _repo.watchIncomingCalls(_currentUserId).listen(
      _onIncomingCallsSnapshot,
      onError: (_) {},
    );
  }

  void _onIncomingCallsSnapshot(List<VoiceCallModel> calls) {
    if (_disposed) return;

    final now = DateTime.now();
    // Filter out stale calls (> 90s old) or calls already dismissed/handled
    final fresh = calls.where((c) {
      if (c.status != VoiceCallStatus.ringing) return false;
      if (_dismissedIncomingIds.contains(c.id)) return false;
      if (_activeCall != null && _activeCall!.id == c.id) return false;
      final ageSeconds = now.difference(c.startedAt).inSeconds.abs();
      return ageSeconds <= 90;
    }).toList();

    if (fresh.isEmpty) {
      if (_incomingCall != null) {
        _incomingCall = null;
        if (_activeCall == null) {
          _engine.stopTones();
        }
        _safeNotify();
      }
      return;
    }

    final candidate = fresh.first;

    // If user is already on an active call, auto-signal busy to the second caller
    if (_activeCall != null && _activeCall!.status.isActive) {
      _dismissedIncomingIds.add(candidate.id);
      _repo.updateCall(candidate.id, {
        'status': VoiceCallStatus.busy.wireValue,
        'endedBy': _currentUserId,
        'endedAt': DateTime.now().toIso8601String(),
      }).catchError((_) {});
      return;
    }

    final isNewRing = _incomingCall?.id != candidate.id;
    _incomingCall = candidate;
    if (isNewRing) {
      _engine.startIncomingRingtone();
    }
    _safeNotify();
  }

  /// Starts a real-time in-app WebRTC voice call to [calleeId].
  Future<bool> startCall({
    required String calleeId,
    required String calleeName,
    String calleePhone = '',
    String contextType = 'ride',
    String contextId = '',
    String tripRoute = '',
  }) async {
    final targetId = calleeId.trim();
    if (_currentUserId.isEmpty) {
      _errorMessage = 'يجب تسجيل الدخول أولاً لإجراء مكالمة صوتية.';
      _safeNotify();
      return false;
    }
    if (targetId.isEmpty || targetId == _currentUserId) {
      _errorMessage = 'لا يمكن الاتصال بهذا الحساب حالياً.';
      _safeNotify();
      return false;
    }

    // Tear down any finished call summary before starting fresh
    if (_activeCall != null && _activeCall!.status.isTerminal) {
      _clearActiveCallState();
    }
    if (_activeCall != null && _activeCall!.status.isActive) {
      _isMinimized = false;
      _safeNotify();
      return true;
    }

    _resetTransientSessionFlags();
    _isOutgoing = true;
    _isMinimized = false;
    _errorMessage = null;

    final now = DateTime.now();
    final callId =
        'call_${now.millisecondsSinceEpoch}_${_currentUserId.hashCode.abs()}';

    final pendingIce = <VoiceCallIceCandidate>[];
    bool callCreatedInBackend = false;

    final initialCall = VoiceCallModel(
      id: callId,
      callerId: _currentUserId,
      callerName:
          _currentUserName.isNotEmpty ? _currentUserName : 'مستخدم رفيقك',
      callerPhone: _currentUserPhone,
      calleeId: targetId,
      calleeName: calleeName.trim().isNotEmpty ? calleeName.trim() : 'السائق',
      calleePhone: calleePhone.trim(),
      contextType: contextType,
      contextId: contextId,
      tripRoute: tripRoute.trim(),
      status: VoiceCallStatus.ringing,
      startedAt: now,
    );

    _activeCall = initialCall;
    _webrtcState = 'initializing';
    _safeNotify();

    try {
      final offerResult = await _engine.createOffer(
        onIceCandidate: (cand) {
          if (callCreatedInBackend) {
            _repo
                .addIceCandidate(
                  callId: callId,
                  isCaller: true,
                  candidate: cand,
                )
                .catchError((_) {});
          } else {
            pendingIce.add(cand);
          }
        },
        onConnectionState: (state) {
          _webrtcState = state;
          _safeNotify();
        },
        onAudioLevel: (level) {
          _audioLevel = level;
          _safeNotify();
        },
      );

      _micGranted = offerResult.micGranted;
      _micWarning = offerResult.warning;

      final callWithOffer = initialCall.copyWith(offer: offerResult.sdp);
      _activeCall = callWithOffer;
      await _repo.createCall(callWithOffer);
      callCreatedInBackend = true;

      for (final ice in pendingIce) {
        await _repo
            .addIceCandidate(callId: callId, isCaller: true, candidate: ice)
            .catchError((_) {});
      }
      pendingIce.clear();

      _engine.startRingbackTone();
      _subscribeToActiveCall(callId: callId, isCaller: true);
      _startRingTimeout(callId);
      _safeNotify();
      return true;
    } catch (e) {
      _engine.hangup();
      _errorMessage = e.toString();
      _activeCall = initialCall.copyWith(
        status: VoiceCallStatus.ended,
        endedAt: DateTime.now(),
        endedBy: _currentUserId,
      );
      _safeNotify();
      return false;
    }
  }

  /// Accepts the currently ringing incoming call and establishes WebRTC audio.
  Future<void> acceptIncomingCall() async {
    final incoming = _incomingCall;
    if (incoming == null) return;

    _engine.stopTones();
    _resetTransientSessionFlags();
    _isOutgoing = false;
    _isMinimized = false;
    _errorMessage = null;
    _incomingCall = null;
    _dismissedIncomingIds.add(incoming.id);

    _activeCall = incoming.copyWith(status: VoiceCallStatus.connecting);
    _webrtcState = 'connecting';
    _safeNotify();

    final callId = incoming.id;
    final pendingIce = <VoiceCallIceCandidate>[];
    bool answerPosted = false;

    try {
      final offer = incoming.offer ??
          const VoiceCallSdp(sdp: 'fallback-offer', type: 'offer');

      final answerResult = await _engine.acceptOffer(
        offer: offer,
        onIceCandidate: (cand) {
          if (answerPosted) {
            _repo
                .addIceCandidate(
                  callId: callId,
                  isCaller: false,
                  candidate: cand,
                )
                .catchError((_) {});
          } else {
            pendingIce.add(cand);
          }
        },
        onConnectionState: (state) {
          _webrtcState = state;
          _safeNotify();
        },
        onAudioLevel: (level) {
          _audioLevel = level;
          _safeNotify();
        },
      );

      _micGranted = answerResult.micGranted;
      _micWarning = answerResult.warning;

      final now = DateTime.now();
      await _repo.updateCall(callId, {
        'status': VoiceCallStatus.connected.wireValue,
        'answer': answerResult.sdp.toMap(),
        'answeredAt': now.toIso8601String(),
      });
      answerPosted = true;

      for (final ice in pendingIce) {
        await _repo
            .addIceCandidate(callId: callId, isCaller: false, candidate: ice)
            .catchError((_) {});
      }
      pendingIce.clear();

      _activeCall = incoming.copyWith(
        status: VoiceCallStatus.connected,
        answer: answerResult.sdp,
        answeredAt: now,
      );
      _playConnectedFeedbackOnce();
      _startDurationTimer();
      _subscribeToActiveCall(callId: callId, isCaller: false);
      _safeNotify();
    } catch (e) {
      _engine.hangup();
      _errorMessage = e.toString();
      _activeCall = incoming.copyWith(
        status: VoiceCallStatus.ended,
        endedAt: DateTime.now(),
        endedBy: _currentUserId,
      );
      _safeNotify();
    }
  }

  /// Declines the currently ringing incoming call.
  Future<void> declineIncomingCall() async {
    final incoming = _incomingCall;
    if (incoming == null) return;

    _engine.stopTones();
    _dismissedIncomingIds.add(incoming.id);
    _incomingCall = null;
    _safeNotify();

    final endedAt = DateTime.now();
    try {
      await _repo.updateCall(incoming.id, {
        'status': VoiceCallStatus.declined.wireValue,
        'endedBy': _currentUserId,
        'endedAt': endedAt.toIso8601String(),
      });
    } catch (_) {}

    final declinedCall = incoming.copyWith(
      status: VoiceCallStatus.declined,
      endedBy: _currentUserId,
      endedAt: endedAt,
      durationSeconds: 0,
    );
    await _logCallToChat(declinedCall, durationSeconds: 0);
  }

  /// Ends the active call cleanly from either side.
  Future<void> endCall() async {
    final current = _activeCall;
    if (current == null) return;

    _ringTimeoutTimer?.cancel();
    _ringTimeoutTimer = null;
    _durationTimer?.cancel();
    _durationTimer = null;
    _activeCallSub?.cancel();
    _activeCallSub = null;
    _remoteIceSub?.cancel();
    _remoteIceSub = null;

    _engine.playEndTone();
    _engine.hangup();

    final finalStatus =
        (current.status == VoiceCallStatus.ringing && _isOutgoing)
            ? VoiceCallStatus.missed
            : VoiceCallStatus.ended;

    final endedAt = DateTime.now();
    final duration = _elapsedSeconds;
    final endedCall = current.copyWith(
      status: finalStatus,
      endedAt: endedAt,
      endedBy: _currentUserId,
      durationSeconds: duration,
    );
    _activeCall = endedCall;
    _audioLevel = 0.0;
    _safeNotify();

    try {
      await _repo.updateCall(current.id, {
        'status': finalStatus.wireValue,
        'endedBy': _currentUserId,
        'endedAt': endedAt.toIso8601String(),
        'durationSeconds': duration,
      });
    } catch (_) {}

    await _logCallToChat(endedCall, durationSeconds: duration);
    if (finalStatus == VoiceCallStatus.missed) {
      await _notifyMissedCallIfApplicable(endedCall);
    }

    _scheduleAutoDismiss();
  }

  /// Toggles microphone mute state on the live WebRTC audio track.
  void toggleMute() {
    _isMuted = _engine.setMuted(!_isMuted);
    if (_isMuted) {
      _audioLevel = 0.0;
    }
    _safeNotify();
  }

  /// Toggles speaker output volume.
  void toggleSpeaker() {
    _isSpeakerOn = _engine.setSpeaker(!_isSpeakerOn);
    _safeNotify();
  }

  void setMinimized(bool minimized) {
    if (_isMinimized == minimized) return;
    _isMinimized = minimized;
    _safeNotify();
  }

  void toggleMinimized() => setMinimized(!_isMinimized);

  /// Immediately closes a finished/missed/declined call summary screen.
  void dismissEndedCall() {
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
    if (_activeCall != null && _activeCall!.status.isTerminal) {
      _clearActiveCallState();
      _safeNotify();
    }
  }

  void _subscribeToActiveCall({
    required String callId,
    required bool isCaller,
  }) {
    _activeCallSub?.cancel();
    _activeCallSub = _repo.watchCall(callId).listen(
      (updated) async {
        if (_disposed || updated == null) return;
        _activeCall = updated;

        // Caller receives remote SDP answer when callee accepts
        if (isCaller && updated.answer != null && !_remoteAnswerApplied) {
          _remoteAnswerApplied = true;
          _ringTimeoutTimer?.cancel();
          _ringTimeoutTimer = null;
          _engine.stopTones();
          try {
            await _engine.setRemoteAnswer(updated.answer!);
          } catch (_) {}
          _playConnectedFeedbackOnce();
          _startDurationTimer();
        }

        if (updated.status == VoiceCallStatus.connected) {
          _ringTimeoutTimer?.cancel();
          _ringTimeoutTimer = null;
          _engine.stopTones();
          _playConnectedFeedbackOnce();
          _startDurationTimer();
        }

        if (updated.status.isTerminal) {
          _ringTimeoutTimer?.cancel();
          _ringTimeoutTimer = null;
          _durationTimer?.cancel();
          _durationTimer = null;
          _engine.playEndTone();
          _engine.hangup();
          _audioLevel = 0.0;
          if (isCaller) {
            if (updated.status == VoiceCallStatus.missed ||
                updated.status == VoiceCallStatus.declined ||
                updated.status == VoiceCallStatus.busy) {
              unawaited(_notifyMissedCallIfApplicable(updated));
            }
            if (updated.status == VoiceCallStatus.busy ||
                updated.endedBy == _currentUserId) {
              unawaited(
                _logCallToChat(
                  updated,
                  durationSeconds: updated.durationSeconds > 0
                      ? updated.durationSeconds
                      : _elapsedSeconds,
                ),
              );
            }
          } else if (updated.endedBy == _currentUserId) {
            unawaited(
              _logCallToChat(
                updated,
                durationSeconds: updated.durationSeconds > 0
                    ? updated.durationSeconds
                    : _elapsedSeconds,
              ),
            );
          }
          _scheduleAutoDismiss();
        }

        _safeNotify();
      },
      onError: (_) {},
    );

    _remoteIceSub?.cancel();
    _remoteIceSub = _repo
        .watchIceCandidates(callId: callId, fromCaller: !isCaller)
        .listen(
      (candidates) {
        if (_disposed) return;
        for (final c in candidates) {
          if (_appliedRemoteCandidateIds.add(c.id)) {
            _engine.addIceCandidate(c).catchError((_) {});
          }
        }
      },
      onError: (_) {},
    );
  }

  void _startRingTimeout(String callId) {
    _ringTimeoutTimer?.cancel();
    _ringTimeoutTimer = Timer(ringTimeout, () async {
      if (_disposed) return;
      final cur = _activeCall;
      if (cur == null || cur.id != callId) return;
      if (cur.status != VoiceCallStatus.ringing) return;

      _engine.playEndTone();
      _engine.hangup();
      final now = DateTime.now();
      final missedCall = cur.copyWith(
        status: VoiceCallStatus.missed,
        endedAt: now,
        endedBy: _currentUserId,
        durationSeconds: 0,
      );
      _activeCall = missedCall;
      _safeNotify();

      try {
        await _repo.updateCall(callId, {
          'status': VoiceCallStatus.missed.wireValue,
          'endedBy': _currentUserId,
          'endedAt': now.toIso8601String(),
        });
      } catch (_) {}

      await _logCallToChat(missedCall, durationSeconds: 0);
      await _notifyMissedCallIfApplicable(missedCall);
    });
  }

  /// Formats a voice call duration in seconds as `MM:SS` (or `HH:MM:SS`).
  static String formatCallDuration(int totalSeconds) {
    final clamped = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = clamped ~/ 3600;
    final mins = ((clamped % 3600) ~/ 60).toString().padLeft(2, '0');
    final secs = (clamped % 60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$mins:$secs';
    }
    return '$mins:$secs';
  }

  /// Builds the Arabic call-log message text stored in `conversations/{id}/messages`.
  static String buildCallLogText(
    VoiceCallModel call, {
    int? overrideDurationSeconds,
  }) {
    final duration = overrideDurationSeconds ?? call.durationSeconds;
    if (call.status == VoiceCallStatus.missed) {
      return '📵 مكالمة فائتة';
    }
    if (call.status == VoiceCallStatus.declined ||
        call.status == VoiceCallStatus.busy) {
      return '📵 مكالمة لم يتم الرد عليها';
    }
    if (duration > 0 ||
        (call.status == VoiceCallStatus.ended && call.answeredAt != null)) {
      return '📞 مكالمة صوتية · ${formatCallDuration(duration)}';
    }
    return '📵 مكالمة لم يتم الرد عليها';
  }

  /// Resolves the canonical conversation ID for a voice call between caller and callee.
  static String resolveConversationIdForCall(VoiceCallModel call) {
    final cleanCtxId = call.contextId.trim();
    final cleanCtxType = call.contextType.trim().toLowerCase();
    if (cleanCtxType == 'chat' &&
        (cleanCtxId.startsWith('dm_') || cleanCtxId.startsWith('chat_'))) {
      return cleanCtxId;
    }
    return IChatRepository.canonicalConversationId(
      uidA: call.callerId,
      uidB: call.calleeId,
      contextType: cleanCtxType.isNotEmpty ? cleanCtxType : 'direct',
      contextId: cleanCtxId,
    );
  }

  Future<void> _logCallToChat(
    VoiceCallModel call, {
    int? durationSeconds,
  }) async {
    if (call.id.trim().isEmpty || _currentUserId.isEmpty) return;
    if (!_loggedCallIds.add(call.id)) return;

    final isCaller = _currentUserId == call.callerId;
    final otherUserId =
        isCaller ? call.calleeId.trim() : call.callerId.trim();
    if (otherUserId.isEmpty || otherUserId == _currentUserId) return;

    final otherUserName =
        isCaller ? call.calleeName.trim() : call.callerName.trim();
    final fallbackMyName =
        isCaller ? call.callerName.trim() : call.calleeName.trim();
    final senderName = _currentUserName.length >= 2
        ? _currentUserName
        : (fallbackMyName.length >= 2 ? fallbackMyName : 'مستخدم رفيقك');

    final conversationId = resolveConversationIdForCall(call);
    final logText =
        buildCallLogText(call, overrideDurationSeconds: durationSeconds);

    try {
      await _chatRepo.sendMessage(
        conversationId: conversationId,
        senderId: _currentUserId,
        senderName: senderName,
        text: logText,
        recipientId: otherUserId,
        recipientName: otherUserName.length >= 2 ? otherUserName : null,
        tripRoute: call.tripRoute.trim().isNotEmpty ? call.tripRoute.trim() : null,
        contextType:
            call.contextType.trim().isNotEmpty ? call.contextType.trim() : 'direct',
        contextId: call.contextId.trim(),
      );
    } catch (_) {
      // Never break call teardown if chat logging fails offline/transiently.
    }
  }

  Future<void> _notifyMissedCallIfApplicable(VoiceCallModel call) async {
    if (call.status != VoiceCallStatus.missed &&
        call.status != VoiceCallStatus.declined &&
        call.status != VoiceCallStatus.busy) {
      return;
    }
    final calleeId = call.calleeId.trim();
    if (_currentUserId.isEmpty ||
        _currentUserId != call.callerId ||
        calleeId.isEmpty ||
        calleeId == _currentUserId) {
      return;
    }
    if (!_notifiedCallIds.add(call.id)) return;

    final callerLabel = call.callerName.trim().isNotEmpty
        ? call.callerName.trim()
        : (_currentUserName.isNotEmpty ? _currentUserName : 'مستخدم رفيقك');
    final conversationId = resolveConversationIdForCall(call);
    const title = 'مكالمة فائتة';
    final body = 'حاول $callerLabel الاتصال بك عبر رفيقك';

    try {
      final customSender = _sendMissedCallNotification;
      if (customSender != null) {
        await customSender(
          recipientId: calleeId,
          senderId: _currentUserId,
          senderName: callerLabel,
          title: title,
          body: body,
          conversationId: conversationId,
        );
      } else {
        await FirebaseNotificationWriter.send(
          recipientId: calleeId,
          senderId: _currentUserId,
          senderName: callerLabel,
          type: 'missed_call',
          category: 'calls',
          title: title,
          titleAr: title,
          titleEn: 'Missed Call',
          body: body,
          bodyAr: body,
          bodyEn: '$callerLabel tried to call you on Rafeeqak',
          conversationId: conversationId,
          targetRoute: '/chat/$conversationId',
        );
      }
    } catch (_) {
      // Never break call teardown if notification write fails.
    }
  }

  void _startDurationTimer() {
    if (_durationTimer != null) return;
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      _elapsedSeconds++;
      _safeNotify();
    });
  }

  void _playConnectedFeedbackOnce() {
    if (_connectedChimePlayed) return;
    _connectedChimePlayed = true;
    _engine.playConnectTone();
  }

  void _scheduleAutoDismiss() {
    _autoDismissTimer?.cancel();
    // Keep terminal state visible briefly so user can see status or tap Call Again / Direct Phone
    _autoDismissTimer = Timer(const Duration(seconds: 8), () {
      if (_disposed) return;
      if (_activeCall != null && _activeCall!.status.isTerminal) {
        _clearActiveCallState();
        _safeNotify();
      }
    });
  }

  void _resetTransientSessionFlags() {
    _ringTimeoutTimer?.cancel();
    _ringTimeoutTimer = null;
    _durationTimer?.cancel();
    _durationTimer = null;
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
    _activeCallSub?.cancel();
    _activeCallSub = null;
    _remoteIceSub?.cancel();
    _remoteIceSub = null;
    _appliedRemoteCandidateIds.clear();
    _remoteAnswerApplied = false;
    _connectedChimePlayed = false;
    _isMuted = false;
    _isSpeakerOn = true;
    _micGranted = true;
    _micWarning = '';
    _audioLevel = 0.0;
    _elapsedSeconds = 0;
  }

  void _clearActiveCallState() {
    _resetTransientSessionFlags();
    _activeCall = null;
    _isMinimized = false;
    _webrtcState = 'idle';
    _errorMessage = null;
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _incomingSub?.cancel();
    _resetTransientSessionFlags();
    _engine.hangup();
    super.dispose();
  }
}
