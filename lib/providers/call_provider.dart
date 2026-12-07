import 'dart:async';
import 'package:flutter/material.dart';
import '../data/repositories/app_repositories.dart';
import '../data/repositories/contracts/i_call_repository.dart';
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
    MashwarVoiceEngine? voiceEngine,
    this.ringTimeout = const Duration(seconds: 45),
  })  : _customRepo = repository,
        _engine = voiceEngine ?? createPlatformVoiceEngine();

  final ICallRepository? _customRepo;
  final MashwarVoiceEngine _engine;
  final Duration ringTimeout;

  ICallRepository get _repo => _customRepo ?? AppRepositories.instance.call;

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
          _currentUserName.isNotEmpty ? _currentUserName : 'مستخدم مشوار',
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

    try {
      await _repo.updateCall(incoming.id, {
        'status': VoiceCallStatus.declined.wireValue,
        'endedBy': _currentUserId,
        'endedAt': DateTime.now().toIso8601String(),
      });
    } catch (_) {}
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
    _activeCall = current.copyWith(
      status: finalStatus,
      endedAt: endedAt,
      endedBy: _currentUserId,
      durationSeconds: _elapsedSeconds,
    );
    _audioLevel = 0.0;
    _safeNotify();

    try {
      await _repo.updateCall(current.id, {
        'status': finalStatus.wireValue,
        'endedBy': _currentUserId,
        'endedAt': endedAt.toIso8601String(),
        'durationSeconds': _elapsedSeconds,
      });
    } catch (_) {}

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
      _activeCall = cur.copyWith(
        status: VoiceCallStatus.missed,
        endedAt: now,
        endedBy: _currentUserId,
      );
      _safeNotify();

      try {
        await _repo.updateCall(callId, {
          'status': VoiceCallStatus.missed.wireValue,
          'endedBy': _currentUserId,
          'endedAt': now.toIso8601String(),
        });
      } catch (_) {}
    });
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
