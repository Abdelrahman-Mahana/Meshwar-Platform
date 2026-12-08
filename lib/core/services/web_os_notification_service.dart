import 'package:flutter/foundation.dart';

import 'web_os_notification_service_stub.dart'
    if (dart.library.js_interop) 'web_os_notification_service_web.dart';

/// Platform-agnostic bridge contract for browser/PWA OS-level notifications.
abstract class WebOsNotificationBridge {
  bool get isSupported;

  /// Returns `'default'`, `'granted'`, `'denied'`, or `'unsupported'`.
  String getPermission();

  /// Requests OS notification permission and registers the dedicated SW.
  Future<String> requestPermission();

  /// Displays a real OS-level notification banner.
  Future<bool> showNotification({
    required String title,
    required String body,
    String? tag,
    String? url,
    bool isUrgent = false,
  });

  /// Attaches a one-time passive user-gesture listener to request permission
  /// if permission is currently `'default'`.
  void bindAutoRequestOnFirstTap();
}

/// Manages real mobile/desktop OS-level notification banners for MASHWAR's PWA.
///
/// Features:
/// - Tracks [_sessionStartedAt] so historical Firestore documents loaded on
///   initial login never spam the user.
/// - Deduplicates notifications in-memory via [_shownTags].
/// - Publishes reactive permission updates via [permissionNotifier].
class WebOsNotificationService {
  WebOsNotificationService({WebOsNotificationBridge? bridge})
      : _bridge = bridge ?? createPlatformWebOsNotificationBridge() {
    permissionNotifier = ValueNotifier<String>(_bridge.getPermission());
  }

  static final WebOsNotificationService instance = WebOsNotificationService();

  static const int _maxTrackedTags = 500;

  final WebOsNotificationBridge _bridge;
  final Set<String> _shownTags = <String>{};

  late final ValueNotifier<String> permissionNotifier;

  String? _activeUserId;
  DateTime? _sessionStartedAt;

  bool get isSupported => _bridge.isSupported;

  String get permission => _bridge.getPermission();

  String? get activeUserId => _activeUserId;

  DateTime? get sessionStartedAt => _sessionStartedAt;

  /// Starts or switches the authenticated notification session.
  ///
  /// Resets deduplication tags and records [_sessionStartedAt] so only
  /// brand-new events arriving after login trigger OS banners.
  void startSession(String userId) {
    final cleanUid = userId.trim();
    if (cleanUid.isEmpty) {
      endSession();
      return;
    }
    if (_activeUserId == cleanUid && _sessionStartedAt != null) {
      refreshPermission();
      return;
    }
    _activeUserId = cleanUid;
    _sessionStartedAt = DateTime.now().toUtc();
    _shownTags.clear();
    refreshPermission();
    if (isSupported && permission == 'default') {
      _bridge.bindAutoRequestOnFirstTap();
    }
  }

  /// Clears session state on sign-out.
  void endSession() {
    _activeUserId = null;
    _sessionStartedAt = null;
    _shownTags.clear();
    refreshPermission();
  }

  /// Refreshes [permissionNotifier] from the underlying browser permission.
  void refreshPermission() {
    final current = _bridge.getPermission();
    if (permissionNotifier.value != current) {
      permissionNotifier.value = current;
    }
  }

  /// Requests OS notification permission (must be called from a user gesture).
  Future<String> requestPermission() async {
    final result = await _bridge.requestPermission();
    permissionNotifier.value = result;
    return result;
  }

  /// Returns `true` if [timestamp] occurred after the current login session began.
  bool isAfterSessionStart(DateTime? timestamp) {
    final startedAt = _sessionStartedAt;
    if (startedAt == null || timestamp == null) return false;
    return timestamp
        .toUtc()
        .isAfter(startedAt.subtract(const Duration(seconds: 2)));
  }

  /// Displays an OS notification banner once per unique [tag].
  Future<bool> showOnce({
    required String tag,
    required String title,
    required String body,
    String? url,
    bool isUrgent = false,
  }) async {
    final cleanTag = tag.trim();
    if (cleanTag.isEmpty || _shownTags.contains(cleanTag)) {
      return false;
    }
    refreshPermission();
    if (!isSupported || permission != 'granted') {
      return false;
    }

    if (_shownTags.length >= _maxTrackedTags) {
      _shownTags.clear();
    }
    _shownTags.add(cleanTag);

    return _bridge.showNotification(
      title: title,
      body: body,
      tag: cleanTag,
      url: url,
      isUrgent: isUrgent,
    );
  }
}
