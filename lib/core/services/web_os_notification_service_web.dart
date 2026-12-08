import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'web_os_notification_service.dart';

/// Browser/PWA implementation backed by `web/js/mashwar_notifications_bridge.js`.
/// Uses `dart:js_interop_unsafe` matching `webrtc_voice_engine_web.dart`.
class PlatformWebOsNotificationBridge implements WebOsNotificationBridge {
  JSObject? get _bridge {
    try {
      final raw = globalContext.getProperty('MashwarNotifications'.toJS);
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

  @override
  String getPermission() {
    try {
      final bridge = _bridge;
      if (bridge == null) return 'unsupported';
      final res = bridge.callMethod('getPermission'.toJS);
      return (res as JSString?)?.toDart ?? 'unsupported';
    } catch (_) {
      return 'unsupported';
    }
  }

  @override
  Future<String> requestPermission() async {
    try {
      final bridge = _bridge;
      if (bridge == null) return 'unsupported';
      final promise =
          bridge.callMethod('requestPermission'.toJS) as JSPromise<JSString>;
      final jsStr = await promise.toDart;
      return jsStr.toDart;
    } catch (_) {
      return getPermission();
    }
  }

  @override
  Future<bool> showNotification({
    required String title,
    required String body,
    String? tag,
    String? url,
    bool isUrgent = false,
  }) async {
    try {
      final bridge = _bridge;
      if (bridge == null) return false;
      final promise = bridge.callMethodVarArgs(
        'showNotification'.toJS,
        [
          title.toJS,
          body.toJS,
          (tag ?? '').toJS,
          (url ?? '/').toJS,
          isUrgent.toJS,
        ],
      ) as JSPromise<JSBoolean>;
      final jsBool = await promise.toDart;
      return jsBool.toDart;
    } catch (_) {
      return false;
    }
  }

  @override
  void bindAutoRequestOnFirstTap() {
    try {
      _bridge?.callMethod('bindAutoRequestOnFirstTap'.toJS);
    } catch (_) {}
  }
}

WebOsNotificationBridge createPlatformWebOsNotificationBridge() =>
    PlatformWebOsNotificationBridge();
