import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import '../models/voice_call_model.dart';
import 'webrtc_voice_engine.dart';

/// Browser WebRTC + Web Audio API implementation backed by `web/js/mashwar_voice_bridge.js`.
/// Uses `dart:js_interop_unsafe` for Dart 3.0+ compatibility without `extension type`.
class PlatformMashwarVoiceEngine implements MashwarVoiceEngine {
  int _iceSeq = 0;

  JSObject? get _bridge {
    try {
      final raw = globalContext.getProperty('MashwarVoice'.toJS);
      if (raw == null || raw.isUndefinedOrNull) return null;
      return raw as JSObject;
    } catch (_) {
      return null;
    }
  }

  @override
  bool get isSupported {
    try {
      final bridge = _bridge;
      if (bridge == null) return false;
      final res = bridge.callMethod('isSupported'.toJS);
      return (res as JSBoolean?)?.toDart ?? false;
    } catch (_) {
      return false;
    }
  }

  VoiceEngineSdpResult _parseSdpJson(String raw, String fallbackType) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return VoiceEngineSdpResult(
      sdp: VoiceCallSdp(
        sdp: (decoded['sdp'] ?? '').toString(),
        type: (decoded['type'] ?? fallbackType).toString(),
      ),
      micGranted: decoded['micGranted'] == true,
      warning: (decoded['warning'] ?? '').toString(),
    );
  }

  JSFunction _wrapIceCallback(
    void Function(VoiceCallIceCandidate candidate) onIceCandidate,
  ) {
    return ((JSString rawJson) {
      try {
        final decoded = jsonDecode(rawJson.toDart) as Map<String, dynamic>;
        final candStr = (decoded['candidate'] ?? '').toString();
        if (candStr.isEmpty) return;
        _iceSeq++;
        onIceCandidate(
          VoiceCallIceCandidate(
            id: 'ice_$_iceSeq',
            candidate: candStr,
            sdpMid: decoded['sdpMid']?.toString(),
            sdpMLineIndex: (decoded['sdpMLineIndex'] is num)
                ? (decoded['sdpMLineIndex'] as num).toInt()
                : null,
          ),
        );
      } catch (_) {}
    }).toJS;
  }

  @override
  Future<VoiceEngineSdpResult> createOffer({
    required void Function(VoiceCallIceCandidate candidate) onIceCandidate,
    required void Function(String connectionState) onConnectionState,
    required void Function(double level) onAudioLevel,
  }) async {
    final bridge = _bridge;
    if (bridge == null) {
      return const VoiceEngineSdpResult(
        sdp: VoiceCallSdp(sdp: 'fallback-offer', type: 'offer'),
        micGranted: false,
        warning: 'voice_bridge_unavailable',
      );
    }
    final promise = bridge.callMethodVarArgs(
      'createOffer'.toJS,
      [
        _wrapIceCallback(onIceCandidate),
        ((JSString s) => onConnectionState(s.toDart)).toJS,
        ((JSNumber n) => onAudioLevel(n.toDartDouble)).toJS,
      ],
    ) as JSPromise<JSString>;
    final jsStr = await promise.toDart;
    return _parseSdpJson(jsStr.toDart, 'offer');
  }

  @override
  Future<VoiceEngineSdpResult> acceptOffer({
    required VoiceCallSdp offer,
    required void Function(VoiceCallIceCandidate candidate) onIceCandidate,
    required void Function(String connectionState) onConnectionState,
    required void Function(double level) onAudioLevel,
  }) async {
    final bridge = _bridge;
    if (bridge == null) {
      return const VoiceEngineSdpResult(
        sdp: VoiceCallSdp(sdp: 'fallback-answer', type: 'answer'),
        micGranted: false,
        warning: 'voice_bridge_unavailable',
      );
    }
    final promise = bridge.callMethodVarArgs(
      'acceptOffer'.toJS,
      [
        offer.sdp.toJS,
        offer.type.toJS,
        _wrapIceCallback(onIceCandidate),
        ((JSString s) => onConnectionState(s.toDart)).toJS,
        ((JSNumber n) => onAudioLevel(n.toDartDouble)).toJS,
      ],
    ) as JSPromise<JSString>;
    final jsStr = await promise.toDart;
    return _parseSdpJson(jsStr.toDart, 'answer');
  }

  @override
  Future<void> setRemoteAnswer(VoiceCallSdp answer) async {
    final bridge = _bridge;
    if (bridge == null) return;
    final promise = bridge.callMethodVarArgs(
      'setRemoteAnswer'.toJS,
      [answer.sdp.toJS, answer.type.toJS],
    ) as JSPromise<JSAny?>;
    await promise.toDart;
  }

  @override
  Future<void> addIceCandidate(VoiceCallIceCandidate candidate) async {
    final bridge = _bridge;
    if (bridge == null) return;
    final promise = bridge.callMethodVarArgs(
      'addIceCandidate'.toJS,
      [jsonEncode(candidate.toMap()).toJS],
    ) as JSPromise<JSAny?>;
    await promise.toDart;
  }

  @override
  bool setMuted(bool muted) {
    try {
      final res = _bridge?.callMethodVarArgs('setMuted'.toJS, [muted.toJS]);
      return (res as JSBoolean?)?.toDart ?? muted;
    } catch (_) {
      return muted;
    }
  }

  @override
  bool setSpeaker(bool enabled) {
    try {
      final res = _bridge?.callMethodVarArgs('setSpeaker'.toJS, [enabled.toJS]);
      return (res as JSBoolean?)?.toDart ?? enabled;
    } catch (_) {
      return enabled;
    }
  }

  @override
  void startRingbackTone() {
    try {
      _bridge?.callMethod('startRingbackTone'.toJS);
    } catch (_) {}
  }

  @override
  void startIncomingRingtone() {
    try {
      _bridge?.callMethod('startIncomingRingtone'.toJS);
    } catch (_) {}
  }

  @override
  void stopTones() {
    try {
      _bridge?.callMethod('stopTones'.toJS);
    } catch (_) {}
  }

  @override
  void playConnectTone() {
    try {
      _bridge?.callMethod('playConnectTone'.toJS);
    } catch (_) {}
  }

  @override
  void playEndTone() {
    try {
      _bridge?.callMethod('playEndTone'.toJS);
    } catch (_) {}
  }

  @override
  void hangup() {
    try {
      _bridge?.callMethod('hangup'.toJS);
    } catch (_) {}
  }
}

MashwarVoiceEngine createPlatformVoiceEngine() => PlatformMashwarVoiceEngine();
