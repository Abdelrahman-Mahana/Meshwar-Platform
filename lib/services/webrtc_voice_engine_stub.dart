import 'dart:io' show Platform;

import '../models/voice_call_model.dart';
import 'webrtc_voice_engine.dart';

/// Deterministic non-web / VM test implementation of [MashwarVoiceEngine].
///
/// In non-web production builds (Android/iOS/Desktop), [isSupported] returns
/// `false` so callers cleanly fall back to the native `tel:` dialer unless
/// explicitly running inside `flutter test` or overridden for tests.
class PlatformMashwarVoiceEngine implements MashwarVoiceEngine {
  final bool allowStubInTests;
  final bool? isSupportedOverride;

  PlatformMashwarVoiceEngine({
    this.allowStubInTests = false,
    this.isSupportedOverride,
  });

  bool _muted = false;
  bool _speaker = true;
  bool isRingbackPlaying = false;
  bool isIncomingRingtonePlaying = false;
  void Function(String)? _onConnectionState;

  static bool get _isRunningInFlutterTest {
    if (const bool.fromEnvironment('FLUTTER_TEST')) return true;
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }

  @override
  bool get isSupported =>
      isSupportedOverride ?? (allowStubInTests || _isRunningInFlutterTest);

  @override
  Future<VoiceEngineSdpResult> createOffer({
    required void Function(VoiceCallIceCandidate candidate) onIceCandidate,
    required void Function(String connectionState) onConnectionState,
    required void Function(double level) onAudioLevel,
  }) async {
    _onConnectionState = onConnectionState;
    onConnectionState('connecting');
    onIceCandidate(const VoiceCallIceCandidate(
      id: 'stub-caller-ice',
      candidate: 'candidate:1 1 UDP 2122252543 127.0.0.1 50000 typ host',
      sdpMid: '0',
      sdpMLineIndex: 0,
    ));
    return const VoiceEngineSdpResult(
      sdp: VoiceCallSdp(
        sdp: 'v=0\r\no=- 1 2 IN IP4 127.0.0.1\r\ns=mashwar-offer\r\n',
        type: 'offer',
      ),
      micGranted: true,
    );
  }

  @override
  Future<VoiceEngineSdpResult> acceptOffer({
    required VoiceCallSdp offer,
    required void Function(VoiceCallIceCandidate candidate) onIceCandidate,
    required void Function(String connectionState) onConnectionState,
    required void Function(double level) onAudioLevel,
  }) async {
    _onConnectionState = onConnectionState;
    onIceCandidate(const VoiceCallIceCandidate(
      id: 'stub-callee-ice',
      candidate: 'candidate:2 1 UDP 2122252543 127.0.0.1 50001 typ host',
      sdpMid: '0',
      sdpMLineIndex: 0,
    ));
    onConnectionState('connected');
    return const VoiceEngineSdpResult(
      sdp: VoiceCallSdp(
        sdp: 'v=0\r\no=- 2 2 IN IP4 127.0.0.1\r\ns=mashwar-answer\r\n',
        type: 'answer',
      ),
      micGranted: true,
    );
  }

  @override
  Future<void> setRemoteAnswer(VoiceCallSdp answer) async {
    _onConnectionState?.call('connected');
  }

  @override
  Future<void> addIceCandidate(VoiceCallIceCandidate candidate) async {}

  @override
  bool setMuted(bool muted) {
    _muted = muted;
    return _muted;
  }

  @override
  bool setSpeaker(bool enabled) {
    _speaker = enabled;
    return _speaker;
  }

  @override
  void startRingbackTone() {
    isRingbackPlaying = true;
    isIncomingRingtonePlaying = false;
  }

  @override
  void startIncomingRingtone() {
    isIncomingRingtonePlaying = true;
    isRingbackPlaying = false;
  }

  @override
  void stopTones() {
    isRingbackPlaying = false;
    isIncomingRingtonePlaying = false;
  }

  @override
  void playConnectTone() {
    stopTones();
  }

  @override
  void playEndTone() {
    stopTones();
  }

  @override
  void hangup() {
    stopTones();
    _onConnectionState = null;
  }
}

MashwarVoiceEngine createPlatformVoiceEngine() => PlatformMashwarVoiceEngine();
