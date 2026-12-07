import 'dart:async';
import '../../../models/voice_call_model.dart';
import '../contracts/i_call_repository.dart';

/// Reactive in-memory voice call signaling repository (used in tests & offline dev mode).
class CallRepositoryImpl implements ICallRepository {
  final Map<String, VoiceCallModel> _calls = {};
  final Map<String, List<VoiceCallIceCandidate>> _callerCandidates = {};
  final Map<String, List<VoiceCallIceCandidate>> _calleeCandidates = {};

  final StreamController<void> _callsChangeController =
      StreamController<void>.broadcast();
  final StreamController<String> _candidatesChangeController =
      StreamController<String>.broadcast();

  VoiceCallModel? getCallSync(String callId) => _calls[callId];

  @override
  Future<void> createCall(VoiceCallModel call) async {
    _calls[call.id] = call;
    _callerCandidates.putIfAbsent(call.id, () => []);
    _calleeCandidates.putIfAbsent(call.id, () => []);
    _callsChangeController.add(null);
  }

  @override
  Future<void> updateCall(String callId, Map<String, dynamic> updates) async {
    final existing = _calls[callId];
    if (existing == null) return;

    final merged = <String, dynamic>{
      ...existing.toCreateMap(),
      ...updates,
    };
    _calls[callId] = VoiceCallModel.fromMap(merged, docId: callId);
    _callsChangeController.add(null);
  }

  @override
  Stream<VoiceCallModel?> watchCall(String callId) {
    late StreamController<VoiceCallModel?> controller;
    StreamSubscription<void>? sub;

    void emit() {
      if (!controller.isClosed) {
        controller.add(_calls[callId]);
      }
    }

    controller = StreamController<VoiceCallModel?>.broadcast(
      onListen: () {
        emit();
        sub = _callsChangeController.stream.listen((_) => emit());
      },
      onCancel: () {
        sub?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Stream<List<VoiceCallModel>> watchIncomingCalls(String userId) {
    late StreamController<List<VoiceCallModel>> controller;
    StreamSubscription<void>? sub;

    void emit() {
      if (controller.isClosed) return;
      final incoming = _calls.values
          .where((c) =>
              c.calleeId == userId && c.status == VoiceCallStatus.ringing)
          .toList()
        ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
      controller.add(incoming);
    }

    controller = StreamController<List<VoiceCallModel>>.broadcast(
      onListen: () {
        emit();
        sub = _callsChangeController.stream.listen((_) => emit());
      },
      onCancel: () {
        sub?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Future<void> addIceCandidate({
    required String callId,
    required bool isCaller,
    required VoiceCallIceCandidate candidate,
  }) async {
    final target = isCaller ? _callerCandidates : _calleeCandidates;
    target.putIfAbsent(callId, () => []).add(candidate);
    _candidatesChangeController.add(callId);
  }

  @override
  Stream<List<VoiceCallIceCandidate>> watchIceCandidates({
    required String callId,
    required bool fromCaller,
  }) {
    late StreamController<List<VoiceCallIceCandidate>> controller;
    StreamSubscription<String>? sub;

    void emit() {
      if (controller.isClosed) return;
      final list = fromCaller
          ? (_callerCandidates[callId] ?? const <VoiceCallIceCandidate>[])
          : (_calleeCandidates[callId] ?? const <VoiceCallIceCandidate>[]);
      controller.add(List<VoiceCallIceCandidate>.unmodifiable(list));
    }

    controller = StreamController<List<VoiceCallIceCandidate>>.broadcast(
      onListen: () {
        emit();
        sub = _candidatesChangeController.stream
            .where((id) => id == callId)
            .listen((_) => emit());
      },
      onCancel: () {
        sub?.cancel();
      },
    );
    return controller.stream;
  }

  void clear() {
    _calls.clear();
    _callerCandidates.clear();
    _calleeCandidates.clear();
    _callsChangeController.add(null);
  }
}
