import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../models/voice_call_model.dart';
import '../../contracts/i_call_repository.dart';

/// Live Firestore WebRTC signaling repository backed by `voice_calls/{callId}`.
class FirebaseCallRepository implements ICallRepository {
  FirebaseCallRepository({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _callsRef =>
      _firestore.collection('voice_calls');

  @override
  Future<void> createCall(VoiceCallModel call) async {
    final data = call.toCreateMap()
      ..['createdAt'] = FieldValue.serverTimestamp()
      ..['updatedAt'] = FieldValue.serverTimestamp();
    await _callsRef.doc(call.id).set(data);
  }

  @override
  Future<void> updateCall(String callId, Map<String, dynamic> updates) async {
    final payload = Map<String, dynamic>.from(updates)
      ..['updatedAt'] = FieldValue.serverTimestamp();
    await _callsRef.doc(callId).update(payload);
  }

  @override
  Stream<VoiceCallModel?> watchCall(String callId) {
    return _callsRef.doc(callId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return VoiceCallModel.fromMap(snap.data()!, docId: snap.id);
    });
  }

  @override
  Stream<List<VoiceCallModel>> watchIncomingCalls(String userId) {
    if (userId.trim().isEmpty) {
      return Stream<List<VoiceCallModel>>.value(const []);
    }
    // Two equality filters only (no orderBy) -> zero composite index required!
    return _callsRef
        .where('calleeId', isEqualTo: userId)
        .where('status', isEqualTo: VoiceCallStatus.ringing.wireValue)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => VoiceCallModel.fromMap(d.data(), docId: d.id))
          .toList()
        ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
      return list;
    });
  }

  @override
  Future<void> addIceCandidate({
    required String callId,
    required bool isCaller,
    required VoiceCallIceCandidate candidate,
  }) async {
    final subCol = isCaller ? 'callerCandidates' : 'calleeCandidates';
    await _callsRef.doc(callId).collection(subCol).add({
      ...candidate.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Stream<List<VoiceCallIceCandidate>> watchIceCandidates({
    required String callId,
    required bool fromCaller,
  }) {
    final subCol = fromCaller ? 'callerCandidates' : 'calleeCandidates';
    return _callsRef
        .doc(callId)
        .collection(subCol)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => VoiceCallIceCandidate.fromMap(d.id, d.data()))
            .toList());
  }
}
