import '../models/voice_call_model.dart';

export 'webrtc_voice_engine_stub.dart'
    if (dart.library.js_interop) 'webrtc_voice_engine_web.dart';

/// Result returned when creating a local WebRTC SDP offer or answer.
class VoiceEngineSdpResult {
  final VoiceCallSdp sdp;
  final bool micGranted;
  final String warning;

  const VoiceEngineSdpResult({
    required this.sdp,
    required this.micGranted,
    this.warning = '',
  });
}

/// Platform-agnostic interface for MASHWAR's real-time WebRTC audio engine.
abstract class MashwarVoiceEngine {
  bool get isSupported;

  Future<VoiceEngineSdpResult> createOffer({
    required void Function(VoiceCallIceCandidate candidate) onIceCandidate,
    required void Function(String connectionState) onConnectionState,
    required void Function(double level) onAudioLevel,
  });

  Future<VoiceEngineSdpResult> acceptOffer({
    required VoiceCallSdp offer,
    required void Function(VoiceCallIceCandidate candidate) onIceCandidate,
    required void Function(String connectionState) onConnectionState,
    required void Function(double level) onAudioLevel,
  });

  Future<void> setRemoteAnswer(VoiceCallSdp answer);

  Future<void> addIceCandidate(VoiceCallIceCandidate candidate);

  bool setMuted(bool muted);

  bool setSpeaker(bool enabled);

  void startRingbackTone();

  void startIncomingRingtone();

  void stopTones();

  void playConnectTone();

  void playEndTone();

  void hangup();
}
