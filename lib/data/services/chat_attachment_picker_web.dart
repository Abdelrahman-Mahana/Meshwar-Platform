import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Web file picker backed by `package:web` (`HTMLInputElement(type='file')`).
///
/// Supports picking any document/file (PDF, DOC, XLSX, TXT, images, etc.)
/// with reliable cancel detection so the returned Future never hangs.
Future<({Uint8List bytes, String fileName, String mimeType})?> pickPlatformFile({
  required String accept,
}) {
  final completer =
      Completer<({Uint8List bytes, String fileName, String mimeType})?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = accept
    ..multiple = false;

  Timer? focusCancelTimer;
  late final JSFunction onWindowFocus;

  void finish(({Uint8List bytes, String fileName, String mimeType})? value) {
    focusCancelTimer?.cancel();
    web.window.removeEventListener('focus', onWindowFocus);
    if (!completer.isCompleted) {
      completer.complete(value);
    }
  }

  onWindowFocus = ((web.Event _) {
    focusCancelTimer?.cancel();
    focusCancelTimer = Timer(const Duration(milliseconds: 600), () {
      if (!completer.isCompleted) {
        final files = input.files;
        if (files == null || files.length == 0) {
          finish(null);
        }
      }
    });
  }).toJS;

  input.addEventListener(
    'cancel',
    ((web.Event _) => finish(null)).toJS,
  );

  Future<void> handleChange() async {
    focusCancelTimer?.cancel();
    try {
      final files = input.files;
      if (files == null || files.length == 0) {
        finish(null);
        return;
      }
      final file = files.item(0);
      if (file == null) {
        finish(null);
        return;
      }
      final jsBuffer = await file.arrayBuffer().toDart;
      final bytes = jsBuffer.toDart.asUint8List();
      finish((
        bytes: bytes,
        fileName: file.name,
        mimeType: file.type,
      ));
    } catch (_) {
      finish(null);
    }
  }

  input.addEventListener(
    'change',
    ((web.Event _) {
      unawaited(handleChange());
    }).toJS,
  );

  web.window.addEventListener('focus', onWindowFocus);
  input.click();
  return completer.future;
}

/// Rejects dangerous URI schemes and active-content `data:` MIME types before
/// creating a browser download anchor (`QA-SEC-11`).
bool isSafeDownloadUrl(String rawUrl) {
  final trimmed = rawUrl.trim();
  if (trimmed.isEmpty) return false;
  final normalized = trimmed.replaceAll(RegExp(r'[\x00-\x20]+'), '').toLowerCase();
  if (normalized.startsWith('javascript:')) return false;
  if (normalized.startsWith('data:text/html') ||
      normalized.startsWith('data:image/svg+xml') ||
      normalized.startsWith('data:application/xhtml+xml')) {
    return false;
  }
  return normalized.startsWith('https://') ||
      normalized.startsWith('http://') ||
      normalized.startsWith('blob:') ||
      normalized.startsWith('data:');
}

/// Triggers a direct browser file download (supports both `data:` URIs and HTTPS URLs).
Future<bool> triggerPlatformDownload({
  required String url,
  required String fileName,
}) async {
  if (!isSafeDownloadUrl(url)) {
    return false;
  }
  try {
    final anchor = web.HTMLAnchorElement()
      ..href = url.trim()
      ..download = fileName.trim().isEmpty ? 'attachment' : fileName.trim()
      ..target = '_blank'
      ..rel = 'noopener noreferrer'
      ..style.display = 'none';
    web.document.body?.appendChild(anchor);
    anchor.click();
    anchor.remove();
    return true;
  } catch (_) {
    return false;
  }
}
