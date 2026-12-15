import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/mashwar_animations.dart';
import '../../models/voice_call_model.dart';
import '../../providers/call_provider.dart';
import '../../state/settings_provider.dart';

/// Full-screen Executive Deep Royal Navy in-app WebRTC voice call interface for MASHWAR.
class VoiceCallScreen extends StatefulWidget {
  const VoiceCallScreen({super.key});

  @override
  State<VoiceCallScreen> createState() => _VoiceCallScreenState();
}

class _VoiceCallScreenState extends State<VoiceCallScreen>
    with SingleTickerProviderStateMixin {
  static const Color _royalNavyTop = Color(0xFF0A2240);
  static const Color _royalNavyMid = Color(0xFF081B33);
  static const Color _royalNavyBottom = Color(0xFF061320);
  static const Color _saudiGold = Color(0xFFF5A524);
  static const Color _emerald = Color(0xFF0D9488);
  static const Color _crimsonEnd = Color(0xFFDC2626);

  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  String _normalizePhone(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return '';
    if (cleaned.startsWith('+')) return cleaned;
    if (cleaned.length == 8) return '+966$cleaned';
    return '+$cleaned';
  }

  Future<void> _launchCarrierFallback(
    BuildContext context,
    String rawPhone,
    bool isAr,
  ) async {
    final normalized = _normalizePhone(rawPhone);
    if (normalized.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: normalized);
    bool launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }
    if (!launched && context.mounted) {
      try {
        await Clipboard.setData(ClipboardData(text: normalized));
      } catch (_) {}
      if (!context.mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم نسخ رقم الهاتف للاتصال المباشر: $normalized'
                : 'Phone number copied for direct dialing: $normalized',
          ),
          backgroundColor: AppColors.navy,
        ),
      );
    }
  }

  String _statusLabel(
    CallProvider callProvider,
    VoiceCallModel call,
    bool isAr,
  ) {
    switch (call.status) {
      case VoiceCallStatus.ringing:
        return callProvider.isOutgoing
            ? (isAr ? 'جاري الرنين لدى الطرف الآخر...' : 'Ringing...')
            : (isAr ? 'مكالمة واردة...' : 'Incoming call...');
      case VoiceCallStatus.connecting:
        return isAr ? 'جاري التوصيل الصوتي...' : 'Connecting audio...';
      case VoiceCallStatus.connected:
        return isAr
            ? 'متصل · ${callProvider.formattedDuration}'
            : 'Connected · ${callProvider.formattedDuration}';
      case VoiceCallStatus.declined:
        return isAr ? 'تم رفض المكالمة' : 'Call Declined';
      case VoiceCallStatus.missed:
        return isAr ? 'لم يتم الرد على المكالمة' : 'No Answer';
      case VoiceCallStatus.busy:
        return isAr ? 'الطرف الآخر في مكالمة أخرى' : 'User Busy';
      case VoiceCallStatus.ended:
        if (callProvider.elapsedSeconds > 0) {
          return isAr
              ? 'انتهت المكالمة · ${callProvider.formattedDuration}'
              : 'Call Ended · ${callProvider.formattedDuration}';
        }
        return isAr ? 'انتهت المكالمة' : 'Call Ended';
    }
  }

  Color _statusAccent(VoiceCallStatus status) {
    switch (status) {
      case VoiceCallStatus.connected:
        return _emerald;
      case VoiceCallStatus.ringing:
      case VoiceCallStatus.connecting:
        return _saudiGold;
      case VoiceCallStatus.declined:
      case VoiceCallStatus.missed:
      case VoiceCallStatus.busy:
      case VoiceCallStatus.ended:
        return const Color(0xFFEF4444);
    }
  }

  @override
  Widget build(BuildContext context) {
    final callProvider = context.watch<CallProvider>();
    final call = callProvider.activeCall;
    if (call == null) return const SizedBox.shrink();

    final isAr = context.select<SettingsProvider, bool>((s) => s.isArabic);
    final peerName =
        callProvider.isOutgoing ? call.calleeName : call.callerName;
    final peerPhone =
        callProvider.isOutgoing ? call.calleePhone : call.callerPhone;
    final peerId = callProvider.isOutgoing ? call.calleeId : call.callerId;
    final initials = peerName.trim().isNotEmpty
        ? peerName.trim().characters.first.toUpperCase()
        : 'M';
    final statusColor = _statusAccent(call.status);
    final isTerminal = call.status.isTerminal;

    return Material(
      key: const ValueKey('voice_call_screen'),
      color: _royalNavyBottom,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _royalNavyTop,
              _royalNavyMid,
              _royalNavyBottom,
            ],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxHeight < 640;
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: isCompact ? 14 : 22,
                  vertical: isCompact ? 10 : 20,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: math.max(
                      0,
                      constraints.maxHeight - (isCompact ? 20 : 40),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Top Bar: Tactile Minimize + Encrypted Saudi HD Voice Pill
                      Row(
                        children: [
                          if (!isTerminal)
                            Semantics(
                              button: true,
                              label:
                                  isAr ? 'تصغير المكالمة' : 'Minimize call',
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: IconButton(
                                  key: const ValueKey('voice_call_minimize_btn'),
                                  onPressed: () =>
                                      callProvider.setMinimized(true),
                                  style: IconButton.styleFrom(
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.1),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      side: BorderSide(
                                        color: Colors.white
                                            .withValues(alpha: 0.16),
                                      ),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 24,
                                  ),
                                ),
                              ),
                            )
                          else
                            const SizedBox(width: 44),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: _saudiGold.withValues(alpha: 0.3),
                                  ),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.lock_rounded,
                                        size: 13,
                                        color: _saudiGold,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        isAr
                                            ? 'مكالمة رفيقك المشفّرة · HD'
                                            : 'RAFEEQAK Secure HD',
                                        maxLines: 1,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 44),
                        ],
                      ),

                      SizedBox(height: isCompact ? 12 : 24),

                      // Center Hero Group: Breathing Voice-Level Rings + Avatar + Status Pill
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedBuilder(
                            animation: _pulseCtrl,
                            builder: (context, child) {
                              final showPulse = !isTerminal;
                              final audioBoost =
                                  call.status == VoiceCallStatus.connected
                                      ? (callProvider.audioLevel * 24.0)
                                      : 0.0;
                              final breathe = showPulse
                                  ? 0.5 -
                                      0.5 *
                                          math.cos(
                                            _pulseCtrl.value * 2 * math.pi,
                                          )
                                  : 0.0;
                              final outerRing = (isCompact ? 132.0 : 182.0) +
                                  (breathe * 16.0) +
                                  audioBoost;
                              final midRing = (isCompact ? 112.0 : 150.0) +
                                  (breathe * 10.0) +
                                  (audioBoost * 0.6);
                              final innerRing = (isCompact ? 94.0 : 124.0) +
                                  (breathe * 5.0) +
                                  (audioBoost * 0.3);

                              return SizedBox(
                                width: isCompact ? 156 : 216,
                                height: isCompact ? 156 : 216,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    if (showPulse)
                                      Container(
                                        width: outerRing,
                                        height: outerRing,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: statusColor.withValues(
                                            alpha: 0.05 + (breathe * 0.05),
                                          ),
                                          border: Border.all(
                                            color: statusColor.withValues(
                                              alpha: 0.14 + (breathe * 0.08),
                                            ),
                                            width: 1,
                                          ),
                                        ),
                                      ),
                                    if (showPulse)
                                      Container(
                                        width: midRing,
                                        height: midRing,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: statusColor.withValues(
                                            alpha: 0.1 + (breathe * 0.06),
                                          ),
                                        ),
                                      ),
                                    if (showPulse)
                                      Container(
                                        width: innerRing,
                                        height: innerRing,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: statusColor.withValues(
                                            alpha: 0.15 + (breathe * 0.08),
                                          ),
                                        ),
                                      ),
                                    child!,
                                  ],
                                ),
                              );
                            },
                            child: Container(
                              width: isCompact ? 80 : 108,
                              height: isCompact ? 80 : 108,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF193C66),
                                    _royalNavyTop,
                                  ],
                                ),
                                border: Border.all(
                                  color: statusColor.withValues(alpha: 0.85),
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: statusColor.withValues(alpha: 0.32),
                                    blurRadius: 28,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                initials,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isCompact ? 30 : 40,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),

                          SizedBox(height: isCompact ? 10 : 18),

                          // Peer Name
                          Text(
                            peerName,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isCompact ? 20 : 26,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),

                          if (call.tripRoute.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.12),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.route_rounded,
                                    size: 14,
                                    color: _saudiGold,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      call.tripRoute,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFFE2E8F0),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 12),

                          // Clear Saudi Executive Status Pill
                          Container(
                            key: const ValueKey('voice_call_status_badge'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: statusColor.withValues(alpha: 0.48),
                              ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: statusColor,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: statusColor.withValues(
                                            alpha: 0.65,
                                          ),
                                          blurRadius: 6,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _statusLabel(callProvider, call, isAr),
                                    maxLines: 1,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          if (!callProvider.micGranted && !isTerminal) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: _saudiGold.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _saudiGold.withValues(alpha: 0.42),
                                ),
                              ),
                              child: Text(
                                isAr
                                    ? 'تنبيه: يرجى السماح بصلاحية الميكروفون في المتصفح للتحدث بصوتك.'
                                    : 'Note: Allow microphone access in your browser to speak.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFFFDE68A),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),

                      SizedBox(height: isCompact ? 14 : 24),

                      // Bottom Tactile Action Dock
                      if (!isTerminal)
                        _buildActiveControls(
                          context: context,
                          callProvider: callProvider,
                          peerPhone: peerPhone,
                          isAr: isAr,
                          isCompact: isCompact,
                        )
                      else
                        _buildTerminalControls(
                          context: context,
                          callProvider: callProvider,
                          call: call,
                          peerId: peerId,
                          peerName: peerName,
                          peerPhone: peerPhone,
                          isAr: isAr,
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildActiveControls({
    required BuildContext context,
    required CallProvider callProvider,
    required String peerPhone,
    required bool isAr,
    required bool isCompact,
  }) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 420),
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 14 : 20,
        vertical: isCompact ? 14 : 20,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: isCompact ? 16 : 22,
            runSpacing: 12,
            children: [
              _CallControlCircle(
                buttonKey: const ValueKey('voice_call_mute_btn'),
                icon: callProvider.isMuted
                    ? Icons.mic_off_rounded
                    : Icons.mic_rounded,
                label: callProvider.isMuted
                    ? (isAr ? 'مكتوم' : 'Muted')
                    : (isAr ? 'كتم' : 'Mute'),
                isActive: callProvider.isMuted,
                activeColor: _saudiGold,
                activeIconColor: _royalNavyTop,
                onTap: callProvider.toggleMute,
              ),
              _CallControlCircle(
                buttonKey: const ValueKey('voice_call_speaker_btn'),
                icon: callProvider.isSpeakerOn
                    ? Icons.volume_up_rounded
                    : Icons.volume_down_rounded,
                label: isAr ? 'السماعة' : 'Speaker',
                isActive: callProvider.isSpeakerOn,
                activeColor: _emerald,
                activeIconColor: Colors.white,
                onTap: callProvider.toggleSpeaker,
              ),
              if (peerPhone.trim().isNotEmpty)
                _CallControlCircle(
                  buttonKey: const ValueKey('voice_call_carrier_btn'),
                  icon: Icons.dialpad_rounded,
                  label: isAr ? 'اتصال هاتفي' : 'Phone',
                  isActive: false,
                  onTap: () => _launchCarrierFallback(context, peerPhone, isAr),
                ),
            ],
          ),
          SizedBox(height: isCompact ? 16 : 22),
          MashwarPressable(
            key: const ValueKey('voice_call_end_btn'),
            borderRadius: BorderRadius.circular(36),
            pressedScale: 0.93,
            onTap: () => callProvider.endCall(),
            child: Container(
              width: isCompact ? 64 : 72,
              height: isCompact ? 64 : 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _crimsonEnd,
                boxShadow: [
                  BoxShadow(
                    color: _crimsonEnd.withValues(alpha: 0.48),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Icon(
                Icons.call_end_rounded,
                color: Colors.white,
                size: isCompact ? 28 : 32,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isAr ? 'إنهاء المكالمة' : 'End Call',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTerminalControls({
    required BuildContext context,
    required CallProvider callProvider,
    required VoiceCallModel call,
    required String peerId,
    required String peerName,
    required String peerPhone,
    required bool isAr,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              key: const ValueKey('voice_call_retry_btn'),
              onPressed: () {
                callProvider.startCall(
                  calleeId: peerId,
                  calleeName: peerName,
                  calleePhone: peerPhone,
                  contextType: call.contextType,
                  contextId: call.contextId,
                  tripRoute: call.tripRoute,
                );
              },
              style: FilledButton.styleFrom(
                backgroundColor: _emerald,
                foregroundColor: Colors.white,
                minimumSize: const Size(44, 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.phone_in_talk_rounded, size: 18),
              label: Text(
                isAr ? 'إعادة الاتصال' : 'Call Again',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (peerPhone.trim().isNotEmpty)
              OutlinedButton.icon(
                key: const ValueKey('voice_call_terminal_carrier_btn'),
                onPressed: () =>
                    _launchCarrierFallback(context, peerPhone, isAr),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  minimumSize: const Size(44, 48),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.phone_forwarded_rounded, size: 18),
                label: Text(
                  isAr ? 'اتصال هاتفي مباشر' : 'Direct Phone',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        TextButton(
          key: const ValueKey('voice_call_dismiss_btn'),
          onPressed: callProvider.dismissEndedCall,
          style: TextButton.styleFrom(
            foregroundColor: Colors.white.withValues(alpha: 0.85),
            minimumSize: const Size(44, 44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: Text(
            isAr ? 'إغلاق' : 'Close',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _CallControlCircle extends StatelessWidget {
  const _CallControlCircle({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
    this.activeColor = Colors.white,
    this.activeIconColor,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;
  final Color activeColor;
  final Color? activeIconColor;

  @override
  Widget build(BuildContext context) {
    final bg =
        isActive ? activeColor : Colors.white.withValues(alpha: 0.11);
    final fg = isActive
        ? (activeIconColor ??
            (activeColor == Colors.white
                ? const Color(0xFF0A2240)
                : Colors.white))
        : Colors.white;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MashwarPressable(
          key: buttonKey,
          borderRadius: BorderRadius.circular(32),
          pressedScale: 0.92,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: bg,
              border: Border.all(
                color: isActive
                    ? activeColor
                    : Colors.white.withValues(alpha: 0.18),
                width: 1.2,
              ),
              boxShadow: isActive
                  ? [
                      BoxShadow(
                        color: activeColor.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Icon(icon, color: fg, size: 25),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.86),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
