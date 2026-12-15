import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/voice_call_model.dart';
import '../providers/call_provider.dart';
import '../state/settings_provider.dart';
import '../screens/call/voice_call_screen.dart';

/// Global call overlay host mounted in `MaterialApp.builder`.
///
/// Displays:
/// 1. Incoming call ringing banner over ANY screen when another user calls you.
/// 2. Minimized active-call floating pill at the top while browsing map/chat.
/// 3. Full-screen [VoiceCallScreen] when an active call is expanded.
class MashwarCallOverlayHost extends StatelessWidget {
  const MashwarCallOverlayHost({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final callProvider = context.watch<CallProvider>();
    final isAr = context.select<SettingsProvider, bool>((s) => s.isArabic);
    final incoming = callProvider.incomingCall;
    final active = callProvider.activeCall;

    return Stack(
      children: [
        child,

        // 1. Minimized Active Call Floating Bar
        if (active != null && callProvider.isMinimized)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const ValueKey('minimized_call_pill'),
                    onTap: () => callProvider.setMinimized(false),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF047857), Color(0xFF059669)],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.phone_in_talk_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              active.status == VoiceCallStatus.connected
                                  ? (isAr
                                      ? 'مكالمة جارية · ${callProvider.formattedDuration} · اضغط للعودة'
                                      : 'Active Call · ${callProvider.formattedDuration} · Tap to return')
                                  : (isAr
                                      ? 'جاري الاتصال بـ ${active.calleeName}...'
                                      : 'Calling ${active.calleeName}...'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () => callProvider.endCall(),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                color: Color(0xFFDC2626),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.call_end_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

        // 2. Full-Screen Active Voice Call UI
        if (active != null && !callProvider.isMinimized)
          const Positioned.fill(
            child: VoiceCallScreen(),
          ),

        // 3. Incoming Call Ringing Card (Highest Priority Overlay)
        if (incoming != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: _IncomingCallCard(
                  call: incoming,
                  isAr: isAr,
                  onAccept: callProvider.acceptIncomingCall,
                  onDecline: callProvider.declineIncomingCall,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _IncomingCallCard extends StatelessWidget {
  const _IncomingCallCard({
    required this.call,
    required this.isAr,
    required this.onAccept,
    required this.onDecline,
  });

  final VoiceCallModel call;
  final bool isAr;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final initials = call.callerName.trim().isNotEmpty
        ? call.callerName.trim().characters.first.toUpperCase()
        : 'M';

    return Material(
      key: const ValueKey('incoming_call_overlay'),
      color: Colors.transparent,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0B1420), Color(0xFF152D46)],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: const Color(0xFF10B981).withValues(alpha: 0.55),
                width: 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.38),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF10B981).withValues(alpha: 0.2),
                        border: Border.all(
                          color: const Color(0xFF10B981),
                          width: 2,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.ring_volume_rounded,
                                size: 14,
                                color: Color(0xFF34D399),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  isAr
                                      ? 'مكالمة صوتية واردة · رفيقك'
                                      : 'Incoming RAFEEQAK Voice Call',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF6EE7B7),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            call.callerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (call.tripRoute.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              call.tripRoute,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.72),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const ValueKey('incoming_call_decline_btn'),
                        onPressed: onDecline,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFDC2626),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.call_end_rounded, size: 18),
                        label: Text(
                          isAr ? 'رفض' : 'Decline',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        key: const ValueKey('incoming_call_accept_btn'),
                        onPressed: onAccept,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.call_rounded, size: 18),
                        label: Text(
                          isAr ? 'رد الآن' : 'Accept',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
