import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_environment.dart';
import 'chat_attachment_picker_stub.dart'
    if (dart.library.js_interop) 'chat_attachment_picker_web.dart'
    as platform_picker;

/// Bilingual exception for chat attachment picking & uploading errors.
class ChatAttachmentException implements Exception {
  final String code;
  final String messageAr;
  final String messageEn;

  const ChatAttachmentException({
    required this.code,
    required this.messageAr,
    required this.messageEn,
  });

  String localized(bool isAr) => isAr ? messageAr : messageEn;

  @override
  String toString() => 'ChatAttachmentException($code): $messageEn';
}

/// Represents a locally selected file or image before upload/sending.
@immutable
class PickedChatAttachment {
  final Uint8List bytes;
  final String fileName;
  final String mimeType;
  final String attachmentType; // 'image' or 'file'

  const PickedChatAttachment({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
    required this.attachmentType,
  });

  int get sizeBytes => bytes.lengthInBytes;
  bool get isImage => attachmentType == 'image';
  String get formattedSize => ChatAttachmentPicker.formatBytes(sizeBytes);
}

/// Represents an uploaded (or inline base64 fallback) chat attachment ready to persist.
@immutable
class UploadedChatAttachment {
  final String url;
  final String fileName;
  final String attachmentType; // 'image' or 'file'
  final int sizeBytes;
  final bool usedInlineFallback;

  const UploadedChatAttachment({
    required this.url,
    required this.fileName,
    required this.attachmentType,
    required this.sizeBytes,
    required this.usedInlineFallback,
  });
}

/// Cross-platform (Web + Mobile) chat file & image picker and uploader with
/// zero external file-picker dependencies.
///
/// - Photos & Camera: uses `image_picker` (with web HTML file input fallback).
/// - Any File / Document (PDF, DOC, XLSX, TXT, images, etc.): uses `package:web`
///   `HTMLInputElement(type='file')` on Web and `ImagePicker.pickMedia()` on mobile.
/// - Uploads to Firebase Storage (`/chat_attachments/{conversationId}/{uid}/{ts}_{safeName}`)
///   and seamlessly falls back to an inline `data:<mime>;base64,...` URI (capped at
///   `<= 350 KB`) whenever Firebase Storage is unavailable or not configured.
class ChatAttachmentPicker {
  static const int maxStorageUploadBytes = 15 * 1024 * 1024; // 15 MB
  static const int maxInlineFallbackBytes = 350 * 1024; // 350 KB

  static const Map<String, String> _extToMime = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'gif': 'image/gif',
    'heic': 'image/heic',
    'heif': 'image/heif',
    'pdf': 'application/pdf',
    'doc': 'application/msword',
    'docx':
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xls': 'application/vnd.ms-excel',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'ppt': 'application/vnd.ms-powerpoint',
    'pptx':
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'txt': 'text/plain',
    'csv': 'text/csv',
    'zip': 'application/zip',
    'rar': 'application/vnd.rar',
  };

  static ChatAttachmentPicker? _debugOverride;
  static bool _storageUnavailableInSession = false;

  @visibleForTesting
  static bool get isStorageCircuitBreakerOpen => _storageUnavailableInSession;

  @visibleForTesting
  static void resetStorageCircuitBreaker() {
    _storageUnavailableInSession = false;
  }

  /// Validates download/open URLs, rejecting `javascript:` and active-content
  /// `data:` MIME types (`text/html`, `image/svg+xml`, `application/xhtml+xml`).
  static bool isSafeAttachmentUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return false;
    final normalized =
        trimmed.replaceAll(RegExp(r'[\x00-\x20]+'), '').toLowerCase();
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

  @visibleForTesting
  static set debugOverride(ChatAttachmentPicker? override) {
    _debugOverride = override;
  }

  static ChatAttachmentPicker get instance =>
      _debugOverride ?? ChatAttachmentPicker();

  final FirebaseStorage? _injectedStorage;

  ChatAttachmentPicker({FirebaseStorage? storage})
      : _injectedStorage = storage;

  static String formatBytes(int? bytes) {
    if (bytes == null || bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(2)} MB';
  }

  static Uint8List? tryDecodeDataUri(String? url) {
    if (url == null) return null;
    final trimmed = url.trim();
    if (!trimmed.startsWith('data:')) return null;
    final commaIndex = trimmed.indexOf(',');
    if (commaIndex <= 0 || commaIndex >= trimmed.length - 1) return null;
    try {
      final header = trimmed.substring(0, commaIndex).toLowerCase();
      final payload = trimmed.substring(commaIndex + 1);
      if (header.contains(';base64')) {
        return base64Decode(payload);
      }
      return Uint8List.fromList(utf8.encode(Uri.decodeComponent(payload)));
    } catch (_) {
      return null;
    }
  }

  static String inferMimeType({
    required String fileName,
    String? explicitMime,
    Uint8List? bytes,
  }) {
    final cleanExplicit = explicitMime?.trim().toLowerCase() ?? '';
    if (cleanExplicit.isNotEmpty && cleanExplicit.contains('/')) {
      return cleanExplicit;
    }
    final dotIdx = fileName.lastIndexOf('.');
    if (dotIdx >= 0 && dotIdx < fileName.length - 1) {
      final ext = fileName.substring(dotIdx + 1).trim().toLowerCase();
      final mapped = _extToMime[ext];
      if (mapped != null) return mapped;
    }
    if (bytes != null) {
      if (bytes.length >= 3 &&
          bytes[0] == 0xFF &&
          bytes[1] == 0xD8 &&
          bytes[2] == 0xFF) {
        return 'image/jpeg';
      }
      if (bytes.length >= 8 &&
          bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4E &&
          bytes[3] == 0x47) {
        return 'image/png';
      }
      if (bytes.length >= 4 &&
          bytes[0] == 0x25 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x44 &&
          bytes[3] == 0x46) {
        return 'application/pdf';
      }
    }
    return 'application/octet-stream';
  }

  static bool isImageMimeOrName(String mimeType, String fileName) {
    final m = mimeType.trim().toLowerCase();
    if (m.startsWith('image/') && m != 'image/svg+xml') return true;
    final lower = fileName.trim().toLowerCase();
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.heic') ||
        lower.endsWith('.heif');
  }

  static String sanitizeSegment(String raw, {required String fallback}) {
    final cleaned = raw
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty ? fallback : cleaned;
  }

  static String sanitizeFileName(String raw, {required String fallbackExt}) {
    final base = raw.trim().split(RegExp(r'[/\\]')).last;
    if (base.isEmpty) {
      return 'attachment_${DateTime.now().millisecondsSinceEpoch}.$fallbackExt';
    }
    final dotIdx = base.lastIndexOf('.');
    if (dotIdx <= 0 || dotIdx == base.length - 1) {
      final stem = sanitizeSegment(base, fallback: 'file');
      return '$stem.$fallbackExt';
    }
    final stem = sanitizeSegment(base.substring(0, dotIdx), fallback: 'file');
    final ext = base
        .substring(dotIdx + 1)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    return '$stem.${ext.isEmpty ? fallbackExt : ext}';
  }

  /// Picks a photo from Gallery or Camera.
  Future<PickedChatAttachment?> pickImage({
    ImageSource source = ImageSource.gallery,
  }) async {
    try {
      final picker = ImagePicker();
      final xfile = await picker.pickImage(
        source: source,
        imageQuality: 78,
        maxWidth: 1600,
      );
      if (xfile != null) {
        final bytes = await xfile.readAsBytes();
        if (bytes.isEmpty) return null;
        final resolvedName = xfile.name.trim().isNotEmpty
            ? xfile.name.trim()
            : 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
        final mime = inferMimeType(
          fileName: resolvedName,
          explicitMime: xfile.mimeType,
          bytes: bytes,
        );
        return PickedChatAttachment(
          bytes: bytes,
          fileName: resolvedName,
          mimeType: mime.startsWith('image/') ? mime : 'image/jpeg',
          attachmentType: 'image',
        );
      }
      return null;
    } catch (_) {
      if (kIsWeb) {
        final picked = await platform_picker.pickPlatformFile(
          accept: 'image/*',
        );
        if (picked == null || picked.bytes.isEmpty) return null;
        final resolvedName = picked.fileName.trim().isNotEmpty
            ? picked.fileName.trim()
            : 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
        final mime = inferMimeType(
          fileName: resolvedName,
          explicitMime: picked.mimeType,
          bytes: picked.bytes,
        );
        return PickedChatAttachment(
          bytes: picked.bytes,
          fileName: resolvedName,
          mimeType: mime.startsWith('image/') ? mime : 'image/jpeg',
          attachmentType: 'image',
        );
      }
      return null;
    }
  }

  /// Picks any file or document (PDF, DOC, XLSX, TXT, images, etc.).
  Future<PickedChatAttachment?> pickAnyFile() async {
    final picked = await platform_picker.pickPlatformFile(accept: '*/*');
    if (picked == null || picked.bytes.isEmpty) return null;

    final resolvedName = picked.fileName.trim().isNotEmpty
        ? picked.fileName.trim()
        : 'file_${DateTime.now().millisecondsSinceEpoch}';
    final mime = inferMimeType(
      fileName: resolvedName,
      explicitMime: picked.mimeType,
      bytes: picked.bytes,
    );
    final isImg = isImageMimeOrName(mime, resolvedName);

    return PickedChatAttachment(
      bytes: picked.bytes,
      fileName: resolvedName,
      mimeType: mime,
      attachmentType: isImg ? 'image' : 'file',
    );
  }

  /// Uploads [attachment] to Firebase Storage under
  /// `/chat_attachments/{conversationId}/{userId}/{ts}_{safeName}`.
  ///
  /// If Firebase Storage is unavailable or not configured, seamlessly falls back
  /// to an inline `data:<mime>;base64,...` URI (enforcing `<= 350 KB`).
  Future<UploadedChatAttachment> uploadAttachment({
    required PickedChatAttachment attachment,
    required String conversationId,
    required String userId,
  }) async {
    if (attachment.bytes.isEmpty) {
      throw const ChatAttachmentException(
        code: 'empty-file',
        messageAr: 'الملف المحدد فارغ ولا يمكن إرساله.',
        messageEn: 'The selected file is empty and cannot be sent.',
      );
    }

    if (attachment.sizeBytes > maxStorageUploadBytes) {
      throw const ChatAttachmentException(
        code: 'file-too-large',
        messageAr: 'حجم الملف يتجاوز الحد الأقصى المسموح به (15 ميجابايت).',
        messageEn: 'File exceeds the maximum allowed size of 15 MB.',
      );
    }

    final cleanConv = sanitizeSegment(conversationId, fallback: 'chat');
    final cleanUid = sanitizeSegment(userId, fallback: 'user');
    final safeName = sanitizeFileName(
      attachment.fileName,
      fallbackExt: attachment.isImage ? 'jpg' : 'bin',
    );
    final ts = DateTime.now().toUtc().millisecondsSinceEpoch;
    final storagePath = 'chat_attachments/$cleanConv/$cleanUid/${ts}_$safeName';

    final shouldTryStorage = !_storageUnavailableInSession &&
        (_injectedStorage != null ||
            (AppEnvironment.isFirebaseRuntimeActive && _hasFirebaseApp()));

    if (shouldTryStorage) {
      try {
        final storage = _injectedStorage ?? FirebaseStorage.instance;
        final ref = storage.ref(storagePath);
        final metadata = SettableMetadata(
          contentType: attachment.mimeType,
          customMetadata: {
            'conversationId': cleanConv,
            'uploadedBy': cleanUid,
            'originalName': attachment.fileName,
          },
        );
        final snap = await ref
            .putData(attachment.bytes, metadata)
            .timeout(const Duration(seconds: 5));
        final downloadUrl =
            await snap.ref.getDownloadURL().timeout(const Duration(seconds: 5));
        if (downloadUrl.trim().isNotEmpty) {
          return UploadedChatAttachment(
            url: downloadUrl.trim(),
            fileName: attachment.fileName,
            attachmentType: attachment.attachmentType,
            sizeBytes: attachment.sizeBytes,
            usedInlineFallback: false,
          );
        }
      } catch (e) {
        _storageUnavailableInSession = true;
        if (kDebugMode) {
          debugPrint(
            '[ChatAttachmentPicker] Storage upload unavailable ($e); opening session circuit-breaker and falling back to inline data URI.',
          );
        }
      }
    }

    // Inline base64 data URI fallback when Storage is unavailable/unconfigured.
    if (attachment.sizeBytes > maxInlineFallbackBytes) {
      throw const ChatAttachmentException(
        code: 'inline-size-limit',
        messageAr:
            'تعذّر الرفع السحابي وحجم الملف يتجاوز 350 كيلوبايت. يرجى اختيار ملف أو صورة أصغر.',
        messageEn:
            'Cloud storage is currently unavailable and this file exceeds 350 KB. Please choose a smaller file.',
      );
    }

    final encoded = base64Encode(attachment.bytes);
    final dataUri = 'data:${attachment.mimeType};base64,$encoded';
    return UploadedChatAttachment(
      url: dataUri,
      fileName: attachment.fileName,
      attachmentType: attachment.attachmentType,
      sizeBytes: attachment.sizeBytes,
      usedInlineFallback: true,
    );
  }

  /// Opens or downloads an attachment URL (supports web blob/data downloads & `url_launcher`).
  Future<bool> openOrDownloadAttachment({
    required String url,
    required String fileName,
  }) async {
    final trimmed = url.trim();
    if (!isSafeAttachmentUrl(trimmed)) return false;

    if (kIsWeb && trimmed.startsWith('data:')) {
      return platform_picker.triggerPlatformDownload(
        url: trimmed,
        fileName: fileName,
      );
    }

    final uri = Uri.tryParse(trimmed);
    if (uri != null) {
      try {
        final launched =
            await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (launched) return true;
      } catch (_) {
        // Fall through to web anchor download if on web.
      }
    }

    if (kIsWeb) {
      return platform_picker.triggerPlatformDownload(
        url: trimmed,
        fileName: fileName,
      );
    }

    return false;
  }

  bool _hasFirebaseApp() {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}
