import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

/// Non-web platform fallback for picking general files without adding extra packages.
Future<({Uint8List bytes, String fileName, String mimeType})?> pickPlatformFile({
  required String accept,
}) async {
  try {
    final picker = ImagePicker();
    final xfile = await picker.pickMedia();
    if (xfile == null) return null;
    final bytes = await xfile.readAsBytes();
    return (
      bytes: bytes,
      fileName: xfile.name,
      mimeType: xfile.mimeType ?? '',
    );
  } catch (_) {
    return null;
  }
}

/// Non-web download hook (handled by `url_launcher` in the main service).
Future<bool> triggerPlatformDownload({
  required String url,
  required String fileName,
}) async {
  return false;
}
