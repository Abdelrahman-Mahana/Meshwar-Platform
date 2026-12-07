import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/config/app_environment.dart';

/// Structured error event captured by [MashwarErrorReporter].
class MashwarErrorEvent {
  final DateTime timestampUtc;
  final String entrypoint;
  final String source;
  final String errorType;
  final String message;
  final String? library;
  final String? context;
  final String? stackTrace;
  final bool fatal;
  final Map<String, dynamic> extras;

  const MashwarErrorEvent({
    required this.timestampUtc,
    required this.entrypoint,
    required this.source,
    required this.errorType,
    required this.message,
    this.library,
    this.context,
    this.stackTrace,
    this.fatal = false,
    this.extras = const {},
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'timestampUtc': timestampUtc.toIso8601String(),
        'environment': AppEnvironment.flavor.name,
        'entrypoint': entrypoint,
        'source': source,
        'errorType': errorType,
        'message': message,
        if (library != null && library!.isNotEmpty) 'library': library,
        if (context != null && context!.isNotEmpty) 'context': context,
        if (stackTrace != null && stackTrace!.isNotEmpty)
          'stackTrace': stackTrace,
        'fatal': fatal,
        if (extras.isNotEmpty) 'extras': extras,
      };
}

/// Structured application error reporter (`QA-REG-05`).
///
/// Captures Flutter framework, platform dispatcher, and repository errors into
/// a bounded in-memory ring buffer for diagnostics, and optionally posts JSON
/// telemetry to an HTTPS endpoint configured via
/// `--dart-define=ERROR_REPORTING_ENDPOINT=https://...`.
class MashwarErrorReporter {
  /// Compile-time optional HTTPS telemetry sink URL.
  static const String configuredEndpoint = String.fromEnvironment(
    'ERROR_REPORTING_ENDPOINT',
    defaultValue: '',
  );

  static const int defaultMaxBufferSize = 100;
  static const int _maxMessageLength = 1000;
  static const int _maxStackLength = 4000;

  static final MashwarErrorReporter instance = MashwarErrorReporter();

  final int maxBufferSize;
  final String _endpointOverride;
  final http.Client? _httpClient;
  final DateTime Function() _clock;
  final ListQueue<MashwarErrorEvent> _buffer = ListQueue<MashwarErrorEvent>();

  MashwarErrorReporter({
    this.maxBufferSize = defaultMaxBufferSize,
    String? endpoint,
    http.Client? httpClient,
    DateTime Function()? clock,
  })  : _endpointOverride = (endpoint ?? configuredEndpoint).trim(),
        _httpClient = httpClient,
        _clock = clock ?? (() => DateTime.now().toUtc());

  /// Resolved telemetry endpoint URI if and only if it is a valid `https://` URI.
  Uri? get telemetryEndpointUri => parseValidHttpsEndpoint(_endpointOverride);

  /// Validates that an error-reporting endpoint uses HTTPS with a non-empty host.
  static Uri? parseValidHttpsEndpoint(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    if (uri.scheme.toLowerCase() != 'https' || uri.host.trim().isEmpty) {
      return null;
    }
    return uri;
  }

  /// Unmodifiable snapshot of buffered error events (oldest to newest).
  List<MashwarErrorEvent> get bufferedEvents =>
      List<MashwarErrorEvent>.unmodifiable(_buffer);

  int get bufferedCount => _buffer.length;

  static String _clamp(String raw, int maxLen) {
    final trimmed = raw.trim();
    if (trimmed.length <= maxLen) return trimmed;
    return trimmed.substring(0, maxLen);
  }

  /// Records a structured error event into the ring buffer and dispatches it
  /// asynchronously to the configured HTTPS telemetry sink (if any).
  MashwarErrorEvent captureError(
    Object error, {
    StackTrace? stackTrace,
    String entrypoint = 'app',
    String source = 'runtime',
    String? library,
    String? context,
    bool fatal = false,
    Map<String, dynamic> extras = const {},
  }) {
    final event = MashwarErrorEvent(
      timestampUtc: _clock().toUtc(),
      entrypoint: entrypoint.trim().isEmpty ? 'app' : entrypoint.trim(),
      source: source.trim().isEmpty ? 'runtime' : source.trim(),
      errorType: error.runtimeType.toString(),
      message: _clamp(error.toString(), _maxMessageLength),
      library: library?.trim(),
      context: context?.trim(),
      stackTrace: stackTrace != null
          ? _clamp(stackTrace.toString(), _maxStackLength)
          : null,
      fatal: fatal,
      extras: Map<String, dynamic>.unmodifiable(extras),
    );

    if (maxBufferSize > 0) {
      while (_buffer.length >= maxBufferSize) {
        _buffer.removeFirst();
      }
      _buffer.addLast(event);
    }

    if (telemetryEndpointUri != null) {
      unawaited(dispatchEvent(event));
    }

    return event;
  }

  /// Convenience wrapper for [FlutterErrorDetails].
  MashwarErrorEvent captureFlutterError(
    FlutterErrorDetails details, {
    String entrypoint = 'app',
  }) {
    return captureError(
      details.exception,
      stackTrace: details.stack,
      entrypoint: entrypoint,
      source: 'flutter_error',
      library: details.library,
      context: details.context?.toDescription(),
      fatal: !details.silent,
    );
  }

  /// Posts a single [MashwarErrorEvent] to [telemetryEndpointUri] when configured.
  /// Returns `true` on HTTP 2xx delivery, `false` otherwise; never throws.
  Future<bool> dispatchEvent(MashwarErrorEvent event) async {
    final uri = telemetryEndpointUri;
    if (uri == null) return false;

    final ownsClient = _httpClient == null;
    final client = _httpClient ?? http.Client();
    try {
      final response = await client
          .post(
            uri,
            headers: const <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(event.toJson()),
          )
          .timeout(const Duration(seconds: 5));
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[MashwarErrorReporter] Telemetry dispatch skipped: $e');
      }
      return false;
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
  }

  /// Clears all buffered diagnostic error events.
  void clear() {
    _buffer.clear();
  }

  // ---------------------------------------------------------------------------
  // Static convenience facade backed by [instance]
  // ---------------------------------------------------------------------------

  static MashwarErrorEvent recordError(
    Object error, {
    StackTrace? stackTrace,
    String entrypoint = 'app',
    String source = 'runtime',
    String? library,
    String? context,
    bool fatal = false,
    Map<String, dynamic> extras = const {},
  }) {
    return instance.captureError(
      error,
      stackTrace: stackTrace,
      entrypoint: entrypoint,
      source: source,
      library: library,
      context: context,
      fatal: fatal,
      extras: extras,
    );
  }

  static MashwarErrorEvent recordFlutterError(
    FlutterErrorDetails details, {
    String entrypoint = 'app',
  }) {
    return instance.captureFlutterError(details, entrypoint: entrypoint);
  }

  static List<MashwarErrorEvent> get recentErrors => instance.bufferedEvents;

  @visibleForTesting
  static void clearForTesting() {
    instance.clear();
  }
}
