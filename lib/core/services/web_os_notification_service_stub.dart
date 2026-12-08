import 'web_os_notification_service.dart';

/// Non-web / VM stub implementation of [WebOsNotificationBridge].
class PlatformWebOsNotificationBridge implements WebOsNotificationBridge {
  @override
  bool get isSupported => false;

  @override
  String getPermission() => 'unsupported';

  @override
  Future<String> requestPermission() async => 'unsupported';

  @override
  Future<bool> showNotification({
    required String title,
    required String body,
    String? tag,
    String? url,
    bool isUrgent = false,
  }) async =>
      false;

  @override
  void bindAutoRequestOnFirstTap() {}
}

WebOsNotificationBridge createPlatformWebOsNotificationBridge() =>
    PlatformWebOsNotificationBridge();
