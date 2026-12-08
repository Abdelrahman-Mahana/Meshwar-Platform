import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/constants/app_colors.dart';
import '../state/auth_provider.dart';
import '../providers/call_provider.dart';

/// Unified 1-tap call launcher for MASHWAR.
///
/// Primary path: starts a real-time in-app WebRTC voice call via [CallProvider]
/// so the driver/peer's app rings immediately and establishes a live audio link.
/// Fallback path: if `peerId` is missing, user is calling themselves, or
/// [CallProvider] is not mounted in a minimal widget harness, gracefully dials
/// `tel:` or copies the phone number.
class MashwarCallLauncher {
  MashwarCallLauncher._();

  static String normalizePhone(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return '';
    if (cleaned.startsWith('+')) return cleaned;
    if (cleaned.startsWith('00966')) return '+966${cleaned.substring(5)}';
    if (cleaned.length == 10 && cleaned.startsWith('05')) {
      return '+966${cleaned.substring(1)}';
    }
    if (cleaned.length == 9 && cleaned.startsWith('5')) return '+966$cleaned';
    if (cleaned.length == 8) return '+966$cleaned';
    return '+$cleaned';
  }

  static Future<bool> callPeer(
    BuildContext context, {
    required String peerId,
    required String peerName,
    String peerPhone = '',
    String contextType = 'ride',
    String contextId = '',
    String tripRoute = '',
    required bool isAr,
  }) async {
    CallProvider? callProvider;
    AuthProvider? authProvider;
    try {
      callProvider = context.read<CallProvider>();
    } catch (_) {
      callProvider = null;
    }
    try {
      authProvider = context.read<AuthProvider>();
    } catch (_) {
      authProvider = null;
    }

    final cleanPeerId = peerId.trim();

    if (callProvider != null) {
      // Ensure CallProvider has synced current user info even in partial harnesses
      if (callProvider.currentUserId.isEmpty && authProvider != null) {
        final u = authProvider.user;
        if (u.id.trim().isNotEmpty) {
          callProvider.syncAuthSession(
            uid: u.id,
            fullName: u.fullName,
            phone: u.phone,
          );
        }
      }

      if (cleanPeerId.isNotEmpty &&
          callProvider.currentUserId.isNotEmpty &&
          cleanPeerId != callProvider.currentUserId) {
        return callProvider.startCall(
          calleeId: cleanPeerId,
          calleeName: peerName,
          calleePhone: peerPhone,
          contextType: contextType,
          contextId: contextId,
          tripRoute: tripRoute,
        );
      }

      if (cleanPeerId.isNotEmpty &&
          cleanPeerId == callProvider.currentUserId) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'أنت صاحب هذه الرحلة — لا يمكنك الاتصال بنفسك.'
                  : 'You are the owner of this trip — you cannot call yourself.',
            ),
            backgroundColor: AppColors.navy,
          ),
        );
        return false;
      }
    }

    // Fallback: Carrier dialer (`tel:`) or clipboard copy
    final dialable = normalizePhone(peerPhone);
    if (dialable.isEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تعذّر بدء الاتصال حالياً — تأكد من تسجيل الدخول.'
                : 'Unable to place call right now — please sign in first.',
          ),
          backgroundColor: AppColors.navy,
        ),
      );
      return false;
    }

    final telUri = Uri(scheme: 'tel', path: dialable);
    bool launched = false;
    try {
      launched = await launchUrl(telUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }
    if (!launched && context.mounted) {
      try {
        await Clipboard.setData(ClipboardData(text: dialable));
      } catch (_) {}
      if (!context.mounted) return false;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'رقم $peerName: $dialable — تم نسخه للاتصال المباشر'
                : '$peerName number: $dialable — copied to clipboard',
          ),
          backgroundColor: AppColors.navy,
        ),
      );
    }
    return launched;
  }
}
