import '../../../models/voice_call_model.dart';

/// Signaling repository contract for real-time in-app MASHWAR voice calls.
abstract class ICallRepository {
  Future<void> createCall(VoiceCallModel call);

  Future<void> updateCall(String callId, Map<String, dynamic> updates);

  Stream<VoiceCallModel?> watchCall(String callId);

  Stream<List<VoiceCallModel>> watchIncomingCalls(String userId);

  Future<void> addIceCandidate({
    required String callId,
    required bool isCaller,
    required VoiceCallIceCandidate candidate,
  });

  Stream<List<VoiceCallIceCandidate>> watchIceCandidates({
    required String callId,
    required bool fromCaller,
  });
}
